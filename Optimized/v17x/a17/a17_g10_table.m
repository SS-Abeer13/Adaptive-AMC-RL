function [tab, score, file, T] = a17_g10_table(cfg, cellname)
% a17_g10_table  Final combined table of a G10 operating point. stage_g10.m did not save it
% (composite_table_<cell>.csv is the pre-search composite), so it is rebuilt from the search
% checkpoints exactly as run_cell_combined_search chooses it: per start, the last sweep;
% across starts 0..3 in order, the first strictly better score (by more than 1e-12).
    d = fullfile(cfg.ck, 'g10');
    best = -Inf; T = struct('start', {}, 'sweep', {}, 'score', {}, 'improved', {}, 'file', {});
    for k = 0:3
        L = dir(fullfile(d, sprintf('calib_comb_%s_start_%d_sweep_*.mat', cellname, k)));
        assert(~isempty(L), 'A17:g10', 'no checkpoint for %s start %d', cellname, k);
        sw = arrayfun(@(x) str2double(regexp(x.name, '_sweep_(\d+)\.mat$', 'tokens', 'once')), L);
        [s, i] = max(sw);
        f = fullfile(d, L(i).name); S = load(f);
        % finished: the last sweep improved nothing, or it is the sixth (the cap)
        assert(~S.out.improved || s >= 6, 'A17:g10', '%s start %d not finished (sweep %d)', cellname, k, s);
        T(end+1) = struct('start', k, 'sweep', s, 'score', S.out.score, 'improved', S.out.improved, 'file', f); %#ok<AGROW>
        if S.out.score > best + 1e-12 || k == 0
            best = S.out.score; tab = S.out.tab; file = f;
        end
    end
    score = best;
end
