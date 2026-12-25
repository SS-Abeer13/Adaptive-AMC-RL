function [env, o, base_seed] = a17_train_env(variant)
% a17_train_env  Training environments of the A17 RL arms.
%   'res'  NR2-fix's (rs/rs_env.m)                       'full' R6a's (stage_r6_fullaction.m:43-56)
%   'rx'   'res' with resid_init_bias 0 and resid_pen 0  (section 6, no other change)
%   'ex'   'res' with expl_eps 0.5                       'exf'  'full' with expl_eps 0.5
    cfg = a17_paths();
    [env, o] = rs_env(rs_config());
    base_seed = cfg.base_seed_res;
    if any(strcmp(variant, {'full', 'exf'}))
        env.resid_actions = -2:4;
        env.scheme_name = 'Deep A2C v17 (full action set, non-oracle base)';
        base_seed = cfg.base_seed_full;
    else
        env.scheme_name = 'Deep A2C v17 (non-oracle base)';
    end
    switch variant
        case {'res', 'full'}
        case 'rx'
            env.resid_init_bias = 0; env.resid_pen = 0;
        case {'ex', 'exf'}
            env.expl_eps = cfg.expl_eps;
        otherwise
            error('A17:env', 'unknown variant %s', variant);
    end
end
