function mx_repeat(bank)
% mx_repeat  Traces 50, 100, ..., 500 computed again in a fresh MATLAB; every stored field must be
% bit-identical (NaN equals NaN). Prints pass or fail only.
    cfg = mx_paths(); rc_mem('start'); a17_require_freeze(cfg); mx_assert_seeds(cfg); a17_gates('objects');
    [C, A] = mx_schemes(bank);
    o = A.o; env = A.env; b0 = min(env.burn_in, o.simTime - 1);
    n_bad = 0;
    for j = 50:50:cfg.n_eval
        L = load(fullfile(cfg.mxout, ['bank_' bank], sprintf('trace_%03d.mat', j)));
        [S, obsS, meta, U, sizes, dec] = mx_trace(cfg, bank, env, o, j);
        R = mx_run_trace(C, S, obsS, meta, U, sizes, b0, dec);
        n_bad = n_bad + ~ps_same_bits(R, L.R);
    end
    assert(n_bad == 0, 'MX:repeat', 'repeat check FAIL');
    f = fullfile(cfg.mxout, ['repeat_' bank '.txt']);
    fid = fopen([f '.tmp'], 'w'); fprintf(fid, 'PASS: traces 50:50:%d bit-identical\n', cfg.n_eval); fclose(fid);
    [ok, msg] = movefile([f '.tmp'], f, 'f'); assert(ok, 'MX:repeat', 'rename failed: %s', msg);
    fprintf('mx repeat %s: PASS\n', bank);
    rc_mem('end');
end
