function d_check_objects(cfg)
% d_check_objects  Section 2: every frozen object is loaded by hash; any mismatch stops the stage.
    if nargin < 1, cfg = d_config(); end
    L = strsplit(strtrim(fileread(cfg.objects)), newline);
    n = 0;
    for k = 1:numel(L)
        ln = strtrim(L{k}); if isempty(ln) || ln(1) == '#', continue; end
        tok = regexp(ln, '^([0-9a-f]{64})\s+(.+)$', 'tokens', 'once');
        p = fullfile(cfg.repo, strrep(tok{2}, '/', filesep));
        assert(exist(p, 'file') == 2, 'D:objects', 'missing object %s', tok{2});
        assert(strcmp(d_sha256(p), tok{1}), 'D:objects', 'hash mismatch: %s', tok{2});
        n = n + 1;
    end
    fprintf('D_objects.sha256: %d objects verified\n', n);
end
