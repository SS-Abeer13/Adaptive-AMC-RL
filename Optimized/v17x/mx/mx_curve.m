function mx_curve(run)
% mx_curve  Learning curve of a refit run: the model after each round on the ten validation traces of the
% original scenario (a17_val_traces), no exploration. Prints no value.
    cfg = mx_paths(); rc_mem('start'); a17_require_freeze(cfg);
    A = a17_point('main');
    V = a17_val_traces(cfg, A.env, A.o);
    f = fullfile(cfg.mxout, 'refit', sprintf('curve_run%d.csv', run));
    fid = fopen([f '.tmp'], 'w'); fprintf(fid, 'run,round,traces_collected,value\n');
    for m = 1:cfg.refit.rounds
        pol = d_load_model(fullfile(cfg.mxout, 'refit', sprintf('run%d', run), sprintf('round%02d_trees.mat', m)));
        v = a17_val_score(cfg, 'dq_full', pol, A.env, A.o, V, @evalPolicy_mx);
        fprintf(fid, '%d,%d,%d,%.17g\n', run, m, m * cfg.refit.traces, v);
    end
    fclose(fid);
    [ok, msg] = movefile([f '.tmp'], f, 'f'); assert(ok, 'MX:curve', 'rename failed: %s', msg);
    fprintf('mx curve run %d: done\n', run);
    rc_mem('end');
end
