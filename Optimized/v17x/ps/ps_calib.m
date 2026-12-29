function TR = ps_calib(cfg, P, n)
% ps_calib  Calibration traces 1..n of a point. main: rc_calib_traces (600000 + j, 610000 + j);
% g2: 901000 + j, 911000 + j; g3: 902000 + j, 912000 + j (as stage_g10.m).
    if strcmp(P.point, 'main'), TR = rc_calib_traces(cfg, n); return; end
    base = struct('g2', [901000 911000], 'g3', [902000 912000]);
    b = base.(P.point); env = P.envC;
    TR = struct('SINR', {}, 'obsS', {}, 'meta', {}, 'U', {});
    for j = 1:n
        rng(b(1) + j);
        [S, ~, meta] = generateChannel_v17(P.o.simTime, env);
        obsS = cqiFeedback_v17(S, env, meta.delays);
        meta.trace_id = 10000 + j;
        rng(b(2) + j); U = rand(P.o.simTime, env.N);
        TR(j).SINR = S; TR(j).obsS = obsS; TR(j).meta = meta; TR(j).U = U;
    end
end
