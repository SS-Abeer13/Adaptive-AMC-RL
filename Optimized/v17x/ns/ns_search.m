function ns_search(ver, limit)
% ns_search  Calibration of the Nominal-table for one count ('ack': original on-time ratio, 'rx': RX
% ratio on the common set), as the fit-table search of ps/ps_search.m: coordinate ascent over offsets
% -4..2, at most 6 sweeps, cells in ascending (g range, age range), cells below the minimum number of
% decisions (counted with start 1) keep their start value, an improvement must exceed 1e-6, ties keep
% the current value. Start 1: ps_fill of the frozen PS Fit-rule of the same version; start 2: the
% stored Fixed offset everywhere; the better is kept, on a tie start 1.
%   limit : timing only: stop after this many candidates, print the seconds, save nothing.
% Saves Dataset/ns/search_nomtab_<ver>.mat. Prints no score.
    cfg = ns_paths(); rc_mem('start'); a17_require_freeze(cfg);
    if nargin < 2, limit = inf; end
    assert(any(strcmp(ver, {'ack', 'rx'})), 'NS:job', 'unknown version');
    P = ps_point(cfg, 'main');
    TR = ps_calib(cfg, P, P.n_cal);
    out = fullfile(cfg.nsout, ['search_nomtab_' ver '.mat']);
    state = fullfile(cfg.nsout, ['state_nomtab_' ver '.mat']);
    if isfinite(limit)
        state = fullfile(tempdir, ['ns_timing_' ver '.mat']);
        if exist(state, 'file'), delete(state); end
    end
    t0 = tic;
    Z = ns_ps_rules(cfg);
    r = Z.rules(strcmp({Z.rules.name}, ['Fit-rule-' upper(ver)]) & strcmp({Z.rules.point}, 'main'));
    assert(numel(r) == 1, 'NS:start', 'frozen Fit-rule not found');
    starts = {ps_fill(P, r.x), P.fixed_off * ones(8, 4)};
    [best, score, ended, info, n_eval] = search(TR, P, starts, ver, state, limit);
    if isfinite(limit)
        fprintf('ns timing nomtab %s: %d candidates in %.1f s\n', ver, n_eval, info.secs_candidates);
        delete(state); rc_mem('end'); return
    end
    rc_save(out, struct('best', best, 'score', score, 'ended', ended, 'info', info, 'seconds', toc(t0)));
    fprintf('ns search nomtab %s: done, ended %s\n', ver, ended);
    rc_mem('end');
end

function [best, score, ended, info, n_eval] = search(TR, P, starts, ver, state, limit)
    cands = -4:2; n_eval = 0; secs = 0; sz = [8 4];
    sub = cell(1, 2); [sub{:}] = ind2sub(sz, (1:prod(sz))');
    order = sortrows([cell2mat(sub), (1:prod(sz))']); order = order(:, end);
    if exist(state, 'file')
        S = load(state); S = S.S;
    else
        [ack, rx, log] = ns_score(TR, with(P.envC, starts{1}), 'nomtab');
        cnt = ps_counts(log, sz);
        S = struct('start', 1, 'tab', starts{1}, 'score', pick(ack, rx, ver), 'sweep', 1, 'row', 0, ...
                   'improved', false, 'counts', cnt, 'sparse', cnt < P.min_cell, 'res', {{}}, 'done', false, 'n_eval', 0);
    end
    while ~S.done
        for r = S.row + 1:numel(order)
            c = order(r);
            if ~S.sparse(c)
                cur = S.tab(c); best_off = cur; best_sc = S.score;
                for off = cands(cands ~= cur)
                    t2 = S.tab; t2(c) = off;
                    t1 = tic; sc = value(TR, P, t2, ver); secs = secs + toc(t1);
                    n_eval = n_eval + 1; S.n_eval = S.n_eval + 1;
                    if sc > best_sc + 1e-6, best_sc = sc; best_off = off; end
                    if n_eval >= limit, break; end
                end
                if best_sc > S.score + 1e-6, S.improved = true; S.score = best_sc; S.tab(c) = best_off; end
            end
            S.row = r; rc_save(state, struct('S', S));
            if n_eval >= limit, break; end
        end
        if n_eval >= limit, break; end
        fprintf('ns table start %d sweep %d complete (improved: %d)\n', S.start, S.sweep, S.improved);
        if ~S.improved || S.sweep >= 6
            ended = 'by itself'; if S.improved, ended = 'at the limit'; end
            S.res{end+1} = struct('tab', S.tab, 'score', S.score, 'ended', ended, 'sweeps', S.sweep);
            if S.start < numel(starts)
                S.start = S.start + 1; S.tab = starts{S.start}; S.sweep = 1; S.row = 0; S.improved = false;
                [ack, rx] = ns_score(TR, with(P.envC, S.tab), 'nomtab');
                S.score = pick(ack, rx, ver);
            else
                S.done = true;
            end
        else
            S.sweep = S.sweep + 1; S.row = 0; S.improved = false;
        end
        rc_save(state, struct('S', S));
    end
    info = struct('counts', S.counts, 'sparse', S.sparse, 'searched', sum(~S.sparse(:)), ...
                  'candidates', S.n_eval, 'secs_candidates', secs);
    if ~S.done, best = S.tab; score = S.score; ended = 'timing'; return; end
    k = 1;
    for i = 2:numel(S.res), if S.res{i}.score > S.res{k}.score + 1e-12, k = i; end, end
    best = S.res{k}.tab; score = S.res{k}.score; ended = S.res{k}.ended;
    info.start_kept = k; info.starts = S.res;
end

function v = value(TR, P, tab, ver)
    [ack, rx] = ns_score(TR, with(P.envC, tab), 'nomtab');
    v = pick(ack, rx, ver);
end

function v = pick(ack, rx, ver)
    if strcmp(ver, 'ack'), v = ack; else, v = rx; end
end

function e = with(e, tab)
    e.ns_nomtab = tab;
end
