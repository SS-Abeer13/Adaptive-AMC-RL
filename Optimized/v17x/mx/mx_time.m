function mx_time(part)
% mx_time  Timings for the hour estimates; prints times only.
%   'search': ten candidates of every kind of search (500 calibration traces)
%   'run'   : one log trace (logging rule and model control), one trace of every pass
    cfg = mx_paths();
    switch part
        case 'search'
            for job = {'fixed_1', 'olla_main', 'fitrule_1', 'fittab_1', 'sizetab_1', 'calib36_1', 'cqitab_1', 'cqitab_main'}
                mx_search(job{1}, 10);
            end
        case 'run'
            rc_mem('start');
            [env, o] = mx_log_env(cfg);
            s = cfg.seed.trial; s.choices = cfg.sizes.MX;
            mx_log_run(env, o, 1, s, []);   % load code once
            t0 = tic; mx_log_run(env, o, 5, s, []); fprintf('mx timing log trace, logging rule: %.2f s\n', toc(t0) / 5);
            M = d_models_selected(d_config());
            t0 = tic; mx_log_run(env, o, 5, s, M.L2.full{1}); fprintf('mx timing log trace, model control: %.2f s\n', toc(t0) / 5);
            jobs = mx_jobs(); Z.rules = struct('job', jobs, 'x', []);
            for i = 1:numel(jobs)
                k = regexp(jobs{i}, '^[a-z0-9]+', 'match', 'once');
                sz = struct('cqitab', [15 4], 'fittab', [8 4], 'sizetab', [8 4], 'calib36', [3 2 3 2], 'fitrule', [2 3], ...
                            'fixed', [1 1], 'olla', [1 2]);
                Z.rules(i).x = -2 * ones(sz.(k)); if strcmp(k, 'olla'), Z.rules(i).x = [0.01 1]; end
            end
            Mx = mx_models(cfg, fullfile(cfg.mxout, 'smoke', 'models'));
            F = repmat(M.L2.full(1), 4, 2);
            TR = mx_calib(cfg, 1, 1, true);
            for bank = {'MX', 'MXU', 'B'}
                [C, A] = mx_schemes(bank{1}, Z, Mx, F);
                b0 = min(A.env.burn_in, A.o.simTime - 1);
                sizes = []; if ~strcmp(bank{1}, 'B'), sizes = mx_sizes(1, cfg.sizes.(bank{1}), A.env.N); end
                mx_run_trace(C, TR(1).SINR, TR(1).obsS, TR(1).meta, TR(1).U, sizes, b0, 990000);
                t0 = tic; mx_run_trace(C, TR(1).SINR, TR(1).obsS, TR(1).meta, TR(1).U, sizes, b0, 990000);
                fprintf('mx timing one trace of pass %s, %d controllers: %.1f s\n', bank{1}, numel(C), toc(t0));
            end
            rc_mem('end');
    end
end
