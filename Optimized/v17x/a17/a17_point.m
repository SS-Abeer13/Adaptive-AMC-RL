function P = a17_point(point)
% a17_point  Environment and frozen comparators of one operating point: 'main', 'g2', 'g3'.
%   P.env, P.o, P.base_off, P.rules (struct array: name, ptype, pol, env), P.nr (G2/G3).
    cfg = a17_paths();
    [env, o] = d_env(d_config());
    P = struct('point', point, 'o', o);
    switch point
        case 'main'
            addpath(fullfile(cfg.v17x, 'ft'));
            ob = ft_load_objects(cfg.v17x, cfg.v17, true);
            P.env = env; P.base_off = env.fixed_offset;
            R = {'Context-joint-500', 'ctxj', [], ob.e_ctxj; 'OLLA', 'olla', [], ob.envFT; ...
                 'OLLA-tuned', 'olla_tuned', [], ob.e_olla; 'Multi-OLLA', 'multi_olla', [], ob.envFT; ...
                 'Fixed', 'fixed', [], ob.e_f; 'Context', 'ctxtab', [], ob.e_ctx; 'Rule', 'rule_cal', ob.chosen_th, ob.envFT};
        case {'g2', 'g3'}
            cellname = 'G2_hi_d10'; pk = 14000; dl = 10; off = -2;
            if strcmp(point, 'g3'), cellname = 'G3_lo_d18'; pk = 8000; dl = 18; off = -3; end
            S = load(fullfile(cfg.ck, 'g10', sprintf('calib_single_%s.mat', cellname)));
            % environment as the exploration logs were made (d1/run_d1_relog.m)
            e = S.out.env; e.base_rule_force = 'fixed'; e.fixed_offset = S.out.fixed_offset;
            e = selectBaseRule_v17n(e, 2, 1000);
            assert(e.pkt_bits == pk && e.pkt_deadline == dl && e.fixed_offset == off && strcmpi(e.scheduler, 'pf'), ...
                'A17:point', 'environment of %s differs from the recorded operating point', cellname);
            P.env = e; P.base_off = off; P.cellname = cellname;
            e_o = e; e_o.olla_target = S.out.olla_setting(1); e_o.olla_target_tuned = S.out.olla_setting(1);
            e_o.olla_step_down = S.out.olla_setting(2);
            e_c = e; [e_c.ctxj_tab, ~, P.comb_file] = a17_g10_table(cfg, cellname);
            R = {'OLLA-tuned', 'olla_tuned', [], e_o; 'Combined', 'ctxj', [], e_c};
            P.nr = cell(1, 5);
            for s = 1:5
                N = load(fullfile(cfg.ck, 'nr_g10', sprintf('train_seed_%s_%d.mat', cellname, s)));
                P.nr{s} = N.out.a2c;
            end
        otherwise
            error('A17:point', 'unknown point %s', point);
    end
    P.rules = cell2struct(R, {'name', 'ptype', 'pol', 'env'}, 2);
end
