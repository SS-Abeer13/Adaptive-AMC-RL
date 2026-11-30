function f = rs_code_files(cfg)
% rs_code_files  Every code file of the RS stage (hashed into the freeze).
    if nargin < 1, cfg = rs_config(); end
    L = [dir(fullfile(cfg.rs, '*.m')); dir(fullfile(cfg.rs, '*.py')); dir(fullfile(cfg.rs, 'rsfix.diff'))];
    f = cellfun(@(n) fullfile(cfg.rs, n), sort({L.name}), 'UniformOutput', false);
end
