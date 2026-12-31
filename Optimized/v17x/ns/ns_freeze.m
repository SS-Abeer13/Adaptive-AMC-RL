function ns_freeze()
% ns_freeze  Collects the two Nominal-table searches into Dataset/ns/ns_rules.mat and hashes it.
    cfg = ns_paths();
    f = fullfile(cfg.nsout, 'ns_rules.mat');
    list = fullfile(cfg.nsout, 'ns_rules.sha256');       % the list marks the freeze as finished
    assert(~exist(list, 'file'), 'NS:freeze', 'ns_rules is frozen and is not overwritten');
    rules = struct('name', {}, 'ver', {}, 'x', {}, 'score', {}, 'ended', {}, 'info', {});
    vers = {'ack', 'rx'};
    for i = 1:2
        S = load(fullfile(cfg.nsout, ['search_nomtab_' vers{i} '.mat']));
        rules(i) = struct('name', ['Nominal-table-' upper(vers{i})], 'ver', vers{i}, 'x', S.best, ...
                          'score', S.score, 'ended', S.ended, 'info', S.info);
    end
    rc_save(f, struct('rules', rules));
    rc_write_list(list, {f});
    fprintf('ns: %d tables frozen\n', numel(rules));
end
