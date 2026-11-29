function d_tune(smoke)
% d_tune  Section 4 tuning of L1 and L2, AFTER the freeze, on the validation traces only
% (80001-80010, CRN 81001-81010, as DeepA2C_Shared_v17.m:1116-1129). Writes
% Dataset/d/tuning_all.csv (every setting) and Dataset/d/tuning.csv (selected settings), which
% must be committed before the evaluation bank is generated (section 9).
%   smoke = true : no freeze check, calibration traces 600001-600002 instead of validation traces,
%                  draw 1, one tiny setting (2 trees, K = 2) -- for checking that the code runs.
    if nargin < 1, smoke = false; end
    cfg = d_config(); addpath(cfg.d);
    [env, o] = d_env(cfg);
    b0 = min(env.burn_in, o.simTime - 1);
    if smoke
        tr = 600000; crn = 610000; nT = 2; draws = 1; leafs = 15; iters = 2; Ks = 2;
        mdir = fullfile(cfg.d, 'smoke_models');
    else
        d_require_freeze(cfg); d_assert_seeds(cfg); d_check_objects(cfg);
        tr = cfg.val.tr; crn = cfg.val.crn; nT = cfg.val.n; draws = 1:4;
        leafs = cfg.grid.max_leaf_nodes; iters = cfg.grid.max_iter; Ks = cfg.grid.K;
        mdir = fullfile(cfg.out, 'tuning_models');
    end
    % traces
    T = struct('S', {}, 'O', {}, 'M', {}, 'U', {});
    for j = 1:nT
        rng(tr + j); [S, ~, meta] = generateChannel_v17(o.simTime, env);
        obsS = cqiFeedback_v17(S, env, meta.delays); meta.trace_id = 70000 + j;
        rng(crn + j); U = rand(o.simTime, env.N);
        T(j).S = S; T(j).O = obsS; T(j).M = meta; T(j).U = U;
    end
    rows = {};
    for learner = {'L1', 'L2'}
        if strcmp(learner{1}, 'L1'), KK = 1; else, KK = Ks; end
        for acts = {'res', 'full'}
            for leaf = leafs, for it = iters, for K = KK
                v = zeros(numel(draws), nT);
                for di = 1:numel(draws)
                    k = draws(di);
                    tag = sprintf('%s_%s_draw%d_leaf%d_iter%d_K%d', learner{1}, acts{1}, k, leaf, it, K);
                    if strcmp(learner{1}, 'L1')   % L1 does not depend on the action set: fit once, under 'res'
                        tag = sprintf('L1_res_draw%d_leaf%d_iter%d_K1', k, leaf, it);
                    end
                    f = fullfile(mdir, [tag '_trees.mat']);
                    if ~exist(f, 'file')
                        a = 'res'; if strcmp(learner{1}, 'L2'), a = acts{1}; end
                        cmd = sprintf('"%s" "%s" --learner %s --draw %d --actions %s --leaf %d --iter %d --lr %g --K %d --out "%s" --tag %s', ...
                            cfg.py_fit, fullfile(cfg.d, 'train_d.py'), learner{1}, k, a, leaf, it, cfg.grid.learning_rate, K, mdir, tag);
                        [st, out] = system(cmd);
                        assert(st == 0, 'D:train', 'train_d.py failed:\n%s', out);
                    end
                    m = d_load_model(f);
                    for j = 1:nT
                        [tp, ~, ~, ~, inf] = evalPolicy_d(['dq_' acts{1}], m, T(j).S, T(j).O, env, T(j).M, T(j).U);
                        [~, ~, v(di, j)] = userMetric_v17(env, tp, inf, b0);
                    end
                end
                rows(end+1, :) = {learner{1}, acts{1}, leaf, it, K, 100 * mean(v(:))}; %#ok<AGROW>
            end, end, end
        end
    end
    % selection (section 4): best mean; within tie_pp of the best prefer fewer trees, fewer leaves, smaller K
    sel = {};
    for learner = {'L1', 'L2'}
        for acts = {'res', 'full'}
            idx = find(strcmp(rows(:, 1), learner{1}) & strcmp(rows(:, 2), acts{1}));
            sc = cell2mat(rows(idx, 6)); best = max(sc);
            ok = idx(sc >= best - cfg.tie_pp);
            key = [cell2mat(rows(ok, 4)), cell2mat(rows(ok, 3)), cell2mat(rows(ok, 5))];
            [~, o2] = sortrows(key); sel(end+1, :) = rows(ok(o2(1)), :); %#ok<AGROW>
        end
    end
    if smoke, outd = mdir; else, outd = cfg.out; end
    if ~exist(outd, 'dir'), mkdir(outd); end
    write_csv(fullfile(outd, 'tuning_all.csv'), rows);
    write_csv(fullfile(outd, 'tuning.csv'), sel);
    fprintf('tuning: %d settings evaluated; selected settings written to %s\n', size(rows, 1), fullfile(outd, 'tuning.csv'));
end

function write_csv(p, R)
    fid = fopen(p, 'w'); fprintf(fid, 'learner,actions,max_leaf_nodes,max_iter,K,mean_ontime_pct\n');
    for k = 1:size(R, 1), fprintf(fid, '%s,%s,%d,%d,%d,%.6f\n', R{k, :}); end
    fclose(fid);
end
