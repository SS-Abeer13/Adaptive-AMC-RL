function ns_committed(cfg, names)
% ns_committed  The hash lists of Dataset/ns named here must be committed and unchanged.
    for k = 1:numel(names)
        f = fullfile(cfg.nsout, names{k});
        [st, out] = system(sprintf('git -C "%s" ls-files --error-unmatch "%s"', cfg.repo, f));
        assert(st == 0, 'NS:commit', '%s is not committed: %s', names{k}, out);
        [st, out] = system(sprintf('git -C "%s" diff --quiet HEAD -- "%s"', cfg.repo, f));
        assert(st == 0, 'NS:commit', '%s has uncommitted changes: %s', names{k}, out);
    end
end
