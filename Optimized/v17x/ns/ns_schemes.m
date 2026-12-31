function [C, P, bank, is_new] = ns_schemes(Z)
% ns_schemes  Schemes of the pass: LQ-hid draws 1-4 (slots 71-74), the Nominal-table of each version
% (slots 75, 76), and two stored schemes in their original slots, LQ-M1fit1 and Context-joint-500.
% Z: ns_rules (default: the frozen file, after checking its hash). is_new marks the schemes of this check.
    cfg = ns_paths();
    if nargin < 1
        f = fullfile(cfg.nsout, 'ns_rules.mat');
        fid = fopen(fullfile(cfg.nsout, 'ns_rules.sha256'), 'r'); assert(fid > 0, 'NS:rules', 'ns_rules is not frozen');
        want = fscanf(fid, '%64s', 1); fclose(fid);
        assert(strcmp(d_sha256(f), want), 'NS:rules', 'ns_rules.mat does not match its hash');
        Z = load(f);
    end
    [A, P] = lq_schemes('main');
    PT = ps_point(cfg, 'main');
    C = [A(strcmp({A.name}, 'LQ-M1fit1')), A(strcmp({A.name}, 'Context-joint-500'))];
    assert(numel(C) == 2, 'NS:stored', 'stored schemes not found');
    bank = cfg.bank.main;
    env = A(strcmp({A.name}, 'LQ-M1fit1')).env;          % LQ-hid: the environment of LQ
    M = ns_models(cfg);
    for k = 1:4
        C(end+1) = struct('name', sprintf('LQ-hid-M1fit%d', k), 'seed', 0, 'ptype', 'dq_full', 'pol', [], ...
                          'env', env, 'slot', 70 + k); %#ok<AGROW>
        C(end).pol = M{k};
    end
    vers = {'ack', 'rx'};
    for i = 1:2
        r = Z.rules(strcmp({Z.rules.ver}, vers{i}));
        e = PT.envE; e.ns_nomtab = r.x;
        C(end+1) = struct('name', r.name, 'seed', 0, 'ptype', 'nomtab', 'pol', [], 'env', e, 'slot', 74 + i); %#ok<AGROW>
    end
    is_new = [false, false, true(1, 6)];
end
