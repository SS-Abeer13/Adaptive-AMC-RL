function T = d_assert_seeds(cfg)
% d_assert_seeds  Section 5: the evaluation bank (traces, CRN, decision draws, latency stream)
% and the validation traces must be disjoint from every seed range used so far. The list is
% assembled from the code (file:line in the 'source' column) and printed.
    if nargin < 1, cfg = d_config(); end
    R = {  % name, lo, hi, source
      'G6/R1b calibration traces (= R1b log draw 1)', 600001, 600500, 'stage_g6a.m:26; stage_r1b_ack.m:80'
      'G6/R1b calibration CRN',                      610001, 610500, 'stage_g6a.m:27; stage_r1b_ack.m:81'
      'R1b exploration stream',                      3050001, 3050500, 'stage_r1b_ack.m:82'
      'R1c M1 draws 2-4 traces / CRN',               620001, 670500, 'stage_r1c.m:69-73'
      'R1c M1 draws 2-4 exploration',                3060001, 3080500, 'stage_r1c.m:69-73'
      'R1c G2/G3 traces, CRN, exploration',          4100001, 4603500, 'stage_r1c.m:89-103'
      'v17 calibration traces / CRN / draws',        60001, 62500, 'calibrateCtx_v17.m:14-18'
      'G10 calibration traces / CRN',                901001, 912500, 'stage_g10.m:98,103'
      'G10 feasibility draws',                       61001, 61020, 'stage_g10.m:145 (61000+j, j<=20)'
      'G10 calibration decision draws',              1061000, 1081099, 'stage_g10.m:173 (61000+100*(10000+j)+c)'
      'validation traces / CRN (trainer)',           80001, 81010, 'DeepA2C_Shared_v17.m:1122,1126'
      'M1-M4 evaluation traces / CRN',               500001, 580500, 'stage_r1b_ack.m:88-90'
      'M1/G2/G3 decision draws',                     77000, 127099, 'eot/eval_set_eot.m (77000+100j+...)'
      'NR2 evaluation traces / CRN',                 1000001, 1010500, 'eot/eval_set_eot.m:104-105'
      'NR2 decision draws / smoke traces',           1020000, 1071099, 'eot/eval_set_eot.m:142 (1020000+100j+10c+s)'
      'R6a decision draws',                          2340000, 2390099, 'eot/eval_set_eot.m:216'
      'G2/G3 (NR-)G10 evaluation traces / CRN',      720001, 750500, 'stage_nr_g10.m:102,106'
      'FT evaluation traces',                        7000001, 7000500, 'ft/eval_ft_pass.m:166'
      'FT CRN',                                      7100001, 7100500, 'ft/eval_ft_pass.m:167'
      'FT decision draws',                           7200101, 7250099, 'ft/eval_ft_pass.m:177-236'
      'OLLA warm-up stream (W = 0 here, unused)',    100000, 107000, 'evalPolicy_presub.m:40'
    };
    new = {
      'D bank traces',         cfg.bank.tr + 1,  cfg.bank.tr + cfg.bank.n
      'D bank CRN',            cfg.bank.crn + 1, cfg.bank.crn + cfg.bank.n
      'D bank decision draws', cfg.bank.dec + 101, cfg.bank.dec + 100 * cfg.bank.n + 99
      'D2 latency stream',     cfg.bank.lat + 1, cfg.bank.lat + cfg.bank.n
    };
    % the D ranges must not overlap each other or any listed range
    for a = 1:size(new, 1)
        for b = 1:size(R, 1)
            assert(new{a, 3} < R{b, 2} || new{a, 2} > R{b, 3}, 'D:seed', '%s overlaps %s', new{a, 1}, R{b, 1});
        end
        for b = a + 1:size(new, 1)
            assert(new{a, 3} < new{b, 2} || new{a, 2} > new{b, 3}, 'D:seed', '%s overlaps %s', new{a, 1}, new{b, 1});
        end
    end
    % validation traces (section 4): exact check. Trace/CRN ranges are intervals; decision-draw
    % families are formulas, so their exact seed sets are used (the interval rows above are envelopes).
    val = [cfg.val.tr + (1:cfg.val.n), cfg.val.crn + (1:cfg.val.n)];
    for b = 1:size(R, 1)
        if contains(R{b, 1}, 'validation') || contains(R{b, 1}, 'decision draws'), continue; end
        assert(all(val < R{b, 2} | val > R{b, 3}), 'D:seed', 'validation seeds overlap %s', R{b, 1});
    end
    js = (1:500)';
    x77 = [10 * (1:14) + 1, 991, 80 + (1:10), 130 + (1:10), 140 + (1:10)];    % offsets in use (rng(77000 + 100*j + x))
    x102 = [10 * (1:10) + 1, 991, 80 + (1:10)];                                % rng(1020000 + 100*j + x)
    fam = {'M1/G2/G3/G10 decision draws (77000+100j+x)', reshape(77000 + 100 * js + x77, 1, []); ...
           'NR2 decision draws (1020000+100j+x)', reshape(1020000 + 100 * js + x102, 1, []); ...
           'R6a decision draws (2340000+100j+s)', reshape(2340000 + 100 * js + (1:10), 1, []); ...
           'FT decision draws (7200000+100j+s)', reshape(7200000 + 100 * js + (1:99), 1, []); ...
           'G10 calibration decision draws', reshape(61000 + 100 * (10000 + (1:200)') + (1:99), 1, [])};
    coll = {};
    for b = 1:size(fam, 1)
        hit = intersect(val, fam{b, 2});
        if ~isempty(hit), coll(end+1, :) = {fam{b, 1}, hit}; end %#ok<AGROW>
        dz = intersect(cfg.bank.tr + (1:cfg.bank.n), fam{b, 2});
        assert(isempty(dz), 'D:seed', 'D bank traces collide with %s', fam{b, 1});
    end
    if ~isempty(coll)
        for b = 1:size(coll, 1)
            fprintf('NOTE validation seed(s) %s are also %s (a different stream: decision sampling, not channel generation)\n', ...
                mat2str(coll{b, 2}), coll{b, 1});
        end
    end
    T = [R; [new, repmat({'D_experiments_prereg.md section 5'}, size(new, 1), 1)]];
    fprintf('Seed ranges asserted disjoint (Amendment 15, section 5):\n');
    for k = 1:size(T, 1), fprintf('  %-45s %9d .. %9d   %s\n', T{k, 1}, T{k, 2}, T{k, 3}, T{k, 4}); end
end
