function al_export(k, ckfile, select)
% al_export  Section 6b: AL's actor as RL's 57-input network with zero weights on the two older
% frames; asserts equal logits on 1,000 logged rows (relative limit 1e-6, A17_correction_1.md) for every stored checkpoint. With
% select (default true) keeps the checkpoint with the best on-time ratio on validation traces
% 80001-80010 and writes Dataset/a17/ckpt/al/train_<k>.mat.
    cfg = a17_paths();
    if nargin < 2 || isempty(ckfile), ckfile = fullfile(cfg.out, 'al', sprintf('AL_draw%d_ckpts.mat', k)); end
    if nargin < 3, select = true; end
    if select, a17_require_freeze(cfg); end
    C = load(ckfile);
    nc = numel(C.steps);
    nets = cell(1, nc);
    worst = 0; flips = 0;
    for c = 1:nc
        W = struct('w1', zeros(128, 57, 'single'), 'b1', C.b1(:, :, c), 'w2', C.w2(:, :, c), ...
                   'b2', C.b2(:, :, c), 'w3', C.w3(:, :, c), 'b3', C.b3(:, :, c));
        W.w1(:, 1:19) = C.w1(:, :, c);
        % older frames: any values must not matter; feed the current frame reversed and doubled
        x = single(C.X_equiv');
        X57 = [x; flipud(x); 2 * x];
        z = W.w3 * max(0, W.w2 * max(0, W.w1 * X57 + W.b1) + W.b2) + W.b3;
        L = C.logits(:, :, c); zt = double(z');
        d = max(abs(zt(:) - L(:))); tol = 1e-6 * max(1, max(abs(L(:))));   % correction 1, section 3
        worst = max(worst, d);
        [~, a1] = max(zt, [], 2); [~, a2] = max(L, [], 2); flips = flips + sum(a1 ~= a2);
        assert(d <= tol, 'A17:alexport', 'checkpoint %d: logits differ by %.3g, limit %.3g', c, d, tol);
        nets{c} = W;
    end
    fprintf('AL export draw %d: %d checkpoints, max logit difference %.3g on %d rows, %d rows with another highest-logit action\n', k, nc, worst, size(C.X_equiv, 1), flips);
    if ~select, return; end
    [env, o] = d_env(d_config());
    V = a17_val_traces(cfg, env, o);
    score = zeros(1, nc);
    for c = 1:nc, score(c) = a17_val_score(cfg, 'a2c_v17', nets{c}, env, o, V); end
    [~, best] = max(score);
    out = struct('a2c', nets{best}, 'step', C.steps(best), 'valc', score, 'steps', C.steps, 'draw', k);
    cdir = fullfile(cfg.out, 'ckpt', 'al'); if ~exist(cdir, 'dir'), mkdir(cdir); end
    f = fullfile(cdir, sprintf('train_%d.mat', k));
    assert(exist(f, 'file') ~= 2, 'A17:exists', '%s exists', f);
    save(f, 'out');
    fprintf('AL draw %d: checkpoint at update %d, validation on-time %.4f\n', k, out.step, score(best));
end
