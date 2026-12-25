function R = a17_run_trace(schemes, S, obsS, meta, U, b0, base_seed)
% a17_run_trace  Runs a list of schemes on one trace. Each scheme: name, seed, ptype, pol, env, slot.
% Decision draws rng(base_seed + slot). One record per scheme: on-time ratio (value) and the
% side effects (goodput, first-transmission BLER, Jain index, worst user's on-time ratio),
% computed as eot/run_audit_500.m does.
    R = struct('scheme', {}, 'seed', {}, 'value', {}, 'goodput', {}, 'bler1', {}, 'jain', {}, 'worst', {});
    for k = 1:numel(schemes)
        s = schemes(k); e = s.env;
        rng(base_seed + s.slot);
        [tp, bler, ~, ~, inf] = evalPolicy_a17(s.ptype, s.pol, S, obsS, e, meta, U);
        [num, den, v] = userMetric_v17(e, tp, inf, b0);
        x = num(den > 0) ./ den(den > 0);
        b = bler(b0+1:end, :); b = b(~isnan(b));
        R(k) = struct('scheme', s.name, 'seed', s.seed, 'value', v, ...
                      'goodput', sum(mean(tp(b0+1:end, :), 1)), 'bler1', mean(b), ...
                      'jain', sum(x)^2 / (numel(x) * sum(x.^2)), 'worst', min(x));
    end
end
