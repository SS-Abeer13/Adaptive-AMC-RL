function a17_unit_checks(ids)
% a17_unit_checks  The 14 unit checks of the Amendment 17 prep phase. No training, tuning or
% evaluation run of the amendment: short fits and 20-100 episode trainings only to test the code;
% traces are calibration traces 60001-60100; all output goes to tempdir/a17_unit.
%   a17_unit_checks        all checks
%   a17_unit_checks([2 3]) selected checks
% A failed check is an error at the end of the run (every selected check is still printed).
%
% Check 3 (redefined with the author's approval, 25 Dec 2026): the chi-square test counts every
% action drawn for a user awaiting a new transmission. Counted over transmitted decisions only, the
% test fails because the scheduler picks the served user from the CQI that includes the drawn action;
% those counts are printed beside it.
    if nargin < 1, ids = 1:14; end
    cfg = a17_paths();
    tmp = fullfile(tempdir, 'a17_unit'); if exist(tmp, 'dir'), rmdir(tmp, 's'); end
    mkdir(tmp);
    % The trainers write a heartbeat into a tracked log, and v17_setup changes the current folder,
    % so it cannot be shadowed: the file is saved here and put back exactly as found.
    hb = fullfile(cfg.v17, 'logs', 'heartbeat_v17.txt');
    before = read_bytes(hb); here = pwd;      % read now: an anonymous function would read at cleanup
    cl = onCleanup(@() restore(hb, before, here));

    failed = [];
    [env, o, base] = a17_train_env('res');
    for id = ids
        t0 = tic;
        try
            switch id
                case 1, ok = c1(cfg);
                case 2, ok = c2(env, o, base);
                case 3, ok = c3(o);
                case 4, ok = c4();
                case 5, ok = c5(env);
                case 6, ok = py(cfg.py_fit, cfg, tmp, 'c6', '');
                case 7, ok = py(cfg.py_nn, cfg, tmp, 'c7', '');
                case 8, ok = c8(cfg, tmp);
                case 9, ok = c9(cfg);
                case 10, ok = c10(cfg, tmp);
                case 11, ok = c11(cfg);
                case 12, ok = py(cfg.py_fit, cfg, tmp, 'c12', '');
                case 13, ok = c13(cfg);
                case 14, ok = py(cfg.py_fit, cfg, tmp, 'c14', '');
            end
        catch err
            fprintf('CHECK %d: ERROR %s\n', id, getReport(err, 'extended', 'hyperlinks', 'off')); ok = false;
        end
        if ~ok, failed(end+1) = id; end %#ok<AGROW>
        fprintf('  [check %d: %.0f s]\n', id, toc(t0));
    end
    assert(isempty(failed), 'A17:unit', 'unit checks failed: %s', mat2str(failed));
    fprintf('A17 unit checks PASS: %s\n', mat2str(ids));
end

function b = read_bytes(f)
    fid = fopen(f, 'rb'); b = fread(fid, Inf, '*uint8'); fclose(fid);
end

function restore(f, b, folder)
    fid = fopen(f, 'wb'); fwrite(fid, b); fclose(fid); cd(folder);
end

% ---------------------------------------------------------------- trainers
function ok = c1(~)
    A = rf_train('unit', 20); B = rf_train('unit', 20);
    ok = a17_bits_equal(A.a2c, B.a2c) && a17_bits_equal(A.critic, B.critic);
    fprintf('CHECK 1: rf_train (frozen trainer), 20 episodes of seed 1 twice, bit-identical weights, pass %d\n', ok);
end

function ok = c2(env, o, base)
    e = env; e.seed_idx = 1; e.a2c.val_every = 0; sd = base + 201;
    [a1, k1] = DeepA2C_Shared_v17_rsfix(o.simTime, 20, sd, e);
    e0 = e; e0.expl_eps = 0;
    [a2, k2] = DeepA2C_Shared_v17_rsfix_eps(o.simTime, 20, sd, e0);
    [a3, k3] = DeepA2C_Shared_v17_rsfix_eps(o.simTime, 20, sd, e);
    ok = a17_bits_equal(a1, a2) && a17_bits_equal(k1, k2) && a17_bits_equal(a1, a3) && a17_bits_equal(k1, k3);
    fprintf('CHECK 2: exploring trainer, eps = 0 and field absent, equals the Amendment 16 trainer over 20 episodes, pass %d\n', ok);
end

function ok = c3(o)
    ok = true;
    for v = {'ex', 'exf'}
        [ex, ~, bs] = a17_train_env(v{1}); ex.seed_idx = 1; ex.a2c.val_every = 0;
        [~, ~, ~, ~, ~, ~, ~, ~, ti] = DeepA2C_Shared_v17_rsfix_eps(o.simTime, 100, bs + 201, ex);
        [p, chi, n] = chi2(ti.expl_all_counts, ti.expl_all_mu);
        [ps, chis, ns] = chi2(ti.expl_counts, ti.expl_mu);
        pass = n >= 10000 && p > 0.001; ok = ok && pass;
        fprintf('CHECK 3 %s: %d actions, %d draws for users awaiting a new transmission, observed/expected %s, chi2 %.3f, p %.4f, pass %d\n', ...
            v{1}, numel(ti.expl_counts), n, mat2str(round((ti.expl_all_counts ./ ti.expl_all_mu)', 3)), chi, p, pass);
        fprintf('   (reported, no test) transmitted first decisions: %d, observed/expected %s, chi2 %.1f, p %.2g\n', ...
            ns, mat2str(round((ti.expl_counts ./ ti.expl_mu)', 3)), chis, ps);
    end
end

function [p, chi, n] = chi2(obs, expected)
    n = sum(obs); chi = sum((obs - expected).^2 ./ expected); p = gammainc(chi/2, (numel(obs) - 1)/2, 'upper');
end

function ok = c4()
    h = DeepA2C_Shared_v17_rsfix_eps('handles');
    ok = true;
    for nA = [3 7]
        rng(12345);
        nF = 6; nB = 8;
        mk = @(n) dlupdate(@double, dlnetwork([featureInputLayer(nF, 'Name', 'in'); fullyConnectedLayer(5, 'Name', 'fc1'); ...
                  tanhLayer('Name', 'r1'); fullyConnectedLayer(n, 'Name', 'logits')]));
        act = mk(nA); cri = mk(1);
        X = dlarray(randn(nF, nB), 'CB'); Aa = randi(nA, 1, nB); R = dlarray(randn(1, nB), 'CB'); pm = ones(1, nB); pm(3) = 0;
        g = dlfeval(h, act, cri, X, Aa, R, 0.01, pm, 0.5);
        num = 0; den = 0; d = 1e-6;
        for i = 1:height(act.Learnables)
            w = extractdata(act.Learnables.Value{i}); an = double(extractdata(g.Value{i}));
            for j = 1:numel(w)
                L = zeros(1, 2);
                for q = 1:2
                    w2 = w; w2(j) = w2(j) + (3 - 2*q)*d; n2 = act; n2.Learnables.Value{i} = dlarray(w2);
                    [~, ~, al] = dlfeval(h, n2, cri, X, Aa, R, 0.01, pm, 0.5);
                    L(q) = double(extractdata(al));
                end
                fd = (L(1) - L(2)) / (2*d);
                num = num + (fd - an(j))^2; den = den + fd^2;
            end
        end
        rel = sqrt(num / den); pass = rel < 1e-3; ok = ok && pass;
        fprintf('CHECK 4: %d actions, eps 0.5, gradient vs central differences (double): relative error %.3e, pass %d\n', nA, rel, pass);
    end
end

function ok = c5(env)
    rx = a17_train_env('rx');
    f = union(fieldnames(env), fieldnames(rx)); d = {};
    for i = 1:numel(f)
        a = isfield(env, f{i}); b = isfield(rx, f{i});
        if a ~= b || (a && ~isequaln(env.(f{i}), rx.(f{i}))), d{end+1} = f{i}; end %#ok<AGROW>
    end
    ok = isequal(sort(d(:)), sort({'resid_init_bias'; 'resid_pen'}));
    for i = 1:numel(d)
        va = 'absent (trainer default 3)'; if isfield(env, d{i}), va = mat2str(env.(d{i})); end
        fprintf('   %s: %s -> %s\n', d{i}, va, mat2str(rx.(d{i})));
    end
    fprintf('CHECK 5: RX environment differs from NR2-fix in %d fields (%s), pass %d\n', numel(d), strjoin(d, ', '), ok);
end

% ---------------------------------------------------------------- learners, evaluator, statistics
function ok = py(exe, cfg, tmp, name, extra)
    [st, out] = system(sprintf('"%s" "%s" %s --tmp "%s" %s', exe, fullfile(cfg.a17, 'a17_unit_checks.py'), name, tmp, extra));
    fprintf('%s', out); ok = st == 0;
end

function ok = c8(cfg, tmp)
    f = fullfile(tmp, 'c8_al.mat');
    [st, out] = system(sprintf('"%s" "%s" --draw 1 --out "%s" --updates 4000 --every 2000 --ntraces 20', ...
        cfg.py_nn, fullfile(cfg.a17, 'train_a17_al.py'), f));
    assert(st == 0, out);
    al_export(1, f, false);     % errors if any logit differs by more than 1e-5
    ok = true;
    fprintf('CHECK 8: exported 57-input network reproduces the Python logits within 1e-5 on 1,000 logged rows, pass 1\n');
end

function T = calib_traces(env, o, n)
    T = a17_val_traces([], env, o, 60000, 62000, n);
    for j = 1:n, T(j).M.trace_id = 10000 + j; end
end

function ok = c9(cfg)
    dcfg = d_config(); [env, o] = d_env(dcfg); P = d_policies(dcfg); M = d_models_selected(dcfg);
    addpath(fullfile(cfg.v17x, 'ft')); ob = ft_load_objects(cfg.v17x, cfg.v17, true);
    T = calib_traces(env, o, 2);
    rng(1);
    deep3 = struct('w1', single(randn(128, 57)/8), 'b1', single(randn(128, 1)/8), 'w2', single(randn(96, 128)/8), ...
                   'b2', single(randn(96, 1)/8), 'w3', single(randn(numel(env.actions), 96)), 'b3', single(randn(numel(env.actions), 1)));
    gru = dlnetwork([sequenceInputLayer(19, 'Name', 'in'); gruLayer(16, 'Name', 'gru'); fullyConnectedLayer(numel(env.actions), 'Name', 'fc')]);
    S = load(fullfile(cfg.ck, 'r6b', 'r6b_trees.mat')); r6b = cell(1, 7);
    for i = 1:7
        m = S.trees_export{i}; if isstruct(m.trees), m.trees = num2cell(m.trees(:)'); end; r6b{i} = m;
    end
    eg = env; eg.genie_bler = 0.1;
    ec = env; ec.fixed_class_tab = [-2 -1 0; -3 -2 -1]; ec.class_tab = ec.fixed_class_tab;
    et = env; et.target_class_tab = [0.05 0.1 0.2; 0.1 0.15 0.3];
    bandit = struct('ctxType', 'delay', 'arm', [-2 -1]); btgt = struct('ctxType', 'delay', 'arm', [0.05 0.2]);
    expl = @() struct('s_exp', RandStream('twister', 'Seed', 77), 'trace_id', 1, 'base_offset', -2);
    C = {'baseline', [], env; 'olla', [], env; 'olla_tuned', [], ob.e_olla; 'warm_olla', [], env; 'multi_olla', [], env; ...
         'fixed', [], ob.e_f; 'fixed_online', [], ec; 'fixed_class', [], ec; 'fixed_oracle', [], ec; ...
         'a2c', P.nr2{1}, env; 'a2c_v17', P.nr2{2}, env; 'ppo_v17', deep3, env; 'a2c_offset_v17', deep3, env; ...
         'a2c_ens', P.nr2(1:3), env; 'gru_v17', gru, env; 'bandit', bandit, env; 'ctxtab', [], ob.e_ctx; ...
         'ctxj', [], ob.e_ctxj; 'olla_target_class', [], et; 'bandit_target', btgt, env; 'rand', [], env; ...
         'genie_cqi', [], eg; 'gbt_res', r6b, env; 'gbt_full', r6b, env; 'dq_res', M.L2.res{1}, env; ...
         'dq_full', M.L2.full{1}, env; 'gbt_res_ack', P.L0{1}, env; 'gbt_full_ack', P.L0{1}, env; ...
         'log_explore', expl, env; 'log_explore_r6b', expl, env; 'rule', [], env; 'rule_cal', ob.chosen_th, env};
    % every label of the evaluator's scheme switch must be covered
    src = fileread(fullfile(cfg.d, 'evalPolicy_d.m'));
    src = src(strfind(src, 'switch lower(ptype)'):end);
    lab = regexp(src(1:strfind(src, 'function ')), '\n            case (\{[^}]*\}|''[^'']*'')', 'tokens');
    lab = cellfun(@(t) regexp(t{1}, '''([^'']+)''', 'tokens'), lab, 'UniformOutput', false);
    lab = [lab{:}]; lab = cellfun(@(t) t{1}, lab, 'UniformOutput', false);
    missing = setdiff(lab, C(:, 1));
    assert(isempty(missing), 'A17:unit', 'scheme types not covered: %s', strjoin(missing, ', '));
    n_ok = 0; bad = {};
    for i = 1:size(C, 1)
        same = true;
        for j = 1:2
            r = cell(2, 5);
            for q = 1:2
                pol = C{i, 2}; if isa(pol, 'function_handle'), pol = pol(); end
                rng(500 + j);
                if q == 1, [r{q, :}] = evalPolicy_d(C{i, 1}, pol, T(j).S, T(j).O, C{i, 3}, T(j).M, T(j).U);
                else,      [r{q, :}] = evalPolicy_a17(C{i, 1}, pol, T(j).S, T(j).O, C{i, 3}, T(j).M, T(j).U);
                end
            end
            same = same && isequaln(r(1, :), r(2, :));
        end
        if same, n_ok = n_ok + 1; else, bad{end+1} = C{i, 1}; end %#ok<AGROW>
    end
    ok = n_ok == size(C, 1);
    fprintf('CHECK 9: evalPolicy_a17 equals evalPolicy_d (tp, bler, cqi_err, act, info) on traces 60001-60002 for %d of %d scheme types %s, pass %d\n', ...
        n_ok, size(C, 1), strjoin(bad, ' '), ok);
    % extra: the G2/G3 combined table through the evaluator stage G10 used
    addpath(fullfile(cfg.v17x, 'g6'));
    for pt = {'g2', 'g3'}
        Q = a17_point(pt{1}); r = Q.rules(strcmp({Q.rules.name}, 'Combined'));
        Tq = calib_traces(Q.env, Q.o, 2); same = true;
        for j = 1:2
            rng(500 + j); a = evalPolicy_v17_g6('ctxj', [], Tq(j).S, Tq(j).O, r.env, Tq(j).M, Tq(j).U);
            rng(500 + j); b = evalPolicy_a17('ctxj', [], Tq(j).S, Tq(j).O, r.env, Tq(j).M, Tq(j).U);
            same = same && isequaln(a, b);
        end
        fprintf('   (extra) %s combined table, evalPolicy_a17 equals the G10 evaluator: %d\n', pt{1}, same);
        ok = ok && same;
    end
end

function ok = c10(cfg, tmp)
    d = fullfile(tmp, 'c10');
    [st, out] = system(sprintf('"%s" "%s" --mode N1 --draw 1 --lr 0.001 --wd 0.0001 --out "%s" --tag n1 --ntraces 100 --epochs 10', ...
        cfg.py_nn, fullfile(cfg.a17, 'train_a17_nn.py'), d));
    assert(st == 0, out);
    net = load(fullfile(d, 'n1_net.mat'));
    [env, o] = d_env(d_config()); T = calib_traces(env, o, 1);
    rng(500); [~, ~, ~, ~, info] = evalPolicy_a17('mlpq_res', net, T.S, T.O, env, T.M, T.U);
    mlpq_log = info.mlpq_log; lf = fullfile(tmp, 'c10_log.mat'); save(lf, 'mlpq_log', '-v7');
    ok = py(cfg.py_nn, cfg, tmp, 'c10', sprintf('--net "%s" --log "%s"', fullfile(d, 'n1_net.mat'), lf));
end

function ok = c11(cfg)
    [st, out] = system(sprintf('set PYTHONIOENCODING=utf-8&& "%s" "%s" --selftest', cfg.py_fit, fullfile(cfg.repo, 'paper', 'analysis', 'a17_stats.py')));
    fprintf('%s', out); ok = st == 0;
    fprintf('CHECK 11: statistics self-test, pass %d\n', ok);
end

function ok = c13(cfg)
    dcfg = d_config(); [env, o] = d_env(dcfg); b0 = min(env.burn_in, o.simTime - 1);
    M = d_models_selected(dcfg); P = d_policies(dcfg);
    e_ctxj = env; e_ctxj.ctxj_tab = P.ctxj_tab;
    C = lq_schemes('main', true);
    C = C(startsWith({C.name}, 'LQ-M1') | startsWith({C.name}, 'L1-full') | strcmp({C.name}, 'Context-joint-500'));
    T = calib_traces(env, o, 2);
    n = 0; bad = 0;
    for j = 1:2
        R = a17_run_trace(C, T(j).S, T(j).O, T(j).M, T(j).U, b0, cfg.bank.main.dec + 100*j);
        for i = 1:numel(C)
            k = str2double(C(i).name(end));
            if startsWith(C(i).name, 'LQ'), pol = M.L2.full{k}; pt = 'dq_full'; e = env;
            elseif startsWith(C(i).name, 'L1'), pol = M.L1.full{k}; pt = 'dq_full'; e = env;
            else, pol = []; pt = 'ctxj'; e = e_ctxj;
            end
            rng(cfg.bank.main.dec + 100*j + C(i).slot);       % d/d_eval.m:run1
            [tp, ~, ~, ~, inf] = evalPolicy_d(pt, pol, T(j).S, T(j).O, e, T(j).M, T(j).U);
            [~, ~, v] = userMetric_v17(e, tp, inf, b0);
            n = n + 1; bad = bad + (v ~= R(i).value);
        end
    end
    ok = bad == 0 && n == 18;
    fprintf('CHECK 13: lq_eval scheme path vs d_eval path, L2-full, L1-full, combined table on traces 60001-60002: %d of %d per-trace values identical, pass %d\n', n - bad, n, ok);
end
