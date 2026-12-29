function [off, code] = ps_offsets(kind, env, ref, Q, H, delays, speeds, t)
% ps_offsets  Offsets of the three rules at TTI t, from what the base station knows: the reference CQI,
% the bits not yet sent, the age of the packet, its deadline and, for 'timetab', the delay class, speed
% class and busy flag of ctxj. SINR_true is not an input.
%   fitrule : env.ps_fitrule, 2 x 3 = [a b o] for the open phase (row 1) and the late phase (row 2)
%   fittab  : env.ps_fittab, 8 ranges of g x 4 age ranges
%   timetab : env.ps_timetab, 6 age ranges x 2 delay x 3 speed x 2 busy
% code (1 x N) = cell + 100 * (CQI sent is q_fit) + 1000 * (offset + 4); the cell is that of the
% fit-table for fitrule and fittab, of the time-table for timetab.
    N = numel(ref);
    D = userDeadline_v17(env, N);
    tbs = tbsFromMCSandRB_v17(0:14, env.total_RB * ones(1, 15));
    off = zeros(1, N); code = zeros(1, N);
    for i = 1:N
        q = ps_qfit(Q.tx_rem(i), tbs);
        g = q - ref(i);
        age = D(i) - (Q.dl(i) - t + 1);          % t - Q.arr(i) while the user holds a packet
        switch kind
            case {'fitrule', 'fittab'}
                gb = min(max(g, -4), 3) + 5;     % <=-4, -3, -2, -1, 0, +1, +2, >=+3 (and Inf)
                switch D(i)
                    case 10, ab = min(max(age, 0), 3) + 1;                     % 0; 1; 2; 3+
                    case 18, ab = 1 + (age > 2) + (age > 6) + (age > 10);      % 0-2; 3-6; 7-10; 11+
                    otherwise, error('PS:deadline', 'no age ranges for deadline %d', D(i));
                end
                c = sub2ind([8 4], gb, ab);
                if strcmp(kind, 'fittab')
                    off(i) = env.ps_fittab(c);
                else
                    p = env.ps_fitrule(1 + (age > D(i) - env.harq_rtt), :);
                    if g <= p(2), off(i) = max(p(1), g); else, off(i) = p(3); end
                end
            case 'timetab'
                assert(D(i) == 10, 'PS:deadline', 'the time-table is for deadline 10');
                ab = 1 + (age > 0) + (age > 1) + (age > 2) + (age > 4) + (age > 7);   % 0; 1; 2; 3-4; 5-7; 8+
                if delays(i) <= 4, d = 1; else, d = 2; end
                sp = mean(speeds(:, i));
                if sp < 10, v = 1; elseif sp <= 20, v = 2; else, v = 3; end
                if sum(H.proc_busy(i, :)) == 0, u = 1; else, u = 2; end
                c = sub2ind([6 2 3 2], ab, d, v, u);
                off(i) = env.ps_timetab(c);
            otherwise
                error('PS:kind', 'unknown rule kind %s', kind);
        end
        cqi = max(env.min_CQI, min(env.max_CQI, ref(i) + off(i)));
        code(i) = c + 100 * (cqi == q) + 1000 * (off(i) + 4);
    end
end
