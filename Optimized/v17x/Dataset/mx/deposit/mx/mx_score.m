function [ack, log] = mx_score(TR, e, ptype)
% mx_score  One candidate on the calibration traces: the original on-time ratio (count at the ACK),
% decision seeds 61500 + j. With TR.sizes the packets of trace j have those sizes. log: decision logs.
    n = numel(TR); A = zeros(2, n); L = cell(1, n);
    b0 = min(e.burn_in, size(TR(1).SINR, 1) - 1);
    sized = isfield(TR, 'sizes');
    for j = 1:n
        t = TR(j);
        if sized, e.mx_sizes = t.sizes; end
        rng(61500 + j, 'twister');
        [tp, ~, ~, ~, inf] = evalPolicy_mx(ptype, [], t.SINR, t.obsS, e, t.meta, t.U);
        [nu, de] = userMetric_v17(e, tp, inf, b0);
        A(:, j) = [sum(nu); sum(de)];
        if nargout > 1, L{j} = inf.sch_log; end
    end
    ack = sum(A(1, :)) / max(sum(A(2, :)), 1);
    if nargout > 1, log = vertcat(L{:}); end
end
