function tab = mx_sizes(seed, choices, N)
% mx_sizes  Packet sizes of one trace, drawn before the trace runs: user x packet number, each with equal
% probability from choices, from a stream of its own. No other random stream is touched.
    s = RandStream('twister', 'Seed', seed);
    tab = reshape(choices(randi(s, numel(choices), N, 20)), N, 20);
end
