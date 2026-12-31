function ns_time()
% ns_time  Times 10 candidates of the table search of each version and one calibration trace with all
% schemes of the pass (made-up tables). Prints no score.
    ns_search('ack', 10); ns_search('rx', 10);
    cfg = ns_paths();
    P = ps_point(cfg, 'main'); TR = ps_calib(cfg, P, 1); t = TR(1);
    Z.rules = struct('name', {'Nominal-table-ACK', 'Nominal-table-RX'}, 'ver', {'ack', 'rx'}, ...
                     'x', {-2 * ones(8, 4), -2 * ones(8, 4)});
    [C, A] = ns_schemes(Z);
    b0 = min(A.env.burn_in, A.o.simTime - 1);
    for k = 1:numel(C)
        t0 = tic; ns_run_trace(C(k), t.SINR, t.obsS, t.meta, t.U, b0, 990000);
        fprintf('ns timing scheme %s: %.2f s\n', C(k).name, toc(t0));
    end
    t0 = tic; ns_run_trace(C, t.SINR, t.obsS, t.meta, t.U, b0, 990000);
    fprintf('ns timing one trace, all %d schemes: %.2f s\n', numel(C), toc(t0));
end
