function [C, P, bank, is_new] = ps_schemes(tag, Z)
% ps_schemes  Schemes of one pass ('main', 'g2', 'g3'): the frozen rules of this check, main in slots
% 61 to 66 and g2, g3 in slots 61 to 64 (Fit-rule, Fit-table, Time-table; ACK then RX), and one stored
% rule in its original slot (Context-joint-500 in main, Combined in g2 and g3). Z: ps_rules (default:
% the frozen file, after checking its hash). is_new marks the rules of this check.
    cfg = ps_paths();
    if nargin < 2
        f = fullfile(cfg.psout, 'ps_rules.mat');
        fid = fopen(fullfile(cfg.psout, 'ps_rules.sha256'), 'r'); want = fscanf(fid, '%64s', 1); fclose(fid);
        assert(strcmp(d_sha256(f), want), 'PS:rules', 'ps_rules.mat does not match its hash');
        Z = load(f);
    end
    [A, P] = lq_schemes(tag);
    PT = ps_point(cfg, tag);
    if strcmp(tag, 'main'), keep = 'Context-joint-500'; else, keep = 'Combined'; end
    C = A(strcmp({A.name}, keep));
    assert(numel(C) == 1, 'PS:stored', 'stored rule %s not found', keep);
    bank = cfg.bank.(tag);
    order = {'fitrule', 'fittab', 'timetab'};
    for i = 1:numel(Z.rules)
        r = Z.rules(i);
        if ~strcmp(r.point, tag), continue; end
        slot = 61 + 2*(find(strcmp(order, r.rule)) - 1) + strcmp(r.ver, 'rx');
        e = PT.envE; if strcmp(r.rule, 'timetab'), e = PT.stored(2).env; end   % the time-table refines ctxj
        e.(['ps_' r.rule]) = r.x;
        C(end+1) = struct('name', r.name, 'seed', 0, 'ptype', r.rule, 'pol', [], 'env', e, 'slot', slot); %#ok<AGROW>
    end
    is_new = [false, true(1, numel(C) - 1)];
end
