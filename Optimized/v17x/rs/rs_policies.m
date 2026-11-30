function P = rs_policies(cfg)
% rs_policies  NR2-fix seeds 1-10, loaded after their hashes are checked (rs_gates 'ckpt'). The section 4
% gate is a hard stop (rs_train), so a reproduced seed 1 is never a separate scheme.
    if nargin < 1, cfg = rs_config(); end
    cdir = fullfile(cfg.out, 'ckpt');
    P.fix = cell(1, 10);
    for s = 1:10, S = load(fullfile(cdir, sprintf('train_fix_seed_%d.mat', s))); P.fix{s} = S.out.a2c; end
end
