function f = a17_code_files(cfg)
% a17_code_files  Every code file of the A17 stage (hashed into the freeze). The virtual
% environment is excluded; its package list is requirements_a17.txt.
    if nargin < 1, cfg = a17_config(); end
    L = [dir(fullfile(cfg.a17, '*.m')); dir(fullfile(cfg.a17, '*.py')); ...
         dir(fullfile(cfg.a17, '*.diff')); dir(fullfile(cfg.a17, 'requirements_a17.txt'))];
    f = cellfun(@(n) fullfile(cfg.a17, n), sort({L.name}), 'UniformOutput', false);
    f = [f, {fullfile(cfg.repo, 'paper', 'analysis', 'a17_stats.py'), fullfile(cfg.repo, 'paper', 'analysis', 'a17_best_table.py')}];
end
