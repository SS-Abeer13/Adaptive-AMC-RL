function rc_search(what, obj, limit)
% rc_search  The G6 searches of stage_g6a.m and stage_g6b.m on the same 500 calibration traces,
% with the objective as the only change.
%   what : 'fixed' (9 offsets -5..+3), 'olla' (10 targets x 3 down-steps), 'table' (coordinate
%          ascent of Context-joint-500 from ONE start, the stored table in cal500_tables.txt)
%   obj  : 'orig' (the original objective: check only) or 'rx' (RX ratio on the common set)
%   limit: table only, 'orig' is always one sweep; for timing, a number of cells (optional)
% Check ('orig'): fixed and olla must return the stored settings; one sweep from the stored table
% must find no improvement. Prints PASS or FAIL only. 'rx' saves Dataset/rc/search_<what>.mat and
% prints no score.
    rc_mem('start'); cfg = rc_paths(); a17_require_freeze(cfg);
    if nargin < 3, limit = inf; end
    assert(any(strcmp(obj, {'orig', 'rx'})), 'RC:obj', 'objective is orig or rx');
    state = fullfile(cfg.rcout, sprintf('search_%s_%s_state.mat', what, obj));
    [traces, envE] = calib_traces(cfg);
    TR = traces;                                        % serial: one MATLAB at a time (D15-8)
    switch what
        case 'fixed'
            cands = -5:3; tot = zeros(numel(cands), 2);
            for c = 1:numel(cands)
                e = envE; e.fixed_offset = cands(c);
                tot(c, :) = total(TR, numel(traces), e, 'fixed', @(j, tid) 61000 + 100*tid + c, obj);
            end
            sc = tot(:, 1) ./ max(tot(:, 2), 1); [~, i] = max(sc); best = cands(i);
            stored = stored_fixed(cfg);
        case 'olla'
            targets = [0.01, 0.02, 0.03, 0.05, 0.07, 0.10, 0.15, 0.20, 0.30, 0.50]; steps = [0.25, 0.5, 1.0];
            [Tg, St] = ndgrid(targets, steps); sets = [Tg(:), St(:)];
            best_score = -Inf; best = [];
            for k = 1:size(sets, 1)
                e = envE; e.olla_target = sets(k, 1); e.olla_target_tuned = sets(k, 1); e.olla_step_down = sets(k, 2);
                x = total(TR, numel(traces), e, 'olla_tuned', @(j, tid) 61500 + j, obj);
                v = x(1) / max(x(2), 1);
                if v > best_score + 1e-12, best_score = v; best = sets(k, :); end
            end
            G = load(fullfile(cfg.ck, 'g6a', 'composite_table.mat')); stored = G.out.olla_setting;
        case 'table'
            stored = stored_table(cfg);
            sparse = stored_sparse(cfg);
            [best, improved, n_cells, secs] = ascent(TR, numel(traces), envE, stored, sparse, obj, state, limit);
            if isfinite(limit)
                fprintf('rc table timing: %d cells in %.0f s; %d cells are searched per sweep\n', n_cells, secs, sum(~sparse(:)));
                rc_mem('end');
                if exist(state, 'file'), delete(state); end
                return
            end
        otherwise
            error('RC:what', 'unknown search %s', what);
    end
    if strcmp(obj, 'orig')
        if strcmp(what, 'table'), ok = ~improved; else, ok = isequal(best, stored); end
        verdict = {'FAIL', 'PASS'};
        fprintf('rc search check %s: %s\n', what, verdict{ok + 1});
        assert(ok, 'RC:check', 'the copied search does not reproduce the stored %s setting', what);
    else
        rc_save(fullfile(cfg.rcout, ['search_' what '.mat']), struct('best', best));
        fprintf('rc search %s: done, setting saved\n', what);
    end
    rc_mem('end');
end

function [traces, envE] = calib_traces(cfg)
% as stage_g6a.m
    v17_setup;
    tag = 'M1_dl_rtt8';
    ov = C.(tag); o = base; fn = fieldnames(ov);
    for k = 1:numel(fn), o.(fn{k}) = ov.(fn{k}); end
    data = load(fullfile(cfg.v17, 'Dataset', sprintf('results_v17_%s.mat', tag)));
    envE = data.results.env; envE.scheduler = 'pf';
    traces = struct('SINR', {}, 'obsS', {}, 'meta', {}, 'U', {});
    for j = 1:500
        rng(600000 + j);
        [Strue, ~, meta] = generateChannel_v17(o.simTime, envE);
        obsS = cqiFeedback_v17(Strue, envE, meta.delays);
        meta.trace_id = 10000 + j;
        rng(610000 + j); Uc = rand(o.simTime, envE.N);
        traces(j).SINR = Strue; traces(j).obsS = obsS; traces(j).meta = meta; traces(j).U = Uc;
    end
end

function x = total(TR, n, e, ptype, seed_of, obj)
    num = zeros(1, n); den = zeros(1, n);
    b0 = min(e.burn_in, size(TR(1).SINR, 1) - 1);
    rx = strcmp(obj, 'rx');
    for j = 1:n
        t = TR(j);
        rng(seed_of(j, t.meta.trace_id), 'twister');
        if rx
            [~, ~, ~, ~, inf] = evalPolicy_g6rc(ptype, [], t.SINR, t.obsS, e, t.meta, t.U);
            c = rc_score(inf, e.N);
            num(j) = sum(c.rx); den(j) = sum(c.n);
        else
            [tp, ~, ~, ~, inf] = evalPolicy_g6rc(ptype, [], t.SINR, t.obsS, e, t.meta, t.U);
            [nu, de] = userMetric_v17(e, tp, inf, b0);
            num(j) = sum(nu); den(j) = sum(de);
        end
    end
    x = [sum(num), sum(den)];
end

function [tab, improved, n_cells, secs] = ascent(TR, n, envE, start, sparse, obj, state, limit)
% stage_g6b.m run_one_sweep, up to 6 sweeps (one for the check). State is saved after every cell.
    max_sweeps = 6; if strcmp(obj, 'orig') || isfinite(limit), max_sweeps = 1; end
    cands = -4:2; t0 = tic; n_cells = 0;
    score_of = @(tb) ratio(total(TR, n, with_table(envE, tb), 'ctxj', @(j, tid) 61500 + j, obj));
    [b, d, v, u] = ndgrid(1:3, 1:2, 1:3, 1:2);
    order = sortrows([b(:), d(:), v(:), u(:)]);          % lexicographic (b, d, v, u)
    if exist(state, 'file')
        S = load(state); S = S.S;
    else
        S = struct('tab', start, 'score', score_of(start), 'sweep', 1, 'row', 0, 'improved_sweep', false, ...
                   'improved_any', false, 'done', false);
    end
    while ~S.done
        for r = S.row + 1:size(order, 1)
            c = num2cell(order(r, :)); idx = sub2ind([3 2 3 2], c{:});
            if ~sparse(idx)
                cur = S.tab(idx); best_off = cur; best_sc = S.score;
                for off = cands(cands ~= cur)
                    t2 = S.tab; t2(idx) = off;
                    sc = score_of(t2);
                    if sc > best_sc + 1e-6, best_sc = sc; best_off = off; end
                end
                if best_sc > S.score + 1e-6
                    S.improved_sweep = true; S.improved_any = true; S.score = best_sc; S.tab(idx) = best_off;
                end
                n_cells = n_cells + 1;
            end
            S.row = r; rc_save(state, struct('S', S));
            if n_cells >= limit, tab = S.tab; improved = S.improved_any; secs = toc(t0); return; end
        end
        fprintf('rc table sweep %d complete (improved: %d)\n', S.sweep, S.improved_sweep);
        if ~S.improved_sweep || S.sweep >= max_sweeps
            S.done = true;
        else
            S.sweep = S.sweep + 1; S.row = 0; S.improved_sweep = false;
        end
        rc_save(state, struct('S', S));
    end
    tab = S.tab; improved = S.improved_any; secs = toc(t0);
end

function v = ratio(x)
    v = x(1) / max(x(2), 1);
end

function e = with_table(e, tab)
    e.ctxj_tab = tab;
end

function f = stored_fixed(cfg)
    m = regexp(fileread(fullfile(cfg.ds, 'cal500_single.txt')), 'Fixed-500: offset = ([+-]?[0-9]+)', 'tokens', 'once');
    f = str2double(m{1});
end

function tab = stored_table(cfg)
    m = regexp(fileread(fullfile(cfg.ds, 'cal500_tables.txt')), 'cell\((\d+),(\d+),(\d+),(\d+)\)\s*=\s*([+-]?\d+)', 'tokens');
    assert(numel(m) == 36, 'RC:table', 'expected 36 cells');
    tab = zeros(3, 2, 3, 2);
    for i = 1:36
        z = str2double(m{i});
        tab(z(1), z(2), z(3), z(4) + 1) = z(5);
    end
end

function sp = stored_sparse(cfg)
% the counting pass of stage_g6b.m does not depend on the objective: its stored output is used
    T = readtable(fullfile(cfg.ds, 'ctxj_cells.csv'));
    sp = false(3, 2, 3, 2);
    for i = 1:height(T)
        sp(T.slack_bin(i), T.delay_class(i), T.speed_class(i), T.busy_bin(i) + 1) = T.is_sparse(i);
    end
end
