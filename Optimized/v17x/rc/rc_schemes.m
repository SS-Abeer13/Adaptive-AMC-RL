function [C, P, bank] = rc_schemes(tag)
% rc_schemes  Schemes of one RC pass. 'main', 'g2', 'g3': the builders of Amendment 17 unchanged
% (the smaller-log variants are dropped; every other slot keeps its number). 'rules': the three
% rules re-searched for the RX count, on the main bank, slots 41 to 43.
    cfg = rc_paths();
    switch tag
        case {'main', 'g2', 'g3'}
            [C, P] = lq_schemes(tag);
            C = C(~startsWith({C.name}, 'LQ-n'));
            bank = cfg.bank.(tag);
        case 'rules'
            [~, P] = lq_schemes('main');
            f = fullfile(cfg.rcout, 'rx_rules.mat');
            fid = fopen(fullfile(cfg.rcout, 'rx_rules.sha256'), 'r'); want = fscanf(fid, '%64s', 1); fclose(fid);
            assert(strcmp(d_sha256(f), want), 'RC:rules', 'rx_rules.mat does not match its hash');
            Z = load(f);
            rule = @(n) P.rules(strcmp({P.rules.name}, n));
            mk = @(name, ptype, env, slot) struct('name', name, 'seed', 0, 'ptype', ptype, 'pol', [], 'env', env, 'slot', slot);
            e = rule('Fixed').env; e.fixed_offset = Z.fixed_offset;
            C = mk('Fixed-RX', 'fixed', e, 41);
            e = rule('OLLA-tuned').env; e.olla_target = Z.olla_setting(1); e.olla_target_tuned = Z.olla_setting(1);
            e.olla_step_down = Z.olla_setting(2);
            C(2) = mk('OLLA-RX', 'olla_tuned', e, 42);
            if isfield(Z, 'ctxj_tab')
                e = rule('Context-joint-500').env; e.ctxj_tab = Z.ctxj_tab;
                C(3) = mk('Table-RX', 'ctxj', e, 43);
            end
            bank = cfg.bank.main;
        otherwise
            error('RC:tag', 'unknown pass %s', tag);
    end
end
