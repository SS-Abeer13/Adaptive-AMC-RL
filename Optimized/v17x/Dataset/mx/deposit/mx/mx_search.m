function mx_search(job, limit)
% mx_search  One calibration search; objective: the original on-time ratio (count at the ACK).
%   job: <rule>_<set>  with rule cqitab, fittab, fitrule, sizetab, calib36, fixed (MX calibration set 1..4),
%        or cqitab_main, olla_main (the original 500 calibration traces).
% Tables: coordinate ascent over offsets -4..2, at most 6 sweeps, cells in ascending order of their
% dimensions, cells below 200 decisions (counted with start 1) keep the start value, improvement above
% 1e-6, ties keep the current value; of two starts the better is kept, on a tie start 1. Fit-rule: as
% ps/ps_search.m from -2 everywhere. Fixed: offsets -6..2. OLLA: the stored grid plus the new one.
%   limit: timing only: stop after this many candidates on 500 trial or calibration traces, save nothing.
% Saves Dataset/mx/search_<job>.mat. Prints no score.
    cfg = mx_paths(); rc_mem('start'); a17_require_freeze(cfg); mx_assert_seeds(cfg);
    if nargin < 2, limit = inf; end
    tok = regexp(job, '^([a-z0-9]+)_(main|[1-4])$', 'tokens', 'once'); assert(~isempty(tok), 'MX:job', 'unknown job %s', job);
    rule = tok{1}; set = tok{2};
    P = ps_point(cfg, 'main');
    if strcmp(set, 'main')
        assert(any(strcmp(rule, {'cqitab', 'olla'})), 'MX:job', 'only cqitab and olla use the original traces');
        TR = rc_calib_traces(cfg, cfg.n_cal); envC = P.envC;
    else
        [TR, envC] = mx_calib(cfg, str2double(set), cfg.n_cal);
    end
    out = fullfile(cfg.mxout, ['search_' job '.mat']);
    state = fullfile(cfg.mxout, ['state_' job '.mat']);
    if isfinite(limit)
        state = fullfile(tempdir, ['mx_timing_' job '.mat']);
        if exist(state, 'file'), delete(state); end
    end
    t0 = tic;
    switch rule
        case 'fitrule', [best, score, ended, info] = search_fitrule(TR, envC, state, limit);
        case 'fixed',   [best, score, ended, info] = search_list(TR, envC, num2cell(-6:2), @set_fixed, 'fixed', limit);
        case 'olla',    [best, score, ended, info] = search_olla(cfg, TR, envC, limit);
        otherwise,      [best, score, ended, info] = search_table(cfg, TR, envC, P, rule, state, limit);
    end
    if isfinite(limit)
        fprintf('mx timing %s: %d candidates in %.1f s\n', job, info.candidates, toc(t0));
        if exist(state, 'file'), delete(state); end
        rc_mem('end'); return
    end
    rc_save(out, struct('best', best, 'score', score, 'ended', ended, 'info', info, 'seconds', toc(t0)));
    fprintf('mx search %s: done, ended %s\n', job, ended);
    rc_mem('end');
end

function [best, score, ended, info] = search_table(cfg, TR, envC, P, rule, state, limit)
    [starts, ptype, field, sz] = mx_starts(cfg, rule, P);
    cands = -4:2; n_eval = 0;
    sub = cell(1, numel(sz)); [sub{:}] = ind2sub(sz, (1:prod(sz))');
    order = sortrows([cell2mat(sub), (1:prod(sz))']); order = order(:, end);
    if exist(state, 'file')
        S = load(state); S = S.S;
    else
        [ack, log] = mx_score(TR, with(envC, field, starts{1}), ptype);
        % scheduled new transmissions after burn-in per cell (columns of the log: user, code, slack, is_retx, ..)
        code = log(log(:, 4) == 0, 2);
        cnt = reshape(accumarray(mod(code, 100), 1, [prod(sz) 1]), sz);
        S = struct('start', 1, 'tab', starts{1}, 'score', ack, 'sweep', 1, 'row', 0, 'improved', false, ...
                   'counts', cnt, 'sparse', cnt < 200, 'res', {{}}, 'done', false, 'n_eval', 0);
    end
    while ~S.done
        for r = S.row + 1:numel(order)
            c = order(r);
            if ~S.sparse(c)
                cur = S.tab(c); best_off = cur; best_sc = S.score;
                for off = cands(cands ~= cur)
                    t2 = S.tab; t2(c) = off;
                    sc = mx_score(TR, with(envC, field, t2), ptype);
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
        fprintf('mx table start %d sweep %d complete (improved: %d)\n', S.start, S.sweep, S.improved);
        if ~S.improved || S.sweep >= 6
            ended = 'by itself'; if S.improved, ended = 'at the limit'; end
            S.res{end+1} = struct('tab', S.tab, 'score', S.score, 'ended', ended, 'sweeps', S.sweep);
            if S.start < numel(starts)
                S.start = S.start + 1; S.tab = starts{S.start}; S.sweep = 1; S.row = 0; S.improved = false;
                S.score = mx_score(TR, with(envC, field, S.tab), ptype);
            else
                S.done = true;
            end
        else
            S.sweep = S.sweep + 1; S.row = 0; S.improved = false;
        end
        rc_save(state, struct('S', S));
    end
    info = struct('counts', S.counts, 'sparse', S.sparse, 'searched', sum(~S.sparse(:)), 'candidates', S.n_eval);
    if ~S.done, best = S.tab; score = S.score; ended = 'timing'; return; end
    k = 1;
    for i = 2:numel(S.res), if S.res{i}.score > S.res{k}.score + 1e-12, k = i; end, end
    best = S.res{k}.tab; score = S.res{k}.score; ended = S.res{k}.ended;
    info.start_kept = k; info.starts = S.res;
end

function [best, score, ended, info] = search_fitrule(TR, envC, state, limit)
    cands = -4:2; n_eval = 0;
    [o, b, a] = ndgrid(cands, cands, cands);
    set3 = [a(:), b(:), o(:)]; set3 = sortrows(set3(set3(:, 1) <= set3(:, 2), :));
    assert(size(set3, 1) == 196, 'MX:set', 'expected 196 settings');
    value = @(p) mx_score(TR, with(envC, 'ps_fitrule', p), 'fitrule');
    if exist(state, 'file')
        S = load(state); S = S.S;
    else
        S = struct('p', -2 * ones(2, 3), 'score', 0, 'round', 1, 'phase', 1, 'k', 0, ...
                   'changed', false, 'done', false, 'ended', '', 'n_eval', 0);
        S.score = value(S.p);
    end
    while ~S.done
        for k = S.k + 1:196
            if ~isequal(set3(k, :), S.p(S.phase, :))
                p = S.p; p(S.phase, :) = set3(k, :);
                sc = value(p); n_eval = n_eval + 1; S.n_eval = S.n_eval + 1;
                if sc > S.score + 1e-6, S.score = sc; S.p = p; S.changed = true; end
            end
            S.k = k;
            if mod(k, 7) == 0 || n_eval >= limit, rc_save(state, struct('S', S)); end
            if n_eval >= limit, break; end
        end
        if n_eval >= limit, break; end
        if S.phase == 1
            S.phase = 2; S.k = 0;
        else
            fprintf('mx fitrule round %d complete (changed: %d)\n', S.round, S.changed);
            if ~S.changed, S.done = true; S.ended = 'by itself';
            elseif S.round >= 3, S.done = true; S.ended = 'at the limit';
            else, S.round = S.round + 1; S.phase = 1; S.k = 0; S.changed = false;
            end
        end
        rc_save(state, struct('S', S));
    end
    best = S.p; score = S.score; ended = S.ended; if isempty(ended), ended = 'timing'; end
    info = struct('rounds', S.round, 'candidates', S.n_eval);
end

function [best, score, ended, info] = search_list(TR, envC, list, apply, ptype, limit)
% a short list, each entry once; strictly better replaces, so a tie keeps the earlier entry
    n = min(numel(list), limit); sc = -inf; best = []; all_sc = nan(1, n);
    for i = 1:n
        all_sc(i) = mx_score(TR, apply(envC, list{i}), ptype);
        if all_sc(i) > sc + 1e-12, sc = all_sc(i); best = list{i}; end
    end
    score = sc; ended = 'by itself';
    info = struct('candidates', n, 'list', {list}, 'scores', all_sc);
end

function [best, score, ended, info] = search_olla(cfg, TR, envC, limit)
    [Tg, St] = ndgrid([0.01 0.02 0.03 0.05 0.07 0.10 0.15 0.20 0.30 0.50], [0.25 0.5 1.0]);
    old = [Tg(:), St(:)];
    [Tg, St] = ndgrid([0.001 0.002 0.005 0.01], [1 1.5 2 3]);
    new = [Tg(:), St(:)];
    sets = [old; new(~ismember(new, old, 'rows'), :)];
    [best, score, ended, info] = search_list(TR, envC, num2cell(sets, 2), @set_olla, 'olla_tuned', limit);
    if ~isfinite(limit)
        % the stored grid must give the stored setting again (pass or fail only)
        G = load(fullfile(cfg.ck, 'g6a', 'composite_table.mat'));
        s = info.scores(1:size(old, 1)); [~, i] = max(s);
        assert(isequal(old(i, :), G.out.olla_setting(:)'), 'MX:olla', 'the stored grid does not give the stored setting');
        fprintf('mx olla: the stored grid gives the stored setting: PASS\n');
        info.at_edge = best(1) == min(sets(:, 1)) || best(1) == max(sets(:, 1)) || ...
                       best(2) == min(sets(:, 2)) || best(2) == max(sets(:, 2));
        fprintf('mx olla: best setting at an edge of the extended grid: %d\n', info.at_edge);
    end
end

function e = set_fixed(e, x)
    e.fixed_offset = x;
end

function e = set_olla(e, x)
    e.olla_target = x(1); e.olla_target_tuned = x(1); e.olla_step_down = x(2);
end

function e = with(e, field, x)
    e.(field) = x;
end
