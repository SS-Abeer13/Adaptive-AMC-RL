function [C, A] = mx_schemes(bank, Z, M, F)
% mx_schemes  Controllers of one evaluation bank: 'MX', 'MXU' (part A), 'B' (parts B, C and D).
%   Z: the frozen searches (default: Dataset/mx/mx_rules.mat), M: the learners of MX, F: the refit models
%   (default: the frozen ones; other values are for tests and timing only).
% Fields: name, seed, ptype, pol, env, slot (decision draws rng(dec + 100 j + slot)).
    cfg = mx_paths();
    if nargin < 2 || isempty(Z), mx_verify(cfg); Z = load(fullfile(cfg.mxout, 'mx_rules.mat')); end
    if nargin < 3, M = []; end
    if nargin < 4, F = []; end
    A = a17_point('main');
    P = ps_point(cfg, 'main');
    rule = @(job) Z.rules(strcmp({Z.rules.job}, job)).x;
    C = struct('name', {}, 'seed', {}, 'ptype', {}, 'pol', {}, 'env', {}, 'slot', {});
    add = @(C, name, seed, ptype, pol, env, slot) [C, struct('name', name, 'seed', seed, 'ptype', ptype, ...
                                                            'pol', {pol}, 'env', env, 'slot', slot)];
    E = P.envE;
    switch bank
        case {'MX', 'MXU'}
            if isempty(M), M = mx_models(cfg); end
            for k = 1:4
                C = add(C, sprintf('LQ-all-M1fit%d', k), 0, 'dq_full', M.all{k}, A.env, k);
                C = add(C, sprintf('LQ-fullsize-M1fit%d', k), 0, 'dq_full', M.full{k}, with(A.env, 'mx_fullsize', true), 24 + k);
                C = add(C, sprintf('Size-table-M1fit%d', k), 0, 'sizetab', [], with(E, 'mx_sizetab', rule(sprintf('sizetab_%d', k))), 20 + k);
                C = add(C, sprintf('LQ-nosize-M1fit%d', k), 0, 'dq_full', M.nosize{k}, A.env, 4 + k);
                C = add(C, sprintf('CQI-table-M1fit%d', k), 0, 'cqitab', [], with(E, 'mx_cqitab', rule(sprintf('cqitab_%d', k))), 8 + k);
                C = add(C, sprintf('Fit-table-M1fit%d', k), 0, 'fittab', [], with(E, 'ps_fittab', rule(sprintf('fittab_%d', k))), 12 + k);
            end
            C = add(C, 'Fit-rule', 0, 'fitrule', [], with(E, 'ps_fitrule', rule('fitrule_1')), 17);
            C = add(C, 'Calibrated-table', 0, 'calib36', [], with(P.stored(2).env, 'mx_calib', rule('calib36_1')), 19);
            C = add(C, 'Fixed', 0, 'fixed', [], with(E, 'fixed_offset', rule('fixed_1')), 20);
        case 'B'
            S = lq_schemes('main');
            keep = startsWith({S.name}, {'LQ-M1fit', 'L1-full'}) | ...
                   ismember({S.name}, {'EXF', 'Context-joint-500', 'OLLA-tuned', 'Rule', 'Fixed'});
            C = S(keep);
            R = ps_schemes('main');
            C = [C, R(ismember({R.name}, {'Fit-rule-ACK', 'Fit-table-ACK', 'Time-table-ACK'}))];
            H = ns_schemes();
            C = [C, H(startsWith({H.name}, 'LQ-hid') | strcmp({H.name}, 'Nominal-table-ACK'))];
            C = add(C, 'CQI-table', 0, 'cqitab', [], with(E, 'mx_cqitab', rule('cqitab_main')), 51);
            o = S(strcmp({S.name}, 'OLLA-tuned'));
            w = rule('olla_main');
            e = o.env; e.olla_target = w(1); e.olla_target_tuned = w(1); e.olla_step_down = w(2);
            C = add(C, 'OLLA-wide', 0, o.ptype, o.pol, e, 52);
            if isempty(F), F = mx_refit_models(cfg); end
            for k = 1:4
                C = add(C, sprintf('Refit-500-M1fit%d', k), 0, 'dq_full', F{k, 1}, A.env, 40 + k);
                C = add(C, sprintf('Refit-3000-M1fit%d', k), 0, 'dq_full', F{k, 2}, A.env, 44 + k);
            end
            % part C: the same controllers under the two scheduler checks, same decision draws
            names = [arrayfun(@(k) sprintf('LQ-M1fit%d', k), 1:4, 'UniformOutput', false), ...
                     {'Fit-rule-ACK', 'Fit-table-ACK', 'CQI-table', 'Context-joint-500', 'Fixed'}];
            base = C(cellfun(@(n) find(strcmp({C.name}, n)), names));
            for v = {'C1', 'sched_on_ref'; 'C2', 'mx_c2'}'
                for i = 1:numel(base)
                    s = base(i); s.name = [s.name '@' v{1}]; s.env.(v{2}) = true;
                    C = [C, s]; %#ok<AGROW>
                end
            end
        otherwise
            error('MX:bank', 'unknown bank %s', bank);
    end
    assert(numel(unique(strcat({C.name}, '/', arrayfun(@(c) sprintf('%d', c.seed), C, 'UniformOutput', false)))) == numel(C), ...
           'MX:names', 'scheme names are not unique');
end

function e = with(e, field, x)
    e.(field) = x;
end
