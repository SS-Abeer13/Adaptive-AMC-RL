function ps_search(rule, point, ver, limit)
% ps_search  Calibration of one rule at one point for one count ('ack': original on-time ratio, 'rx':
% RX ratio on the common set). An improvement must exceed 1e-6, ties keep the current value, candidates
% run in ascending order. State is saved after every candidate block through a temporary name.
%   fitrule : from a = b = o = stored Fixed offset; all 196 settings of the open phase, then all 196 of
%             the late phase; rounds until nothing changes, at most 3.
%   fittab  : coordinate ascent over offsets -4..2, at most 6 sweeps; start 1 the best fit-rule of the
%             same version, main also start 2 (stored Fixed offset everywhere); the better, tie start 1.
%   timetab : the same ascent, one start: the stored table ('ack') or the table re-searched in RC ('rx').
%   limit   : timing only: stop after this many candidates, print the seconds, save nothing.
% Saves Dataset/ps/search_<rule>_<point>_<ver>.mat. Prints no score.
    cfg = ps_paths(); rc_mem('start'); a17_require_freeze(cfg);
    if nargin < 4, limit = inf; end
    assert(any(strcmp(rule, {'fitrule', 'fittab', 'timetab'})) && any(strcmp(ver, {'ack', 'rx'})), 'PS:job', 'unknown job');
    assert(~strcmp(rule, 'timetab') || strcmp(point, 'main'), 'PS:job', 'the time-table is for main only');
    P = ps_point(cfg, point);
    TR = ps_calib(cfg, P, P.n_cal);
    tag = sprintf('%s_%s_%s', rule, point, ver);
    out = fullfile(cfg.psout, ['search_' tag '.mat']);
    state = fullfile(cfg.psout, ['state_' tag '.mat']);
    if isfinite(limit), state = fullfile(tempdir, ['ps_timing_' tag '.mat']); out = ''; end
    if isfinite(limit) && exist(state, 'file'), delete(state); end
    t0 = tic;
    if strcmp(rule, 'fitrule')
        [best, score, ended, info, n_eval] = search_fitrule(TR, P, ver, state, limit);
    else
        [best, score, ended, info, n_eval] = search_table(cfg, TR, P, rule, ver, state, limit);
    end
    if isfinite(limit)
        fprintf('ps timing %s: %d candidates in %.1f s\n', tag, n_eval, info.secs_candidates);
        delete(state); rc_mem('end'); return
    end
    rc_save(out, struct('best', best, 'score', score, 'ended', ended, 'info', info, 'seconds', toc(t0)));
    fprintf('ps search %s: done, ended %s\n', tag, ended);
    rc_mem('end');
end

function [best, score, ended, info, n_eval] = search_fitrule(TR, P, ver, state, limit)
    cands = -4:2;
    [o, b, a] = ndgrid(cands, cands, cands);
    set3 = [a(:), b(:), o(:)]; set3 = sortrows(set3(set3(:, 1) <= set3(:, 2), :));   % ascending a, b, o
    assert(size(set3, 1) == 196, 'PS:set', 'expected 196 settings');
    n_eval = 0; secs = 0;
    if exist(state, 'file')
        S = load(state); S = S.S;
    else
        S = struct('p', repmat(P.fixed_off, 2, 3), 'score', 0, 'round', 1, 'phase', 1, 'k', 0, ...
                   'changed', false, 'done', false, 'ended', '', 'n_eval', 0);
        S.score = value(TR, P, 'fitrule', S.p, ver);
    end
    while ~S.done
        for k = S.k + 1:196
            if ~isequal(set3(k, :), S.p(S.phase, :))
                p = S.p; p(S.phase, :) = set3(k, :);
                t1 = tic; sc = value(TR, P, 'fitrule', p, ver); secs = secs + toc(t1);
                n_eval = n_eval + 1; S.n_eval = S.n_eval + 1;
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
            fprintf('ps fitrule round %d complete (changed: %d)\n', S.round, S.changed);
            if ~S.changed, S.done = true; S.ended = 'by itself';
            elseif S.round >= 3, S.done = true; S.ended = 'at the limit';
            else, S.round = S.round + 1; S.phase = 1; S.k = 0; S.changed = false;
            end
        end
        rc_save(state, struct('S', S));
    end
    best = S.p; score = S.score; ended = S.ended;
    info = struct('rounds', S.round, 'candidates', S.n_eval, 'secs_candidates', secs);
end

function [best, score, ended, info, n_eval] = search_table(cfg, TR, P, rule, ver, state, limit)
    cands = -4:2; n_eval = 0; secs = 0;
    if strcmp(rule, 'fittab')
        sz = [8 4];
        if isfinite(limit)                          % timing: no search result is needed
            starts = {P.fixed_off * ones(sz)};
        else
            F = load(fullfile(cfg.psout, sprintf('search_fitrule_%s_%s.mat', P.point, ver)));
            starts = {ps_fill(P, F.best)};
            if strcmp(P.point, 'main'), starts{2} = P.fixed_off * ones(sz); end
        end
    else
        sz = [6 2 3 2];
        if strcmp(ver, 'ack')
            starts = {ps_table72(P.stored(2).env.ctxj_tab)};
        else
            fid = fopen(fullfile(cfg.rcout, 'rx_rules.sha256'), 'r'); want = fscanf(fid, '%64s', 1); fclose(fid);
            f = fullfile(cfg.rcout, 'rx_rules.mat');
            assert(strcmp(d_sha256(f), want), 'PS:rx', 'rx_rules.mat does not match its hash');
            Z = load(f); starts = {ps_table72(Z.ctxj_tab)};
        end
    end
    sub = cell(1, numel(sz)); [sub{:}] = ind2sub(sz, (1:prod(sz))');
    order = sortrows([cell2mat(sub), (1:prod(sz))']); order = order(:, end);        % lexicographic in the dimensions
    if exist(state, 'file')
        S = load(state); S = S.S;
    else
        [ack, rx, log] = ps_score(TR, with(P.envC, rule, starts{1}), rule);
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
                    t1 = tic; sc = value(TR, P, rule, t2, ver); secs = secs + toc(t1);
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
        fprintf('ps table start %d sweep %d complete (improved: %d)\n', S.start, S.sweep, S.improved);
        if ~S.improved || S.sweep >= 6
            ended = 'by itself'; if S.improved, ended = 'at the limit'; end
            S.res{end+1} = struct('tab', S.tab, 'score', S.score, 'ended', ended, 'sweeps', S.sweep);
            if S.start < numel(starts)
                S.start = S.start + 1; S.tab = starts{S.start}; S.sweep = 1; S.row = 0; S.improved = false;
                [ack, rx] = ps_score(TR, with(P.envC, rule, S.tab), rule);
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

function v = value(TR, P, rule, x, ver)
    [ack, rx] = ps_score(TR, with(P.envC, rule, x), rule);
    v = pick(ack, rx, ver);
end

function v = pick(ack, rx, ver)
    if strcmp(ver, 'ack'), v = ack; else, v = rx; end
end

function e = with(e, rule, x)
    e.(['ps_' rule]) = x;
end
