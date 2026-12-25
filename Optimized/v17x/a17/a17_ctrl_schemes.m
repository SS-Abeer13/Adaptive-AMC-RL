function [C, env, o] = a17_ctrl_schemes(cfg)
% a17_ctrl_schemes  The new schemes of section 7 and their decision-draw slots.
    [env, o] = d_env(d_config());
    envFull = env; envFull.resid_actions = -2:4;
    M = a17_models(cfg);
    C = struct('name', {}, 'seed', {}, 'ptype', {}, 'pol', {}, 'env', {}, 'slot', {});
    for s = cfg.seeds
        C(end+1) = one('RF', s, 'a2c_v17', a17_policy(cfg, 'rf', s), envFull, s); %#ok<AGROW>
        C(end+1) = one('RX1', s, 'a2c_v17', a17_policy(cfg, 'rx1', s), env, 10 + s); %#ok<AGROW>
        C(end+1) = one('RX2', s, 'a2c_v17', a17_policy(cfg, 'rx2', s), env, 20 + s); %#ok<AGROW>
        C(end+1) = one('EX', s, 'a2c_v17', a17_policy(cfg, 'ex', s), env, 30 + s); %#ok<AGROW>
    end
    for k = cfg.draws
        C(end+1) = one(sprintf('L1np-res-M1fit%d', k), 0, 'dq_res', M.L1np.res{k}, env, 40 + k); %#ok<AGROW>
        C(end+1) = one(sprintf('L1np-full-M1fit%d', k), 0, 'dq_full', M.L1np.full{k}, env, 44 + k); %#ok<AGROW>
        C(end+1) = one(sprintf('N1-res-M1fit%d', k), 0, 'mlpq_res', M.N1{k}, env, 50 + k); %#ok<AGROW>
        C(end+1) = one(sprintf('N2-res-M1fit%d', k), 0, 'mlpq_res', M.N2{k}, env, 54 + k); %#ok<AGROW>
        C(end+1) = one(sprintf('AL-res-M1fit%d', k), 0, 'a2c_v17', a17_policy(cfg, 'al', k), env, 60 + k); %#ok<AGROW>
    end
end

function c = one(name, seed, ptype, pol, env, slot)
    c = struct('name', name, 'seed', seed, 'ptype', ptype, 'pol', [], 'env', env, 'slot', slot);
    c.pol = pol;
end
