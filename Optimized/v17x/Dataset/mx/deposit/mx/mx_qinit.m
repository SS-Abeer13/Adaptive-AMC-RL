function Q = mx_qinit(Q, env, N)
% mx_qinit  Two fields more than trafficInit_v17: packets that have arrived per user, and the size of the
% user's latest packet.
    Q.npk = zeros(1, N);
    Q.size = env.pkt_bits * ones(1, N);
end
