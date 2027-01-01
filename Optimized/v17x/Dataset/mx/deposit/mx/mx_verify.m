function mx_verify(cfg)
% mx_verify  Dataset/mx/mx_frozen.sha256 is committed, unchanged, and every file in it matches.
    f = fullfile(cfg.mxout, 'mx_frozen.sha256');
    [st, out] = system(sprintf('git -C "%s" ls-files --error-unmatch "%s"', cfg.repo, f));
    assert(st == 0, 'MX:commit', 'mx_frozen.sha256 is not committed: %s', out);
    [st, out] = system(sprintf('git -C "%s" diff --quiet HEAD -- "%s"', cfg.repo, f));
    assert(st == 0, 'MX:commit', 'mx_frozen.sha256 has uncommitted changes: %s', out);
    L = strsplit(strtrim(fileread(f)), newline);
    for k = 1:numel(L)
        t = regexp(strtrim(L{k}), '^([0-9a-f]{64}) \*(.+)$', 'tokens', 'once');
        assert(strcmp(d_sha256(fullfile(cfg.mxout, t{2})), t{1}), 'MX:hash', 'hash mismatch: %s', t{2});
    end
end
