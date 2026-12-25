function a17_pass(tag, bank, schemes, o, env, meta_id)
% a17_pass  One evaluation pass over a 500-trace bank: per-trace .mat files (resumable), then one
% per-trace CSV and one side-effect CSV, both hashed. Nothing per trace is printed or summarised
% before all schemes have finished on all traces (section 7, no peeking).
%   meta_id : [] (trace_id as generated) or an offset (warm-up pass: trace_id = meta_id + j)
    cfg = a17_config();
    bdir = fullfile(cfg.out, ['bank_' tag]); if ~exist(bdir, 'dir'), mkdir(bdir); end
    b0 = min(env.burn_in, o.simTime - 1);
    for j = 1:cfg.bank.n
        f = fullfile(bdir, sprintf('trace_%03d.mat', j));
        if exist(f, 'file'), continue; end
        [S, obsS, meta, U] = a17_bank_trace(bank, env, o, j);
        if ~isempty(meta_id), meta.trace_id = meta_id + j; end
        R = a17_run_trace(schemes, S, obsS, meta, U, b0, bank.dec + 100*j);
        save(f, 'R');
        if mod(j, 25) == 0, fprintf('%s: %d/%d traces done\n', tag, j, cfg.bank.n); end
    end
    p1 = fullfile(cfg.out, ['pertrace_' tag '.csv']); p2 = fullfile(cfg.out, ['side_' tag '.csv']);
    f1 = fopen(p1, 'w'); fprintf(f1, 'trace_set,scheme,seed,trace,value\n');
    f2 = fopen(p2, 'w'); fprintf(f2, 'trace_set,scheme,seed,trace,goodput,bler1,jain,worst\n');
    set_id = upper(tag); if any(strcmp(tag, {'ctrl', 'best_ctrl'})), set_id = 'D'; end   % ctrl = Amendment 15's set 'D'
    if strcmp(tag, 'best_lqm'), set_id = 'LQM'; end                % section 7a, main bank
    for j = 1:cfg.bank.n
        L = load(fullfile(bdir, sprintf('trace_%03d.mat', j)));
        assert(numel(L.R) == numel(schemes), 'A17:pass', 'trace %d holds %d schemes, expected %d', j, numel(L.R), numel(schemes));
        for r = L.R
            fprintf(f1, '%s,%s,%d,%d,%.17g\n', set_id, r.scheme, r.seed, j, r.value);
            fprintf(f2, '%s,%s,%d,%d,%.17g,%.17g,%.17g,%.17g\n', set_id, r.scheme, r.seed, j, r.goodput, r.bler1, r.jain, r.worst);
        end
    end
    fclose(f1); fclose(f2);
    fid = fopen(fullfile(cfg.out, ['pertrace_' tag '.sha256']), 'w');
    for p = {p1, p2}
        [~, n, x] = fileparts(p{1}); fprintf(fid, '%s *%s%s\n', d_sha256(p{1}), n, x);
    end
    fclose(fid);
    fprintf('%s: pass complete, per-trace files written and hashed\n', tag);
end
