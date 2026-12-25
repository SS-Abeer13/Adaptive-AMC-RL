function v = a17_val_score(cfg, ptype, pol, env, o, T)
% a17_val_score  Mean on-time ratio of one policy on the validation traces.
    b0 = min(env.burn_in, o.simTime - 1);
    x = zeros(1, numel(T));
    for j = 1:numel(T)
        rng(cfg.val.crn + 1000 + j);   % decision draws (greedy policies take none)
        [tp, ~, ~, ~, inf] = evalPolicy_a17(ptype, pol, T(j).S, T(j).O, env, T(j).M, T(j).U);
        [~, ~, x(j)] = userMetric_v17(env, tp, inf, b0);
    end
    v = mean(x);
end
