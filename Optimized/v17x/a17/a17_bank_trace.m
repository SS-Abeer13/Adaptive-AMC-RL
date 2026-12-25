function [S, obsS, meta, U] = a17_bank_trace(bank, env, o, j)
% a17_bank_trace  Trace j of a bank struct (tr, crn), built as d/d_bank_trace.m.
    rng(bank.tr + j, 'twister'); [S, ~, meta] = generateChannel_v17(o.simTime, env);
    obsS = cqiFeedback_v17(S, env, meta.delays); meta.trace_id = bank.tr + j;
    rng(bank.crn + j, 'twister'); U = rand(o.simTime, env.N);
end
