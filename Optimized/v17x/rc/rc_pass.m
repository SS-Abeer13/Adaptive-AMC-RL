function rc_pass(tag)
% rc_pass  One full pass over 500 traces ('main', 'g2', 'g3', 'rules'), as a17/a17_pass.m: per-trace
% .mat files (resumable), then CSVs and their hashes in Dataset/rc. Nothing is printed per trace
% before the pass ends. At the end: exact match of the original ratio with the stored A17 values
% (not for 'rules') and the invariants; pass or fail only.
    rc_mem('start'); cfg = rc_paths(); a17_require_freeze(cfg); a17_assert_seeds(cfg); a17_gates('objects');
    [C, P, bank] = rc_schemes(tag);
    o = P.o; env = P.env; b0 = min(env.burn_in, o.simTime - 1);
    bdir = fullfile(cfg.rcout, ['bank_' tag]); if ~exist(bdir, 'dir'), mkdir(bdir); end
    for j = 1:cfg.bank.n
        f = fullfile(bdir, sprintf('trace_%03d.mat', j));
        if exist(f, 'file'), continue; end
        [S, obsS, meta, U] = a17_bank_trace(bank, env, o, j);
        R = rc_run_trace(C, S, obsS, meta, U, b0, bank.dec + 100*j);
        rc_save(f, struct('R', {R}));
        if mod(j, 25) == 0, fprintf('rc %s: %d/%d traces done\n', tag, j, cfg.bank.n); end
    end
    set_id = upper(tag); if any(strcmp(tag, {'main', 'rules'})), set_id = 'LQM'; end
    names = {'orig', 'ack', 'rx'}; field = {'value', 'ack', 'rx'};
    paths = cellfun(@(n) fullfile(cfg.rcout, sprintf('pertrace_%s_%s.csv', n, tag)), names, 'UniformOutput', false);
    paths{end+1} = fullfile(cfg.rcout, ['side_' tag '.csv']);
    F = cellfun(@(p) fopen(p, 'w'), paths);
    for i = 1:3, fprintf(F(i), 'trace_set,scheme,seed,trace,value\n'); end
    fprintf(F(4), 'trace_set,scheme,seed,trace,goodput,bler1,worst_rx,retx_share\n');
    V = nan(cfg.bank.n, numel(C)); bad = [0 0 0];     % ACK not RX; ACK needed a retransmission; ACK later than limit
    n_oku = 0;                                        % logged ACK packets differ from sum(okU)
    lim = 2; if strcmp(tag, 'g3'), lim = 10; end
    for j = 1:cfg.bank.n
        L = load(fullfile(bdir, sprintf('trace_%03d.mat', j)));
        assert(numel(L.R) == numel(C), 'RC:pass', 'trace %d holds %d schemes, expected %d', j, numel(L.R), numel(C));
        for k = 1:numel(C)
            r = L.R(k);
            for i = 1:3, fprintf(F(i), '%s,%s,%d,%d,%.17g\n', set_id, r.scheme, r.seed, j, r.(field{i})); end
            fprintf(F(4), '%s,%s,%d,%d,%.17g,%.17g,%.17g,%.17g\n', set_id, r.scheme, r.seed, j, r.goodput, r.bler1, r.worst_rx, r.retx_share);
            V(j, k) = r.value;
            n_oku = n_oku + (r.oku_diff ~= 0);
            bad = bad + [r.ack_not_rx > 0, r.ack_retx > 0 && ~strcmp(tag, 'g3'), r.ack_maxage > lim];
        end
    end
    arrayfun(@fclose, F);
    if ~strcmp(tag, 'rules')
        n_bad = rc_exact(cfg, tag, C, V);
        assert(n_bad == 0, 'RC:exact', 'exact match FAIL on %s: %d values differ', tag, n_bad);
        fprintf('rc %s: exact match PASS on %d traces\n', tag, cfg.bank.n);
    end
    assert(all(bad == 0), 'RC:invariant', 'invariant FAIL on %s (ACK-not-RX, ACK-retx, ACK-late): %d %d %d', tag, bad);
    assert(n_oku == 0, 'RC:oku', 'okU count FAIL on %s', tag);
    fprintf('rc %s: okU count PASS\n', tag);
    % the hash file marks the pass as finished, so it is written only after the checks
    rc_write_list(fullfile(cfg.rcout, ['rc_' tag '.sha256']), paths);
    fprintf('rc %s: invariants PASS; pass complete, files written and hashed\n', tag);
    rc_mem('end');
end
