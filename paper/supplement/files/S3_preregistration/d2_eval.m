function d2_eval(smoke)
% d2_eval  Section 8 D2 (descriptive): on-time ratio with and without the latency model on the
% evaluation bank. Each TTI draws one decision time from the scheme's pooled pinned samples at
% N = 10 (d/d2_samples.mat, written by d3_timing.py from the review28 B2 raw samples and the D3
% samples), with the stream rng(8300000 + j); above the budget, every new transmission of that
% TTI uses the Fixed offset. Decision draws are those of the scheme in d_eval (paired).
%   smoke = true: no freeze check, calibration traces 600001-600002, NR2 seed 1 and L0 fit 1,
%                 synthetic samples (for checking that the code runs).
    if nargin < 1, smoke = false; end
    cfg = d_config(); addpath(cfg.d);
    [env, o] = d_env(cfg); P = d_policies(cfg);
    b0 = min(env.burn_in, o.simTime - 1);
    if smoke
        nT = 2; seeds = 1; fits = 1;
        L.rl = [100 2000]; L.l0res_all = [500 1500]; L.l0full_all = [900 1100]; L.l0res_bnd = [300 600]; L.l0full_bnd = [400 1200];
        trace = @(j) smoke_trace(env, o, j);
        decb = 0; latb = 0;    % smoke: no D-bank seed stream is touched
    else
        d_require_freeze(cfg); d_assert_seeds(cfg); d_check_objects(cfg);
        assert(exist(fullfile(cfg.out, 'pertrace_d.csv'), 'file') == 2, 'D:order', 'run d_eval first');
        nT = cfg.d2.n_traces; seeds = 1:10; fits = 1:4;    % r2 section 8: traces 1-200 of the bank
        L = load(fullfile(cfg.d, 'd2_samples.mat'));
        trace = @(j) d_bank_trace_wrap(cfg, env, o, j);
        decb = cfg.bank.dec; latb = cfg.bank.lat;
    end
    out = struct('scheme', {}, 'seed', {}, 'budget_us', {}, 'trace', {}, 'ontime', {}, 'fallback_share', {});
    for j = 1:nT
        [S, obsS, meta, U] = trace(j);
        lat = latb + j;
        for B = cfg.d2.budgets_us
            for s = seeds
                v = run_lat(decb + 100*j + cfg.slot.nr2(s), 'a2c_v17', P.nr2{s}, S, obsS, env, meta, U, b0, L.rl, B, lat);
                out(end+1) = v2r('NR2', s, B, j, v); %#ok<AGROW>
            end
            for k = fits
                for var = {'all', 'bnd'}
                    v = run_lat(decb + 100*j + cfg.slot.L0res(k), 'gbt_res_ack', P.L0{k}, S, obsS, env, meta, U, b0, L.(['l0res_' var{1}]), B, lat);
                    out(end+1) = v2r(sprintf('L0-res-%s-M1fit%d', var{1}, k), 0, B, j, v); %#ok<AGROW>
                    v = run_lat(decb + 100*j + cfg.slot.L0full(k), 'gbt_full_ack', P.L0{k}, S, obsS, env, meta, U, b0, L.(['l0full_' var{1}]), B, lat);
                    out(end+1) = v2r(sprintf('L0-full-%s-M1fit%d', var{1}, k), 0, B, j, v); %#ok<AGROW>
                end
            end
        end
    end
    if smoke
        fprintf('d2_eval smoke: %d runs completed (fallback share range %.3f-%.3f)\n', numel(out), min([out.fallback_share]), max([out.fallback_share]));
        return;
    end
    T = struct2table(out); writetable(T, fullfile(cfg.out, 'd2_pertrace.csv'));
    fprintf('d2_eval: d2_pertrace.csv written\n');
end

function v = run_lat(seed, ptype, pol, S, obsS, e, meta, U, b0, samples, budget, latseed)
    e.d2 = struct('samples_us', samples(:), 'budget_us', budget, 'stream', RandStream('twister', 'Seed', latseed));
    rng(seed);
    [tp, ~, ~, ~, inf] = evalPolicy_d(ptype, pol, S, obsS, e, meta, U);
    [~, ~, ot] = userMetric_v17(e, tp, inf, b0);
    v = [ot, inf.d2_fallback / max(inf.d2_ttis, 1)];
end

function r = v2r(name, seed, B, j, v)
    r = struct('scheme', name, 'seed', seed, 'budget_us', B, 'trace', j, 'ontime', v(1), 'fallback_share', v(2));
end

function [S, obsS, meta, U] = d_bank_trace_wrap(cfg, env, o, j)
    [S, obsS, meta, U] = d_bank_trace(cfg, env, o, j);
end

function [S, obsS, meta, U] = smoke_trace(env, o, j)
    rng(600000 + j, 'twister'); [S, ~, meta] = generateChannel_v17(o.simTime, env);
    obsS = cqiFeedback_v17(S, env, meta.delays); meta.trace_id = j;
    rng(610000 + j, 'twister'); U = rand(o.simTime, env.N);
end
