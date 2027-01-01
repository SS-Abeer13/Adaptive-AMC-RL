function tab = mx_from_nominal(nom, n_rb)
% mx_from_nominal  The Nominal-table rewritten by reference CQI: in the original scenario the smallest CQI
% that carries a 12000-bit packet is a constant q, so cell (CQI, age) holds nom(g = q - CQI, age).
    q = ps_qfit(12000, tbsFromMCSandRB_v17(0:14, n_rb * ones(1, 15)));
    assert(q == 8, 'MX:nominal', 'the smallest CQI for 12000 bits is %g, expected 8', q);
    tab = zeros(15, 4);
    for cqi = 1:15, tab(cqi, :) = nom(min(max(q - cqi, -4), 3) + 5, :); end
end
