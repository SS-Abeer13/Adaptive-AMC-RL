function ps_time(point)
% ps_time  Times 10 candidates of every rule of one point on its calibration traces, and, for the
% time-table, counts the cells the search would visit with each start table. Prints no score.
    cfg = ps_paths(); rc_mem('start'); a17_require_freeze(cfg);
    rules = {'fitrule', 'fittab'}; if strcmp(point, 'main'), rules{3} = 'timetab'; end
    for i = 1:numel(rules), ps_search(rules{i}, point, 'rx', 10); end
    P = ps_point(cfg, point); TR = ps_calib(cfg, P, P.n_cal);
    e = P.envC; e.ps_fittab = P.fixed_off * ones(8, 4);
    [~, ~, log] = ps_score(TR, e, 'fittab');
    fprintf('ps cells %s fit-table (Fixed offset everywhere): %d of 32 cells have enough decisions\n', ...
            point, sum(sum(ps_counts(log, [8 4]) >= P.min_cell)));
    if strcmp(point, 'main')
        Z = load(fullfile(cfg.rcout, 'rx_rules.mat'));
        tabs = {P.stored(2).env.ctxj_tab, Z.ctxj_tab}; ver = {'ack', 'rx'};
        for k = 1:2
            e = P.envC; e.ps_timetab = ps_table72(tabs{k});
            [~, ~, log] = ps_score(TR, e, 'timetab');
            fprintf('ps cells main time-table, %s start: %d of 72 cells have enough decisions\n', ver{k}, ...
                    sum(reshape(ps_counts(log, [6 2 3 2]), [], 1) >= P.min_cell));
        end
    end
    rc_mem('end');
end
