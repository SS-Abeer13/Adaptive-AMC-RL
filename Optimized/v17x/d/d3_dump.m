function d3_dump(n_tr)
% d3_dump  Section 8 D3 inputs at N = 10: replays the all-users L0 decision (fit 1) on calibration
% traces 60001..60000+n_tr (trace seed 60000+j, CRN 62000+j, as stage_ft_preflight.m:22-28) and
% stores each TTI's scheduler state (features, reference CQI, bits, PF averages, eligibility,
% retransmission flags) to d/d3_states_N10.mat. Calibration traces only.
    if nargin < 1, n_tr = 20; end
    cfg = d_config(); addpath(cfg.d);
    [env, o] = d_env(cfg); P = d_policies(cfg);
    for mode = {'gbt_res_ack', 'gbt_full_ack'}
        st = [];
        for j = 1:n_tr
            rng(60000 + j, 'twister'); [S, ~, meta] = generateChannel_v17(o.simTime, env);
            obsS = cqiFeedback_v17(S, env, meta.delays); meta.trace_id = 60000 + j;
            rng(62000 + j, 'twister'); U = rand(o.simTime, env.N);
            [~, ~, ~, ~, inf] = evalPolicy_d3dump(mode{1}, P.L0{1}, S, obsS, env, meta, U);
            assert(all(inf.d3(:, 2) == inf.d3(:, 6) & inf.d3(:, 3) == inf.d3(:, 7)), 'bounded variant differs');
            st = [st, inf.d3s]; %#ok<AGROW>
        end
        D.(mode{1}) = st;
    end
    D.total_RB = env.total_RB; D.minC = env.min_CQI; D.maxC = env.max_CQI; D.n_tr = n_tr;
    save(fullfile(cfg.d, 'd3_states_N10.mat'), '-struct', 'D', '-v7');
    fprintf('d3_states_N10.mat: %d / %d TTIs (res / full)\n', numel(D.gbt_res_ack), numel(D.gbt_full_ack));
end
