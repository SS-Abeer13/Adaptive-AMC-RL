function cfg = ns_paths()
% ns_paths  PS, RC and Amendment 17 paths plus this folder. Data of this check go to Dataset/ns only.
    here = fileparts(mfilename('fullpath'));
    addpath(fullfile(fileparts(here), 'ps'));
    cfg = ps_paths();
    cfg.ns = here; addpath(here);
    cfg.nsout = fullfile(cfg.ds, 'ns');
    if ~exist(cfg.nsout, 'dir'), mkdir(cfg.nsout); end
end
