function rs_check_trainer(cfg)
% rs_check_trainer  Section 3: the corrected trainer equals the frozen trainer plus the RS fix and
% nothing else (rs_trainer_patch.py check, which also asserts the frozen trainer's SHA-256).
    if nargin < 1, cfg = rs_config(); end
    py = 'D:\miniconda\python.exe';
    [st, out] = system(sprintf('"%s" "%s" check', py, fullfile(cfg.rs, 'rs_trainer_patch.py')));
    assert(st == 0 && contains(out, 'RS TRAINER CHECK PASS'), 'RS:trainer', 'trainer check failed:\n%s', out);
    fprintf('%s', out);
end
