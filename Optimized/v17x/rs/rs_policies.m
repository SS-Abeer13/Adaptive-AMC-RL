function P = rs_policies(cfg)
% rs_policies  NR2-fix seeds 1-10 (and the reproduced seed 1 when the section 4 gate was not
% bit-identical), loaded after their hashes are checked (rs_gates 'ckpt').
    if nargin < 1, cfg = rs_config(); end
    cdir = fullfile(cfg.out, 'ckpt');
    P.fix = cell(1, 10);
    for s = 1:10, S = load(fullfile(cdir, sprintf('train_fix_seed_%d.mat', s))); P.fix{s} = S.out.a2c; end
    P.repro = [];
    f = fullfile(cdir, 'train_repro_seed_1.mat');
    if exist(f, 'file')
        S = load(f); if ~S.repro_identical, P.repro = S.out.a2c; end
    end
end
