function s = rc_score(info, N)
% rc_score  ACK and RX counts on the common packet set: arr > countFrom and arr + D <= T.
%   s.n, s.ack, s.rx : 1 x N counts per user. s.on_ack, s.on_rx, s.P : per packet of the common set.
    P = info.pkt;
    P = P(P(:, 2) > info.countFrom & P(:, 2) + P(:, 3) <= info.T, :);
    on_ack = P(:, 5) <= P(:, 2) + P(:, 3);        % NaN compares false
    on_rx  = P(:, 4) <= P(:, 2) + P(:, 3) - 1;
    cnt = @(m) accumarray(P(m, 1), 1, [N 1])';
    s = struct('n', cnt(true(size(P, 1), 1)), 'ack', cnt(on_ack), 'rx', cnt(on_rx), ...
               'on_ack', on_ack, 'on_rx', on_rx, 'P', P);
end
