function M = mx_models(cfg, folder)
% mx_models  The twelve learners of part A, each export checked against scikit-learn (d_load_model).
    if nargin < 2, folder = fullfile(cfg.mxout, 'models'); end
    for k = 1:4
        M.all{k} = d_load_model(fullfile(folder, sprintf('LQall_draw%d_trees.mat', k)));
        M.full{k} = d_load_model(fullfile(folder, sprintf('LQfullsize_draw%d_trees.mat', k)));
        M.nosize{k} = d_load_model(fullfile(folder, sprintf('LQnosize_draw%d_trees.mat', k)));
    end
end
