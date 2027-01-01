function F = mx_refit_models(cfg)
% mx_refit_models  F{run, 1}: the model after 5 rounds (Refit-500), F{run, 2}: after 30 (Refit-3000).
    F = cell(cfg.refit.runs, 2);
    for k = 1:cfg.refit.runs
        for i = 1:2
            F{k, i} = d_load_model(fullfile(cfg.mxout, 'refit', sprintf('run%d', k), ...
                                            sprintf('round%02d_trees.mat', cfg.refit.keep(i))));
        end
    end
end
