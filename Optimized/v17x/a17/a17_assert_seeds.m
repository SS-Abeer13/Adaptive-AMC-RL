function T = a17_assert_seeds(cfg)
% a17_assert_seeds  Section 7 and 6d: every new range is disjoint from all earlier ones and from
% each other. Earlier ranges come from d_assert_seeds (Amendment 15, which also asserts them).
    if nargin < 1, cfg = a17_paths(); end
    R = d_assert_seeds(d_config());
    n = cfg.bank.n;
    new = {};
    for b = {'main', 'g2', 'g3'}
        B = cfg.bank.(b{1});
        new(end+1, :) = {['A17 ' b{1} ' traces'], B.tr + 1, B.tr + n};                 %#ok<AGROW>
        new(end+1, :) = {['A17 ' b{1} ' CRN'], B.crn + 1, B.crn + n};                  %#ok<AGROW>
        new(end+1, :) = {['A17 ' b{1} ' decision draws'], B.dec + 101, B.dec + 100*n + 99}; %#ok<AGROW>
    end
    new(end+1, :) = {'A17 control-bank decision draws', cfg.bank.ctrl.dec + 101, cfg.bank.ctrl.dec + 100*n + 99};
    new(end+1, :) = {'A17 latency stream', cfg.lat + 1, cfg.lat + n};
    new(end+1, :) = {'A17 warm-up stream (envelope)', 100000 + 7*cfg.warm_ttis + 1000*(cfg.warm_id + 1), ...
                     100000 + 7*cfg.warm_ttis + 1000*(cfg.warm_id + n)};
    for a = 1:size(new, 1)
        assert(new{a, 3} < 2^32, 'A17:seed', '%s exceeds the seed limit', new{a, 1});
        for b = 1:size(R, 1)
            assert(new{a, 3} < R{b, 2} || new{a, 2} > R{b, 3}, 'A17:seed', '%s overlaps %s', new{a, 1}, R{b, 1});
        end
        for b = a + 1:size(new, 1)
            assert(new{a, 3} < new{b, 2} || new{a, 2} > new{b, 3}, 'A17:seed', '%s overlaps %s', new{a, 1}, new{b, 1});
        end
    end
    T = [R(:, 1:3); new];
    fprintf('A17 seed ranges asserted disjoint (%d new ranges against %d earlier ones):\n', size(new, 1), size(R, 1));
    for k = 1:size(new, 1), fprintf('  %-40s %9d .. %9d\n', new{k, :}); end
end
