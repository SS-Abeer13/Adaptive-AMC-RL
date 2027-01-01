function L = mx_pktlog(op, L, varargin)
% MX (paper/proposals/MX_mixed_sizes_plan.md): copy of rc_pktlog.m; completion at the size of this packet; columns 10 to 12 hold size, decoded bits, acknowledged bits.
% rc_pktlog  Passive per-packet log. Reads Q, H, rb and the feedback list; changes none of them and
% draws no random number.
%   L = rc_pktlog('init', N)
%   L = rc_pktlog('arrive', L, Q, t)        after trafficPre_v17: packets that arrived at t
%   L = rc_pktlog('tx', L, H, Q, rb, isRetxTx, env, t)   after harqTransmit_v17
%   L = rc_pktlog('fb', L, fbList, t)       after harqFeedback_v17
% L.P, one row per packet: [user arr D t_rx t_ack n_new n_retx last_age needed_retx]
% t_rx: first TTI in which the useful bits of the successfully decoded blocks reach pkt_bits
% (NaN: never); t_ack: TTI of the ACK that completes the packet (NaN: never); last_age = t_rx - arr;
% needed_retx: one of the blocks counted up to t_rx was delivered by a retransmission.
% Decoding is taken as immediate.
    switch op
        case 'init'
            N = L;
            L = struct('P', nan(256, 12), 'n', 0, 'cur', zeros(1, N), 'bits', zeros(1, N));
        case 'arrive'
            [Q, t] = varargin{:};
            for u = find(Q.has & Q.arr == t)
                L.n = L.n + 1;
                if L.n > size(L.P, 1), L.P = [L.P; nan(256, 12)]; end
                L.P(L.n, :) = [u, t, Q.dl(u) - t + 1, NaN, NaN, 0, 0, NaN, 0, Q.size(u), 0, 0];
                L.cur(u) = L.n; L.bits(u) = 0;
            end
        case 'tx'
            [H, Q, rb, isRetxTx, env, t] = varargin{:};
            ready = t + max(env.harq_rtt, 1);
            for u = find(rb > 0)
                p = find(H.proc_busy(u, :) & H.proc_ready_t(u, :) == ready);
                if isempty(p), continue; end            % scheduled but no free process: nothing sent
                assert(numel(p) == 1 && Q.has(u) && L.cur(u) > 0, 'RC:tx', 'transmission cannot be assigned to a packet');
                k = L.cur(u);
                if isRetxTx(u), L.P(k, 7) = L.P(k, 7) + 1; else, L.P(k, 6) = L.P(k, 6) + 1; end
                if H.proc_ok(u, p) && isnan(L.P(k, 4))  % each successful block is counted once
                    L.bits(u) = L.bits(u) + H.proc_bits(u, p);
                    if isRetxTx(u), L.P(k, 9) = 1; end
                    L.P(k, 11) = L.bits(u);                                     % MX
                    if L.bits(u) >= L.P(k, 10)
                        L.P(k, 4) = t; L.P(k, 8) = t - L.P(k, 2);
                    end
                end
            end
        case 'fb'
            [fbList, t] = varargin{:};
            for i = 1:numel(fbList)
                if fbList(i).is_ack                                             % MX
                    kk = L.cur(fbList(i).user); L.P(kk, 12) = L.P(kk, 12) + fbList(i).bits;   % MX
                end                                                             % MX
                if fbList(i).completed
                    k = L.cur(fbList(i).user);
                    assert(k > 0 && isnan(L.P(k, 5)), 'RC:fb', 'completion cannot be assigned to a packet');
                    L.P(k, 5) = t;
                end
            end
        otherwise
            error('RC:op', 'unknown operation %s', op);
    end
end
