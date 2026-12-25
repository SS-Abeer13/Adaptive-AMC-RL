function lq_side_effects()
% lq_side_effects  Section 6d, descriptive: (1) late-decision replay (D2 protocol) for LQ on main-
% bank traces 1-200 at 1 ms and 500 us, latency stream rng(9500000 + j); (2) cost of logging: the
% exploring log policy against the Fixed rule on the first 100 calibration traces of each draw.
% Goodput, first-transmission BLER, Jain and worst-user values of every main-bank scheme are
% already in Dataset/a17/side_lqm.csv (lq_eval). Run lq_eval('main') and lq_timing.py first.
    cfg = a17_paths(); a17_require_freeze(cfg); a17_assert_seeds(cfg);
    P = a17_point('main'); env = P.env; o = P.o; b0 = min(env.burn_in, o.simTime - 1);
    M = d_models_selected(d_config());
    % ---- (1) late decisions ----
    L = load(fullfile(cfg.out, 'd2_lq_samples.mat'));
    fid = fopen(fullfile(cfg.out, 'lq_late.csv'), 'w');
    fprintf(fid, 'scheme,budget_us,trace,ontime,fallback_share\n');
    for j = 1:cfg.n_lat_traces
        [S, obsS, meta, U] = a17_bank_trace(cfg.bank.main, env, o, j);
        for B = cfg.budgets_us
            for k = cfg.draws
                e = env;
                e.d2 = struct('samples_us', L.lq_bnd(:), 'budget_us', B, 'stream', RandStream('twister', 'Seed', cfg.lat + j));
                rng(cfg.bank.main.dec + 100*j + k);          % paired with lq_eval's LQ slot k
                [tp, ~, ~, ~, inf] = evalPolicy_a17('dq_full', M.L2.full{k}, S, obsS, e, meta, U);
                [~, ~, v] = userMetric_v17(e, tp, inf, b0);
                fprintf(fid, 'LQ-M1fit%d,%d,%d,%.17g,%.17g\n', k, B, j, v, inf.d2_fallback / max(inf.d2_ttis, 1));
            end
        end
    end
    fclose(fid);
    % ---- (2) cost of logging ----
    % trace / CRN / exploration seed bases of the four main-scenario logs (d1/run_d1_relog.m)
    bases = [600000 610000 3050000; 620000 630000 3060000; 640000 650000 3070000; 660000 670000 3080000];
    eF = P.rules(strcmp({P.rules.name}, 'Fixed')).env;
    fid = fopen(fullfile(cfg.out, 'lq_logcost.csv'), 'w');
    fprintf(fid, 'draw,trace,ontime_log,ontime_fixed,goodput_log,goodput_fixed\n');
    for k = cfg.draws
        for j = 1:cfg.n_logcost
            bank = struct('tr', bases(k, 1), 'crn', bases(k, 2));
            [S, obsS, meta, U] = a17_bank_trace(bank, env, o, j); meta.trace_id = j;
            pol = struct('s_exp', RandStream('twister', 'Seed', bases(k, 3) + j), 'trace_id', j, 'base_offset', P.base_off);
            [tp, ~, ~, ~, inf] = evalPolicy_a17('log_explore', pol, S, obsS, env, meta, U);
            [~, ~, v1] = userMetric_v17(env, tp, inf, b0); g1 = sum(mean(tp(b0+1:end, :), 1));
            [tp, ~, ~, ~, inf] = evalPolicy_a17('fixed', [], S, obsS, eF, meta, U);
            [~, ~, v2] = userMetric_v17(eF, tp, inf, b0); g2 = sum(mean(tp(b0+1:end, :), 1));
            fprintf(fid, '%d,%d,%.17g,%.17g,%.17g,%.17g\n', k, j, v1, v2, g1, g2);
        end
    end
    fclose(fid);
    fprintf('lq_side_effects: lq_late.csv and lq_logcost.csv written\n');
end
