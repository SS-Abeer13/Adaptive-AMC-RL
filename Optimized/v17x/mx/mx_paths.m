function cfg = mx_paths()
% mx_paths  NS, PS, RC and Amendment 17 paths plus this folder, and the constants of MX
% (paper/proposals/MX_mixed_sizes_plan.md). Data of this check go to Dataset/mx only.
    here = fileparts(mfilename('fullpath'));
    addpath(fullfile(fileparts(here), 'ns'));
    cfg = ns_paths();
    cfg.mxdir = here; addpath(here);
    cfg.mxout = fullfile(cfg.ds, 'mx');
    cfg.mxlogs = fullfile(cfg.mxout, 'logs');
    if ~exist(cfg.mxlogs, 'dir'), mkdir(cfg.mxlogs); end
    % packet sizes (bits)
    cfg.sizes.MX  = [4000 8000 12000 16000 20000];
    cfg.sizes.MXU = [6000 10000 14000 18000];
    % seeds: set or run k adds 10000*(k-1); trace j adds j
    cfg.seed.log    = struct('tr', 20000000, 'crn', 20100000, 'exp', 20200000, 'size', 20300000);
    cfg.seed.refit  = struct('tr', 21000000, 'crn', 21100000, 'exp', 21200000);
    cfg.seed.MX     = struct('tr', 22000000, 'crn', 22100000, 'dec', 22200000, 'size', 22300000);
    cfg.seed.MXU    = struct('tr', 23000000, 'crn', 23100000, 'dec', 23200000, 'size', 23300000);
    cfg.seed.B      = struct('tr', 24000000, 'crn', 24100000, 'dec', 24200000);
    cfg.seed.trial  = struct('tr', 25000000, 'crn', 25100000, 'exp', 25200000, 'size', 25300000);
    cfg.n_eval = 500; cfg.n_cal = 500; cfg.n_log = 500;
    cfg.refit = struct('runs', 4, 'rounds', 30, 'traces', 100, 'keep', [5 30]);
end
