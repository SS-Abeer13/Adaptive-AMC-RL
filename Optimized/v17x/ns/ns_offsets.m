function [off, code] = ns_offsets(env, ref, Q, t)
% ns_offsets  Offsets of the Nominal-table at TTI t: ps_offsets 'fittab' with the fitting CQI of the full
% packet, env.pkt_bits, in place of that of the unsent rest. Inputs: the reference CQI, the packet size,
% the age of the packet and its deadline. Not used: Q.tx_rem, bits in flight, HARQ processes.
%   env.ns_nomtab : 8 ranges of g = q_full - ref x 4 age ranges
% code (1 x N) = cell + 100 * (CQI sent is q_full) + 1000 * (offset + 4).
    N = numel(ref);
    D = userDeadline_v17(env, N);
    q = ps_qfit(env.pkt_bits, tbsFromMCSandRB_v17(0:14, env.total_RB * ones(1, 15)));
    off = zeros(1, N); code = zeros(1, N);
    for i = 1:N
        g = q - ref(i);
        age = D(i) - (Q.dl(i) - t + 1);
        gb = min(max(g, -4), 3) + 5;             % <=-4, -3, -2, -1, 0, +1, +2, >=+3 (and Inf)
        switch D(i)
            case 10, ab = min(max(age, 0), 3) + 1;                     % 0; 1; 2; 3+
            case 18, ab = 1 + (age > 2) + (age > 6) + (age > 10);      % 0-2; 3-6; 7-10; 11+
            otherwise, error('NS:deadline', 'no age ranges for deadline %d', D(i));
        end
        c = sub2ind([8 4], gb, ab);
        off(i) = env.ns_nomtab(c);
        cqi = max(env.min_CQI, min(env.max_CQI, ref(i) + off(i)));
        code(i) = c + 100 * (cqi == q) + 1000 * (off(i) + 4);
    end
end
