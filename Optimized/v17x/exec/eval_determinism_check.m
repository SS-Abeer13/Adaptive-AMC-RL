function eval_determinism_check()
% eval_determinism_check  D15-8 / D16-6: one completed evaluation unit per driver is recomputed and
% must be identical. For d_eval and rs_eval: trace_001.mat is moved to a determinism_check folder,
% the frozen driver is re-run (it recomputes only the missing trace and rewrites its per-trace CSV),
% and the recomputed R must equal the original (isequaln) and the CSV must be byte-identical.
% Only the comparison result is printed (no values: no peeking).
    v = fileparts(fileparts(mfilename('fullpath'))); ds = fullfile(v, 'Dataset');
    addpath(fullfile(v, 'd')); addpath(fullfile(v, 'rs'));
    jobs = {'d', 'pertrace_d.csv', @d_eval; 'rs', 'pertrace_rs.csv', @rs_eval};
    out = fopen(fullfile(ds, 'eval_determinism_check.txt'), 'w');
    for i = 1:size(jobs, 1)
        b = fullfile(ds, jobs{i, 1}); dc = fullfile(b, 'determinism_check'); if ~exist(dc, 'dir'), mkdir(dc); end
        h0 = d_sha256(fullfile(b, jobs{i, 2}));
        movefile(fullfile(b, 'bank', 'trace_001.mat'), fullfile(dc, 'trace_001_original.mat'));
        jobs{i, 3}();
        A = load(fullfile(dc, 'trace_001_original.mat')); B = load(fullfile(b, 'bank', 'trace_001.mat'));
        same = isequaln(A.R, B.R); h1 = d_sha256(fullfile(b, jobs{i, 2}));
        fprintf(out, '%s: trace_001 recomputed identical = %d | %s byte-identical = %d\n', jobs{i, 1}, same, jobs{i, 2}, strcmp(h0, h1));
        assert(same && strcmp(h0, h1), 'EXEC:determinism', 'DETERMINISM CHECK FAILED for %s', jobs{i, 1});
    end
    fprintf(out, 'EVAL DETERMINISM CHECK PASS\n'); fclose(out);
end
