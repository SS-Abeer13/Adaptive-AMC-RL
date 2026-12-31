function n_bad = ns_exact(cfg, C, V, VA, VR)
% ns_exact  Number of values of the stored schemes C (traces x schemes, traces 1..size(V,1)) that are not
% exactly the stored ones: original ratio (Dataset/a17), ACK and RX ratios (Dataset/rc). Prints nothing.
    n_bad = rc_exact(cfg, 'main', C, V);
    W = {VA, VR}; stem = {'ack', 'rx'};
    for i = 1:2
        T = readtable(fullfile(cfg.rcout, ['pertrace_' stem{i} '_main.csv']), 'Delimiter', ',', 'TextType', 'char');
        for k = 1:numel(C)
            m = strcmp(T.scheme, C(k).name) & T.seed == C(k).seed;
            x = nan(max(T.trace), 1); x(T.trace(m)) = T.value(m);
            n_bad = n_bad + sum(~(x(1:size(W{i}, 1)) == W{i}(:, k)));
        end
    end
end
