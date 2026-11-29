% sanity_b3  One NR2 trace, baseline and OLLA: counter totals vs evaluator okU/resU.
here = fileparts(mfilename('fullpath')); v17x = fileparts(here);
rmpath(fullfile(v17x, 'eot')); addpath(fullfile(here, 'eot_instr'));
addpath(fullfile(fileparts(v17x), 'v17')); addpath(v17x); addpath(fullfile(v17x, 'g6')); addpath(fullfile(v17x, 'nr1'));
v17_setup;
tag = 'M1_dl_rtt8'; ov = C.(tag); o = base; fn = fieldnames(ov); for k = 1:numel(fn), o.(fn{k}) = ov.(fn{k}); end
d = load(fullfile(fileparts(v17x), 'v17', 'Dataset', sprintf('results_v17_%s.mat', tag)));
e = d.results.env; e.base_rule_force = 'fixed'; e.fixed_offset = -2; e = selectBaseRule_v17n(e, 2, o.simTime);
e.scheduler = 'pf'; e.eot_mode = 'asrun';
rng(1000001, 'twister'); [S, ~, meta] = generateChannel_v17(o.simTime, e); obsS = cqiFeedback_v17(S, e, meta.delays); meta.trace_id = 1;
rng(1010001, 'twister'); U = rand(o.simTime, e.N);
global R28_RECS
for p = {'baseline', 'olla'}
    R28_RECS = {};
    [~, ~, ~, ~, inf] = evalPolicy_g6_eot(p{1}, [], S, obsS, e, meta, U);
    r = R28_RECS{1};
    fprintf('%s: records=%d | counters delivered=%d missed=%d | okU=%d resU=%d | d=[%s]\n', p{1}, numel(R28_RECS), ...
        sum(r.d), r.miss, sum(inf.okU), sum(inf.resU), num2str(r.d));
end
