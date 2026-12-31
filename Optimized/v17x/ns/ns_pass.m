function ns_pass()
% ns_pass  The one pass over the 500 traces of the main bank, as ps/ps_pass.m: per-trace .mat files
% (resumable), then CSVs and their hash list in Dataset/ns. Nothing per trace is printed before the pass
% ends. At the end, pass or fail only: the two stored schemes equal their stored values on all traces;
% the invariants; the okU count.
    cfg = ns_paths(); rc_mem('start'); a17_require_freeze(cfg); a17_assert_seeds(cfg); a17_gates('objects');
    ns_committed(cfg, {'ns_models.sha256', 'ns_rules.sha256'});
    [C, P, bank, is_new] = ns_schemes();
    o = P.o; env = P.env; b0 = min(env.burn_in, o.simTime - 1);
    bdir = fullfile(cfg.nsout, 'bank_main'); if ~exist(bdir, 'dir'), mkdir(bdir); end
    for j = 1:cfg.bank.n
        f = fullfile(bdir, sprintf('trace_%03d.mat', j));
        if exist(f, 'file'), continue; end
        [S, obsS, meta, U] = a17_bank_trace(bank, env, o, j);
        R = ns_run_trace(C, S, obsS, meta, U, b0, bank.dec + 100*j);
        rc_save(f, struct('R', {R}));
        if mod(j, 25) == 0, fprintf('ns: %d/%d traces done\n', j, cfg.bank.n); end
    end
    names = {'orig', 'ack', 'rx'}; field = {'value', 'ack', 'rx'};
    paths = cellfun(@(n) fullfile(cfg.nsout, sprintf('pertrace_%s_main.csv', n)), names, 'UniformOutput', false);
    paths{end+1} = fullfile(cfg.nsout, 'side_main.csv');
    F = cellfun(@(p) fopen(p, 'w'), paths);
    for i = 1:3, fprintf(F(i), 'trace_set,scheme,seed,trace,value\n'); end
    fprintf(F(4), 'trace_set,scheme,seed,trace,goodput,bler1,worst_rx,retx_share,new_n,new_fit,part_n,part_fit\n');
    V = nan(cfg.bank.n, numel(C)); VA = V; VR = V; bad = [0 0 0]; n_oku = 0;
    for j = 1:cfg.bank.n
        L = load(fullfile(bdir, sprintf('trace_%03d.mat', j)));
        assert(numel(L.R) == numel(C), 'NS:pass', 'trace %d holds %d schemes, expected %d', j, numel(L.R), numel(C));
        for k = 1:numel(C)
            r = L.R(k);
            for i = 1:3, fprintf(F(i), 'LQM,%s,%d,%d,%.17g\n', r.scheme, r.seed, j, r.(field{i})); end
            fprintf(F(4), 'LQM,%s,%d,%d,%.17g,%.17g,%.17g,%.17g,%d,%d,%d,%d\n', r.scheme, r.seed, j, ...
                    r.goodput, r.bler1, r.worst_rx, r.retx_share, r.fit);
            V(j, k) = r.value; VA(j, k) = r.ack; VR(j, k) = r.rx;
            n_oku = n_oku + (r.oku_diff ~= 0);
            bad = bad + [r.ack_not_rx > 0, r.ack_retx > 0, r.ack_maxage > 2];
        end
    end
    arrayfun(@fclose, F);
    n_bad = ns_exact(cfg, C(~is_new), V(:, ~is_new), VA(:, ~is_new), VR(:, ~is_new));
    assert(n_bad == 0, 'NS:exact', 'exact match FAIL: %d values differ', n_bad);
    fprintf('ns: stored schemes exact match PASS on %d traces\n', cfg.bank.n);
    assert(all(bad == 0), 'NS:invariant', 'invariant FAIL (ACK-not-RX, ACK-retx, ACK-late): %d %d %d', bad);
    assert(n_oku == 0, 'NS:oku', 'okU count FAIL');
    % the hash list marks the pass as finished, so it is written only after the checks
    rc_write_list(fullfile(cfg.nsout, 'ns_main.sha256'), paths);
    fprintf('ns: invariants and okU count PASS; pass complete, files written and hashed\n');
    rc_mem('end');
end
