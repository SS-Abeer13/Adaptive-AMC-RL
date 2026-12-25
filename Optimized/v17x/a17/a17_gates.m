function a17_gates(which)
% a17_gates  Gates of Amendment 17. Every failure is an error (STOP).
%   'objects' : A17_objects.sha256 is committed, unchanged and matches every listed file
%   'frozen'  : the stored per-trace results reused for pairing are unchanged (their hashes)
%   'repro'   : RF, RX1, RX2, EX seed 1 on traces 1-20 of the NR2 set identical through
%               evalPolicy_d and the frozen evalPolicy_presub, and L1-np (restricted and full), N1,
%               N2 and AL reproduce their own validation scores exactly (section 7)
%   'lqrepro' : stored L2-full, L1-full and combined table on traces 1-20 of the second fresh
%               bank reproduced exactly through the A17 path (section 10)
    cfg = a17_paths();
    switch which
        case 'objects', objects_gate(cfg);
        case 'frozen', frozen_gate(cfg);
        case 'repro', repro_gate(cfg, 20); score_gate(cfg);
        case 'lqrepro', lq_repro(cfg, 20);
        otherwise, error('A17:gate', 'unknown gate %s', which);
    end
end

function objects_gate(cfg)
    assert(exist(cfg.objects, 'file') == 2, 'A17:objects', 'A17_objects.sha256 missing');
    [st, out] = system(sprintf('git -C "%s" ls-files --error-unmatch "%s"', cfg.repo, cfg.objects));
    assert(st == 0, 'A17:objects', 'A17_objects.sha256 is not committed: %s', out);
    [st, out] = system(sprintf('git -C "%s" diff --quiet HEAD -- "%s"', cfg.repo, cfg.objects));
    assert(st == 0, 'A17:objects', 'A17_objects.sha256 has uncommitted changes: %s', out);
    L = strsplit(strtrim(fileread(cfg.objects)), newline);
    for k = 1:numel(L)
        t = regexp(strtrim(L{k}), '^([0-9a-f]{64})\s+(.+)$', 'tokens', 'once');
        f = fullfile(cfg.repo, t{2});
        assert(exist(f, 'file') == 2 && strcmp(d_sha256(f), t{1}), 'A17:objects', 'hash mismatch: %s', t{2});
    end
    % the same list of names, not only the same number
    listed = regexprep(cellfun(@strtrim, L(:), 'UniformOutput', false), '^[0-9a-f]{64}\s+', '');
    disk = a17_objects(false);
    disk = cellfun(@(f) strrep(f(numel(cfg.repo)+2:end), '\', '/'), disk(:), 'UniformOutput', false);
    extra = setdiff(disk, listed); missing = setdiff(listed, disk);
    assert(isempty(extra) && isempty(missing) && numel(disk) == numel(listed), 'A17:objects', ...
        'files on disk differ from A17_objects.sha256; not listed: %s; listed but absent: %s', ...
        strjoin(extra, ', '), strjoin(missing, ', '));
    fprintf('A17 objects gate PASS: %d objects\n', numel(listed));
end

function frozen_gate(cfg)
    % the stored results must be the committed ones
    f = {fullfile(cfg.ds, 'd', 'pertrace_d.csv'), fullfile(cfg.ds, 'rs', 'pertrace_rs.csv')};
    for k = 1:numel(f)
        assert(exist(f{k}, 'file') == 2, 'A17:frozen', 'missing %s', f{k});
        [st, out] = system(sprintf('git -C "%s" ls-files --error-unmatch "%s"', cfg.repo, f{k}));
        assert(st == 0, 'A17:frozen', 'not tracked: %s', out);
        [st, out] = system(sprintf('git -C "%s" diff --quiet HEAD -- "%s"', cfg.repo, f{k}));
        assert(st == 0, 'A17:frozen', 'stored per-trace file changed: %s %s', f{k}, out);
        fprintf('A17 frozen results: %s  %s\n', d_sha256(f{k}), f{k});
    end
end

function repro_gate(cfg, n)
    [env, o] = d_env(d_config()); b0 = min(env.burn_in, o.simTime - 1);
    envFull = env; envFull.resid_actions = -2:4;
    arms = {'rf', 'rx1', 'rx2', 'ex'}; envs = {envFull, env, env, env};
    for a = 1:numel(arms)
        pol = a17_policy(cfg, arms{a}, 1); e = envs{a};
        for j = 1:n
            rng(1000000 + j, 'twister'); [S, ~, meta] = generateChannel_v17(o.simTime, env);
            obsS = cqiFeedback_v17(S, env, meta.delays); meta.trace_id = 1000000 + j;
            rng(1010000 + j, 'twister'); U = rand(o.simTime, env.N);
            sd = 1020000 + 100*j + 10*8 + 1;
            rng(sd); [tp, ~, ~, ~, inf] = evalPolicy_d('a2c_v17', pol, S, obsS, e, meta, U);
            [~, ~, v1] = userMetric_v17(e, tp, inf, b0);
            rng(sd); [tp, ~, ~, ~, inf] = evalPolicy_presub('a2c_v17', pol, S, obsS, e, meta, U);
            [~, ~, v2] = userMetric_v17(e, tp, inf, b0);
            assert(v1 == v2, 'A17:repro', '%s seed 1 trace %d: %.17g vs frozen path %.17g', arms{a}, j, v1, v2);
        end
        fprintf('A17 REPRO PASS: %s seed 1 identical on traces 1-%d through evalPolicy_d and evalPolicy_presub\n', arms{a}, n);
    end
end

function score_gate(cfg)
    % the new learners reproduce their own validation scores through the evaluator of sections 4-6b
    [env, o] = d_env(d_config());
    V = a17_val_traces(cfg, env, o);
    M = a17_models(cfg);                % loads the committed tuning table
    T = readtable(fullfile(cfg.out, 'tuning_a17.csv'), 'TextType', 'string');
    seen = strings(0);
    for i = 1:height(T)
        L = char(T.learner(i)); act = char(T.actions(i)); k = T.draw(i);
        switch L
            case 'L1np', v = a17_val_score(cfg, ['dq_' act], M.L1np.(act){k}, env, o, V, @evalPolicy_d);
            case {'N1', 'N2'}, v = a17_val_score(cfg, 'mlpq_res', M.(L){k}, env, o, V, @evalPolicy_a17);
            otherwise, error('A17:repro', 'unknown learner %s in the tuning table', L);
        end
        assert(v == T.draw_ontime(i), 'A17:repro', '%s %s draw %d: %.17g vs stored %.17g', L, act, k, v, T.draw_ontime(i));
        seen(end+1) = sprintf('%s-%s-%d', L, act, k); %#ok<AGROW>
    end
    want = strings(0);
    for c = {'L1np-res', 'L1np-full', 'N1-res', 'N2-res'}
        for k = cfg.draws, want(end+1) = sprintf('%s-%d', c{1}, k); end %#ok<AGROW>
    end
    assert(isequal(sort(seen), sort(want)), 'A17:repro', 'the tuning table does not hold one row per learner, action set and draw');
    for k = cfg.draws
        S = load(fullfile(cfg.out, 'ckpt', 'al', sprintf('train_%d.mat', k)));
        stored = S.out.valc(S.out.steps == S.out.step);
        v = a17_val_score(cfg, 'a2c_v17', S.out.a2c, env, o, V, @evalPolicy_d);
        assert(isscalar(stored) && v == stored, 'A17:repro', 'AL draw %d: %.17g vs stored %.17g', k, v, stored);
    end
    fprintf('A17 REPRO PASS: L1-np (restricted, full), N1, N2 and AL reproduce their validation scores exactly\n');
end

function lq_repro(cfg, n)
    dcfg = d_config(); [env, o] = d_env(dcfg); b0 = min(env.burn_in, o.simTime - 1);
    M = d_models_selected(dcfg); P = a17_point('main');
    r = P.rules(strcmp({P.rules.name}, 'Context-joint-500'));
    C = struct('name', {}, 'seed', {}, 'ptype', {}, 'pol', {}, 'env', {}, 'slot', {});
    for k = cfg.draws
        C(end+1) = struct('name', sprintf('L2-full-M1fit%d', k), 'seed', 0, 'ptype', 'dq_full', 'pol', [], 'env', env, 'slot', dcfg.slot.L2full(k)); %#ok<AGROW>
        C(end).pol = M.L2.full{k};
        C(end+1) = struct('name', sprintf('L1-full-M1fit%d', k), 'seed', 0, 'ptype', 'dq_full', 'pol', [], 'env', env, 'slot', dcfg.slot.L1full(k)); %#ok<AGROW>
        C(end).pol = M.L1.full{k};
    end
    C(end+1) = struct('name', r.name, 'seed', 0, 'ptype', r.ptype, 'pol', [], 'env', r.env, 'slot', dcfg.slot.ctxj);
    T = readtable(fullfile(cfg.ds, 'd', 'pertrace_d.csv'), 'TextType', 'string');
    for j = 1:n
        [S, obsS, meta, U] = d_bank_trace(dcfg, env, o, j);
        R = a17_run_trace(C, S, obsS, meta, U, b0, dcfg.bank.dec + 100*j);
        for i = 1:numel(R)
            v = T.value(T.scheme == R(i).scheme & T.seed == 0 & T.trace == j);
            % the stored CSV holds 17 significant digits, so the comparison is exact
            assert(numel(v) == 1 && v == R(i).value, 'A17:lqrepro', '%s trace %d: %.17g vs stored %.17g', R(i).scheme, j, R(i).value, v);
        end
    end
    fprintf('A17 LQ REPRO PASS: stored L2-full, L1-full and combined table reproduced on traces 1-%d\n', n);
end
