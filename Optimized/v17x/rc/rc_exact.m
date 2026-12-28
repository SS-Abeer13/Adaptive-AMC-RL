function n_bad = rc_exact(cfg, tag, C, V)
% rc_exact  Number of values of V (traces x schemes, traces 1..size(V,1)) that are not exactly the
% stored A17 value of the original on-time ratio. Prints nothing.
    stem = tag; if strcmp(tag, 'main'), stem = 'lqm'; end
    T = readtable(fullfile(cfg.out, ['pertrace_' stem '.csv']), 'Delimiter', ',', 'TextType', 'char');
    n_bad = 0;
    for k = 1:numel(C)
        m = strcmp(T.scheme, C(k).name) & T.seed == C(k).seed;
        x = nan(max(T.trace), 1); x(T.trace(m)) = T.value(m);
        n_bad = n_bad + sum(~(x(1:size(V, 1)) == V(:, k)));
    end
end
