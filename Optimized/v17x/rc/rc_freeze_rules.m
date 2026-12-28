function rc_freeze_rules(with_table)
% rc_freeze_rules  Collects the re-searched settings into Dataset/rc/rx_rules.mat and hashes it.
    cfg = rc_paths();
    f = fullfile(cfg.rcout, 'rx_rules.mat');
    list = fullfile(cfg.rcout, 'rx_rules.sha256');   % the list marks the freeze as finished
    assert(~exist(list, 'file'), 'RC:freeze', 'rx_rules is frozen and is not overwritten');
    g = @(w) getfield(load(fullfile(cfg.rcout, ['search_' w '.mat'])), 'best'); %#ok<GFLD>
    Z = struct('fixed_offset', g('fixed'), 'olla_setting', g('olla'));
    if with_table, Z.ctxj_tab = g('table'); end
    rc_save(f, Z);
    rc_write_list(list, {f});
    fprintf('rc: re-searched settings frozen\n');
end
