function v = a17_val_score(cfg, ptype, pol, env, o, T, evaluator)
% a17_val_score  Mean on-time ratio of one policy on the validation traces.
%   evaluator (default @evalPolicy_a17): the gate passes the one the amendment assigns.
    if nargin < 7, evaluator = @evalPolicy_a17; end
    b0 = min(env.burn_in, o.simTime - 1);
    x = zeros(1, numel(T));
    for j = 1:numel(T)
        rng(cfg.val.crn + 1000 + j);   % decision draws (greedy policies take none)
        [tp, ~, ~, ~, inf] = evaluator(ptype, pol, T(j).S, T(j).O, env, T(j).M, T(j).U);
        [~, ~, x(j)] = userMetric_v17(env, tp, inf, b0);
    end
    v = mean(x);
end
