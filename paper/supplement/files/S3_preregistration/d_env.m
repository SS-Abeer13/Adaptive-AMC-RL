function [env, o] = d_env(cfg)
% d_env  The NR2 evaluation environment, built exactly as eot/eval_set_eot.m:39-48 and
% stage_r1b_ack.m:30-33 (M1 env, Fixed base -2 forced, PF), and asserted field by field
% (section 5: "NR2's environment checked field by field").
    if nargin < 1, cfg = d_config(); end
    addpath(cfg.v17); addpath(cfg.v17x); addpath(fullfile(cfg.v17x, 'g6')); addpath(fullfile(cfg.v17x, 'nr1'));
    v17_setup;
    tag = 'M1_dl_rtt8'; ov = C.(tag); o = base; fn = fieldnames(ov);
    for k = 1:numel(fn), o.(fn{k}) = ov.(fn{k}); end
    data = load(fullfile(cfg.v17, 'Dataset', sprintf('results_v17_%s.mat', tag)));
    env = data.results.env;
    env.base_rule_force = 'fixed'; env.fixed_offset = cfg.base_off;
    env = selectBaseRule_v17n(env, 2, o.simTime);
    env.scheduler = 'pf';
    chk = {'harq_rtt', 8; 'pkt_bits', 12000; 'pkt_deadline', 10; 'pkt_period', 20; 'N', 10; ...
           'gamma', 0.95; 'ontime_bonus', 1; 'miss_pen', 1; 'shape_c', 0.5; 'resid_pen', 0.02; 'fixed_offset', cfg.base_off};
    for k = 1:size(chk, 1)
        assert(isequal(env.(chk{k, 1}), chk{k, 2}), 'D:env', 'NR2 env field %s = %s, expected %s', ...
            chk{k, 1}, mat2str(env.(chk{k, 1})), mat2str(chk{k, 2}));
    end
    assert(strcmpi(env.reward_kind, 'ontime_shaped') && strcmpi(env.pf_avg, 'scheduled') && env.drain == 1);
    assert(o.simTime == 200);
end
