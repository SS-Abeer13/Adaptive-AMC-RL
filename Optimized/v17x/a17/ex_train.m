function ex_train(arm, seeds)
% ex_train  Amendment 17 sections 6a and 6c: online RL with 50 % uniform exploration.
%   arm 'ex' (restricted, NR2-fix recipe) or 'exf' (seven actions, R6a-fix recipe); seeds default 1:10.
    cfg = a17_paths(); a17_require_freeze(cfg); a17_check_trainer(cfg, true);
    if nargin < 2, seeds = cfg.seeds; end
    assert(any(strcmp(arm, {'ex', 'exf'})), 'A17:arm', 'unknown arm %s', arm);
    [env, o, base_seed] = a17_train_env(arm);
    for s = seeds
        a17_train_run(arm, @DeepA2C_Shared_v17_rsfix_eps, env, o.simTime, base_seed, s, cfg.ep);
    end
end
