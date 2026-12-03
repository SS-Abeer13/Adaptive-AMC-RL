function cfg = rs_config()
% rs_config  Constants of Amendment 16 (paper/proposals/RS_retrain_prereg.md). The NR2 recipe is
% taken from stage_nr2.m (frozen): base_seed 25042 (:28), seed = base_seed + 200 + s (:297),
% ep_deep 3000 (:26), env = M1 env with Fixed -2 forced (:41-47).
    here = fileparts(mfilename('fullpath'));
    cfg.rs = here; cfg.v17x = fileparts(here); cfg.v17 = fullfile(fileparts(cfg.v17x), 'v17');
    cfg.repo = fileparts(fileparts(cfg.v17x)); cfg.ds = fullfile(cfg.v17x, 'Dataset'); cfg.ck = fullfile(cfg.ds, 'ckpt');
    cfg.out = fullfile(cfg.ds, 'rs'); cfg.d = fullfile(cfg.v17x, 'd');
    cfg.prereg = fullfile(cfg.repo, 'paper', 'proposals', 'RS_retrain_prereg.md');
    cfg.base_seed = 25042; cfg.ep_deep = 3000; cfg.seeds = 1:10;
    cfg.frozen_trainer = fullfile(cfg.v17, 'DeepA2C_Shared_v17.m');
    cfg.fixed_trainer = fullfile(here, 'DeepA2C_Shared_v17_rsfix.m');
    cfg.slot0 = 60;   % decision-draw slots of NR2-fix on the Amendment 15 bank: rng(8200000 + 100 j + 60 + s), s = 1..10
end
