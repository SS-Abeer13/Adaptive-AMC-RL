function ns_repeat()
% ns_repeat  Traces 50, 100, ..., 500 computed again in a fresh MATLAB; every stored field must be
% bit-identical (NaN equals NaN). Prints pass or fail only.
    cfg = ns_paths(); rc_mem('start'); a17_require_freeze(cfg); a17_assert_seeds(cfg); a17_gates('objects');
    ns_committed(cfg, {'ns_models.sha256', 'ns_rules.sha256'});
    [C, P, bank] = ns_schemes();
    o = P.o; env = P.env; b0 = min(env.burn_in, o.simTime - 1);
    n_bad = 0;
    for j = 50:50:cfg.bank.n
        L = load(fullfile(cfg.nsout, 'bank_main', sprintf('trace_%03d.mat', j)));
        [S, obsS, meta, U] = a17_bank_trace(bank, env, o, j);
        R = ns_run_trace(C, S, obsS, meta, U, b0, bank.dec + 100*j);
        n_bad = n_bad + ~ps_same_bits(R, L.R);
    end
    assert(n_bad == 0, 'NS:repeat', 'repeat check FAIL');
    f = fullfile(cfg.nsout, 'repeat_main.txt');
    fid = fopen([f '.tmp'], 'w'); fprintf(fid, 'PASS: traces 50:50:%d bit-identical\n', cfg.bank.n); fclose(fid);
    [ok, msg] = movefile([f '.tmp'], f, 'f'); assert(ok, 'NS:repeat', 'rename failed: %s', msg);
    fprintf('ns repeat: PASS\n');
    rc_mem('end');
end
