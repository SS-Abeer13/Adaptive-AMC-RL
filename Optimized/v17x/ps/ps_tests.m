function ps_tests(part)
% ps_tests  The tests before any search (plan section 6). Prints PASS or FAIL only.
%   'qfit'    : hand-made cases for q_fit, through the real HARQ functions
%   'cal'     : Fixed and Context-joint-500 through evalPolicy_ps give the stored calibration scores
%               (cal500_single.txt, cal500_tables.txt); g2, g3: stored Fixed and Combined scores (added)
%   'same'    : traces 1-20, those two rules: same ACK and RX counts per user as evalPolicy_rc
%   'special' : traces 1-20, bit-identical: fit-rule(-2,-2,-2) = Fixed; fit-table filled from a fit-rule
%               = that fit-rule (three random settings, main and g3); time-table from the stored table =
%               the stored table
%   'hidden'  : changing SINR_true at TTI t and later does not change the offset chosen at t
%   'exact'   : evaluation traces 1-20: the stored rules equal their stored Amendment 17 values
%   'smoke'   : the scheme lists of the passes, built with made-up settings, run on a calibration trace
    cfg = ps_paths(); rc_mem('start'); a17_require_freeze(cfg);
    switch part
        case 'qfit',    qfit_cases();
        case 'cal',     cal(cfg);
        case 'same',    same(cfg);
        case 'special', special(cfg);
        case 'hidden',  hidden(cfg);
        case 'exact',   a17_assert_seeds(cfg); exact(cfg);
        case 'smoke',   smoke(cfg);
        otherwise, error('PS:part', 'unknown part %s', part);
    end
    rc_mem('end');
end

function report(name, ok)
    verdict = {'FAIL', 'PASS'};
    fprintf('ps test %-70s %s\n', name, verdict{ok + 1});
    assert(ok, 'PS:test', 'test failed: %s', name);
end

function qfit_cases()
    A = a17_point('main'); env = A.env; env.N = 1; env.pkt_period = 40;
    tbs = tbsFromMCSandRB_v17(0:14, env.total_RB * ones(1, 15));
    assert(all(diff(tbs) > 0), 'PS:tbs', 'block sizes are not increasing');
    report('a rest equal to a block size gives that CQI', ps_qfit(tbs(7), tbs) == 7);
    report('one bit more gives the next CQI', ps_qfit(tbs(7) + 1, tbs) == 8);
    report('a rest above the largest block gives Inf', isinf(ps_qfit(tbs(15) + 1, tbs)) && ps_qfit(tbs(15), tbs) == 15);
    % a second block after a partial one
    env.pkt_bits = tbs(6) + tbs(3);
    H = harqInit_v17(1, env); Q = trafficInit_v17(env, 1, 0); t = 0;
    while ~Q.has, t = t + 1; [Q, H] = trafficPre_v17(Q, t, env, H); end
    [H, Q] = harqTransmit_v17(6, 30, env.total_RB, H, Q, env, t, 1);          % CQI 6, succeeds
    report('a second block after a partial one: q_fit of the rest', Q.tx_rem == tbs(3) && ps_qfit(Q.tx_rem, tbs) == 3);
    % a block that is given up: Q.tx_rem is restored
    H = harqInit_v17(1, env); Q = trafficInit_v17(env, 1, 0); env.pkt_deadline = 1000; t = 0;
    while ~Q.has, t = t + 1; [Q, H] = trafficPre_v17(Q, t, env, H); end
    before = Q.tx_rem; off = 0; dropped = false;
    [H, Q] = harqTransmit_v17(6, -30, env.total_RB, H, Q, env, t, 0);         % fails
    after_tx = Q.tx_rem;
    for s = t+1:t+200
        [H, Q, off, ~, ~, dropEv] = harqFeedback_v17(H, Q, off, env, s, 0, 0);
        dropped = dropped || any(dropEv);
        if dropped, break; end
        if any(H.proc_isRetx(:)), [H, Q] = harqTransmit_v17(6, -30, env.total_RB, H, Q, env, s, 0); end
    end
    report('Q.tx_rem is restored after a block that was given up', ...
           dropped && after_tx == before - tbs(6) && Q.tx_rem == before && ps_qfit(Q.tx_rem, tbs) == ps_qfit(before, tbs));
end

function cal(cfg)
    single = fileread(fullfile(cfg.ds, 'cal500_single.txt'));
    want_f = str2double(regexp(single, 'Fixed-500: offset = [+-]?\d+ \| score = ([0-9.]+)', 'tokens', 'once'));
    tabs = fileread(fullfile(cfg.ds, 'cal500_tables.txt'));
    want_c = str2double(regexp(tabs, 'Context_joint_500=([0-9.]+)', 'tokens', 'once'));
    P = ps_point(cfg, 'main'); TR = ps_calib(cfg, P, 500);
    e = P.envC; e.fixed_offset = P.fixed_off;
    c = find(-5:3 == P.fixed_off);
    got = ps_score(TR, e, 'fixed', @(j, tid) 61000 + 100*tid + c);
    report('main: Fixed gives its stored calibration score', strcmp(sprintf('%.5f', got), sprintf('%.5f', want_f)));
    e = P.envC; e.ctxj_tab = P.stored(2).env.ctxj_tab;
    got = ps_score(TR, e, 'ctxj');
    report('main: Context-joint-500 gives its stored calibration score', strcmp(sprintf('%.5f', got), sprintf('%.5f', want_c)));
    for point = {'g2', 'g3'}
        P = ps_point(cfg, point{1}); TR = ps_calib(cfg, P, P.n_cal);
        S = load(fullfile(cfg.ck, 'g10', sprintf('calib_single_%s.mat', cellname(point{1}))));
        e = P.envC; c = find(-5:3 == P.fixed_off);
        got = ps_score(TR, e, 'fixed', @(j, tid) 61000 + 100*tid + c);
        report([point{1} ': Fixed gives its stored calibration score'], abs(got - S.out.fixed_score) < 1e-12);
        [tab, score] = a17_g10_table(cfg, cellname(point{1}));
        e = P.envC; e.ctxj_tab = tab;
        got = ps_score(TR, e, 'ctxj');
        report([point{1} ': Combined gives its stored calibration score'], abs(got - score) < 1e-12);
    end
end

function n = cellname(point)
    n = 'G2_hi_d10'; if strcmp(point, 'g3'), n = 'G3_lo_d18'; end
end

function same(cfg)
    P = ps_point(cfg, 'main'); TR = ps_calib(cfg, P, 20);
    types = {'fixed', 'ctxj'}; names = {'Fixed', 'Context-joint-500'};
    for i = 1:2
        e1 = P.envC; e1.fixed_offset = P.fixed_off; e1.ctxj_tab = P.stored(2).env.ctxj_tab;
        sets = {e1, P.stored(i).env}; label = {'calibration environment', 'evaluation environment'};
        for m = 1:2
            e = sets{m}; ok = true;
            for j = 1:20
                t = TR(j);
                rng(61500 + j, 'twister'); [~, ~, ~, ~, a] = evalPolicy_ps(types{i}, [], t.SINR, t.obsS, e, t.meta, t.U);
                rng(61500 + j, 'twister'); [~, ~, ~, ~, b] = evalPolicy_rc(types{i}, [], t.SINR, t.obsS, e, t.meta, t.U);
                x = rc_score(a, e.N); y = rc_score(b, e.N);
                ok = ok && sum(x.n) > 0 && isequal(x.n, y.n) && isequal(x.ack, y.ack) && isequal(x.rx, y.rx);
            end
            report(sprintf('%s, %s: ACK and RX counts as evalPolicy_rc', names{i}, label{m}), ok);
        end
    end
end

function r = run_one(ptype, e, t, seed, SINR)
    if nargin < 5, SINR = t.SINR; end
    rng(seed, 'twister');
    [tp, bler, err, act, info] = evalPolicy_ps(ptype, [], SINR, t.obsS, e, t.meta, t.U);
    r = struct('tp', tp, 'bler', bler, 'err', err, 'act', act, 'pkt', info.pkt, 'okU', info.okU, ...
               'resU', info.resU, 'sch', info.sch_log);
end

function ok = same_run(a, b, with_act)
    if ~with_act, a.act = []; b.act = []; a.sch(:, 2) = 0; b.sch(:, 2) = 0; end
    ok = ps_same_bits(a, b) && size(a.sch, 1) > 0;
end

function x = random_fitrule()
    x = zeros(2, 3);
    for p = 1:2
        ab = sort(randi([-4 2], 1, 2)); x(p, :) = [ab, randi([-4 2])];
    end
end

function special(cfg)
    P = ps_point(cfg, 'main'); TR = ps_calib(cfg, P, 20);
    e0 = P.envC; e0.fixed_offset = -2; e0.ps_fitrule = -2 * ones(2, 3);
    e1 = P.envC; e1.ctxj_tab = P.stored(2).env.ctxj_tab; e1.ps_timetab = ps_table72(e1.ctxj_tab);
    ok0 = true; ok1 = true;
    for j = 1:20
        t = TR(j);
        ok0 = ok0 && same_run(run_one('fitrule', e0, t, 61500 + j), run_one('fixed', e0, t, 61500 + j), false);
        ok1 = ok1 && same_run(run_one('timetab', e1, t, 61500 + j), run_one('ctxj', e1, t, 61500 + j), false);
    end
    report('fit-rule with a = b = o = -2 equals Fixed, bit-identical', ok0);
    report('time-table filled from the stored table equals the stored table, bit-identical', ok1);
    rng(20261229, 'twister'); X = {random_fitrule(), random_fitrule(), random_fitrule()};
    for point = {'main', 'g3'}
        P = ps_point(cfg, point{1}); TR = ps_calib(cfg, P, 20);
        for k = 1:3
            e = P.envC; e.ps_fitrule = X{k}; e.ps_fittab = ps_fill(P, X{k});
            ok = true;
            for j = 1:20
                t = TR(j);
                ok = ok && same_run(run_one('fittab', e, t, 61500 + j), run_one('fitrule', e, t, 61500 + j), true);
            end
            report(sprintf('%s: fit-table filled from random fit-rule %d equals it, bit-identical', point{1}, k), ok);
        end
    end
end

function hidden(cfg)
    rng(20261230, 'twister');
    for point = {'main', 'g2', 'g3'}
        P = ps_point(cfg, point{1}); TR = ps_calib(cfg, P, 3);
        types = {'fitrule', 'fittab'}; if strcmp(point{1}, 'main'), types{3} = 'timetab'; end
        e = P.envC; e.ps_fitrule = [-4 0 -2; -3 1 -1]; e.ps_fittab = randi([-4 2], 8, 4);
        e.ps_timetab = randi([-4 2], 6, 2, 3, 2);
        for i = 1:numel(types)
            ok = true; changed = false;
            for j = 1:3
                t = TR(j); a = run_one(types{i}, e, t, 61500 + j);
                for t0 = [150 600 1200]
                    t0 = min(t0, size(t.SINR, 1) - 50); %#ok<FXSET>
                    S2 = t.SINR; S2(t0:end, :) = S2(t0:end, :) - 25;
                    b = run_one(types{i}, e, t, 61500 + j, S2);
                    ok = ok && isequal(a.act(1:t0, :), b.act(1:t0, :));
                    changed = changed || ~isequal(a.pkt, b.pkt);
                end
            end
            report(sprintf('%s %s: no offset up to TTI t depends on SINR_true from t on', point{1}, types{i}), ok && changed);
        end
    end
end

function exact(cfg)
    for tag = {'main', 'g2', 'g3'}
        [A, P] = lq_schemes(tag{1});
        if strcmp(tag{1}, 'main'), keep = {'Context-joint-500', 'Fixed'}; else, keep = {'Combined'}; end
        C = A(ismember({A.name}, keep));
        assert(numel(C) == numel(keep), 'PS:stored', 'stored rules not found');
        bank = cfg.bank.(tag{1}); o = P.o; env = P.env; b0 = min(env.burn_in, o.simTime - 1);
        V = nan(20, numel(C));
        for j = 1:20
            [S, obsS, meta, U] = a17_bank_trace(bank, env, o, j);
            R = ps_run_trace(C, false(1, numel(C)), S, obsS, meta, U, b0, bank.dec + 100*j);
            V(j, :) = [R.value];
        end
        report(sprintf('%s: %s equal the stored A17 values on evaluation traces 1-20', tag{1}, strjoin(keep, ', ')), ...
               rc_exact(cfg, tag{1}, C, V) == 0);
    end
end

function smoke(cfg)
    J = ps_jobs();
    for tag = {'main', 'g2', 'g3'}
        P = ps_point(cfg, tag{1}); TR = ps_calib(cfg, P, 1); t = TR(1);
        rules = struct('name', {}, 'rule', {}, 'point', {}, 'ver', {}, 'x', {});
        label = struct('fitrule', 'Fit-rule', 'fittab', 'Fit-table', 'timetab', 'Time-table');
        for i = 1:size(J, 1)
            [rule, point, ver] = J{i, :};
            switch rule
                case 'fitrule', x = [-3 0 -2; -4 1 -1];
                case 'fittab',  x = -2 * ones(8, 4);
                case 'timetab', x = -2 * ones(6, 2, 3, 2);
            end
            rules(i) = struct('name', [label.(rule) '-' upper(ver)], 'rule', rule, 'point', point, 'ver', ver, 'x', x);
        end
        [C, A, ~, is_new] = ps_schemes(tag{1}, struct('rules', rules));
        b0 = min(A.env.burn_in, A.o.simTime - 1);
        R = ps_run_trace(C, is_new, t.SINR, t.obsS, t.meta, t.U, b0, 990000);
        want = [61:64]; if strcmp(tag{1}, 'main'), want = 61:66; end
        ok = isequal(sort([C(is_new).slot]), want) && numel(R) == numel(C) && all(isfinite([R.value])) && ...
             all(isfinite([R(is_new).qfit_share])) && all([R.oku_diff] == 0) && all([R.ack_not_rx] == 0);
        report(sprintf('%s: pass schemes run, slots as planned (made-up settings)', tag{1}), ok);
    end
end
