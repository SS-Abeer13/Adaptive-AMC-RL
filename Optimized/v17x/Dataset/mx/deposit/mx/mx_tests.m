function mx_tests(part)
% mx_tests  Tests of the plan, section 9 (MATLAB parts). Prints PASS or FAIL only; no evaluation trace.
%   trial    : the 20-trace trial log for the trial models (seeds of tests and timing only)
%   same     : 1  same simulator: evaluator and logger with 12000-bit sizes equal the old ones
%   conserve : 2  conservation with mixed sizes
%   cond     : 3  same conditions for all controllers; shares of the sizes
%   blind    : 4  nobody sees what it should not
%   special  : 5  special cases
%   sched    : 6  scheduler switches
%   refit    : 7  refit logger
%   seeds    : 8  seed ranges
%   smoke    : 9  a smoke run of every pass on calibration traces
%   fullsize : 10 column 13 of LQ-fullsize in the logs and in the evaluator (trial log and trial models)
%   freeze   : 11 the freeze on made-up search results in a temporary folder
    cfg = mx_paths(); rc_mem('start'); a17_require_freeze(cfg);
    switch part
        case 'trial',    trial(cfg);
        case 'same',     same(cfg);
        case 'conserve', conserve(cfg);
        case 'cond',     cond(cfg);
        case 'blind',    blind(cfg);
        case 'special',  special(cfg);
        case 'sched',    sched(cfg);
        case 'refit',    refit(cfg);
        case 'seeds',    a17_assert_seeds(cfg); T = mx_assert_seeds(cfg);
                         for k = 1:size(T, 1), fprintf('  %-48s %10d .. %10d\n', T{k, :}); end
                         report('8: all new seed ranges are disjoint from every earlier one and from each other', true);
        case 'smoke',    smoke(cfg);
        case 'fullsize', fullsize(cfg);
        case 'freeze',   freeze(cfg);
        otherwise, error('MX:part', 'unknown part %s', part);
    end
    rc_mem('end');
end

function report(name, ok)
    verdict = {'FAIL', 'PASS'};
    fprintf('mx test %-90s %s\n', name, verdict{ok + 1});
    assert(ok, 'MX:test', 'test failed: %s', name);
end

function r = run_one(fn, ptype, pol, e, t, seed)
    rng(seed, 'twister');
    [tp, bler, err, act, info] = fn(ptype, pol, t.SINR, t.obsS, e, t.meta, t.U);
    r = struct('tp', tp, 'bler', bler, 'err', err, 'act', act, 'pkt', info.pkt(:, 1:9), 'okU', info.okU, ...
               'resU', info.resU, 'sch', info.sch_log);
end

function r = plain(r)
% without the rule's own cell codes (act and the second column of the decision log)
    r = rmfield(r, 'act'); r.sch(:, 2) = 0;
end

function [P, A, TR] = base(cfg)
    P = ps_point(cfg, 'main'); A = a17_point('main'); TR = rc_calib_traces(cfg, 20);
end

function e = with(e, field, x)
    e.(field) = x;
end

function S = six(cfg, P, A)
% the six controllers of test 1: name, evaluator type, policy, environment
    Z = ns_ps_rules(cfg);
    ps = @(n) Z.rules(strcmp({Z.rules.name}, n) & strcmp({Z.rules.point}, 'main')).x;
    M = d_models_selected(d_config());
    S = {'Fixed', 'fixed', [], P.envE; 'Context-joint-500', 'ctxj', [], P.stored(2).env; ...
         'Fit-rule-ACK', 'fitrule', [], with(P.envE, 'ps_fitrule', ps('Fit-rule-ACK')); ...
         'Fit-table-ACK', 'fittab', [], with(P.envE, 'ps_fittab', ps('Fit-table-ACK')); ...
         'Nominal-table-ACK', 'nomtab', [], with(P.envE, 'ns_nomtab', mx_nominal(cfg)); ...
         'LQ-M1fit1', 'dq_full', M.L2.full{1}, A.env};
end

function trial(cfg)
    [env, o] = mx_log_env(cfg);
    s = cfg.seed.trial; s.choices = cfg.sizes.MX;
    D = mx_log_run(env, o, 20, s, []);
    d = fullfile(cfg.mxout, 'smoke'); if ~exist(d, 'dir'), mkdir(d); end
    save(fullfile(d, 'd1_log_trial.mat'), '-struct', 'D', '-v7');
    report('trial log of 20 traces written', numel(D.t) > 1000);
end

function same(cfg)
    [P, A, TR] = base(cfg);
    S = six(cfg, P, A);
    sizes = 12000 * ones(A.env.N, 20);
    for i = 1:size(S, 1)
        ok = true;
        for j = 1:20
            a = run_one(@evalPolicy_mx, S{i, 2}, S{i, 3}, with(S{i, 4}, 'mx_sizes', sizes), TR(j), 61500 + j);
            b = run_one(@evalPolicy_ns, S{i, 2}, S{i, 3}, S{i, 4}, TR(j), 61500 + j);
            ok = ok && ps_same_bits(a, b) && size(a.sch, 1) > 0;
        end
        report(sprintf('1: %s: mixed-size evaluator with all sizes 12000 equals the old one, traces 1-20', S{i, 1}), ok);
    end
    [env, o] = mx_log_env(cfg);
    D = mx_log_run(env, o, 20, struct('tr', 600000, 'crn', 610000, 'exp', 3050000, 'size', 1, 'choices', 12000), []);
    report('1: the mixed-size logger with all sizes 12000 equals traces 1-20 of d1_log_r1b, every field', same_log(cfg, D, 20));
end

function ok = same_log(cfg, D, n)
    S = load(fullfile(cfg.v17x, 'd1', 'logs', 'd1_log_r1b.mat'));
    m = sum(S.trace_id <= n);
    f = setdiff(fieldnames(S), {'source'});
    ok = isequal(sort([f; {'size_pre'; 'size_end'}]), sort(fieldnames(D)));
    ok = ok && all(D.size_pre == 12000) && all(isnan(D.size_end(D.terminal == 0))) && ...
         all(ismember(D.size_end(D.terminal == 1), [0 12000]));
    for i = 1:numel(f)
        x = S.(f{i}); ok = ok && isequaln(D.(f{i}), x(1:m, :)) && strcmp(class(D.(f{i})), class(x));
    end
end

function conserve(cfg)
    [TR, envC] = mx_calib(cfg, 1, 20, true);
    P = ps_point(cfg, 'main'); A = a17_point('main');
    S = {'Fixed', 'fixed', [], P.envE; ...
         'CQI-table, -4 everywhere', 'cqitab', [], with(P.envE, 'mx_cqitab', -4 * ones(15, 4)); ...
         'Size-table, +2 everywhere', 'sizetab', [], with(P.envE, 'mx_sizetab', 2 * ones(8, 4)); ...
         'LQ', 'dq_full', d_models_selected(d_config()).L2.full{1}, A.env};
    for i = 1:size(S, 1)
        ok = true; n = 0; zs = [];
        for j = 1:20
            e = with(S{i, 4}, 'mx_sizes', TR(j).sizes);
            rng(61500 + j, 'twister');
            [~, ~, ~, ~, inf] = evalPolicy_mx(S{i, 2}, S{i, 3}, TR(j).SINR, TR(j).obsS, e, TR(j).meta, TR(j).U);
            Q = inf.pkt; n = n + size(Q, 1); zs = [zs; Q(:, 10)]; %#ok<AGROW>
            % the size of the k-th packet of a user is the k-th entry of the table
            k = zeros(1, e.N);
            for r = 1:size(Q, 1), u = Q(r, 1); k(u) = k(u) + 1; ok = ok && Q(r, 10) == TR(j).sizes(u, k(u)); end
            ok = ok && all(Q(:, 11) <= Q(:, 10)) && all(Q(:, 12) <= Q(:, 10)) && all(isfinite(Q(:, 5)) == (Q(:, 12) >= Q(:, 10))) && ...
                 all(isfinite(Q(:, 4)) == (Q(:, 11) >= Q(:, 10))) && ...
                 sum(Q(:, 2) > inf.countFrom & isfinite(Q(:, 5))) == sum(inf.okU);
        end
        ok = ok && numel(unique(zs)) == 5 && any(isfinite(Q(:, 5)));
        report(sprintf('2: %s: delivered bits never exceed the size, complete exactly when acknowledged, log agrees with okU (%d packets)', S{i, 1}, n), ok);
    end
    assert(isequal(envC.pkt_bits, 12000));
end

function cond(cfg)
    [env, o] = mx_log_env(cfg);
    tbs = tbsFromMCSandRB_v17(0:14, env.total_RB * ones(1, 15));
    q = arrayfun(@(s) ps_qfit(s, tbs), cfg.sizes.MX);
    report('3: the smallest CQIs that carry 4, 8, 12, 16, 20 kbit are 3, 6, 8, 11, 13', isequal(q, [3 6 8 11 13]));
    rng(7); a = rand(1, 5); rng(7); mx_sizes(1, cfg.sizes.MX, 10); b = rand(1, 5);
    report('3: drawing a size table touches no other random stream', isequal(a, b));
    % channels, common random numbers and sizes of calibration set k are those of log k
    ok = true;
    for k = 1:4
        TR = mx_calib(cfg, k, 3);
        for j = 1:3
            d = 10000 * (k - 1);
            rng(cfg.seed.log.tr + d + j, 'twister'); [S, ~, meta] = generateChannel_v17(o.simTime, env);
            obsS = cqiFeedback_v17(S, env, meta.delays);
            rng(cfg.seed.log.crn + d + j, 'twister'); U = rand(o.simTime, env.N);
            ok = ok && isequal(S, TR(j).SINR) && isequal(obsS, TR(j).obsS) && isequal(U, TR(j).U) && ...
                 isequal(mx_sizes(cfg.seed.log.size + d + j, cfg.sizes.MX, env.N), TR(j).sizes);
        end
    end
    report('3: calibration set k has the channels, random numbers and sizes of log k, k = 1..4', ok);
    for bank = {'MX', 'MXU'}
        z = cfg.sizes.(bank{1}); n = cfg.n_eval;
        T = zeros(10, 20, 4 * n);
        for j = 1:4 * n, T(:, :, j) = mx_sizes(cfg.seed.(bank{1}).size + j, z, 10); end
        share = arrayfun(@(s) mean(T(:) == s), z);
        byu = zeros(10, numel(z)); byk = zeros(20, numel(z));
        for i = 1:numel(z)
            byu(:, i) = squeeze(mean(mean(T == z(i), 2), 3));
            byk(:, i) = squeeze(mean(mean(T == z(i), 1), 3));
        end
        p = 1 / numel(z);
        report(sprintf('3: %s sizes: equal shares overall, per user and per packet number; mean 12 kbit', bank{1}), ...
               all(abs(share - p) < 0.005) && all(abs(byu(:) - p) < 0.015) && all(abs(byk(:) - p) < 0.02) && ...
               abs(mean(T(:)) - 12000) < 60);
    end
end

function v = predict(m, x)
    v = m.baseline;
    for k = 1:numel(m.trees)
        t = m.trees{k}; i = 1;
        while ~t.is_leaf(i)
            if x(t.feat(i)) <= t.th(i), i = t.left(i); else, i = t.right(i); end
        end
        v = v + t.val(i);
    end
end

function blind(cfg)
    P = ps_point(cfg, 'main'); env = P.envE; N = env.N;
    rs = RandStream('twister', 'Seed', 5);
    env.mx_cqitab = randi(rs, [-4 2], 15, 4); env.mx_sizetab = randi(rs, [-4 2], 8, 4);
    env.mx_calib = randi(rs, [-4 2], 3, 2, 3, 2);
    ok_c = true; ok_k = true; ok_s = true; differs = false;
    for i = 1:5000
        t = 50; Q = struct('dl', t - 1 + randi(rs, [1 10], 1, N), 'tx_rem', randi(rs, [0 20000], 1, N), ...
                           'size', randi(rs, [4000 20000], 1, N));
        ref = randi(rs, [1 15], 1, N); delays = randi(rs, [2 8], 1, N); speeds = 30 * rand(rs, 1, N);
        H = harqInit_v17(N, env); H.proc_busy(:, 1) = rand(rs, N, 1) > 0.5;
        Q2 = Q; Q2.tx_rem = randi(rs, [0 20000], 1, N); Q2.size = randi(rs, [4000 20000], 1, N);
        Q3 = Q; Q3.tx_rem = Q2.tx_rem;
        ok_c = ok_c && isequal(mx_offsets('cqitab', env, ref, Q, delays, speeds, H, t), mx_offsets('cqitab', env, ref, Q2, delays, speeds, H, t));
        ok_k = ok_k && isequal(mx_offsets('calib36', env, ref, Q, delays, speeds, H, t), mx_offsets('calib36', env, ref, Q2, delays, speeds, H, t));
        a = mx_offsets('sizetab', env, ref, Q, delays, speeds, H, t);
        ok_s = ok_s && isequal(a, mx_offsets('sizetab', env, ref, Q3, delays, speeds, H, t));
        differs = differs || ~isequal(a, mx_offsets('sizetab', env, ref, Q2, delays, speeds, H, t));
    end
    report('4: size and rest of a packet do not change the choice of the CQI-table (5000 states)', ok_c);
    report('4: size and rest of a packet do not change the choice of the Calibrated table', ok_k);
    report('4: the rest of a packet does not change the choice of the Size-table; the size does', ok_s && differs);
    % LQ-nosize (trial models before STOP 1, the four real ones before the freeze)
    folder = fullfile(cfg.mxout, 'models');
    if ~exist(fullfile(folder, 'LQnosize_draw4_trees.mat'), 'file'), folder = fullfile(cfg.mxout, 'smoke', 'models'); end
    M = mx_models(cfg, folder);
    ok = true;
    for k = 1:4
        for i = 1:500
            x = [rand(rs, 1, 19) * 2 - 0.5, randi(rs, [-2 4]), randi(rs, [0 14]), randi(rs, [0 20000])];
            y = x; y([13 14 16]) = rand(rs, 1, 3) * 3 - 1; y(22) = randi(rs, [0 20000]);
            ok = ok && predict(M.nosize{k}, x) == predict(M.nosize{k}, y);
        end
        for t = M.nosize{k}.trees(:)'
            u = t{1}.feat(~logical(t{1}.is_leaf)); ok = ok && ~any(ismember(u, [13 14 16 22]));
        end
    end
    [~, last] = fileparts(fileparts(folder));
    report(sprintf('4: LQ-nosize predictions do not depend on columns 13, 14, 16, 22 (models in %s)', last), ok);
    blind_full(cfg, env);
end

function blind_full(cfg, env)
% LQ-fullsize: no split on 14, 16, 22; the unsent rest does not change its choice, the full size can
    folder = fullfile(cfg.mxout, 'models');
    if ~exist(fullfile(folder, 'LQfullsize_draw4_trees.mat'), 'file'), folder = fullfile(cfg.mxout, 'smoke', 'models'); end
    M = mx_models(cfg, folder);
    L = load(fullfile(cfg.mxout, 'smoke', 'd1_log_trial.mat'), 'X_feat');
    rs = RandStream('twister', 'Seed', 6); N = env.N;
    split_ok = true; rest_ok = true; size_changes = false;
    for k = 1:4
        for t = M.full{k}.trees(:)'
            u = t{1}.feat(~logical(t{1}.is_leaf)); split_ok = split_ok && ~any(ismember(u, [14 16 22]));
        end
        for i = 1:200
            x = double(L.X_feat(randi(rs, size(L.X_feat, 1)), :));
            Q = struct('has', true(1, N), 'size', cfg.sizes.MX(randi(rs, 5)) * ones(1, N), ...
                       'rem', randi(rs, [1 4000], 1, N), 'tx_rem', randi(rs, [0 4000], 1, N));
            Q2 = Q; Q2.rem = randi(rs, [1 20000], 1, N); Q2.tx_rem = randi(rs, [0 20000], 1, N);
            Q3 = Q; Q3.size = cfg.sizes.MX(randi(rs, 5)) * ones(1, N);
            a = choice(M.full{k}, mx_obsfull(x, Q, 1, env), env, Q.tx_rem(1));
            rest_ok = rest_ok && isequal(mx_obsfull(x, Q, 1, env), mx_obsfull(x, Q2, 1, env)) && ...
                      a == choice(M.full{k}, mx_obsfull(x, Q2, 1, env), env, Q2.tx_rem(1));
            size_changes = size_changes || a ~= choice(M.full{k}, mx_obsfull(x, Q3, 1, env), env, Q3.tx_rem(1));
        end
    end
    [~, last] = fileparts(fileparts(folder));
    report(sprintf('4: no LQ-fullsize tree splits on columns 14, 16, 22 (models in %s)', last), split_ok);
    report('4: the unsent rest does not change the choice of LQ-fullsize; the full size can', rest_ok && size_changes);
end

function pick = choice(m, x, env, rest)
% the MCS of highest value, as dq_best_mcs of the evaluator (payload = min(block size, unsent rest))
    ref = round(x(1) * 15); cand = -4:2;
    cm = max(0, min(14, max(env.min_CQI, min(env.max_CQI, ref + cand)) - 1));
    best = -inf; pick = NaN;
    for mc = unique(cm)
        dl = cand(cm == mc) + 2; [~, ix] = min(abs(dl) + 1e-6 * (dl > 0));
        v = predict(m, [x, dl(ix), mc, min(tbsFromMCSandRB_v17(mc, env.total_RB), rest)]);
        if v > best + 1e-12, best = v; pick = mc; end
    end
end

function fullsize(cfg)
% column 13: the log's sizes and the evaluator's inputs against the size tables
    [env, o] = mx_log_env(cfg);
    s = cfg.seed.trial; P = env.pkt_period;
    D = load(fullfile(cfg.mxout, 'smoke', 'd1_log_trial.mat'));
    n = numel(D.t); pre = zeros(n, 1); succ = zeros(n, 1); held = true;
    for j = unique(double(D.trace_id))'
        Z = mx_sizes(s.size + j, cfg.sizes.MX, env.N);
        for r = find(D.trace_id == j)'
            u = double(D.u(r)); a = double(D.pkt_id(r));
            pre(r) = Z(u, floor((a - 1) / P) + 1);
        end
    end
    for r = 1:n
        if D.terminal(r) == 0, succ(r) = pre(D.next_row(r)); continue; end
        % the user's last arrival of the trace; a packet is held then exactly when column 13 of X_end is above 0
        if D.X_end(r, 13) > 0
            ph = mod(double(D.pkt_id(r)) - 1, P); last = ph + 1 + P * floor((o.simTime - 1 - ph) / P);
            Z = mx_sizes(s.size + double(D.trace_id(r)), cfg.sizes.MX, env.N);
            succ(r) = Z(double(D.u(r)), floor((last - 1) / P) + 1);
            held = held && o.simTime - last <= 9;
        end
    end
    term = D.terminal == 1;
    report(sprintf('10: trial log: the logged size of every decision (%d rows) and of every end state (%d) is that of the table', n, sum(term)), ...
           held && isequal(double(D.size_pre), pre) && isequal(double(D.size_end(term)), succ(term)) && numel(unique(pre)) == 5);
    save(fullfile(cfg.mxout, 'smoke', 'trial_expected.mat'), 'pre', 'succ', '-v7');
    % the evaluator, mixed sizes and then all packets 12000 bits
    M = mx_models(cfg, fullfile(cfg.mxout, 'smoke', 'models'));
    A = a17_point('main'); [TR, ~] = mx_calib(cfg, 1, 20, true);
    e = A.env; e.mx_fullsize = true;
    for mixed = [true false]
        ok = true; m = 0;
        for j = 1:20
            Z = TR(j).sizes; if ~mixed, Z = 12000 * ones(size(Z)); end
            rng(61500 + j, 'twister');
            [~, ~, ~, ~, inf] = evalPolicy_mx('dq_full', M.full{1 + mod(j, 4)}, TR(j).SINR, TR(j).obsS, with(e, 'mx_sizes', Z), TR(j).meta, TR(j).U);
            c = inf.mx_c13; m = m + size(c, 1);
            want = Z(sub2ind(size(Z), c(:, 1), floor((c(:, 2) - 1) / P) + 1));
            ok = ok && isequal(c(:, 3), double(single(want / e.pkt_bits)));
            if ~mixed, ok = ok && all(c(:, 3) == 1); end
        end
        if mixed, what = 'equals the table entry'; else, what = 'is 1 with 12000-bit packets'; end
        report(sprintf('10: evaluator: column 13 of LQ-fullsize %s at every decision (%d)', what, m), ok && m > 1000);
    end
    d = mx_log_run(env, o, 20, struct('tr', 600000, 'crn', 610000, 'exp', 3050000, 'size', 1, 'choices', 12000), []);
    report('10: logger: with 12000-bit packets column 13 of LQ-fullsize is 1 at every decision', all(d.size_pre == 12000));
end

function freeze(cfg)
% the freeze has no search result before step 2: made-up ones, in a temporary folder
    root = tempname; mkdir(root); mkdir(fullfile(root, 'logs')); mkdir(fullfile(root, 'models'));
    jobs = mx_jobs(); rs = RandStream('twister', 'Seed', 12); X = cell(size(jobs));
    for i = 1:numel(jobs)
        X{i} = made_up(jobs{i}, rs);
        rc_save(fullfile(root, ['search_' jobs{i} '.mat']), struct('best', X{i}, 'score', rand(rs), ...
                'ended', 'by itself', 'info', struct('candidates', 1), 'seconds', 1));
    end
    src = fullfile(cfg.mxout, 'smoke', 'models');
    copyfile(fullfile(src, 'LQ*'), fullfile(root, 'models'));
    for k = 1:4
        d = fullfile(root, 'refit', sprintf('run%d', k)); mkdir(d);
        copyfile(fullfile(src, 'LQall_draw1_trees.mat'), fullfile(d, 'round05_trees.mat'));
        copyfile(fullfile(src, 'LQall_draw1_trees.mat'), fullfile(d, 'round30_trees.mat'));
    end
    copyfile(fullfile(cfg.mxout, 'smoke', 'd1_log_trial.mat'), fullfile(root, 'logs', 'd1_log_mx_1.mat'));
    mx_freeze(root);
    Z = load(fullfile(root, 'mx_rules.mat'));
    J = jsondecode(fileread(fullfile(root, 'mx_rules.json')));
    ok = numel(Z.rules) == numel(jobs) && numel(J) == numel(jobs);
    for i = 1:numel(jobs)
        ok = ok && isequal(Z.rules(i).x, X{i}) && strcmp(J(i).job, jobs{i}) && isequal(double(J(i).x(:)), X{i}(:));
    end
    report(sprintf('11: freeze dry run: %d made-up settings written to mx_rules.mat and mx_rules.json', numel(jobs)), ok);
    L = strsplit(strtrim(fileread(fullfile(root, 'mx_frozen.sha256'))), newline);
    ok = true;
    for k = 1:numel(L)
        t = regexp(strtrim(L{k}), '^([0-9a-f]{64}) \*(.+)$', 'tokens', 'once');
        ok = ok && strcmp(d_sha256(fullfile(root, t{2})), t{1});
    end
    n = 2 + numel(dir(fullfile(root, 'models', '*.*'))) - 2 + 8 + 1;
    report(sprintf('11: freeze dry run: hash list of %d files, every hash matches', numel(L)), ok && numel(L) == n);
    again = false; try, mx_freeze(root); catch err, again = strcmp(err.identifier, 'MX:freeze'); end
    report('11: freeze dry run: a second freeze is refused', again);
    [C, ~] = mx_schemes('MX', Z, mx_models(cfg, src), []);
    report('11: freeze dry run: the controllers of bank MX are built from the frozen file', numel(C) == 27);
    rmdir(root, 's');
end

function x = made_up(job, rs)
    switch regexp(job, '^[a-z0-9]+', 'match', 'once')
        case 'cqitab', x = randi(rs, [-4 2], 15, 4);
        case {'fittab', 'sizetab'}, x = randi(rs, [-4 2], 8, 4);
        case 'calib36', x = randi(rs, [-4 2], 3, 2, 3, 2);
        case 'fitrule', x = -2 * ones(2, 3);
        case 'fixed', x = -2;
        case 'olla', x = [0.01 1];
    end
end

function special(cfg)
    [P, ~, TR] = base(cfg);
    nom = mx_nominal(cfg); st = P.stored(2).env.ctxj_tab; m2 = -2;
    E = P.envE;
    pairs = {'CQI-table filled from the Nominal-table equals the Nominal-table', 'cqitab', with(E, 'mx_cqitab', mx_from_nominal(nom, E.total_RB)), 'nomtab', with(E, 'ns_nomtab', nom); ...
             'Size-table with the same cells equals the Nominal-table', 'sizetab', with(E, 'mx_sizetab', nom), 'nomtab', with(E, 'ns_nomtab', nom); ...
             'CQI-table with -2 everywhere equals Fixed', 'cqitab', with(E, 'mx_cqitab', m2 * ones(15, 4)), 'fixed', E; ...
             'Size-table with -2 everywhere equals Fixed', 'sizetab', with(E, 'mx_sizetab', m2 * ones(8, 4)), 'fixed', E; ...
             'Fit-table with -2 everywhere equals Fixed', 'fittab', with(E, 'ps_fittab', m2 * ones(8, 4)), 'fixed', E; ...
             'Calibrated table with -2 everywhere equals Fixed', 'calib36', with(E, 'mx_calib', m2 * ones(3, 2, 3, 2)), 'fixed', E; ...
             'Calibrated table with the stored cells equals Context-joint-500 (added)', 'calib36', with(P.stored(2).env, 'mx_calib', st), 'ctxj', P.stored(2).env};
    assert(E.fixed_offset == -2);
    for i = 1:size(pairs, 1)
        ok = true;
        for j = 1:20
            a = run_one(@evalPolicy_mx, pairs{i, 2}, [], pairs{i, 3}, TR(j), 61500 + j);
            b = run_one(@evalPolicy_mx, pairs{i, 4}, [], pairs{i, 5}, TR(j), 61500 + j);
            ok = ok && ps_same_bits(plain(a), plain(b)) && size(a.sch, 1) > 0;
        end
        report(['5: ' pairs{i, 1} ', traces 1-20'], ok);
    end
end

function sched(cfg)
    [P, A, TR] = base(cfg);
    S = six(cfg, P, A);
    for i = 1:size(S, 1)
        ok = true;
        for j = 1:20
            e = with(with(S{i, 4}, 'mx_c2', false), 'sched_on_ref', false);
            ok = ok && ps_same_bits(run_one(@evalPolicy_mx, S{i, 2}, S{i, 3}, e, TR(j), 61500 + j), ...
                                    run_one(@evalPolicy_ns, S{i, 2}, S{i, 3}, S{i, 4}, TR(j), 61500 + j));
        end
        report(sprintf('6: %s: with C1 and C2 switched off the evaluator is unchanged, traces 1-20', S{i, 1}), ok);
    end
    for i = [1 6]
        n = zeros(4, 3);
        for j = 1:20
            for v = 1:4   % off, C1, C2, both
                e = with(S{i, 4}, 'mx_probe', 900 + j);
                e.sched_on_ref = any(v == [2 4]); e.mx_c2 = v >= 3;
                rng(61500 + j, 'twister');
                [~, ~, ~, ~, inf] = evalPolicy_mx(S{i, 2}, S{i, 3}, TR(j).SINR, TR(j).obsS, e, TR(j).meta, TR(j).U);
                n(v, :) = n(v, :) + inf.mx_probe;
            end
        end
        report(sprintf('6: %s: with C1, other offsets never change who is served in that TTI (%d TTIs; without C1 they do)', S{i, 1}, n(2, 1)), ...
               n(2, 2) == 0 && n(4, 2) == 0 && n(1, 2) > 0);
        report(sprintf('6: %s: with C2, no transmission starts whose ACK would be late (without C2 some do)', S{i, 1}), ...
               n(3, 3) == 0 && n(4, 3) == 0 && n(1, 3) > 0);
    end
end

function refit(cfg)
    [env, o] = mx_log_env(cfg);
    seeds = struct('tr', 600000, 'crn', 610000, 'exp', 3050000);
    D = mx_log_run(env, o, 100, seeds, []);
    report('7: round 1 with the seeds of log 1 reproduces the first 100 traces of d1_log_r1b, every field', same_log(cfg, D, 100));
    % a model-controlled round: where the offset was not replaced, the logged MCS is the model's choice
    M = d_models_selected(d_config()); m = M.L2.full{1};
    t = cfg.seed.trial;
    D = mx_log_run(env, o, 5, struct('tr', t.tr, 'crn', t.crn, 'exp', t.exp), m);
    ref = round(double(D.X_feat(:, 1)) * 15);
    cqi = max(env.min_CQI, min(env.max_CQI, ref + double(D.off_taken)));
    ok = all(max(0, min(14, cqi - 1)) == double(D.mcs_taken));
    idx = find(D.explored == 0); n_other = 0;
    for r = idx(1:min(400, numel(idx)))'
        x = double(D.X_feat(r, :)); cand = -4:2;
        cm = max(0, min(14, max(env.min_CQI, min(env.max_CQI, ref(r) + cand)) - 1));
        best = -inf; pick = NaN;
        for mc = unique(cm)
            dl = cand(cm == mc) + 2; [~, ix] = min(abs(dl) + 1e-6 * (dl > 0));
            v = predict(m, [x, dl(ix), mc, min(tbsFromMCSandRB_v17(mc, env.total_RB), double(D.bits_pre(r)))]);
            if v > best + 1e-12, best = v; pick = mc; end
        end
        n_other = n_other + (pick ~= double(D.mcs_taken(r)));
    end
    share = mean(double(D.explored));
    % X_feat is stored in single precision; a split threshold can round the other way in a rare row
    report(sprintf('7: model-controlled round: unreplaced choices are the model''s (%d of 400 differ), half replaced (%.3f)', n_other, share), ...
           ok && n_other <= 2 && share > 0.4 && share < 0.6);
end

function smoke(cfg)
    rs = RandStream('twister', 'Seed', 11);
    jobs = mx_jobs();
    Z.rules = struct('job', jobs, 'x', []);
    for i = 1:numel(jobs)
        x = made_up(jobs{i}, rs);
        Z.rules(i).x = x;
    end
    M = mx_models(cfg, fullfile(cfg.mxout, 'smoke', 'models'));
    L = d_models_selected(d_config());
    F = repmat(L.L2.full(1), 4, 2);
    TR = mx_calib(cfg, 1, 1);
    orig = rc_calib_traces(cfg, 1);
    for bank = {'MX', 'MXU', 'B'}
        [C, A] = mx_schemes(bank{1}, Z, M, F);
        b0 = min(A.env.burn_in, A.o.simTime - 1);
        if strcmp(bank{1}, 'B'), t = orig(1); sizes = [];
        else, t = TR(1); sizes = mx_sizes(1, cfg.sizes.(bank{1}), A.env.N);
        end
        R = mx_run_trace(C, t.SINR, t.obsS, t.meta, t.U, sizes, b0, 990000);
        ok = numel(R) == numel(C) && all([R.ack_not_rx] == 0) && all([R.ack_retx] == 0) && all([R.ack_maxage] <= 2) && ...
             all([R.oku_diff] == 0) && all([R.cons] == 0) && all(isfinite([R.value]));
        report(sprintf('9: smoke run of pass %s: %d controllers on one calibration trace', bank{1}, numel(C)), ok);
    end
end
