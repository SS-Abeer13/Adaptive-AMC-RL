function lq_eval(bankname)
% lq_eval  Section 6d evaluation: 'main' (third fresh bank), 'main_warm' (LQ-W), 'g2', 'g3'.
    cfg = a17_paths(); a17_require_freeze(cfg); a17_assert_seeds(cfg);
    a17_gates('objects'); a17_gates('lqrepro');
    [C, P] = lq_schemes(bankname);
    switch bankname
        case 'main',      a17_pass('lqm', cfg.bank.main, C, P.o, P.env, []);
        case 'main_warm', a17_pass('lqw', cfg.bank.main, C, P.o, P.env, cfg.warm_id);
        case {'g2', 'g3'}, a17_pass(bankname, cfg.bank.(bankname), C, P.o, P.env, []);
        otherwise, error('A17:bank', 'unknown bank %s', bankname);
    end
end
