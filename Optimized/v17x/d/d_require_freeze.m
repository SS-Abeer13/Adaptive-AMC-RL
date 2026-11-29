function d_require_freeze(cfg)
% d_require_freeze  Section 9 order: no validation or evaluation trace of this stage before the
% amendment, D_objects.sha256 and the D-stage code are hashed in FREEZE.sha256 and match.
    if nargin < 1, cfg = d_config(); end
    assert(exist(cfg.freeze, 'file') == 2, 'D:freeze', 'FREEZE.sha256 missing');
    fr = fileread(cfg.freeze);
    files = [{cfg.prereg, cfg.objects}, d_code_files(cfg)];
    for k = 1:numel(files)
        h = d_sha256(files{k});
        assert(contains(fr, h), 'D:freeze', 'not frozen (hash not in FREEZE.sha256): %s', files{k});
    end
end
