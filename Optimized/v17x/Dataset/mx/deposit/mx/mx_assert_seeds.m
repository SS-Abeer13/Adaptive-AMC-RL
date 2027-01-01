function T = mx_assert_seeds(cfg)
% mx_assert_seeds  Every new range is disjoint from every earlier one (a17_assert_seeds) and from each other.
    if nargin < 1, cfg = mx_paths(); end
    evalc('R = a17_assert_seeds(cfg);');
    new = {};
    add = @(name, lo, hi) {name, lo, hi};
    for k = 1:4
        d = 10000 * (k - 1);
        for f = {'tr', 'crn', 'exp', 'size'}
            b = cfg.seed.log.(f{1}) + d;
            new(end+1, :) = add(sprintf('MX log/calibration set %d %s', k, f{1}), b + 1, b + cfg.n_log); %#ok<AGROW>
        end
        for f = {'tr', 'crn', 'exp'}
            b = cfg.seed.refit.(f{1}) + d;
            new(end+1, :) = add(sprintf('MX refit run %d %s', k, f{1}), b + 1, b + cfg.refit.rounds * cfg.refit.traces); %#ok<AGROW>
        end
    end
    for bank = {'MX', 'MXU', 'B'}
        B = cfg.seed.(bank{1});
        for f = fieldnames(B)'
            b = B.(f{1});
            if strcmp(f{1}, 'dec'), new(end+1, :) = add(sprintf('MX bank %s decision draws', bank{1}), b + 101, b + 100*cfg.n_eval + 99); %#ok<AGROW>
            else, new(end+1, :) = add(sprintf('MX bank %s %s', bank{1}, f{1}), b + 1, b + cfg.n_eval); %#ok<AGROW>
            end
        end
    end
    for f = fieldnames(cfg.seed.trial)'
        b = cfg.seed.trial.(f{1});
        new(end+1, :) = add(['MX trial (tests and timing) ' f{1}], b + 1, b + 1000); %#ok<AGROW>
    end
    for a = 1:size(new, 1)
        assert(new{a, 3} < 2^32, 'MX:seed', '%s exceeds the seed limit', new{a, 1});
        for b = 1:size(R, 1)
            assert(new{a, 3} < R{b, 2} || new{a, 2} > R{b, 3}, 'MX:seed', '%s overlaps %s', new{a, 1}, R{b, 1});
        end
        for b = a + 1:size(new, 1)
            assert(new{a, 3} < new{b, 2} || new{a, 2} > new{b, 3}, 'MX:seed', '%s overlaps %s', new{a, 1}, new{b, 1});
        end
    end
    T = new;
end
