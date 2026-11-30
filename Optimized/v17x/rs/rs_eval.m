function rs_eval()
% rs_eval  Amendment 16 section 5: NR2-fix (seeds 1-10, and the reproduced seed 1 if the gate of
% section 4 was not bit-identical) on Amendment 15's evaluation bank, through Amendment 15's FROZEN
% evaluator evalPolicy_d.m (the path NR2 takes in d_eval.m), RL acting greedily. Decision draws rng(8200000 + 100 j + 60 + s), slots 61-70
% (71 for the reproduced seed), disjoint from Amendment 15's slots 1-50. No Amendment 15 file is
% edited. Per-trace values: Dataset/rs/bank/trace_###.mat, then Dataset/rs/pertrace_rs.csv in the
% format of pertrace_d.csv (trace_set 'D'). Nothing is printed per trace (no peeking).
    cfg = rs_config(); addpath(cfg.d);
    dcfg = d_config();
    rs_require_freeze(cfg); d_require_freeze(dcfg); d_assert_seeds(dcfg); d_check_objects(dcfg);
    rs_gates('ckpt');
    assert(all(cfg.slot0 + (1:11) <= 99) && isempty(intersect(cfg.slot0 + (1:11), cell2mat(struct2cell(dcfg.slot)'))), 'RS:slots');
    [env, o] = d_env(dcfg); b0 = min(env.burn_in, o.simTime - 1);
    P = rs_policies(cfg);
    rs_gates('repro');                                          % section 5 REPRO gate (incl. NR2-fix seed 1)
    bdir = fullfile(cfg.out, 'bank'); if ~exist(bdir, 'dir'), mkdir(bdir); end
    for j = 1:dcfg.bank.n
        f = fullfile(bdir, sprintf('trace_%03d.mat', j));
        if exist(f, 'file'), continue; end
        [S, obsS, meta, U] = d_bank_trace(dcfg, env, o, j);
        R = struct('scheme', {}, 'seed', {}, 'value', {});
        for s = 1:10
            R(end+1) = struct('scheme', 'NR2-fix', 'seed', s, ...
                'value', rs_run1(dcfg.bank.dec + 100*j + cfg.slot0 + s, P.fix{s}, S, obsS, env, meta, U, b0)); %#ok<AGROW>
        end
        if ~isempty(P.repro)
            R(end+1) = struct('scheme', 'NR2-repro', 'seed', 1, ...
                'value', rs_run1(dcfg.bank.dec + 100*j + cfg.slot0 + 11, P.repro, S, obsS, env, meta, U, b0)); %#ok<AGROW>
        end
        save(f, 'R');
        if mod(j, 50) == 0, fprintf('rs_eval: %d/%d traces done\n', j, dcfg.bank.n); end
    end
    fid = fopen(fullfile(cfg.out, 'pertrace_rs.csv'), 'w');
    fprintf(fid, 'trace_set,scheme,seed,trace,value\n');
    for j = 1:dcfg.bank.n
        S = load(fullfile(bdir, sprintf('trace_%03d.mat', j)));
        for r = S.R, fprintf(fid, 'D,%s,%d,%d,%.17g\n', r.scheme, r.seed, j, r.value); end
    end
    fclose(fid); fprintf('rs_eval: pertrace_rs.csv written\n');
end
