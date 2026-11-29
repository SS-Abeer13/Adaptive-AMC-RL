function P = d_policies(cfg)
% d_policies  Frozen policies of section 2, loaded as the eot/FT evaluators load them.
    if nargin < 1, cfg = d_config(); end
    ck = cfg.ck;
    P.L0 = cell(1, 4);
    r = load(fullfile(ck, 'r1b_ack', 'equiv.mat')); P.L0{1} = r.out;
    for k = 2:4
        S = load(fullfile(ck, 'r1c', sprintf('r1c_trees_m1_%d.mat', k))); m = S.trees_export;
        if isstruct(m.trees) && numel(m.trees) > 1
            tc = cell(1, numel(m.trees)); for it = 1:numel(m.trees), tc{it} = m.trees(it); end
            m.trees = tc;
        end
        P.L0{k} = m;
    end
    P.nr2 = cell(1, 10); P.rlfull = cell(1, 10);
    for s = 1:10
        S = load(fullfile(ck, 'nr2', sprintf('train_seed_%d.mat', s))); P.nr2{s} = S.out.a2c;
        S = load(fullfile(ck, 'r6_fullaction', sprintf('train_%d.mat', s))); P.rlfull{s} = S.out.a2c;
    end
    P.ctxj_tab = d_read_ctxj(fullfile(cfg.ds, 'cal500_tables.txt'));
end

function tab = d_read_ctxj(fpath)
% as eot/eval_set_eot.m:read_ctxj_from_tables
    tab = zeros(3, 2, 3, 2);
    lines = strsplit(fileread(fpath), sprintf('\n'));
    for i = 1:numel(lines)
        tok = regexp(strtrim(lines{i}), 'cell\((\d+),(\d+),(\d+),(\d+)\) = ([+-]?\d+)', 'tokens', 'once');
        if ~isempty(tok)
            tab(str2double(tok{1}), str2double(tok{2}), str2double(tok{3}), str2double(tok{4}) + 1) = str2double(tok{5});
        end
    end
end
