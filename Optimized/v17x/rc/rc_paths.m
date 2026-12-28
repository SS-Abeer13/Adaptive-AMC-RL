function cfg = rc_paths()
% rc_paths  Amendment 17 paths plus this folder. Data of the check go to Dataset/rc only.
    addpath(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'a17'));
    cfg = a17_paths();
    cfg.rc = fileparts(mfilename('fullpath')); addpath(cfg.rc);
    cfg.rcout = fullfile(cfg.ds, 'rc');
    if ~exist(cfg.rcout, 'dir'), mkdir(cfg.rcout); end
end
