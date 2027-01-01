function mx_log(kind, k, m)
% mx_log  One log, saved to Dataset/mx/logs/d1_log_<name>.mat.
%   mx_log('mx', k)        : log k of the MX scenario, 500 traces, the logging rule            -> mx_k
%   mx_log('refit', k, m)  : round m of refit run k, 100 traces; round 1 the logging rule, later
%                            rounds the model of round m-1 (Dataset/mx/refit/run<k>)           -> rf<k>_<m>
    cfg = mx_paths(); rc_mem('start'); a17_require_freeze(cfg); a17_assert_seeds(cfg); mx_assert_seeds(cfg);
    [env, o] = mx_log_env(cfg);
    model = [];
    switch kind
        case 'mx'
            name = sprintf('mx_%d', k); n = cfg.n_log;
            seeds = shift(cfg.seed.log, 10000 * (k - 1)); seeds.choices = cfg.sizes.MX;
        case 'refit'
            name = sprintf('rf%d_%02d', k, m); n = cfg.refit.traces;
            seeds = shift(cfg.seed.refit, 10000 * (k - 1) + n * (m - 1));
            if m > 1
                model = d_load_model(fullfile(cfg.mxout, 'refit', sprintf('run%d', k), sprintf('round%02d_trees.mat', m - 1)));
            end
        otherwise
            error('MX:log', 'unknown log kind %s', kind);
    end
    D = mx_log_run(env, o, n, seeds, model);
    D.source = struct('name', name, 'seeds', seeds, 'base_offset', -2, 'n_traces', n);
    f = fullfile(cfg.mxlogs, ['d1_log_' name '.mat']);
    save([f '.tmp'], '-struct', 'D', '-v7');
    [ok, msg] = movefile([f '.tmp'], f, 'f'); assert(ok, 'MX:log', 'rename failed: %s', msg);
    fprintf('mx log %s: done, %d rows\n', name, numel(D.t));
    rc_mem('end');
end

function s = shift(s, d)
    f = fieldnames(s);
    for i = 1:numel(f), s.(f{i}) = s.(f{i}) + d; end
end
