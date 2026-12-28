function rc_tests(part, tags)
% rc_tests  Section 2 of the plan.
%   'hand'  : hand-made cases on a small synthetic trace, through the real HARQ functions
%   'inv'   : invariants on traces that are not evaluation traces (calibration seeds 600001-600020),
%             including: logged packets with arr > countFrom and an ACK equal sum(info.okU)
%   'exact' : original on-time ratio of every scheme on traces 1-20 of main, g2, g3 equals the stored
%             value exactly; also prints the seconds per trace. Prints PASS or FAIL only.
%             tags: banks to check (default main, g2, g3).
    cfg = rc_paths(); a17_require_freeze(cfg); a17_assert_seeds(cfg);
    switch part
        case 'hand', hand();
        case 'inv'
            if nargin < 2, tags = {'main', 'g2', 'g3'}; end
            rc_mem('start'); invariants(cfg, cellstr(tags)); rc_mem('end');
        case 'exact'
            if nargin < 2, tags = {'main', 'g2', 'g3'}; end
            rc_mem('start'); exact(cfg, cellstr(tags)); rc_mem('end');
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
