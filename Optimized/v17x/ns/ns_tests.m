function ns_tests(part)
% ns_tests  Tests 3 to 6 of the plan (tests 1 and 2: ns_train.py). Prints PASS or FAIL only.
%   'export' : test 3: d_load_model reproduces scikit-learn (1e-9) for the four LQ-hid models
%   'same'   : test 4: calibration traces 1-20, Fixed, Context-joint-500 and the frozen Fit-tables:
%              evalPolicy_ns equals evalPolicy_ps bit-identically
%   'nomtab' : test 5: Nominal-table
%   'exact'  : test 6: evaluation traces 1-20: the two stored schemes equal their stored values
%   'smoke'  : the scheme list of the pass, with made-up tables, on one calibration trace (added)
    cfg = ns_paths(); rc_mem('start'); a17_require_freeze(cfg);
    switch part
        case 'export', export(cfg);
        case 'same',   same(cfg);
        case 'nomtab', nomtab(cfg);
        case 'exact',  a17_assert_seeds(cfg); exact(cfg);
        case 'smoke',  smoke(cfg);
        otherwise, error('NS:part', 'unknown part %s', part);
    end
    rc_mem('end');
end

function report(name, ok)
    verdict = {'FAIL', 'PASS'};
    fprintf('ns test %-80s %s\n', name, verdict{ok + 1});
    assert(ok, 'NS:test', 'test failed: %s', name);
end

function export(cfg)
    ns_models(cfg);              % errors if any model differs by more than 1e-9 or a hash differs
    report('3: the four LQ-hid exports reproduce scikit-learn (1e-9)', true);
end

function r = run_one(fn, ptype, e, t, seed)
    rng(seed, 'twister');
    [tp, bler, err, act, info] = fn(ptype, [], t.SINR, t.obsS, e, t.meta, t.U);
    r = struct('tp', tp, 'bler', bler, 'err', err, 'act', act, 'pkt', info.pkt, 'okU', info.okU, ...
               'resU', info.resU, 'sch', info.sch_log);
end

function same(cfg)
    P = ps_point(cfg, 'main'); TR = ps_calib(cfg, P, 20);
    Z = ns_ps_rules(cfg);
    sets = {'Fixed', 'fixed', P.stored(1).env; 'Context-joint-500', 'ctxj', P.stored(2).env};
    for v = {'Fit-table-ACK', 'Fit-table-RX'}
        r = Z.rules(strcmp({Z.rules.name}, v{1}) & strcmp({Z.rules.point}, 'main'));
        e = P.envE; e.ps_fittab = r.x;
        sets(end+1, :) = {v{1}, 'fittab', e}; %#ok<AGROW>
    end
    for i = 1:size(sets, 1)
        ok = true;
        for j = 1:20
            a = run_one(@evalPolicy_ns, sets{i, 2}, sets{i, 3}, TR(j), 61500 + j);
            b = run_one(@evalPolicy_ps, sets{i, 2}, sets{i, 3}, TR(j), 61500 + j);
            ok = ok && ps_same_bits(a, b) && size(a.sch, 1) > 0;
        end
        report(sprintf('4: %s through evalPolicy_ns equals evalPolicy_ps, traces 1-20', sets{i, 1}), ok);
    end
end

function nomtab(cfg)
    P = ps_point(cfg, 'main'); TR = ps_calib(cfg, P, 20);
    e = P.envC; e.fixed_offset = -2; e.ns_nomtab = -2 * ones(8, 4);
    ok = true;
    for j = 1:20
        a = run_one(@evalPolicy_ns, 'nomtab', e, TR(j), 61500 + j);
        b = run_one(@evalPolicy_ns, 'fixed', e, TR(j), 61500 + j);
        a.act = []; b.act = []; a.sch(:, 2) = 0; b.sch(:, 2) = 0;     % a stored rule records no code
        ok = ok && ps_same_bits(a, b) && size(a.sch, 1) > 0;
    end
    report('5a: Nominal-table with -2 in every cell equals Fixed, traces 1-20, bit-identical', ok);

    Z = ns_ps_rules(cfg);
    env = P.envE; N = env.N; D = userDeadline_v17(env, N);
    rng(20261231, 'twister');
    for v = {'Fit-table-ACK', 'Fit-table-RX'}
        r = Z.rules(strcmp({Z.rules.name}, v{1}) & strcmp({Z.rules.point}, 'main'));
        e = env; e.ps_fittab = r.x; e.ns_nomtab = r.x;
        ok1 = true; ok2 = true; differs = false; seen = false(8, 4);
        for it = 1:20000
            t = randi([20 200]); ref = randi([1 15], 1, N);
            Q = struct('dl', t - 1 + randi([1 D(1)], 1, N), 'tx_rem', env.pkt_bits * ones(1, N));
            H = struct('proc_busy', false(N, env.harq_nproc));
            [a, ca] = ns_offsets(e, ref, Q, t);
            b = ps_offsets('fittab', e, ref, Q, H, 4 * ones(1, N), ones(1, N), t);
            ok1 = ok1 && isequal(a, b);
            seen(mod(ca, 100)) = true;
            Q.tx_rem = randi([0 env.pkt_bits - 1], 1, N);
            [a2, ca2] = ns_offsets(e, ref, Q, t);
            ok2 = ok2 && isequal(a, a2) && isequal(ca, ca2);
            differs = differs || ~isequal(a, ps_offsets('fittab', e, ref, Q, H, 4 * ones(1, N), ones(1, N), t));
        end
        report(sprintf('5b: cells of %s, untouched packets: same offset as the Fit-table (20000 states)', v{1}), ok1);
        report(sprintf('5c: cells of %s: changing Q.tx_rem changes no offset (and does change the Fit-table''s)', v{1}), ok2 && differs);
        fprintf('ns test 5: %d of 32 cells reached by the random states\n', sum(seen(:)));
    end
end

function exact(cfg)
    [A, P] = lq_schemes('main');
    C = [A(strcmp({A.name}, 'LQ-M1fit1')), A(strcmp({A.name}, 'Context-joint-500'))];
    assert(numel(C) == 2, 'NS:stored', 'stored schemes not found');
    bank = cfg.bank.main; o = P.o; env = P.env; b0 = min(env.burn_in, o.simTime - 1);
    V = nan(20, 2); VA = V; VR = V;
    for j = 1:20
        [S, obsS, meta, U] = a17_bank_trace(bank, env, o, j);
        R = ns_run_trace(C, S, obsS, meta, U, b0, bank.dec + 100*j);
        V(j, :) = [R.value]; VA(j, :) = [R.ack]; VR(j, :) = [R.rx];
    end
    report('6: LQ-M1fit1 and Context-joint-500 equal their stored values on evaluation traces 1-20', ...
           ns_exact(cfg, C, V, VA, VR) == 0);
end

function Z = made_up()
    Z.rules = struct('name', {'Nominal-table-ACK', 'Nominal-table-RX'}, 'ver', {'ack', 'rx'}, ...
                     'x', {-2 * ones(8, 4), -1 * ones(8, 4)});
end

function smoke(cfg)
    P = ps_point(cfg, 'main'); TR = ps_calib(cfg, P, 1); t = TR(1);
    [C, A, ~, is_new] = ns_schemes(made_up());
    b0 = min(A.env.burn_in, A.o.simTime - 1);
    R = ns_run_trace(C, t.SINR, t.obsS, t.meta, t.U, b0, 990000);
    fit = vertcat(R.fit);
    ok = isequal([C(is_new).slot], 71:76) && numel(R) == 8 && all(isfinite([R.value])) && ...
         all([R.oku_diff] == 0) && all([R.ack_not_rx] == 0) && all(fit(:, 1) > 0) && all(fit(:, 2) <= fit(:, 1)) && ...
         all(fit(:, 4) <= fit(:, 3));
    report('smoke: pass schemes run, slots as planned, counts consistent (made-up tables)', ok);
end
