function a17_eval_best()
% a17_eval_best  Section 7a (descriptive, no test, no verdict): the validation-best networks
% (out.abest) of the RL arms, seeds 1-10, each on its arm's bank with the decision-draw slot of the
% matching last network.
%   main bank         : RF, EXF                     -> pertrace_best_lqm.csv
%   second fresh bank : RF, EX, RX1, RX2, NR2-fix   -> pertrace_best_ctrl.csv  (NR2-fix: the stored
%                       Amendment 16 checkpoints, slots 71-80)
% a17_stats.py does not read these files; paper/analysis/a17_best_table.py does.
    cfg = a17_paths(); a17_require_freeze(cfg); a17_assert_seeds(cfg);
    a17_gates('objects'); a17_gates('frozen');
    check_stored_nr2fix(cfg);

    [C, P] = lq_schemes('main');
    a17_pass('best_lqm', cfg.bank.main, best_of(cfg, C, {'RF', 'EXF'}), P.o, P.env, []);

    [C, env, o] = a17_ctrl_schemes(cfg);
    B = best_of(cfg, C, {'RF', 'EX', 'RX1', 'RX2'});
    for s = cfg.seeds
        B(end+1) = struct('name', 'NR2-fix-best', 'seed', s, 'ptype', 'a2c_v17', ...
                          'pol', a17_policy(cfg, 'nr2fix', s, 'best'), 'env', env, 'slot', 70 + s); %#ok<AGROW>
    end
    a17_pass('best_ctrl', cfg.bank.ctrl, B, o, env, []);
end

function B = best_of(cfg, C, names)
    % the last-network schemes of these arms, with only the network exchanged
    B = C(ismember({C.name}, names));
    assert(numel(B) == numel(names) * numel(cfg.seeds), 'A17:best', 'unexpected number of schemes');
    for i = 1:numel(B)
        B(i).pol = a17_policy(cfg, lower(B(i).name), B(i).seed, 'best');
        B(i).name = [B(i).name '-best'];
    end
end

function check_stored_nr2fix(cfg)
    d = fullfile(cfg.ds, 'rs', 'ckpt');
    list = fileread(fullfile(d, 'RS_ckpt.sha256'));
    for s = cfg.seeds
        n = sprintf('train_fix_seed_%d.mat', s);
        t = regexp(list, ['([0-9a-f]{64}) \*' regexptranslate('escape', n)], 'tokens', 'once');
        assert(~isempty(t) && strcmp(t{1}, d_sha256(fullfile(d, n))), 'A17:best', 'stored checkpoint differs from RS_ckpt.sha256: %s', n);
    end
    fprintf('A17 stored NR2-fix checkpoints match RS_ckpt.sha256 (%d files)\n', numel(cfg.seeds));
end
