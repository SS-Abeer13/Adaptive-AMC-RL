function rx_train(arm, seeds)
% rx_train  Amendment 17 section 6: residual A2C without its prior, corrected trainer.
%   arm 'rx1' (3,000 episodes) or 'rx2' (6,000); seeds default 1:10.
    cfg = a17_paths(); a17_require_freeze(cfg); rs_check_trainer(rs_config());
    if nargin < 2, seeds = cfg.seeds; end
    switch arm
        case 'rx1', n_ep = cfg.ep;
        case 'rx2', n_ep = cfg.ep_rx2;
        otherwise, error('A17:arm', 'unknown arm %s', arm);
    end
    [env, o, base_seed] = a17_train_env('rx');
    for s = seeds
        a17_train_run(arm, @DeepA2C_Shared_v17_rsfix, env, o.simTime, base_seed, s, n_ep);
    end
end
