function [C, P] = lq_schemes(bank, frozen_only)
% lq_schemes  Schemes of one LQ pass (section 6d): 'main', 'main_warm', 'g2', 'g3'. Slots give the
% decision draws rng(bank.dec + 100 j + slot); the warm-up pass keeps the cold pass's slots.
    if nargin < 2, frozen_only = false; end     % true: leave out the schemes not yet trained (unit check 13)
    cfg = a17_paths();
    C = struct('name', {}, 'seed', {}, 'ptype', {}, 'pol', {}, 'env', {}, 'slot', {});
    warm = strcmp(bank, 'main_warm');
    if warm || strcmp(bank, 'main')
        P = a17_point('main'); env = P.env;
        M = d_models_selected(d_config());      % LQ = stored L2-full (15, 300, K = 5); L1-full (31, 100)
        for k = cfg.draws
            C(end+1) = one(sprintf('LQ-M1fit%d', k), 0, 'dq_full', M.L2.full{k}, env, k); %#ok<AGROW>
        end
        rule = @(n) P.rules(strcmp({P.rules.name}, n));
        if warm
            r = rule('OLLA'); C(end+1) = one(r.name, 0, r.ptype, r.pol, r.env, 32);
            r = rule('OLLA-tuned'); C(end+1) = one(r.name, 0, r.ptype, r.pol, r.env, 33);
            for k = 1:numel(C), C(k).env.olla_warm_ttis = cfg.warm_ttis; end
            return
        end
        for k = cfg.draws
            C(end+1) = one(sprintf('L1-full-M1fit%d', k), 0, 'dq_full', M.L1.full{k}, env, 4 + k); %#ok<AGROW>
        end
        envFull = env; envFull.resid_actions = -2:4;
        for s = cfg.seeds(1:numel(cfg.seeds) * ~frozen_only)
            C(end+1) = one('RF', s, 'a2c_v17', a17_policy(cfg, 'rf', s), envFull, 10 + s); %#ok<AGROW>
            C(end+1) = one('EXF', s, 'a2c_v17', a17_policy(cfg, 'exf', s), envFull, 20 + s); %#ok<AGROW>
        end
        names = {'Context-joint-500', 'OLLA', 'OLLA-tuned', 'Multi-OLLA', 'Fixed', 'Context', 'Rule'};
        for i = 1:numel(names)
            r = rule(names{i}); C(end+1) = one(r.name, 0, r.ptype, r.pol, r.env, 30 + i); %#ok<AGROW>
        end
        slot = 40;
        if frozen_only, return; end
        for n = cfg.data_sizes
            for k = cfg.draws
                slot = slot + 1;
                C(end+1) = one(sprintf('LQ-n%d-M1fit%d', n, k), 0, 'dq_full', lq_models(cfg, 'main', k, n), env, slot); %#ok<AGROW>
            end
        end
    else
        P = a17_point(bank); env = P.env;
        for k = cfg.draws
            C(end+1) = one(sprintf('LQ-M1fit%d', k), 0, 'dq_full', lq_models(cfg, bank, k), env, k); %#ok<AGROW>
        end
        for i = 1:numel(P.rules)
            r = P.rules(i); C(end+1) = one(r.name, 0, r.ptype, r.pol, r.env, 4 + i); %#ok<AGROW>
        end
        for s = 1:5
            C(end+1) = one('NR-G10', s, 'a2c_v17', P.nr{s}, env, 10 + s); %#ok<AGROW>
        end
    end
end

function c = one(name, seed, ptype, pol, env, slot)
    c = struct('name', name, 'seed', seed, 'ptype', ptype, 'pol', [], 'env', env, 'slot', slot);
    c.pol = pol;
end
