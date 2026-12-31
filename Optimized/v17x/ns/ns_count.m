function n = ns_count(n, sent, Q, rb, retxReady, env, t, b0)
% ns_count  Passive count, no effect on the run: of the scheduled new transmissions after burn-in in
% the open phase (age <= D - harq_rtt), how many are sent with the smallest CQI that carries the true
% unsent rest. n = [untouched, of these with that CQI, partly sent, of these with that CQI].
% Untouched: the unsent rest is the full packet. Called before harqTransmit_v17 changes Q.tx_rem.
    if t <= b0, return; end
    users = find(rb > 0 & ~retxReady);
    if isempty(users), return; end
    D = userDeadline_v17(env, numel(sent));
    tbs = tbsFromMCSandRB_v17(0:14, env.total_RB * ones(1, 15));
    for u = users(:)'
        if D(u) - (Q.dl(u) - t + 1) > D(u) - env.harq_rtt, continue; end
        k = 1; if Q.tx_rem(u) < env.pkt_bits, k = 3; end
        n(k) = n(k) + 1;
        n(k + 1) = n(k + 1) + (sent(u) == ps_qfit(Q.tx_rem(u), tbs));
    end
end
