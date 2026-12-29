function ps_freeze()
% ps_freeze  Collects every search of ps_jobs into Dataset/ps/ps_rules.mat and hashes it.
    cfg = ps_paths(); J = ps_jobs();
    f = fullfile(cfg.psout, 'ps_rules.mat');
    list = fullfile(cfg.psout, 'ps_rules.sha256');       % the list marks the freeze as finished
    assert(~exist(list, 'file'), 'PS:freeze', 'ps_rules is frozen and is not overwritten');
    rules = struct('name', {}, 'rule', {}, 'point', {}, 'ver', {}, 'x', {}, 'score', {}, 'ended', {}, 'info', {});
    label = struct('fitrule', 'Fit-rule', 'fittab', 'Fit-table', 'timetab', 'Time-table');
    for i = 1:size(J, 1)
        [rule, point, ver] = J{i, :};
        S = load(fullfile(cfg.psout, sprintf('search_%s_%s_%s.mat', rule, point, ver)));
        rules(i) = struct('name', sprintf('%s-%s', label.(rule), upper(ver)), 'rule', rule, 'point', point, ...
                          'ver', ver, 'x', S.best, 'score', S.score, 'ended', S.ended, 'info', S.info);
    end
    rc_save(f, struct('rules', rules));
    rc_write_list(list, {f});
    fprintf('ps: %d rules frozen\n', numel(rules));
end
