function R = ps_run_trace(schemes, is_new, S, obsS, meta, U, b0, base_seed)
% ps_run_trace  rc/rc_run_trace.m with the evaluator evalPolicy_ps and one more field, qfit_share: of the
% scheduled new transmissions after burn-in in the open phase (age <= D - harq_rtt), the share sent
% with q_fit. NaN for a stored rule, which does not record it.
    R = struct('scheme', {}, 'seed', {}, 'value', {}, 'ack', {}, 'rx', {}, 'goodput', {}, 'bler1', {}, ...
               'worst_rx', {}, 'retx_share', {}, 'ack_not_rx', {}, 'ack_retx', {}, 'ack_maxage', {}, 'oku_diff', {}, ...
               'qfit_share', {}, 'pkt', {});
    for k = 1:numel(schemes)
        s = schemes(k); e = s.env;
        rng(base_seed + s.slot);
        [tp, bler, ~, ~, inf] = evalPolicy_ps(s.ptype, s.pol, S, obsS, e, meta, U);
        [~, ~, v] = userMetric_v17(e, tp, inf, b0);
        b = bler(b0+1:end, :); b = b(~isnan(b));
        c = rc_score(inf, size(tp, 2));
        x = c.rx(c.n > 0) ./ c.n(c.n > 0);
        q = NaN;
        if is_new(k)
            D = userDeadline_v17(e, size(tp, 2)); sl = inf.sch_log;
            open = sl(:, 4) == 0 & (reshape(D(sl(:, 1)), [], 1) - sl(:, 3)) <= reshape(D(sl(:, 1)), [], 1) - e.harq_rtt;
            q = sum(open & mod(floor(sl(:, 2) / 100), 10) == 1) / max(sum(open), 1);
        end
        R(k) = struct('scheme', s.name, 'seed', s.seed, 'value', v, ...
                      'ack', sum(c.ack) / max(sum(c.n), 1), 'rx', sum(c.rx) / max(sum(c.n), 1), ...
                      'goodput', sum(mean(tp(b0+1:end, :), 1)), 'bler1', mean(b), 'worst_rx', min(x), ...
                      'retx_share', sum(c.on_rx & c.P(:, 9) == 1) / max(sum(c.on_rx), 1), ...
                      'ack_not_rx', sum(c.on_ack & ~c.on_rx), 'ack_retx', sum(c.on_ack & c.P(:, 9) == 1), ...
                      'ack_maxage', max([-1; c.P(c.on_ack, 8)]), ...
                      'oku_diff', sum(inf.pkt(:, 2) > inf.countFrom & isfinite(inf.pkt(:, 5))) - sum(inf.okU), ...
                      'qfit_share', q, 'pkt', single(inf.pkt));
    end
end
