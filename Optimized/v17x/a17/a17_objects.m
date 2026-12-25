function files = a17_objects(write)
% a17_objects  Every new object of the stage (checkpoints, fitted models, tuning table).
% a17_objects(true) writes paper/proposals/A17_objects.sha256, to be committed before evaluation.
    cfg = a17_paths();
    L = [dir(fullfile(cfg.out, 'ckpt', '*', 'train_*.mat')); ...
         dir(fullfile(cfg.out, 'lq_models', '*_trees.mat')); ...
         dir(fullfile(cfg.out, 'tuning_models', '*.mat')); ...
         dir(fullfile(cfg.out, 'tuning_a17.csv'))];
    files = sort(arrayfun(@(x) fullfile(x.folder, x.name), L, 'UniformOutput', false));
    if nargin > 0 && write
        fid = fopen(cfg.objects, 'w');
        for k = 1:numel(files)
            rel = strrep(files{k}(numel(cfg.repo)+2:end), '\', '/');
            fprintf(fid, '%s  %s\n', d_sha256(files{k}), rel);
        end
        fclose(fid);
        fprintf('A17_objects.sha256: %d objects\n', numel(files));
    end
end
