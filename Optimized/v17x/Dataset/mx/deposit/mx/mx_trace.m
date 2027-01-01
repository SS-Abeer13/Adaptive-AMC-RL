function [S, obsS, meta, U, sizes, dec] = mx_trace(cfg, bank, env, o, j)
% mx_trace  Trace j of an evaluation bank ('MX', 'MXU', 'B') and the base of its decision draws.
    B = cfg.seed.(bank);
    [S, obsS, meta, U] = a17_bank_trace(B, env, o, j);
    sizes = [];
    if isfield(B, 'size'), sizes = mx_sizes(B.size + j, cfg.sizes.(bank), env.N); end
    dec = B.dec + 100 * j;
end
