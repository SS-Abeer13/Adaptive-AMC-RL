function a17_eval()
% a17_eval  Section 7: the new schemes of the controls on Amendment 15's second fresh bank
% (traces rng(8000000 + j), CRN rng(8100000 + j)), decision draws rng(8400000 + 100 j + s).
% Frozen schemes are not re-run: their stored per-trace values are reused for pairing.
    cfg = a17_paths(); a17_require_freeze(cfg); a17_assert_seeds(cfg);
    a17_gates('objects'); a17_gates('frozen'); a17_gates('repro');
    [C, env, o] = a17_ctrl_schemes(cfg);
    a17_pass('ctrl', cfg.bank.ctrl, C, o, env, []);
end
