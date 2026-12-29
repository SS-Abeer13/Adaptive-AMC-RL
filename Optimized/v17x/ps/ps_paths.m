function cfg = ps_paths()
% ps_paths  RC and Amendment 17 paths plus this folder. Data of this check go to Dataset/ps only.
    here = fileparts(mfilename('fullpath'));
    addpath(fullfile(fileparts(here), 'rc'));
    cfg = rc_paths();
    cfg.ps = here; addpath(here);
    cfg.psout = fullfile(cfg.ds, 'ps');
    if ~exist(cfg.psout, 'dir'), mkdir(cfg.psout); end
end
