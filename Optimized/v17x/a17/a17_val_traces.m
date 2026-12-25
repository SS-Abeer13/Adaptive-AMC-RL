function T = a17_val_traces(cfg, env, o, tr, crn, n)
% a17_val_traces  Validation traces rng(80000 + j), CRN rng(81000 + j), trace_id 70000 + j, as
% d/d_tune.m. Other bases may be given (unit checks use calibration traces).
    if nargin < 4, tr = cfg.val.tr; crn = cfg.val.crn; n = cfg.val.n; end
    T = struct('S', {}, 'O', {}, 'M', {}, 'U', {});
    for j = 1:n
        rng(tr + j); [S, ~, meta] = generateChannel_v17(o.simTime, env);
        obsS = cqiFeedback_v17(S, env, meta.delays); meta.trace_id = 70000 + j;
        rng(crn + j); U = rand(o.simTime, env.N);
        T(j).S = S; T(j).O = obsS; T(j).M = meta; T(j).U = U;
    end
end
