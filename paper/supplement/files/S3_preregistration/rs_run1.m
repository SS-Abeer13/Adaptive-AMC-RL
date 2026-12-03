function v = rs_run1(seed, pol, S, obsS, env, meta, U, b0)
% rs_run1  One greedy RL evaluation through Amendment 15's frozen evaluator evalPolicy_d.m, exactly as
% NR2 is evaluated on the bank (d/d_eval.m:20-22, run1 at :49). For 'a2c_v17' evalPolicy_d equals the
% frozen evalPolicy_presub.m (Amendment 15 REPRO gate; rs_gates 'repro' re-checks it for NR2-fix).
    rng(seed);
    [tp, ~, ~, ~, inf] = evalPolicy_d('a2c_v17', pol, S, obsS, env, meta, U);
    [~, ~, v] = userMetric_v17(env, tp, inf, b0);
end
