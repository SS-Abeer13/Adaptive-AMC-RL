function [env, o] = mx_log_env(cfg)
% mx_log_env  The logging environment of the main scenario, as d1/run_d1_relog.m builds it (eM1).
    addpath(fullfile(cfg.v17x, 'd1'));
    v17_setup;
    tag = 'M1_dl_rtt8'; ov = C.(tag); o = base; fn = fieldnames(ov);
    for k = 1:numel(fn), o.(fn{k}) = ov.(fn{k}); end
    data = load(fullfile(cfg.v17, 'Dataset', sprintf('results_v17_%s.mat', tag)));
    env = data.results.env; env.base_rule_force = 'fixed'; env.fixed_offset = -2;
    [env, ~] = selectBaseRule_v17n(env, 2, o.simTime);
end
