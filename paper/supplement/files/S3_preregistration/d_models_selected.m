function M = d_models_selected(cfg)
% d_models_selected  Trains (or loads) L1/L2 for draws 1-4 with the settings of the committed
% Dataset/d/tuning.csv (section 4). Returns M.(L).(acts){k} = exported model.
    tf = fullfile(cfg.out, 'tuning.csv');
    assert(exist(tf, 'file') == 2, 'D:tuning', 'tuning.csv missing: tune first (section 9 order)');
    [st, out] = system(sprintf('git -C "%s" ls-files --error-unmatch "%s"', cfg.repo, tf));
    assert(st == 0, 'D:tuning', 'tuning.csv is not committed (section 9): %s', out);
    [st, out] = system(sprintf('git -C "%s" diff --quiet -- "%s"', cfg.repo, tf));
    assert(st == 0, 'D:tuning', 'tuning.csv has uncommitted changes: %s', out);
    T = readtable(tf, 'TextType', 'string');
    mdir = fullfile(cfg.out, 'eval_models');
    for i = 1:height(T)
        L = char(T.learner(i)); a = char(T.actions(i));
        for k = 1:4
            tag = sprintf('%s_%s_draw%d_leaf%d_iter%d_K%d', L, a, k, T.max_leaf_nodes(i), T.max_iter(i), T.K(i));
            f = fullfile(mdir, [tag '_trees.mat']);
            if ~exist(f, 'file')
                cmd = sprintf('"%s" "%s" --learner %s --draw %d --actions %s --leaf %d --iter %d --lr %g --K %d --out "%s" --tag %s', ...
                    cfg.py_fit, fullfile(cfg.d, 'train_d.py'), L, k, a, T.max_leaf_nodes(i), T.max_iter(i), cfg.grid.learning_rate, T.K(i), mdir, tag);
                [st, out] = system(cmd); assert(st == 0, 'D:train', 'train_d.py failed:\n%s', out);
            end
            M.(L).(a){k} = d_load_model(f);
        end
    end
end
