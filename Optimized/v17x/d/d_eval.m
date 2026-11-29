function d_eval()
% d_eval  Section 5/6 evaluation of D1 on the evaluation bank (500 traces). Order (section 9):
% freeze -> D3 -> tuning -> commit tuning.csv -> THIS. Per-trace values go to
% Dataset/d/bank/trace_###.mat (resumable) and, at the end, Dataset/d/pertrace_d.csv in the
% format of paper/analysis/presub_stats.py:load_pertrace. Nothing per trace is printed or
% summarised before all schemes have finished on all traces (no peeking).
    cfg = d_config(); addpath(cfg.d);
    d_require_freeze(cfg); d_assert_seeds(cfg); d_check_objects(cfg);
    d_gates('repro');
    [env, o] = d_env(cfg); P = d_policies(cfg); M = d_models_selected(cfg);
    b0 = min(env.burn_in, o.simTime - 1);
    e_ctxj = env; e_ctxj.ctxj_tab = P.ctxj_tab;
    envFull = env; envFull.resid_actions = -2:4;          % R6a, as eot/eval_set_eot.m:65
    bdir = fullfile(cfg.out, 'bank'); if ~exist(bdir, 'dir'), mkdir(bdir); end
    for j = 1:cfg.bank.n
        f = fullfile(bdir, sprintf('trace_%03d.mat', j));
        if exist(f, 'file'), continue; end
        [S, obsS, meta, U] = d_bank_trace(cfg, env, o, j);
        R = struct('scheme', {}, 'seed', {}, 'value', {});
        ev = @(slot, ptype, pol, e) run1(cfg.bank.dec + 100*j + slot, ptype, pol, S, obsS, e, meta, U, b0);
        for s = 1:10
            R(end+1) = rec('NR2', s, ev(cfg.slot.nr2(s), 'a2c_v17', P.nr2{s}, env)); %#ok<AGROW>
            R(end+1) = rec('RL-full', s, ev(cfg.slot.rlfull(s), 'a2c_v17', P.rlfull{s}, envFull)); %#ok<AGROW>
        end
        for k = 1:4
            R(end+1) = rec(sprintf('L0-res-M1fit%d', k), 0, ev(cfg.slot.L0res(k), 'gbt_res_ack', P.L0{k}, env)); %#ok<AGROW>
            R(end+1) = rec(sprintf('L0-full-M1fit%d', k), 0, ev(cfg.slot.L0full(k), 'gbt_full_ack', P.L0{k}, env)); %#ok<AGROW>
            for L = {'L1', 'L2'}
                for a = {'res', 'full'}
                    R(end+1) = rec(sprintf('%s-%s-M1fit%d', L{1}, a{1}, k), 0, ...
                        ev(cfg.slot.([L{1} a{1}])(k), ['dq_' a{1}], M.(L{1}).(a{1}){k}, env)); %#ok<AGROW>
                end
            end
        end
        R(end+1) = rec('Context-joint-500', 0, ev(cfg.slot.ctxj, 'ctxj', [], e_ctxj)); %#ok<AGROW>
        save(f, 'R');
        if mod(j, 25) == 0, fprintf('d_eval: %d/%d traces done\n', j, cfg.bank.n); end
    end
    fid = fopen(fullfile(cfg.out, 'pertrace_d.csv'), 'w');
    fprintf(fid, 'trace_set,scheme,seed,trace,value\n');
    for j = 1:cfg.bank.n
        S = load(fullfile(bdir, sprintf('trace_%03d.mat', j)));
        for r = S.R, fprintf(fid, 'D,%s,%d,%d,%.17g\n', r.scheme, r.seed, j, r.value); end
    end
    fclose(fid);
    fprintf('d_eval: pertrace_d.csv written\n');
end

function v = run1(seed, ptype, pol, S, obsS, e, meta, U, b0)
    rng(seed);
    [tp, ~, ~, ~, inf] = evalPolicy_d(ptype, pol, S, obsS, e, meta, U);
    [~, ~, v] = userMetric_v17(e, tp, inf, b0);
end

function r = rec(name, seed, v)
    r = struct('scheme', name, 'seed', seed, 'value', v);
end
