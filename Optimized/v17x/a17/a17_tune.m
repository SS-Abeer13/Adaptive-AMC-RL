function a17_tune(learners)
% a17_tune  Tuning of PA (L1-np) and NQ (N1, N2) on validation traces 80001-80010 only, AFTER the
% freeze. Selection is Amendment 15's rule (d/d_tune.m): mean on-time ratio over the four draws;
% within 0.1 pp of the best prefer, for trees, fewer trees, then fewer leaves; for networks,
% smaller K, then larger weight decay, then larger learning rate.
%   learners : cell array out of {'L1np', 'N1', 'N2'} (default all)
% Writes Dataset/a17/tuning_a17_all.csv and tuning_a17.csv (one row per learner, action set, draw),
% which must be committed before evaluation. draw_ontime is the selected model's own validation
% score (full precision); a17_gates('repro') must reproduce it exactly.
    cfg = a17_paths(); a17_require_freeze(cfg); a17_assert_seeds(cfg);
    if nargin < 1, learners = {'L1np', 'N1', 'N2'}; end
    dcfg = d_config(); [env, o] = d_env(dcfg);
    V = a17_val_traces(cfg, env, o);
    mdir = fullfile(cfg.out, 'tuning_models'); if ~exist(mdir, 'dir'), mkdir(mdir); end
    lrs = [1e-3 3e-4]; wds = [1e-4 1e-3]; Ks = [5 10 20];
    all_rows = struct('learner', {}, 'actions', {}, 'setting', {}, 'key', {}, 'score', {}, 'sc', {}, 'tags', {});
    for L = learners
        L1 = L{1};
        switch L1
            case 'L1np'
                for leaf = dcfg.grid.max_leaf_nodes
                    for it = dcfg.grid.max_iter
                        tags = arrayfun(@(k) sprintf('L1np_draw%d_leaf%d_iter%d', k, leaf, it), cfg.draws, 'UniformOutput', false);
                        for k = cfg.draws
                            fit_once(fullfile(mdir, [tags{k} '_trees.mat']), sprintf('"%s" "%s" --draw %d --leaf %d --iter %d --out "%s" --tag %s', ...
                                cfg.py_fit, fullfile(cfg.a17, 'train_a17_trees.py'), k, leaf, it, mdir, tags{k}));
                        end
                        for a = {'res', 'full'}
                            sc = zeros(1, 4);
                            for k = cfg.draws
                                m = d_load_model(fullfile(mdir, [tags{k} '_trees.mat']));
                                sc(k) = a17_val_score(cfg, ['dq_' a{1}], m, env, o, V);
                            end
                            all_rows(end+1) = row('L1np', a{1}, sprintf('leaf%d_iter%d', leaf, it), [it, leaf], sc, tags); %#ok<AGROW>
                        end
                    end
                end
            case {'N1', 'N2'}
                for lr = lrs
                    for wd = wds
                        base = arrayfun(@(k) sprintf('%s_draw%d_lr%g_wd%g', L1, k, lr, wd), cfg.draws, 'UniformOutput', false);
                        KK = 1; if strcmp(L1, 'N2'), KK = Ks; end
                        for k = cfg.draws
                            tg = base{k}; if strcmp(L1, 'N2'), tg = sprintf('%s_K%d', base{k}, max(KK)); end
                            fit_once(fullfile(mdir, [tg '_net.mat']), sprintf('"%s" "%s" --mode %s --draw %d --lr %g --wd %g --K %s --out "%s" --tag %s', ...
                                cfg.py_nn, fullfile(cfg.a17, 'train_a17_nn.py'), L1, k, lr, wd, strjoin(string(KK), ','), mdir, base{k}));
                        end
                        for K = KK
                            tags = base; if strcmp(L1, 'N2'), tags = cellfun(@(b) sprintf('%s_K%d', b, K), base, 'UniformOutput', false); end
                            sc = zeros(1, 4);
                            for k = cfg.draws
                                m = load(fullfile(mdir, [tags{k} '_net.mat']));
                                sc(k) = a17_val_score(cfg, 'mlpq_res', m, env, o, V);
                            end
                            all_rows(end+1) = row(L1, 'res', sprintf('lr%g_wd%g_K%d', lr, wd, K), [K, -wd, -lr], sc, tags); %#ok<AGROW>
                        end
                    end
                end
            otherwise
                error('A17:tune', 'unknown learner %s', L1);
        end
    end
    fa = fopen(fullfile(cfg.out, 'tuning_a17_all.csv'), 'w'); fprintf(fa, 'learner,actions,setting,mean_ontime_pct\n');
    for r = all_rows, fprintf(fa, '%s,%s,%s,%.6f\n', r.learner, r.actions, r.setting, r.score); end
    fclose(fa);
    fs = fopen(fullfile(cfg.out, 'tuning_a17.csv'), 'w'); fprintf(fs, 'learner,actions,draw,setting,tag,mean_ontime_pct,draw_ontime\n');
    G = unique(strcat({all_rows.learner}, '|', {all_rows.actions}), 'stable');
    for g = 1:numel(G)
        idx = find(strcmp(strcat({all_rows.learner}, '|', {all_rows.actions}), G{g}));
        sc = [all_rows(idx).score];
        ok = idx(sc >= max(sc) - dcfg.tie_pp);
        [~, order] = sortrows(vertcat(all_rows(ok).key));
        r = all_rows(ok(order(1)));
        for k = cfg.draws
            fprintf(fs, '%s,%s,%d,%s,%s,%.6f,%.17g\n', r.learner, r.actions, k, r.setting, r.tags{k}, r.score, r.sc(k));
        end
    end
    fclose(fs);
    fprintf('a17_tune: %d settings; selected settings written to tuning_a17.csv (commit it before evaluation)\n', numel(all_rows));
end

function fit_once(f, cmd)
    if exist(f, 'file'), return; end
    [st, out] = system(cmd); assert(st == 0, 'A17:fit', 'fit failed:\n%s', out);
end

function r = row(learner, actions, setting, key, sc, tags)
    r = struct('learner', learner, 'actions', actions, 'setting', setting, 'key', key, 'score', 100 * mean(sc), 'sc', sc, 'tags', []);
    r.tags = tags;
end
