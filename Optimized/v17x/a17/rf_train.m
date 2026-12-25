function out = rf_train(mode, seeds)
% rf_train  Amendment 17 section 3: RL-full (R6a recipe).
%   'repro' : seed 1 with the UNCHANGED frozen trainer; must equal the stored R6a seed 1 bit for
%             bit (hard stop). Run first.
%   'unit'  : out = rf_train('unit', n_ep): seed 1, unchanged frozen trainer, n_ep episodes, no
%             validation, nothing saved, no freeze (unit check 1)
%   'fix'   : seeds (default 1:10) with rs/DeepA2C_Shared_v17_rsfix.m (R6a-fix); needs the gate.
    cfg = a17_paths();
    [env, o, base_seed] = a17_train_env('full');
    if strcmp(mode, 'unit')
        env.seed_idx = 1; env.a2c.val_every = 0;
        [a2c, critic] = DeepA2C_Shared_v17(o.simTime, seeds, base_seed + 201, env);
        out = struct('a2c', a2c, 'critic', critic, 'seed', base_seed + 201);
        return
    end
    a17_require_freeze(cfg);
    cdir = fullfile(cfg.out, 'ckpt', 'rf_repro');
    gate = fullfile(cdir, 'train_1.mat');
    switch mode
        case 'repro'
            out = a17_train_run('rf_repro', @DeepA2C_Shared_v17, env, o.simTime, base_seed, 1, cfg.ep);
            check_gate(cfg, out);
        case 'fix'
            if nargin < 2, seeds = cfg.seeds; end
            rs_check_trainer(rs_config());
            assert(exist(gate, 'file') == 2, 'A17:gate', 'run rf_train(''repro'') first');
            G = load(gate); check_gate(cfg, G.out);
            for s = seeds
                a17_train_run('rf', @DeepA2C_Shared_v17_rsfix, env, o.simTime, base_seed, s, cfg.ep);
            end
        otherwise
            error('A17:mode', 'unknown mode %s', mode);
    end
end

function check_gate(cfg, out)
    S = load(fullfile(cfg.ck, 'r6_fullaction', 'train_1.mat'));
    same = a17_bits_equal(out.a2c, S.out.a2c) && a17_bits_equal(out.critic, S.out.critic) && a17_bits_equal(out.abest, S.out.abest);
    assert(same, 'A17:gate', 'RF GATE FAILED: the unchanged trainer does not reproduce the stored R6a seed 1. STOP (RF only).');
    fprintf('RF reproducibility gate PASS: stored R6a seed 1 reproduced bit for bit\n');
end
