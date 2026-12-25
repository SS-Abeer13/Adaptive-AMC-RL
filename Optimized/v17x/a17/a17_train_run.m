function out = a17_train_run(arm, trainer, env, simTime, base_seed, s, n_ep)
% a17_train_run  One training unit (one arm, one seed): train, save one checkpoint, append its hash.
% Seeds and recipe as the stored runs: seed = base_seed + 200 + s, env.seed_idx = s.
    cfg = a17_paths();
    cdir = fullfile(cfg.out, 'ckpt', arm); if ~exist(cdir, 'dir'), mkdir(cdir); end
    f = fullfile(cdir, sprintf('train_%d.mat', s));
    assert(exist(f, 'file') ~= 2, 'A17:exists', '%s exists; one checkpoint per seed, never overwritten', f);
    env.seed_idx = s;
    seed = base_seed + 200 + s;
    t0 = tic;
    [a2c, critic, lc, ent, abest, ~, bestEp, valc, trainInfo] = trainer(simTime, n_ep, seed, env);
    el = toc(t0);
    out = struct('a2c', a2c, 'critic', critic, 'lc', lc, 'ent', ent, 'abest', abest, 'bestEp', bestEp, ...
                 'valc', valc, 'seed', seed, 'trainInfo', trainInfo);
    save(f, 'out', 'el');
    fid = fopen(fullfile(cdir, 'ckpt.sha256'), 'a'); fprintf(fid, '%s *train_%d.mat\n', d_sha256(f), s); fclose(fid);
    fprintf('A17 %s seed %d (seed %d): %d episodes in %.1f s\n', arm, s, seed, n_ep, el);
end
