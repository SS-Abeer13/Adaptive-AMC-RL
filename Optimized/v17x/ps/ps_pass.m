function ps_pass(tag)
% ps_pass  One pass over the 500 traces of a bank ('main', 'g2', 'g3'), as rc/rc_pass.m: per-trace .mat
% files (resumable), then CSVs and their hash list in Dataset/ps. Nothing per trace is printed before the
% pass ends. At the end, pass or fail only: the stored rule equals its stored value on all traces; the
% invariants; the okU count.
    cfg = ps_paths(); rc_mem('start'); a17_require_freeze(cfg); a17_assert_seeds(cfg); a17_gates('objects');
    [C, P, bank, is_new] = ps_schemes(tag);
    o = P.o; env = P.env; b0 = min(env.burn_in, o.simTime - 1);
    bdir = fullfile(cfg.psout, ['bank_' tag]); if ~exist(bdir, 'dir'), mkdir(bdir); end
    for j = 1:cfg.bank.n
        f = fullfile(bdir, sprintf('trace_%03d.mat', j));
        if exist(f, 'file'), continue; end
        [S, obsS, meta, U] = a17_bank_trace(bank, env, o, j);
        R = ps_run_trace(C, is_new, S, obsS, meta, U, b0, bank.dec + 100*j);
        rc_save(f, struct('R', {R}));
        if mod(j, 25) == 0, fprintf('ps %s: %d/%d traces done\n', tag, j, cfg.bank.n); end
    end
    set_id = upper(tag); if strcmp(tag, 'main'), set_id = 'LQM'; end
    names = {'orig', 'ack', 'rx'}; field = {'value', 'ack', 'rx'};
    paths = cellfun(@(n) fullfile(cfg.psout, sprintf('pertrace_%s_%s.csv', n, tag)), names, 'UniformOutput', false);
    paths{end+1} = fullfile(cfg.psout, ['side_' tag '.csv']);
    F = cellfun(@(p) fopen(p, 'w'), paths);
    for i = 1:3, fprintf(F(i), 'trace_set,scheme,seed,trace,value\n'); end
    fprintf(F(4), 'trace_set,scheme,seed,trace,goodput,bler1,worst_rx,retx_share,qfit_share\n');
    V = nan(cfg.bank.n, numel(C)); bad = [0 0 0]; n_oku = 0;
    lim = 2; if strcmp(tag, 'g3'), lim = 10; end
    for j = 1:cfg.bank.n
        L = load(fullfile(bdir, sprintf('trace_%03d.mat', j)));
        assert(numel(L.R) == numel(C), 'PS:pass', 'trace %d holds %d schemes, expected %d', j, numel(L.R), numel(C));
        for k = 1:numel(C)
            r = L.R(k);
            for i = 1:3, fprintf(F(i), '%s,%s,%d,%d,%.17g\n', set_id, r.scheme, r.seed, j, r.(field{i})); end
            fprintf(F(4), '%s,%s,%d,%d,%.17g,%.17g,%.17g,%.17g,%.17g\n', set_id, r.scheme, r.seed, j, ...
                    r.goodput, r.bler1, r.worst_rx, r.retx_share, r.qfit_share);
            V(j, k) = r.value;
            n_oku = n_oku + (r.oku_diff ~= 0);
            bad = bad + [r.ack_not_rx > 0, r.ack_retx > 0 && ~strcmp(tag, 'g3'), r.ack_maxage > lim];
        end
    end
    arrayfun(@fclose, F);
    n_bad = rc_exact(cfg, tag, C(~is_new), V(:, ~is_new));
    assert(n_bad == 0, 'PS:exact', 'exact match FAIL on %s: %d values differ', tag, n_bad);
    fprintf('ps %s: stored rule exact match PASS on %d traces\n', tag, cfg.bank.n);
    assert(all(bad == 0), 'PS:invariant', 'invariant FAIL on %s (ACK-not-RX, ACK-retx, ACK-late): %d %d %d', tag, bad);
    assert(n_oku == 0, 'PS:oku', 'okU count FAIL on %s', tag);
    % the hash list marks the pass as finished, so it is written only after the checks
    rc_write_list(fullfile(cfg.psout, ['ps_' tag '.sha256']), paths);
    fprintf('ps %s: invariants and okU count PASS; pass complete, files written and hashed\n', tag);
    rc_mem('end');
end
