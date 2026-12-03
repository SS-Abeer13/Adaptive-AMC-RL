function f = d_code_files(cfg)
% d_code_files  Every code file of the D stage (hashed into the freeze).
    if nargin < 1, cfg = d_config(); end
    L = [dir(fullfile(cfg.d, '*.m')); dir(fullfile(cfg.d, '*.py')); dir(fullfile(cfg.d, 'tbs_lut.csv')); dir(fullfile(cfg.d, 'd3_states_N10.mat'))];
    f = cellfun(@(n) fullfile(cfg.d, n), sort({L.name}), 'UniformOutput', false);
    f = [f, {fullfile(cfg.v17x, 'd1', 'evalPolicy_d1log.m'), fullfile(cfg.v17x, 'd1', 'run_d1_relog.m')}];
end
