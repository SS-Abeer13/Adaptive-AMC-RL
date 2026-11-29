function [S, obsS, meta, U] = d_bank_trace(cfg, env, o, j)
% d_bank_trace  Section 5: evaluation-bank trace j, rng(8000000 + j), CRN rng(8100000 + j).
    assert(j >= 1 && j <= cfg.bank.n);
    rng(cfg.bank.tr + j, 'twister'); [S, ~, meta] = generateChannel_v17(o.simTime, env);
    obsS = cqiFeedback_v17(S, env, meta.delays); meta.trace_id = cfg.bank.tr + j;
    rng(cfg.bank.crn + j, 'twister'); U = rand(o.simTime, env.N);
end
