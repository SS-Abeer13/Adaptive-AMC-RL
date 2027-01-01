function [starts, ptype, field, sz] = mx_starts(cfg, rule, P)
% mx_starts  Start tables of one search, its evaluator type and environment field.
    switch rule
        case 'cqitab'
            sz = [15 4]; ptype = 'cqitab'; field = 'mx_cqitab';
            starts = {-2 * ones(sz), mx_from_nominal(mx_nominal(cfg), P.envC.total_RB)};
        case {'fittab', 'sizetab'}
            sz = [8 4]; ptype = rule; field = 'ps_fittab'; if strcmp(rule, 'sizetab'), field = 'mx_sizetab'; end
            Z = ns_ps_rules(cfg);
            r = Z.rules(strcmp({Z.rules.name}, 'Fit-rule-ACK') & strcmp({Z.rules.point}, 'main'));
            assert(numel(r) == 1, 'MX:start', 'frozen Fit-rule not found');
            starts = {-2 * ones(sz), ps_fill(P, r.x)};
        case 'calib36'
            sz = [3 2 3 2]; ptype = 'calib36'; field = 'mx_calib';
            starts = {P.stored(2).env.ctxj_tab, -2 * ones(sz)};
        otherwise
            error('MX:rule', 'unknown table rule %s', rule);
    end
end
