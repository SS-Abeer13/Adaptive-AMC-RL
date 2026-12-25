function pol = a17_policy(cfg, arm, s)
% a17_policy  Actor of a trained A17 arm ('rf', 'rx1', 'rx2', 'ex', 'exf', 'al'), seed or draw s.
    f = fullfile(cfg.out, 'ckpt', arm, sprintf('train_%d.mat', s));
    assert(exist(f, 'file') == 2, 'A17:ckpt', 'missing %s', f);
    S = load(f); pol = S.out.a2c;
end
