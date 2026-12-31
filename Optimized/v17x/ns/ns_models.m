function M = ns_models(cfg)
% ns_models  The four LQ-hid models, after checking every file against Dataset/ns/ns_models.sha256,
% loaded with d_load_model's export-equivalence check.
    mdir = fullfile(cfg.nsout, 'models');
    L = strsplit(strtrim(fileread(fullfile(cfg.nsout, 'ns_models.sha256'))), newline);
    assert(numel(L) == 16, 'NS:models', 'ns_models.sha256 should list 16 files');
    for k = 1:numel(L)
        t = regexp(strtrim(L{k}), '^([0-9a-f]{64}) \*(.+)$', 'tokens', 'once');
        assert(strcmp(d_sha256(fullfile(mdir, t{2})), t{1}), 'NS:models', 'hash mismatch: %s', t{2});
    end
    M = cell(1, 4);
    for k = 1:4, M{k} = d_load_model(fullfile(mdir, sprintf('LQhid_draw%d_trees.mat', k))); end
end
