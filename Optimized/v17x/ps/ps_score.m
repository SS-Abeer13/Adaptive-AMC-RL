function [ack, rx, log] = ps_score(TR, e, ptype, seed_of)
% ps_score  One candidate on the calibration traces: the original on-time ratio (ack, as for the stored
% rules) and the pooled RX ratio on the common packet set (rx). log: the decision logs, stacked.
    if nargin < 4, seed_of = @(j, tid) 61500 + j; end
    n = numel(TR); A = zeros(2, n); R = zeros(2, n); L = cell(1, n);
    b0 = min(e.burn_in, size(TR(1).SINR, 1) - 1);
    for j = 1:n
        t = TR(j);
        rng(seed_of(j, t.meta.trace_id), 'twister');
        [tp, ~, ~, ~, inf] = evalPolicy_ps(ptype, [], t.SINR, t.obsS, e, t.meta, t.U);
        [nu, de] = userMetric_v17(e, tp, inf, b0);
        c = rc_score(inf, e.N);
        A(:, j) = [sum(nu); sum(de)]; R(:, j) = [sum(c.rx); sum(c.n)];
        if nargout > 2, L{j} = inf.sch_log; end
    end
    ack = sum(A(1, :)) / max(sum(A(2, :)), 1);
    rx = sum(R(1, :)) / max(sum(R(2, :)), 1);
    if nargout > 2, log = vertcat(L{:}); end
end
