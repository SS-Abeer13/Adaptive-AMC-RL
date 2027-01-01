function [TR, envC] = mx_calib(cfg, set, n, trial)
% mx_calib  Calibration traces of the MX scenario, set 1..4: the channels, common random numbers and
% packet sizes of log k, without its random offsets. envC: the calibration environment of the stored
% searches (rc_calib_traces). trial = true: seeds for tests and timing only.
    [~, envC] = rc_calib_traces(cfg, 0);
    o = a17_point('main').o;
    if nargin > 3 && trial, s = cfg.seed.trial; d = 0; else, s = cfg.seed.log; d = 10000 * (set - 1); end
    TR = struct('SINR', {}, 'obsS', {}, 'meta', {}, 'U', {}, 'sizes', {});
    for j = 1:n
        rng(s.tr + d + j, 'twister');
        [S, ~, meta] = generateChannel_v17(o.simTime, envC);
        obsS = cqiFeedback_v17(S, envC, meta.delays);
        meta.trace_id = j;
        rng(s.crn + d + j, 'twister'); U = rand(o.simTime, envC.N);
        TR(j).SINR = S; TR(j).obsS = obsS; TR(j).meta = meta; TR(j).U = U;
        TR(j).sizes = mx_sizes(s.size + d + j, cfg.sizes.MX, envC.N);
    end
end
