function [off, code] = mx_offsets(kind, env, ref, Q, delays, speeds, H, t)
% mx_offsets  Offsets of the three new table rules at TTI t.
%   cqitab  : env.mx_cqitab, 15 reference CQIs x 4 ages (0; 1; 2; 3+). No packet size.
%   sizetab : env.mx_sizetab, 8 ranges of g x 4 ages, g = q(full size of this packet) - ref.
%   calib36 : env.mx_calib, the 36 classes of Context-joint-500 (as case 'ctxj'). No packet size.
% SINR_true is not an input. code (1 x N) = cell + 100*(CQI sent is the smallest that carries the unsent
% rest) + 1000*(offset + 4).
    N = numel(ref);
    D = userDeadline_v17(env, N);
    tbs = tbsFromMCSandRB_v17(0:14, env.total_RB * ones(1, 15));
    off = zeros(1, N); code = zeros(1, N);
    for i = 1:N
        age = D(i) - (Q.dl(i) - t + 1);
        ab = min(max(age, 0), 3) + 1;
        switch kind
            case 'cqitab'
                assert(D(i) == 10 && ref(i) >= 1 && ref(i) <= 15, 'MX:cqitab', 'outside the table');
                c = sub2ind([15 4], ref(i), ab);
                off(i) = env.mx_cqitab(c);
            case 'sizetab'
                assert(D(i) == 10, 'MX:sizetab', 'outside the table');
                gb = min(max(ps_qfit(Q.size(i), tbs) - ref(i), -4), 3) + 5;
                c = sub2ind([8 4], gb, ab);
                off(i) = env.mx_sizetab(c);
            case 'calib36'
                sl = Q.dl(i) - t + 1;
                if sl <= 2, b = 1; elseif sl <= 5, b = 2; else, b = 3; end
                if delays(i) <= 4, d = 1; else, d = 2; end
                sp = mean(speeds(:, i));
                if sp < 10, v = 1; elseif sp <= 20, v = 2; else, v = 3; end
                if sum(H.proc_busy(i, :)) == 0, u = 1; else, u = 2; end
                c = sub2ind([3 2 3 2], b, d, v, u);
                off(i) = env.mx_calib(c);
            otherwise
                error('MX:kind', 'unknown rule kind %s', kind);
        end
        cqi = max(env.min_CQI, min(env.max_CQI, ref(i) + off(i)));
        code(i) = c + 100 * (cqi == ps_qfit(Q.tx_rem(i), tbs)) + 1000 * (off(i) + 4);
    end
end
