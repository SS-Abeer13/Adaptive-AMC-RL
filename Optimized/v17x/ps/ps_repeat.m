function ps_repeat(tag)
% ps_repeat  Traces 50, 100, ..., 500 of one bank computed again in a fresh MATLAB; every stored field
% must be bit-identical (NaN equals NaN). Prints pass or fail only.
    cfg = ps_paths(); rc_mem('start'); a17_require_freeze(cfg); a17_assert_seeds(cfg); a17_gates('objects');
    [C, P, bank, is_new] = ps_schemes(tag);
    o = P.o; env = P.env; b0 = min(env.burn_in, o.simTime - 1);
    n_bad = 0;
    for j = 50:50:cfg.bank.n
        L = load(fullfile(cfg.psout, ['bank_' tag], sprintf('trace_%03d.mat', j)));
        [S, obsS, meta, U] = a17_bank_trace(bank, env, o, j);
        R = ps_run_trace(C, is_new, S, obsS, meta, U, b0, bank.dec + 100*j);
        n_bad = n_bad + ~ps_same_bits(R, L.R);
    end
    assert(n_bad == 0, 'PS:repeat', 'repeat check FAIL on %s', tag);
    f = fullfile(cfg.psout, ['repeat_' tag '.txt']);
    fid = fopen([f '.tmp'], 'w'); fprintf(fid, 'PASS: traces 50:50:%d bit-identical\n', cfg.bank.n); fclose(fid);
    [ok, msg] = movefile([f '.tmp'], f, 'f'); assert(ok, 'PS:repeat', 'rename failed: %s', msg);
    fprintf('ps repeat %s: PASS\n', tag);
    rc_mem('end');
end
