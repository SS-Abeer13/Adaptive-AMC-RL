function a17_check_trainer(cfg, with_eps)
% a17_check_trainer  Sections 3 and 6: rs/rs_trainer_patch.py check (the Amendment 16 trainer is the
% frozen trainer plus the RS fix and nothing else), run with cfg.py_fit. rs/rs_check_trainer.m is not
% used: its interpreter path no longer exists. with_eps (sections 6a, 6c): eps.diff must still be the
% difference between the Amendment 16 trainer and the exploring copy (a17_check_eps.py).
    if nargin < 1, cfg = a17_config(); end
    if nargin < 2, with_eps = false; end
    run_check(cfg.py_fit, fullfile(cfg.rs, 'rs_trainer_patch.py'), 'RS TRAINER CHECK PASS', 'check');
    if with_eps
        run_check(cfg.py_fit, fullfile(cfg.a17, 'a17_check_eps.py'), 'A17 EPS DIFF CHECK PASS', '');
    end
end

function run_check(py, script, pass_line, args)
    [st, out] = system(sprintf('"%s" "%s" %s', py, script, args));
    assert(st == 0 && contains(out, pass_line), 'A17:trainer', 'trainer check failed:\n%s', out);
    fprintf('%s', out);
end
