function q = ps_qfit(rest_bits, tbs)
% ps_qfit  Smallest CQI 1..15 whose block (tbs(q), MCS q-1, all RBs) carries rest_bits; Inf if none.
    q = find(tbs >= rest_bits, 1);
    if isempty(q), q = Inf; end
end
