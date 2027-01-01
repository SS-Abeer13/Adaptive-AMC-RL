function M = mx_models(cfg, folder)
% mx_models  The eight learners of part A, each export checked against scikit-learn (d_load_model).
    if nargin < 2, folder = fullfile(cfg.mxout, 'models'); end
    for k = 1:4
        M.size{k} = d_load_model(fullfile(folder, sprintf('LQsize_draw%d_trees.mat', k)));
        M.nosize{k} = d_load_model(fullfile(folder, sprintf('LQnosize_draw%d_trees.mat', k)));
    end
end
