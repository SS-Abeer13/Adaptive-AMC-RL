function R = mx_run_trace(C, S, obsS, meta, U, sizes, b0, base_seed)
% mx_run_trace  All controllers on one trace, as ns/ns_run_trace.m, with evalPolicy_mx. sizes: packet-size
% table of the trace ([] for 12000-bit packets). R(k).bysize: [size, packets, on time at ACK, on time on
% arrival] on the common packet set. R(k).cons: packets that break conservation.
    R = struct('scheme', {}, 'seed', {}, 'value', {}, 'ack', {}, 'rx', {}, 'goodput', {}, 'bler1', {}, ...
               'worst_rx', {}, 'ack_not_rx', {}, 'ack_retx', {}, 'ack_maxage', {}, 'oku_diff', {}, 'cons', {}, ...
               'bysize', {}, 'pkt', {});
    for k = 1:numel(C)
        s = C(k); e = s.env;
        if ~isempty(sizes), e.mx_sizes = sizes; end
        rng(base_seed + s.slot);
        [tp, bler, ~, ~, inf] = evalPolicy_mx(s.ptype, s.pol, S, obsS, e, meta, U);
        [~, ~, v] = userMetric_v17(e, tp, inf, b0);
        b = bler(b0+1:end, :); b = b(~isnan(b));
        c = rc_score(inf, size(tp, 2));
        x = c.rx(c.n > 0) ./ c.n(c.n > 0);
        z = c.P(:, 10);
        u = unique(z)';
        bysize = zeros(numel(u), 4);
        for i = 1:numel(u)
            m = z == u(i);
            bysize(i, :) = [u(i), sum(m), sum(c.on_ack & m), sum(c.on_rx & m)];
        end
        Q = inf.pkt;
        cons = sum(Q(:, 11) > Q(:, 10) | Q(:, 12) > Q(:, 10) | isfinite(Q(:, 5)) ~= (Q(:, 12) >= Q(:, 10)));
        R(k) = struct('scheme', s.name, 'seed', s.seed, 'value', v, ...
                      'ack', sum(c.ack) / max(sum(c.n), 1), 'rx', sum(c.rx) / max(sum(c.n), 1), ...
                      'goodput', sum(mean(tp(b0+1:end, :), 1)), 'bler1', mean(b), 'worst_rx', min(x), ...
                      'ack_not_rx', sum(c.on_ack & ~c.on_rx), 'ack_retx', sum(c.on_ack & c.P(:, 9) == 1), ...
                      'ack_maxage', max([-1; c.P(c.on_ack, 8)]), ...
                      'oku_diff', sum(inf.pkt(:, 2) > inf.countFrom & isfinite(inf.pkt(:, 5))) - sum(inf.okU), ...
                      'cons', cons, 'bysize', bysize, 'pkt', single(inf.pkt));
    end
end
