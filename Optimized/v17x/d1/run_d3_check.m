function out = run_d3_check(n_tr)
% run_d3_check  D3 prep (P2), check only, no timing: scheduled-user scoring of the ACK-trained
% learner (fit 1, restricted and full) on calibration traces 60001..60000+n_tr
% (trace seed 60000 + j, CRN seed 62000 + j, as stage_ft_preflight.m:22-28).
% Acceptance: the scheduled-user-only variant V gives the same MCS as the all-users version
% for the scheduled user in every TTI (this needs V to schedule the same user).
    here = fileparts(mfilename('fullpath'));
    v17x = fileparts(here); v17 = fullfile(fileparts(v17x), 'v17');
    addpath(v17); addpath(v17x); addpath(fullfile(v17x, 'g6')); addpath(fullfile(v17x, 'nr1')); addpath(here);
    v17_setup;
    tag = 'M1_dl_rtt8'; ov = C.(tag); o = base; fn = fieldnames(ov);
    for k = 1:numel(fn), o.(fn{k}) = ov.(fn{k}); end
    data = load(fullfile(v17, 'Dataset', sprintf('results_v17_%s.mat', tag)));
    envN2 = data.results.env;          % as eot/eval_set_eot.m:42-48 (NR2 evaluation env)
    envN2.base_rule_force = 'fixed'; envN2.fixed_offset = -2;
    envN2 = selectBaseRule_v17n(envN2, 2, o.simTime); envN2.scheduler = 'pf';
    m = load(fullfile(v17x, 'Dataset', 'ckpt', 'r1b_ack', 'equiv.mat')); model = m.out;
    out = struct();
    for mode = {'gbt_res_ack', 'gbt_full_ack'}
        R = [];
        for j = 1:n_tr
            rng(60000 + j, 'twister'); [S, ~, meta] = generateChannel_v17(o.simTime, envN2);
            obsS = cqiFeedback_v17(S, envN2, meta.delays); meta.trace_id = 60000 + j;
            rng(62000 + j, 'twister'); U = rand(o.simTime, envN2.N);
            [~, ~, ~, ~, inf] = evalPolicy_d3check(mode{1}, model, S, obsS, envN2, meta, U);
            R = [R; [j * ones(size(inf.d3, 1), 1), inf.d3]]; %#ok<AGROW>
        end
        % columns: trace, t, u_all, mcs_all, u_V, mcs_V, u_B, mcs_B, n_scored_B, n_eligible_new
        sameUV = R(:, 3) == R(:, 5); sameMV = sameUV & R(:, 4) == R(:, 6);
        sameUB = R(:, 3) == R(:, 7); sameMB = sameUB & R(:, 4) == R(:, 8);
        s = struct('ttis', size(R, 1), 'V_same_user', mean(sameUV), 'V_same_mcs', mean(sameMV), ...
                   'V_same_mcs_given_same_user', mean(R(sameUV, 4) == R(sameUV, 6)), ...
                   'B_same_user', mean(sameUB), 'B_same_mcs', mean(sameMB), ...
                   'B_mean_scored', mean(R(:, 9)), 'B_max_scored', max(R(:, 9)), 'mean_eligible_new', mean(R(:, 10)), 'rows', R);
        out.(mode{1}) = s;
        fprintf('%s: TTIs %d | V same user %.4f, same MCS %.4f (same MCS when same user %.4f) | B same user %.4f, same MCS %.4f, users scored mean %.2f max %d (eligible new %.2f)\n', ...
            mode{1}, s.ttis, s.V_same_user, s.V_same_mcs, s.V_same_mcs_given_same_user, s.B_same_user, s.B_same_mcs, s.B_mean_scored, s.B_max_scored, s.mean_eligible_new);
    end
    save(fullfile(here, 'logs', 'd3_check.mat'), 'out');
end
