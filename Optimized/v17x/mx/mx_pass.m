function mx_pass(bank)
% mx_pass  The one pass over the 500 traces of a bank: per-trace .mat files (resumable), then CSVs and their
% hash list in Dataset/mx. Nothing per trace is printed before the pass ends. At the end, pass or fail
% only: invariants, the okU count and conservation.
    cfg = mx_paths(); rc_mem('start'); a17_require_freeze(cfg); mx_assert_seeds(cfg); a17_gates('objects');
    [C, A] = mx_schemes(bank);
    o = A.o; env = A.env; b0 = min(env.burn_in, o.simTime - 1);
    bdir = fullfile(cfg.mxout, ['bank_' bank]); if ~exist(bdir, 'dir'), mkdir(bdir); end
    for j = 1:cfg.n_eval
        f = fullfile(bdir, sprintf('trace_%03d.mat', j));
        if exist(f, 'file'), continue; end
        [S, obsS, meta, U, sizes, dec] = mx_trace(cfg, bank, env, o, j);
        R = mx_run_trace(C, S, obsS, meta, U, sizes, b0, dec);
        rc_save(f, struct('R', {R}));
        if mod(j, 25) == 0, fprintf('mx %s: %d/%d traces done\n', bank, j, cfg.n_eval); end
    end
    stem = {'orig', 'arr', 'side', 'bysize'};
    paths = cellfun(@(n) fullfile(cfg.mxout, sprintf('pertrace_%s_%s.csv', n, bank)), stem, 'UniformOutput', false);
    F = cellfun(@(p) fopen(p, 'w'), paths);
    for i = 1:2, fprintf(F(i), 'trace_set,scheme,seed,trace,value\n'); end
    fprintf(F(3), 'trace_set,scheme,seed,trace,goodput,bler1,worst_rx,ack_common\n');
    fprintf(F(4), 'trace_set,scheme,seed,trace,size,packets,ontime_ack,ontime_arr\n');
    bad = zeros(1, 5);
    for j = 1:cfg.n_eval
        L = load(fullfile(bdir, sprintf('trace_%03d.mat', j)));
        assert(numel(L.R) == numel(C), 'MX:pass', 'trace %d holds %d schemes, expected %d', j, numel(L.R), numel(C));
        for k = 1:numel(C)
            r = L.R(k);
            fprintf(F(1), '%s,%s,%d,%d,%.17g\n', bank, r.scheme, r.seed, j, r.value);
            fprintf(F(2), '%s,%s,%d,%d,%.17g\n', bank, r.scheme, r.seed, j, r.rx);
            fprintf(F(3), '%s,%s,%d,%d,%.17g,%.17g,%.17g,%.17g\n', bank, r.scheme, r.seed, j, r.goodput, r.bler1, r.worst_rx, r.ack);
            for i = 1:size(r.bysize, 1)
                fprintf(F(4), '%s,%s,%d,%d,%d,%d,%d,%d\n', bank, r.scheme, r.seed, j, r.bysize(i, :));
            end
            bad = bad + [r.ack_not_rx > 0, r.ack_retx > 0, r.ack_maxage > 2, r.oku_diff ~= 0, r.cons > 0];
        end
    end
    arrayfun(@fclose, F);
    assert(all(bad(1:3) == 0), 'MX:invariant', 'invariant FAIL (ACK-not-RX, ACK-retx, ACK-late): %d %d %d', bad(1:3));
    assert(bad(4) == 0, 'MX:oku', 'okU count FAIL');
    assert(bad(5) == 0, 'MX:cons', 'conservation FAIL');
    % the hash list marks the pass as finished, so it is written only after the checks
    rc_write_list(fullfile(cfg.mxout, ['mx_' bank '.sha256']), paths);
    fprintf('mx %s: invariants, okU count and conservation PASS; pass complete, files written and hashed\n', bank);
    rc_mem('end');
end
