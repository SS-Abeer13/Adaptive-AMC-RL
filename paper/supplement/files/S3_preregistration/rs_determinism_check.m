function rs_determinism_check(n_ep)
% rs_determinism_check  Amendment 16 prep (a): trains NR2 seed 1 (seed 25243) for n_ep episodes
% twice with the UNCHANGED frozen trainer and compares every learnable of the actor and the critic
% bit for bit. Training traces come from the trainer's own seeded RNG (no evaluation trace).
    if nargin < 1, n_ep = 20; end
    cfg = rs_config(); [env, o] = rs_env(cfg);
    env.scheme_name = 'Deep A2C v17 (non-oracle base)'; env.seed_idx = 1;   % as stage_nr2.m:300-302
    seed = cfg.base_seed + 200 + 1;
    R = cell(1, 2);
    for r = 1:2
        t0 = tic;
        [a, c] = DeepA2C_Shared_v17(o.simTime, n_ep, seed, env);
        R{r} = struct('a', a, 'c', c, 't', toc(t0));
    end
    same = true;
    for net = {'a', 'c'}
        L1 = R{1}.(net{1}).Learnables; L2 = R{2}.(net{1}).Learnables;
        for k = 1:height(L1)
            v1 = extractdata(L1.Value{k}); v2 = extractdata(L2.Value{k});
            if ~isequal(typecast(v1(:), 'uint32'), typecast(v2(:), 'uint32')), same = false;
                fprintf('DIFF %s %s/%s max|d| = %g\n', net{1}, L1.Layer{k}, L1.Parameter{k}, max(abs(v1(:) - v2(:)))); end
        end
    end
    fprintf('DETERMINISM %d episodes x 2 runs (seed %d, %d computational threads): bit-identical = %d | %.1f s and %.1f s\n', ...
        n_ep, seed, maxNumCompThreads, same, R{1}.t, R{2}.t);
end
