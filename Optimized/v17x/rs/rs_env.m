function [envN2, o] = rs_env(cfg)
% rs_env  NR2 training environment exactly as stage_nr2.m:24-47 (M1 env, Fixed -2 forced).
    if nargin < 1, cfg = rs_config(); end
    addpath(cfg.v17); addpath(fullfile(cfg.v17, 'headroom')); addpath(fullfile(cfg.v17x, 'g6'));
    addpath(fullfile(cfg.v17x, 'nr1')); addpath(cfg.v17x); addpath(cfg.rs);
    v17_setup;
    tag = 'M1_dl_rtt8'; ov = C.(tag); o = base; fn = fieldnames(ov);
    for k = 1:numel(fn), o.(fn{k}) = ov.(fn{k}); end
    data = load(fullfile(cfg.v17, 'Dataset', sprintf('results_v17_%s.mat', tag)));
    envN2 = data.results.env;
    envN2.base_rule_force = 'fixed'; envN2.fixed_offset = -2;
    [envN2, ~] = selectBaseRule_v17n(envN2, 2, o.simTime);
    assert(strcmp(envN2.base_rule_kind, 'fixed') && envN2.fixed_offset == -2);
end
