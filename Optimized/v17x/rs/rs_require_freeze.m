function rs_require_freeze(cfg)
% rs_require_freeze  Amendment 16 section 9: no training or evaluation of this stage before the
% amendment and every RS code file are hashed in FREEZE.sha256 (and the trainer check passes).
    if nargin < 1, cfg = rs_config(); end
    addpath(cfg.d);
    fr = fileread(fullfile(cfg.repo, 'paper', 'proposals', 'FREEZE.sha256'));
    files = [{cfg.prereg}, rs_code_files(cfg)];
    for k = 1:numel(files)
        assert(contains(fr, d_sha256(files{k})), 'RS:freeze', 'not frozen (hash not in FREEZE.sha256): %s', files{k});
    end
    rs_check_trainer(cfg);
end
