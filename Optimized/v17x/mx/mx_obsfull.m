function obs19 = mx_obsfull(obs19, Q, i, env)
% mx_obsfull  Inputs of LQ-fullsize for user i: column 13 is the full size of the current packet / env.pkt_bits
% (0 without a packet), not its unsent rest; columns 14 and 16 are 0. Single precision, as the logged features.
    obs19(13) = double(single(double(Q.has(i)) * Q.size(i) / env.pkt_bits));
    obs19([14 16]) = 0;
end
