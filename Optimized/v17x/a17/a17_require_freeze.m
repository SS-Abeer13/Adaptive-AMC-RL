function a17_require_freeze(cfg)
% a17_require_freeze  Section 10: nothing of this stage runs before the amendment and every A17
% code file are hashed in FREEZE.sha256 and match.
    if nargin < 1, cfg = a17_config(); end
    addpath(cfg.d);
    assert(exist(cfg.freeze, 'file') == 2, 'A17:freeze', 'FREEZE.sha256 missing');
    fr = fileread(cfg.freeze);
    files = [{cfg.prereg}, a17_code_files(cfg)];
    for k = 1:numel(files)
        assert(contains(fr, d_sha256(files{k})), 'A17:freeze', 'not frozen (hash not in FREEZE.sha256): %s', files{k});
    end
end
