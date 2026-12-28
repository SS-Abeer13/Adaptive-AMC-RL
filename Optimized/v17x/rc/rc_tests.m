function rc_tests(part, tags)
% rc_tests  Section 2 of the plan.
%   'hand'  : hand-made cases on a small synthetic trace, through the real HARQ functions
%   'inv'   : invariants on traces that are not evaluation traces (calibration seeds 600001-600020),
%             including: logged packets with arr > countFrom and an ACK equal sum(info.okU)
%   'exact' : original on-time ratio of every scheme on traces 1-20 of main, g2, g3 equals the stored
%             value exactly; also prints the seconds per trace. Prints PASS or FAIL only.
%             tags: banks to check (default main, g2, g3).
%   'inv6'  : the invariants and the okU count for evalPolicy_g6rc, three stored rules, on calibration
%             traces 1-20 of the rule searches, with the search's environment and random numbers
%   'same'  : on the same traces, the three stored rules through evalPolicy_g6rc and evalPolicy_rc
%             with the same environment, channel and random numbers: ACK and RX counts identical
    cfg = rc_paths(); a17_require_freeze(cfg); a17_assert_seeds(cfg);
    switch part
        case 'hand', hand();
        case 'inv'
            if nargin < 2, tags = {'main', 'g2', 'g3'}; end
            rc_mem('start'); invariants(cfg, cellstr(tags)); rc_mem('end');
        case 'exact'
            if nargin < 2, tags = {'main', 'g2', 'g3'}; end
            rc_mem('start'); exact(cfg, cellstr(tags)); rc_mem('end');
        case 'inv6', rc_mem('start'); invariants_g6(cfg); rc_mem('end');
        case 'same', rc_mem('start'); same_measurement(cfg); rc_mem('end');
        otherwise, error('RC:part', 'unknown part %s', part);
    end
end

function hand()
    env0 = a17_point('main').env; env0.N = 1; env0.pkt_period = 40; env0.pkt_deadline = 10;
    mcs = 5; tbs = tbsFromMCSandRB_v17(mcs, env0.total_RB);
    % name, blocks in the packet, [age success] of every send, expected [ack rx]
    cases = {'a: sent at age 0, ACK',                     1, [0 1],           [1 1]
             'b: sent at age 3, success',                 1, [3 1],           [0 1]
             'c: NACK at 0, retransmitted at 8, success', 1, [0 0; 8 1],      [0 1]
             'c: NACK at 0, retransmitted at 9, success', 1, [0 0; 9 1],      [0 1]
             'd: sent at age 2, NACK',                    1, [2 0],           [0 0]
             'e: two blocks, one lost',                   2, [0 1; 1 0],      [0 0]
             'e: two blocks, the lost one repaired',      2, [0 1; 1 0; 9 1], [0 1]
             'e: two blocks, both ACKed in time',         2, [0 1; 1 1],      [1 1]};
    all_ok = true;
    for i = 1:size(cases, 1)
        env = env0; env.pkt_bits = cases{i, 2} * tbs; sends = cases{i, 3};
        T = 30; H = harqInit_v17(1, env); Q = trafficInit_v17(env, 1, 0); L = rc_pktlog('init', 1); off = 0;
        for t = 1:T
            [H, Q, off, ~, ~, ~, ~, fbList] = harqFeedback_v17(H, Q, off, env, t, 0, 0);
            L = rc_pktlog('fb', L, fbList, t);
            [Q, H] = trafficPre_v17(Q, t, env, H);
            L = rc_pktlog('arrive', L, Q, t);
            k = [];
            if L.n == 1, k = find(sends(:, 1) == t - L.P(1, 2)); end
            if ~isempty(k) && (any(H.proc_isRetx) || Q.tx_rem > 0) && Q.has
                [H, Q, ~, isRetxTx] = harqTransmit_v17(mcs + 1, 30, env.total_RB, H, Q, env, t, sends(k, 2));
                L = rc_pktlog('tx', L, H, Q, env.total_RB, isRetxTx, env, t);
            end
        end
        info = struct('pkt', L.P(1, :), 'countFrom', 0, 'T', T);
        c = rc_score(info, 1);
        ok = isequal([c.ack c.rx], cases{i, 4}) && c.n == 1;
        all_ok = all_ok && ok;
        verdict = {'FAIL', 'PASS'};
        fprintf('rc hand case %-45s %s\n', cases{i, 1}, verdict{ok + 1});
    end
    assert(all_ok, 'RC:hand', 'a hand-made case failed');
end

function invariants(cfg, tags) %#ok<INUSL>
    bank = struct('tr', 600000, 'crn', 610000);
    for tag = tags
        [C, P] = rc_schemes(tag{1}); o = P.o; env = P.env; b0 = min(env.burn_in, o.simTime - 1);
        lim = 2; if strcmp(tag{1}, 'g3'), lim = 10; end
        bad = [0 0 0]; n_retx_rx = 0; n_oku = 0;
        for j = 1:20
            [S, obsS, meta, U] = a17_bank_trace(bank, env, o, j);
            R = rc_run_trace(C, S, obsS, meta, U, b0, 990000 + 100*j);
            bad = bad + [sum([R.ack_not_rx]), ~strcmp(tag{1}, 'g3') * sum([R.ack_retx]), sum([R.ack_maxage] > lim)];
            n_retx_rx = n_retx_rx + sum([R.retx_share] > 0);
            n_oku = n_oku + sum([R.oku_diff] ~= 0);
        end
        assert(all(bad == 0), 'RC:inv', 'invariant FAIL on %s: %d %d %d', tag{1}, bad);
        assert(n_retx_rx > 0, 'RC:inv', 'no retransmitted packet was counted on %s: the RX path is untested', tag{1});
        assert(n_oku == 0, 'RC:oku', 'logged ACK packets differ from sum(okU) on %s in %d cases', tag{1}, n_oku);
        fprintf('rc invariants %s: PASS (20 calibration-seed traces, %d schemes, okU count included)\n', tag{1}, numel(C));
    end
end

function exact(cfg, tags)
    verdict = {'FAIL', 'PASS'}; all_ok = true;
    for tag = tags
        [C, P, bank] = rc_schemes(tag{1}); o = P.o; env = P.env; b0 = min(env.burn_in, o.simTime - 1);
        V = nan(20, numel(C)); t0 = tic;
        for j = 1:20
            [S, obsS, meta, U] = a17_bank_trace(bank, env, o, j);
            R = rc_run_trace(C, S, obsS, meta, U, b0, bank.dec + 100*j);
            V(j, :) = [R.value];
        end
        secs = toc(t0) / 20;
        ok = rc_exact(cfg, tag{1}, C, V) == 0; all_ok = all_ok && ok;
        fprintf('rc exact match %s: %s (%d schemes, 20 traces, %.1f s per trace)\n', tag{1}, verdict{ok + 1}, numel(C), secs);
    end
    assert(all_ok, 'RC:exact', 'exact match failed');
end

function [TR, envS, envA, rules] = stored_rules(cfg)
% envS: the search's environment with the stored settings; envA: the Amendment 17 rule environments
    [~, P] = rc_schemes('main');
    [TR, envE] = rc_calib_traces(cfg, 20);
    names = {'Fixed', 'OLLA-tuned', 'Context-joint-500'};
    for i = 1:3
        r = P.rules(strcmp({P.rules.name}, names{i})); rules(i) = struct('name', r.name, 'ptype', r.ptype); %#ok<AGROW>
        envA{i} = r.env; %#ok<AGROW>
        e = envE;
        switch r.ptype
            case 'fixed', e.fixed_offset = r.env.fixed_offset;
            case 'olla_tuned'
                e.olla_target = r.env.olla_target_tuned; e.olla_target_tuned = r.env.olla_target_tuned;
                e.olla_step_down = r.env.olla_step_down;
            case 'ctxj', e.ctxj_tab = r.env.ctxj_tab;
            otherwise, error('RC:rule', 'unexpected rule type %s', r.ptype);
        end
        envS{i} = e; %#ok<AGROW>
    end
end

function s = search_seed(ptype, e, j, tid)
    switch ptype
        case 'fixed', s = 61000 + 100*tid + find(-5:3 == e.fixed_offset);
        otherwise,    s = 61500 + j;
    end
end

function invariants_g6(cfg)
    [TR, envS, ~, rules] = stored_rules(cfg);
    for i = 1:3
        bad = [0 0 0]; n_retx_rx = 0; n_oku = 0;
        for j = 1:20
            t = TR(j); e = envS{i};
            rng(search_seed(rules(i).ptype, e, j, t.meta.trace_id), 'twister');
            [~, ~, ~, ~, inf] = evalPolicy_g6rc(rules(i).ptype, [], t.SINR, t.obsS, e, t.meta, t.U);
            c = rc_score(inf, e.N);
            bad = bad + [sum(c.on_ack & ~c.on_rx), sum(c.on_ack & c.P(:, 9) == 1), sum(c.P(c.on_ack, 8) > 2)];
            n_retx_rx = n_retx_rx + sum(c.on_rx & c.P(:, 9) == 1);
            n_oku = n_oku + (sum(inf.pkt(:, 2) > inf.countFrom & isfinite(inf.pkt(:, 5))) ~= sum(inf.okU));
        end
        assert(all(bad == 0), 'RC:inv', 'invariant FAIL on g6rc %s: %d %d %d', rules(i).name, bad);
        assert(n_retx_rx > 0, 'RC:inv', 'no retransmitted packet was counted for %s: the RX path is untested', rules(i).name);
        assert(n_oku == 0, 'RC:oku', 'logged ACK packets differ from sum(okU) for %s in %d traces', rules(i).name, n_oku);
        fprintf('rc invariants g6rc %s: PASS (20 calibration traces, okU count included)\n', rules(i).name);
    end
end

function same_measurement(cfg)
    [TR, envS, envA, rules] = stored_rules(cfg);
    sets = {envS, envA}; label = {'search environment', 'Amendment 17 rule environment'};
    verdict = {'FAIL', 'PASS'}; all_ok = true;
    for m = 1:2
        for i = 1:3
            ok = true;
            for j = 1:20
                t = TR(j); e = sets{m}{i}; seed = search_seed(rules(i).ptype, e, j, t.meta.trace_id);
                rng(seed, 'twister'); [~, ~, ~, ~, i6] = evalPolicy_g6rc(rules(i).ptype, [], t.SINR, t.obsS, e, t.meta, t.U);
                rng(seed, 'twister'); [~, ~, ~, ~, ia] = evalPolicy_rc(rules(i).ptype, [], t.SINR, t.obsS, e, t.meta, t.U);
                a = rc_score(i6, e.N); b = rc_score(ia, e.N);
                ok = ok && isequal(a.n, b.n) && isequal(a.ack, b.ack) && isequal(a.rx, b.rx) && sum(a.n) > 0;
            end
            all_ok = all_ok && ok;
            fprintf('rc same measurement, %s, %s: %s (20 traces)\n', label{m}, rules(i).name, verdict{ok + 1});
        end
    end
    assert(all_ok, 'RC:same', 'the two evaluators count differently');
end
