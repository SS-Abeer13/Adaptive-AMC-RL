function d_gates(which)
% d_gates  Section 9 gates of Amendment 15, hard stop on any failure.
%   'seeds'   : section 5 disjointness (d_assert_seeds)
%   'objects' : section 2 hashes (d_check_objects)
%   'repro'   : traces 1-20 of the NR2 set reproduce the stored per-trace values EXACTLY for
%               L0 (eight fits), NR2 (10 seeds) and the combined table, through evalPolicy_d.m
%   'logs'    : the four main-scenario re-logs reproduce the stored R1b/R1c logs exactly
%   'all'     : all of the above
    if nargin < 1, which = 'all'; end
    cfg = d_config(); addpath(cfg.d); addpath(fullfile(cfg.v17x, 'd1'));
    if any(strcmpi(which, {'seeds', 'all'})), d_assert_seeds(cfg); end
    if any(strcmpi(which, {'objects', 'all'})), d_check_objects(cfg); end
    if any(strcmpi(which, {'repro', 'all'})), repro_gate(cfg, 20); end
    if any(strcmpi(which, {'logs', 'all'})), run_d1_relog({'r1b', 'm1_2', 'm1_3', 'm1_4'}, 500, false); end
end

function repro_gate(cfg, n)
    [env, o] = d_env(cfg); P = d_policies(cfg);
    b0 = min(env.burn_in, o.simTime - 1);
    st_nr2 = load(fullfile(cfg.ck, 'nr2', 'eval.mat'));
    st_r1b = load(fullfile(cfg.ck, 'r1b_ack', 'eval_NR2.mat'));
    st_r1c = load(fullfile(cfg.ck, 'r1c', 'eval_nr2.mat'));
    e_ctxj = env; e_ctxj.ctxj_tab = P.ctxj_tab;
    nchk = 0; t0 = tic;
    for j = 1:n
        rng(1000000 + j, 'twister'); [S, ~, meta] = generateChannel_v17(o.simTime, env);
        obsS = cqiFeedback_v17(S, env, meta.delays); meta.trace_id = j;
        rng(1010000 + j, 'twister'); U = rand(o.simTime, env.N);
        for s = 1:10    % NR2, as eot/eval_set_eot.m:139-142
            rng(1020000 + 100*j + 10*8 + s);
            [tp, ~, ~, ~, inf] = evalPolicy_d('a2c_v17', P.nr2{s}, S, obsS, env, meta, U);
            [~, ~, v] = userMetric_v17(env, tp, inf, b0); chk('NR2', s, j, v, st_nr2.out.nr2_seeds(s, j)); nchk = nchk + 1;
        end
        rng(1020000 + 100*j + 10*99 + 1);   % combined table, as stage_r1b_ack.m:251
        [tp, ~, ~, ~, inf] = evalPolicy_d('ctxj', [], S, obsS, e_ctxj, meta, U);
        [~, ~, v] = userMetric_v17(e_ctxj, tp, inf, b0); chk('Context-joint-500', 0, j, v, st_nr2.out.cmp.ctxj500(j)); nchk = nchk + 1;
        for k = 1:4     % L0, as eot/eval_set_eot.m:228-246
            [tp, ~, ~, ~, inf] = evalPolicy_d('gbt_res_ack', P.L0{k}, S, obsS, env, meta, U);
            [~, ~, vr] = userMetric_v17(env, tp, inf, b0);
            [tp, ~, ~, ~, inf] = evalPolicy_d('gbt_full_ack', P.L0{k}, S, obsS, env, meta, U);
            [~, ~, vf] = userMetric_v17(env, tp, inf, b0);
            if k == 1, sr = st_r1b.out.gbt_res(j); sf = st_r1b.out.gbt_full(j);
            else, sr = st_r1c.out.res(k, j); sf = st_r1c.out.full(k, j); end
            chk('L0-res', k, j, vr, sr); chk('L0-full', k, j, vf, sf); nchk = nchk + 2;
        end
    end
    fprintf('REPRO gate PASS: %d values on traces 1-%d reproduced exactly (L0 x8, NR2 x10, Context-joint-500), %.0f s\n', nchk, n, toc(t0));
end

function chk(name, s, j, v, stored)
    if v ~= stored
        error('D:repro', 'REPRO FAIL: %s %d trace %d: computed %.17g, stored %.17g', name, s, j, v, stored);
    end
end
