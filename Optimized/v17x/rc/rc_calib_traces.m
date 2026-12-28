function [traces, envE] = rc_calib_traces(cfg, n)
% rc_calib_traces  Calibration traces 1..n of the rule searches, as stage_g6a.m.
    v17_setup;
    tag = 'M1_dl_rtt8';
    ov = C.(tag); o = base; fn = fieldnames(ov);
    for k = 1:numel(fn), o.(fn{k}) = ov.(fn{k}); end
    data = load(fullfile(cfg.v17, 'Dataset', sprintf('results_v17_%s.mat', tag)));
    envE = data.results.env; envE.scheduler = 'pf';
    traces = struct('SINR', {}, 'obsS', {}, 'meta', {}, 'U', {});
    for j = 1:n
        rng(600000 + j);
        [Strue, ~, meta] = generateChannel_v17(o.simTime, envE);
        obsS = cqiFeedback_v17(Strue, envE, meta.delays);
        meta.trace_id = 10000 + j;
        rng(610000 + j); Uc = rand(o.simTime, envE.N);
        traces(j).SINR = Strue; traces(j).obsS = obsS; traces(j).meta = meta; traces(j).U = Uc;
    end
end
