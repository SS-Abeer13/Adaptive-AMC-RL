function n = ps_counts(log, sz)
% ps_counts  Scheduled new transmissions per table cell, from the decision log of ps_score
% (columns: user, code, slack, is_retx, busy processes, ...; after burn-in, as stage_g6b.m).
    code = log(log(:, 4) == 0, 2);
    n = reshape(accumarray(mod(code, 100), 1, [prod(sz) 1]), sz);
end
