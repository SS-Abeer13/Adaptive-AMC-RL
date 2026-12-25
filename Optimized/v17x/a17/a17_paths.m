function cfg = a17_paths()
% a17_paths  Adds every folder an A17 driver needs and returns the config.
    cfg = a17_config();
    addpath(cfg.v17); addpath(fullfile(cfg.v17, 'headroom')); addpath(cfg.v17x);
    addpath(fullfile(cfg.v17x, 'g6')); addpath(fullfile(cfg.v17x, 'nr1'));
    addpath(cfg.d); addpath(cfg.rs); addpath(cfg.a17);
end
