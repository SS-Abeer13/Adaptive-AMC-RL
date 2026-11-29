function run_b3(sets, n_eval, out_name)
% run_b3  review28 B3: per-packet retransmission shares on stored trace sets.
% Uses eot_instr/ (copy of v17x/eot/ with counters only; both evaluators byte-identical)
% in asrun mode, where eval_set_eot asserts every per-trace value against the stored
% value (|diff| <= 1e-9) and stops on the first mismatch. No training.
    here = fileparts(mfilename('fullpath'));
    v17x = fileparts(here);
    warning('off', 'MATLAB:rmpath:DirNotFound');
    rmpath(fullfile(v17x, 'eot'));
    addpath(fullfile(here, 'eot_instr'));
    global R28_RECS R28_LOG R28_MAXN R28_NACK
    ctx = struct('hbf', @(s) fprintf('[%s] %s\n', datestr(now, 'HH:MM:SS'), s));
    for k = 1:numel(sets)
        R28_RECS = {}; R28_LOG = {}; R28_MAXN = []; R28_NACK = [];
        t0 = tic;
        out = eval_set_eot(sets{k}, 'asrun', n_eval, ctx); %#ok<NASGU>
        assert(isempty(R28_RECS), 'unconsumed evaluation records: %d', numel(R28_RECS));
        log = [R28_LOG{:}]; %#ok<NASGU>
        el = toc(t0);
        save(fullfile(here, 'raw', sprintf('%s_%s.mat', out_name, sets{k})), 'log', 'n_eval', 'el');
        fprintf('SET %s done: %d evaluations, max |diff| = %g, %.0f s\n', sets{k}, numel(R28_LOG), ...
            max(cellfun(@(r) r.absdiff, R28_LOG)), el);
    end
end
