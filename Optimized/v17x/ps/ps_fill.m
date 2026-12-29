function tab = ps_fill(P, fitrule)
% ps_fill  The fit-table that equals a fit-rule at a point: cell (g range, age range) holds the offset
% the rule takes there. Every fit-rule is such a special case.
    g = -4:3;                       % one representative per range; -4 stands for <= -4, 3 for >= +3
    D = P.envC.pkt_deadline(1); R = P.envC.harq_rtt;
    if D == 10, age = [0 1 2 3]; else, age = [0 3 7 11]; end
    tab = zeros(8, 4);
    for i = 1:8
        for k = 1:4
            p = fitrule(1 + (age(k) > D - R), :);
            if g(i) <= p(2), tab(i, k) = max(p(1), g(i)); else, tab(i, k) = p(3); end
        end
    end
end
