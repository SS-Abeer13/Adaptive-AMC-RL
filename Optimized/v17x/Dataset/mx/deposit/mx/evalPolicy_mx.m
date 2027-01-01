function [tp, bler, cqi_err, act, info] = evalPolicy_mx(ptype, policy, SINR_true, obs_SINR, env, meta, U)
% MX (paper/proposals/MX_mixed_sizes_plan.md): copy of evalPolicy_ns.m; mixed packet sizes, three table rules, the late-packet switch env.mx_c2 and a passive probe.
% NS (paper/proposals/NS_hidden_packet_size_plan.md): copy of ps/evalPolicy_ps.m with one new case
% (nomtab) and a passive count in info.ns (ns_count). Only insertions, marked NS.
% PS (packet-size rules, paper/proposals/PS_packet_size_rule_plan.md): copy of rc/evalPolicy_rc.m with
% three new cases (fitrule, fittab, timetab). Only insertions, marked PS. act holds the code of ps_offsets.
% RC (receiver-side counting check, paper/proposals/RC_receiver_count_plan.md): copy of
% a17/evalPolicy_a17.m with a passive per-packet log in info.pkt. Only insertions, marked RC.
% A17 (section 5): copy of d/evalPolicy_d.m plus the scheme type 'mlpq_res' (neural value model,
% restricted action set); info.mlpq_log records its decisions [obs19, ref, bits, MCS].
% evalPolicy_d  Amendment 15 (D_experiments_prereg.md) evaluator: the frozen evalPolicy_presub.m
% with two additions and nothing else changed (checked by the REPRO gate, d_gates.m):
%   1. ptype 'dq_res' / 'dq_full': learner L1 or L2 (policy = exported regression trees of a value
%      model Q(x, delta, MCS, payload)); argmax over the action set, as L0 does it (local function
%      dq_best_mcs; candidates that map to the same MCS are merged, ties go to the lower MCS).
%   2. env.d2 (optional, section 8): one decision time per TTI drawn from env.d2.samples_us with
%      the stream env.d2.stream; above env.d2.budget_us every new transmission of that TTI uses the
%      Fixed offset env.fixed_offset. Uses its own RandStream, so no other draw changes.
% v9: U (T x N uniforms, optional) = common random numbers for outcome draws;
%     'bandit' ptype = frozen UCB bandit offset (global or per delay class).
% evalPolicy_v17  Unified frozen-policy evaluation harness for all 7 comparators:
%   1. 'baseline'     : Open-loop 3GPP CQI mapping (no outer loop)
%   2. 'olla'         : Standard 3GPP OLLA integrator
%   3. 'warm_olla'    : Converged steady-state OLLA (1000-TTI pre-convergence)
%   4. 'multi_olla'   : Multi-Offset OLLA with fast/slow tracking (arXiv:2604.20459)
%   5. 'fixed'        : Global best fixed offset
%   6. 'fixed_online' : Realistic online heuristic classifier (Doppler/delay)
%   7. 'fixed_class'  : Theoretical offline oracle ceiling (FixedPU)
%   8. 'a2c'          : Autonomous Recurrent/Temporal Deep A2C (v8)
%   9. 'rand'         : Uniform random action control
    [T, N] = size(SINR_true);
    if nargin < 7, U = []; end
    if ~(isfield(env, 'crn') && env.crn), U = []; end
    % v17: 'olla_tuned' = OLLA with the calibrated target BLER;
    %      'ctxtab'     = OLLA + calibrated per-cue-bin offset (same information as the A2C cue)
    if strcmpi(ptype, 'olla_tuned'), env.olla_target = env.olla_target_tuned; ptype = 'olla'; end
    isCtx = strcmpi(ptype, 'ctxtab');
    A = env.actions;
    no_op = find(A == 0);
    maxC = env.max_CQI; minC = env.min_CQI;
    maxD = env.max_delta; minD = env.min_delta;
    L_seq = 3;

    useOLLA = ~any(strcmpi(ptype, {'baseline', 'genie_cqi'}));
    isWarmOLLA = strcmpi(ptype, 'warm_olla');

    % Steady-state warm-up: independent channel segment with same user parameters
    W = 0;
    burst = meta.burst; speeds = meta.speeds; delays = meta.delays;
    if (useOLLA && isfield(env, 'olla_warm_ttis') && env.olla_warm_ttis > 0) || isWarmOLLA
        if isWarmOLLA
            W = 1000;
        else
            W = round(env.olla_warm_ttis);
        end
        rs = rng;
        if isfield(meta, 'trace_id')
            rng(100000 + 7*W + 1000*meta.trace_id);   % v9: unique per trace
        else
            rng(100000 + 7*W + 13*N + 101*round(mean(delays)));
        end
        Sw = []; Ow = []; Bw = []; Vw = [];
        while size(Sw, 1) < W
            [Sb, ~, mb] = generateChannel_v17(T, env, meta);
            Ob = cqiFeedback_v17(Sb, env, delays);
            Sw = [Sw; Sb]; Ow = [Ow; Ob]; %#ok<AGROW>
            Bw = [Bw; mb.burst]; Vw = [Vw; mb.speeds]; %#ok<AGROW>
        end
        Uw = rand(W, N);   % warm-up outcome draws, common to all schemes on this trace
        rng(rs);
        if ~isempty(U), U = [Uw; U]; end
        SINR_true = [Sw(1:W, :); SINR_true];
        obs_SINR  = [Ow(1:W, :); obs_SINR];
        burst     = [Bw(1:W); burst];
        speeds    = [Vw(1:W, :); speeds];
        T = T + W;
    end

    Pq = 1; if isfield(env, 'cqi_period'), Pq = max(1, round(env.cqi_period)); end
    ageM = cqiAge_v17(T - W, N, Pq);
    if W > 0, ageM = [cqiAge_v17(W, N, Pq); ageM]; end
    emaO = obs_SINR(1, :);      % long-run EMA of each user's reports
    cn = 0;                     % cell-wide NACK EMA
    Q = trafficInit_v17(env, N, W + min(env.burn_in, T - W - 1));
    Q = mx_qinit(Q, env, N);                                                              % MX
    mxProbe = [0 0 0]; if isfield(env, 'mx_probe'), mxS = RandStream('twister', 'Seed', env.mx_probe); end   % MX
    mxC13 = nan(1, N); mx13 = zeros(0, 3);                                                % MX

    tp = zeros(T, N);
    bler = nan(T, N);
    cqi_err = zeros(T, N);
    act = no_op * ones(T, N);

    burstObsM = zeros(T, N);
    for i = 1:N
        idx = max((1:T).' - delays(i), 1);
        burstObsM(:, i) = double(burst(idx));
    end

    % Oracle per-class offset table (FixedPU)
    fco = zeros(1, N);
    if any(strcmpi(ptype, {'fixed_class', 'fixed_oracle'}))
        for i = 1:N
            [dc, vc] = userClass_v17(delays(i), mean(speeds(:, i)));
            if isfield(env, 'class_tab') && ~isempty(env.class_tab)
                fco(i) = env.class_tab(dc, vc);
            else
                fco(i) = env.fixed_class_tab(dc, vc);
            end
        end
    end

    % Bandit baseline: frozen per-context offset (context = observable delay class)
    bo = zeros(1, N);
    if strcmpi(ptype, 'bandit')
        for i = 1:N
            if strcmpi(policy.ctxType, 'delay'), c = 1 + (delays(i) >= 5); else, c = 1; end
            bo(i) = policy.arm(c);
        end
    end

    % P1 (README_v17.md): same-information target-mode comparators, both
    % frozen per-user for the whole trace (like fco/bo above).
    %   'olla_target_class' : per-class tuned target (same info as FixedPU)
    %   'bandit_target'     : contextual (delay-class) bandit over targets
    tgo = []; bto = [];
    if strcmpi(ptype, 'olla_target_class')
        tgo = zeros(1, N);
        for i = 1:N
            [dc, vc] = userClass_v17(delays(i), mean(speeds(:, i)));
            tgo(i) = env.target_class_tab(dc, vc);
        end
    end
    if strcmpi(ptype, 'bandit_target')
        bto = zeros(1, N);
        for i = 1:N
            if strcmpi(policy.ctxType, 'delay'), c = 1 + (delays(i) >= 5); else, c = 1; end
            bto(i) = policy.arm(c);
        end
    end

    % P1: action_mode = 'target' -- the A2C/'rand' action selects an OLLA
    % target BLER (env.target_set) held for env.target_epoch TTIs (semi-MDP),
    % instead of a CQI offset. curAIdx/targVec persist across TTIs here.
    targMode = isfield(env, 'action_mode') && strcmpi(env.action_mode, 'target');
    Tset = env.target_set;
    curAIdx = ones(1, N);
    targVec = Tset(curAIdx);

    [~, sOneHot] = schedContext_v5(env.scheduler, env);
    ctx = single(repmat(sOneHot, 1, N));
    % B2 fallback fix (PLAN_v17.md): "Deep PPO v17" is dispatched through its
    % own ptype ('ppo_v17') because, even when env.action_mode = 'resid'
    % globally (A2C-resid is the primary scheme), DeepPPO_Shared_v17 was
    % ported WITHOUT resid support (offset-mode fallback -- see README_v17
    % B2) -- its logits are over numel(env.actions) offsets, not
    % numel(env.resid_actions) deltas. Decoding it through the shared
    % isResid branch below indexed resid_actions(aAll) with aAll up to
    % numel(env.actions) and crashed ("Index exceeds... must not exceed 3").
    isDeep = any(strcmpi(ptype, {'a2c', 'a2c_v17', 'ppo_v17', 'a2c_offset_v17'}));
    isEns  = strcmpi(ptype, 'a2c_ens');
    isResid = isfield(env, 'action_mode') && strcmpi(env.action_mode, 'resid');
    isGRU = strcmpi(ptype, 'gru_v17');   % P4: recurrent policy, greedy action
    isMultiOLLA = strcmpi(ptype, 'multi_olla');

    off = zeros(1, N);
    off_fast = zeros(1, N);
    off_slow = zeros(1, N);
    H = harqInit_v17(N, env);
    assert(isfield(env, 'harq_rtt') && env.harq_rtt > 0, 'RC:rtt', 'the log needs delayed feedback');   % RC
    rcLog = mx_pktlog('init', N);                                                        % RC
    useRTT = isfield(env, 'harq_rtt') && env.harq_rtt > 0;
    useDrain = isfield(env, 'drain') && env.drain && useRTT;
    useScheduledPF = isfield(env, 'pf_avg') && strcmpi(env.pf_avg, 'scheduled');
    R_emas = zeros(1, N);
    nsN = zeros(1, 4);                                                                    % NS
    ema = 0.05;
    nk = zeros(1, N);
    prevRef = baseCQI_v17(obs_SINR(1, :) + off, env);
    % P4: trackers for the 'ack8'/'tsince'/'offtrend' feat_extra/ctx_cue
    % options (read causally -- end-of-previous-TTI values -- like nk/cn).
    ack8 = zeros(1, N); tsince = zeros(1, N); offEma = zeros(1, N);

    if upper(env.state_tier) == 'A', nBase = 5; elseif upper(env.state_tier) == 'O', nBase = 10; else, nBase = 13; end
    nSingle = nBase + numel(env.sched_list);
    nSingle = nSingle + nExtra_v17(env);
    nFeat = nSingle * L_seq;
    histS = zeros(nSingle, N, L_seq, 'single');
    % R6a secondary/descriptive logging opt-in (R6_fullaction_prereg.md
    % Section 3): widens sch_log with per-user resid delta and a
    % CQI-floor/ceiling clip flag when the caller sets env.r6_delta_log.
    % Every other caller is unaffected (sch_log stays 5 columns).
    wantR6Log = isfield(env, 'r6_delta_log') && env.r6_delta_log;
    sch_log_width = 5; if wantR6Log, sch_log_width = 7; end
    sch_log = zeros(T, sch_log_width); n_sch = 0;
    % R6b (R_presub_prereg.md is R1b; R6_fullaction_prereg.md Section 4 is R6b):
    % 'log_explore_r6b' reuses 'log_explore' row-for-row (identical RNG draw
    % order and taken actions, so the stored R1b log is reproduced exactly),
    % with 7 extra columns (42-48) carrying the per-candidate analytic
    % success probability c_psucc from the simulator's true SINR -- the R1
    % label ingredient not available to the ACK-only R1b/R1c log.
    mlpq_log = zeros(0, 22);
    r1b_log_width = 41; if strcmpi(ptype, 'log_explore_r6b'), r1b_log_width = 48; end
    r1b_log_buf = zeros(T, r1b_log_width); n_r1b_log = 0;
    r1b_deploy_buf = zeros(T, 4); n_r1b_deploy = 0;
    p_hat_users = zeros(1, N); log_explored_u = zeros(1, N); log_off_u = zeros(1, N);
    useD2 = isfield(env, 'd2') && ~isempty(env.d2); d2_fallback = 0; d2_ttis = 0;
    trace_id_val = 0; if isfield(meta, 'trace_id'), trace_id_val = meta.trace_id; end
    b0 = min(env.burn_in, T - 1);


    b_i = zeros(1, N);
    if isResid
        base_kind = 'fixed';
        if isfield(env, 'base_rule_kind'), base_kind = lower(env.base_rule_kind); end
        if strcmpi(base_kind, 'fixed_class') || strcmpi(base_kind, 'fixedpu')
            for i = 1:N
                [dc, vc] = userClass_v17(delays(i), mean(speeds(:, i)));
                if isfield(env, 'class_tab') && ~isempty(env.class_tab)
                    b_i(i) = env.class_tab(dc, vc);
                else
                    b_i(i) = env.fixed_class_tab(dc, vc);
                end
            end
        else
            b_i(:) = env.fixed_offset;
        end
    end

    if isDeep
        if isstruct(policy)
            Wa = policy;
        else
            L = policy.Learnables;
            Wa.w1 = extractdata(L.Value{L.Layer == "fc1" & L.Parameter == "Weights"});
            Wa.b1 = extractdata(L.Value{L.Layer == "fc1" & L.Parameter == "Bias"});
            Wa.w2 = extractdata(L.Value{L.Layer == "fc2" & L.Parameter == "Weights"});
            Wa.b2 = extractdata(L.Value{L.Layer == "fc2" & L.Parameter == "Bias"});
            isL3 = (L.Layer == "logits" | L.Layer == "value") & L.Parameter == "Weights";
            Wa.w3 = extractdata(L.Value{isL3});
            isB3 = (L.Layer == "logits" | L.Layer == "value") & L.Parameter == "Bias";
            Wa.b3 = extractdata(L.Value{isB3});
        end
    end
    if isEns
        K_ens = numel(policy);
        Wa_ens = cell(1, K_ens);
        for kE = 1:K_ens
            L = policy{kE}.Learnables;
            Wak.w1 = extractdata(L.Value{L.Layer == "fc1" & L.Parameter == "Weights"});
            Wak.b1 = extractdata(L.Value{L.Layer == "fc1" & L.Parameter == "Bias"});
            Wak.w2 = extractdata(L.Value{L.Layer == "fc2" & L.Parameter == "Weights"});
            Wak.b2 = extractdata(L.Value{L.Layer == "fc2" & L.Parameter == "Bias"});
            isL3 = (L.Layer == "logits" | L.Layer == "value") & L.Parameter == "Weights";
            Wak.w3 = extractdata(L.Value{isL3});
            isB3 = (L.Layer == "logits" | L.Layer == "value") & L.Parameter == "Bias";
            Wak.b3 = extractdata(L.Value{isB3});
            Wa_ens{kE} = Wak;
        end
    end
    if isGRU
        % P4: same hand-coded GRU step as DeepGRU_Shared_v17 (gate order
        % reset/update/new, verified against dlnetwork's own forward()).
        Lp = policy.Learnables;
        Wg.Wi  = extractdata(Lp.Value{Lp.Layer == "gru" & Lp.Parameter == "InputWeights"});
        Wg.Wh  = extractdata(Lp.Value{Lp.Layer == "gru" & Lp.Parameter == "RecurrentWeights"});
        Wg.b   = extractdata(Lp.Value{Lp.Layer == "gru" & Lp.Parameter == "Bias"});
        Wg.Wfc = extractdata(Lp.Value{Lp.Layer == "fc" & Lp.Parameter == "Weights"});
        Wg.bfc = extractdata(Lp.Value{Lp.Layer == "fc" & Lp.Parameter == "Bias"});
        nH = size(Wg.Wh, 2);
        h_gru = zeros(nH, N);
        idxg = @(k) (k-1)*nH+1 : k*nH;
    end

    % Per-TTI scratch for the R6a logging above (set in the 'a2c_v17' isResid
    % branch below when wantR6Log is true; otherwise unused).
    delta_cur = zeros(1, N); clip_cur = zeros(1, N);

    for t = 1:T
        if useRTT
            % Step 1: Feedback arrival at TTI t
            if isMultiOLLA
                dd_slow = env.multi_olla_slow;
                du_slow = dd_slow * env.olla_target / (1 - env.olla_target);
                dd_fast = env.multi_olla_fast;
                du_fast = dd_fast * env.olla_target / (1 - env.olla_target);
                [H, Q, off_fast, ackEv, nackEv, dropEv, tp_ack, fbList] = harqFeedback_v17(H, Q, off_fast, env, t, du_fast, dd_fast);
                for fbi = 1:numel(fbList)
                    ui = fbList(fbi).user;
                    if fbList(fbi).is_ack
                        if fbList(fbi).nret > 0, off_slow(ui) = off_slow(ui) + 0.5 * du_slow;
                        else, off_slow(ui) = off_slow(ui) + du_slow; end
                    else
                        if fbList(fbi).nret > env.harq_max_retx || fbList(fbi).nret == 0
                            off_slow(ui) = off_slow(ui) - dd_slow;
                        else
                            off_slow(ui) = off_slow(ui) - 0.5 * dd_slow;
                        end
                    end
                end
                if isfield(env, 'olla_off_lim') && ~isempty(env.olla_off_lim)
                    off_slow = max(-env.olla_off_lim, min(env.olla_off_lim, off_slow));
                    off_fast = max(-env.olla_off_lim, min(env.olla_off_lim, off_fast));
                end
                off = 0.5 * off_fast + 0.5 * off_slow;
            elseif useOLLA
                targ = env.olla_target;
                if targMode && any(strcmpi(ptype, {'a2c', 'a2c_v17', 'rand'})), targ = targVec;
                elseif strcmpi(ptype, 'olla_target_class'), targ = tgo;
                elseif strcmpi(ptype, 'bandit_target'), targ = bto;
                end
                if isscalar(targ), targ = targ * ones(1, N); end
                du = env.olla_step_down * targ ./ (1 - targ);
                dd = env.olla_step_down;
                [H, Q, off, ackEv, nackEv, dropEv, tp_ack, fbList] = harqFeedback_v17(H, Q, off, env, t, du, dd);
                if isfield(env, 'olla_off_lim') && ~isempty(env.olla_off_lim)
                    off = max(-env.olla_off_lim, min(env.olla_off_lim, off));
                end
            else
                [H, Q, ~, ackEv, nackEv, dropEv, tp_ack, fbList] = harqFeedback_v17(H, Q, off, env, t, 0, 0);
            end
        end

        rcLog = mx_pktlog('fb', rcLog, fbList, t);                                              % RC
        [Q, H] = mx_trafficPre(Q, t, env, H);
        rcLog = mx_pktlog('arrive', rcLog, Q, t);                                               % RC
        X = struct('age', ageM(t, :), 'dev', obs_SINR(t, :) - emaO, 'cn', cn, 'Q', Q, 't', t, ...
                    'ack8', ack8, 'tsince', tsince, 'offtrend', off - offEma, 'H', H);
        if isCtx, ctxOff = env.ctx_tab(ctxBin_v17(env, X)); end
        ref  = baseCQI_v17(obs_SINR(t, :) + off, env);
        dRef = max(minD, min(maxD, ref - prevRef));
        dS   = obs_SINR(t, :) - obs_SINR(max(t-1, 1), :);
        t0   = max(t-4, 1);
        slope4 = (obs_SINR(t, :) - obs_SINR(t0, :)) / max(t - t0, 1);

        if isDeep || isEns || any(strcmpi(ptype, {'gbt_res', 'gbt_full', 'gbt_res_ack', 'gbt_full_ack', 'log_explore', 'log_explore_r6b', 'rule', 'rule_cal', 'dq_res', 'dq_full', 'mlpq_res'}))
            s_now = stateFeat_v17(env.state_tier, ref, dRef, obs_SINR(t, :), dS, off, ...
                                 slope4, nk, H, speeds(t, :), burstObsM(t, :), ...
                                 delays, R_emas, ctx, featExtra_v17(env, X));
            if isDeep || isEns
                histS(:, :, 2:L_seq) = histS(:, :, 1:L_seq-1);
                histS(:, :, 1) = s_now;
                S_temporal = reshape(permute(histS, [1, 3, 2]), nFeat, N);
            end
        end

        if isDeep
            x1 = max(0, Wa.w1 * S_temporal + Wa.b1);
            x2 = max(0, Wa.w2 * x1 + Wa.b2);
            logits = Wa.w3 * x2 + Wa.b3;
        end

        if isEns
            nA_ens = 3;
            if ~isResid, nA_ens = numel(A); end
            P_ens = zeros(nA_ens, N);
            for kE = 1:K_ens
                Wak = Wa_ens{kE};
                x1 = max(0, Wak.w1 * S_temporal + Wak.b1);
                x2 = max(0, Wak.w2 * x1 + Wak.b2);
                logk = double(Wak.w3 * x2 + Wak.b3);
                logk = logk - max(logk, [], 1);
                Pk = exp(logk) ./ sum(exp(logk), 1);
                P_ens = P_ens + Pk / K_ens;
            end
        end
        if isGRU
            % P4: single-frame state (no finite-difference history inputs
            % -- the GRU hidden state is the memory, matching
            % DeepGRU_Shared_v17's stateFeat_gru_v17).
            x_now = single(stateFeat_v17(env.state_tier, ref, zeros(1, N), obs_SINR(t, :), zeros(1, N), off, ...
                                 zeros(1, N), nk, H, speeds(t, :), burstObsM(t, :), ...
                                 delays, R_emas, ctx, featExtra_v17(env, X)));
            rg = idxg(1); zg = idxg(2); ng = idxg(3);
            rGate = 1 ./ (1 + exp(-(Wg.Wi(rg,:)*x_now + Wg.Wh(rg,:)*h_gru + Wg.b(rg))));
            zGate = 1 ./ (1 + exp(-(Wg.Wi(zg,:)*x_now + Wg.Wh(zg,:)*h_gru + Wg.b(zg))));
            nGate = tanh(Wg.Wi(ng,:)*x_now + rGate .* (Wg.Wh(ng,:)*h_gru) + Wg.b(ng));
            h_gru = (1 - zGate) .* nGate + zGate .* h_gru;
            gruLogits = Wg.Wfc * h_gru + Wg.bfc;
        end

        % P0.2: vectorised over users (was a per-user for-loop). ptype is the
        % same for every user in a call, so the switch runs once; only
        % 'fixed_online' (unused by the current comparator set) still needs
        % userClass_v17 per user. 'rand' draws randi(numel(A), 1, N) in one
        % call, which consumes the global RNG stream in the same ascending-
        % user order as N sequential randi() calls, so CRN draws are
        % unchanged (see test_equivalence_v17.m).
        alpha_vec = 0.5 * ones(1, N);
        switch lower(ptype)
            case {'baseline', 'olla', 'warm_olla'}
                cqiAll = ref;
            case 'multi_olla'
                % Blended fast/slow multi-offset
                alpha_vec = 0.5 + 0.3 * (abs(slope4) > 1.0) + 0.2 * (nk > 0.4);
                cqi_eff_sinr = obs_SINR(t, :) + alpha_vec .* off_fast + (1 - alpha_vec) .* off_slow;
                cqiAll = baseCQI_v17(cqi_eff_sinr, env);
            case 'fixed'
                cqiAll = max(minC, min(maxC, ref + env.fixed_offset));
            case 'fixed_online'
                cqiAll = zeros(1, N);
                for i = 1:N
                    % Online estimated velocity and delay
                    est_v = mean(speeds(max(t-20,1):t, i));
                    est_d = delays(i); % Available from ACK feedback latency
                    [dc_on, vc_on] = userClass_v17(est_d, est_v);
                    if isfield(env, 'class_tab') && ~isempty(env.class_tab)
                        tab_val = env.class_tab(dc_on, vc_on);
                    else
                        tab_val = env.fixed_class_tab(dc_on, vc_on);
                    end
                    cqiAll(i) = max(minC, min(maxC, ref(i) + tab_val));
                end
            case {'fixed_class', 'fixed_oracle'}
                cqiAll = max(minC, min(maxC, ref + fco));
            case {'a2c', 'a2c_v17'}
                if targMode
                    if mod(t - 1, env.target_epoch) == 0
                        [~, curAIdx] = max(logits, [], 1);
                    end
                    act(t, :) = curAIdx;
                    targVec = Tset(curAIdx);
                    cqiAll = ref;
                elseif isResid
                    [~, aAll] = max(logits, [], 1);
                    act(t, :) = aAll;
                    delta = env.resid_actions(aAll);
                    preclip = ref + b_i + delta;
                    cqiAll = max(minC, min(maxC, preclip));
                    if wantR6Log
                        delta_cur = delta;
                        clip_cur = double(preclip < minC | preclip > maxC);
                    end
                else
                    [~, aAll] = max(logits, [], 1);
                    act(t, :) = aAll;
                    cqiAll = max(minC, min(maxC, ref + A(aAll)));
                end
            case 'ppo_v17'
                % B2 fallback: PPO always decodes in offset mode, regardless
                % of the global isResid flag (see note above isPPOoffset).
                [~, aAll] = max(logits, [], 1);
                act(t, :) = aAll;
                cqiAll = max(minC, min(maxC, ref + A(aAll)));
            case 'a2c_offset_v17'
                % C2 (README_v17.md §3.3): "Deep A2C v17 (offset)" -- the
                % legacy offset-action scheme trained alongside the primary
                % resid scheme -- always decodes in offset mode, regardless
                % of the global isResid flag (same reasoning as 'ppo_v17').
                [~, aAll] = max(logits, [], 1);
                act(t, :) = aAll;
                cqiAll = max(minC, min(maxC, ref + A(aAll)));
            case 'a2c_ens'
                [~, aAll] = max(P_ens, [], 1);
                act(t, :) = aAll;
                if isResid
                    delta = env.resid_actions(aAll);
                    cqiAll = max(minC, min(maxC, ref + b_i + delta));
                else
                    cqiAll = max(minC, min(maxC, ref + A(aAll)));
                end
            case 'gru_v17'
                % P4: greedy offset action from the recurrent policy (no
                % target-mode semi-MDP -- see README_v17.md P4 scope note).
                [~, aAll] = max(gruLogits, [], 1);
                act(t, :) = aAll;
                cqiAll = max(minC, min(maxC, ref + A(aAll)));
            case 'bandit'
                cqiAll = max(minC, min(maxC, ref + bo));
            case 'ctxtab'
                cqiAll = max(minC, min(maxC, ref + ctxOff));
            case 'ctxj'
                ctxjOff = zeros(1, N);
                for ii = 1:N
                    sl_ii = Q.dl(ii) - t + 1;
                    if sl_ii <= 2, b_ii = 1; elseif sl_ii <= 5, b_ii = 2; else, b_ii = 3; end
                    if delays(ii) <= 4, d_ii = 1; else, d_ii = 2; end
                    sp_ii = mean(speeds(:, ii));
                    if sp_ii < 10, v_ii = 1; elseif sp_ii <= 20, v_ii = 2; else, v_ii = 3; end
                    if sum(H.proc_busy(ii, :)) == 0, u_ii = 1; else, u_ii = 2; end
                    ctxjOff(ii) = env.ctxj_tab(b_ii, d_ii, v_ii, u_ii);
                end
                cqiAll = max(minC, min(maxC, ref + ctxjOff));
            case 'fitrule'                                                                    % PS
                [psOff, act(t, :)] = ps_offsets('fitrule', env, ref, Q, H, delays, speeds, t);  % PS
                cqiAll = max(minC, min(maxC, ref + psOff));                              % PS
            case 'fittab'                                                                    % PS
                [psOff, act(t, :)] = ps_offsets('fittab', env, ref, Q, H, delays, speeds, t);  % PS
                cqiAll = max(minC, min(maxC, ref + psOff));                              % PS
            case 'timetab'                                                                    % PS
                [psOff, act(t, :)] = ps_offsets('timetab', env, ref, Q, H, delays, speeds, t);  % PS
                cqiAll = max(minC, min(maxC, ref + psOff));                              % PS
            case 'nomtab'                                                                    % NS
                [nsOff, act(t, :)] = ns_offsets(env, ref, Q, t);                          % NS
                cqiAll = max(minC, min(maxC, ref + nsOff));                              % NS
            case 'cqitab'                                                                     % MX
                [mxOff, act(t, :)] = mx_offsets('cqitab', env, ref, Q, delays, speeds, H, t);  % MX
                cqiAll = max(minC, min(maxC, ref + mxOff));                                % MX
            case 'sizetab'                                                                     % MX
                [mxOff, act(t, :)] = mx_offsets('sizetab', env, ref, Q, delays, speeds, H, t);  % MX
                cqiAll = max(minC, min(maxC, ref + mxOff));                                % MX
            case 'calib36'                                                                     % MX
                [mxOff, act(t, :)] = mx_offsets('calib36', env, ref, Q, delays, speeds, H, t);  % MX
                cqiAll = max(minC, min(maxC, ref + mxOff));                                % MX
            case 'olla_target_class'
                cqiAll = ref;
            case 'bandit_target'
                cqiAll = ref;
            case 'rand'
                if targMode
                    if mod(t - 1, env.target_epoch) == 0
                        curAIdx = randi(numel(Tset), 1, N);
                    end
                    act(t, :) = curAIdx;
                    targVec = Tset(curAIdx);
                    cqiAll = ref;
                else
                    aAll = randi(numel(A), 1, N);
                    act(t, :) = aAll;
                    cqiAll = max(minC, min(maxC, ref + A(aAll)));
                end
            case 'genie_cqi'
                % Stage 0 (PLAN_v17.md S0.1): Perfect-CSI bound.
                % User i gets largest CQI q in 1:15 such that estimateBLER_v17(SINR_true(t,i), q-1) <= env.genie_bler
                cqiAll = ones(1, N);
                for i = 1:N
                    gamma_i = SINR_true(t, i);
                    blers_i = estimateBLER_v17(gamma_i * ones(1, 15), 0:14);
                    valid_q = find(blers_i <= env.genie_bler);
                    if ~isempty(valid_q)
                        cqiAll(i) = max(valid_q);
                    else
                        cqiAll(i) = 1;
                    end
                end
                cqiAll = max(minC, min(maxC, cqiAll));
            case {'gbt_res', 'gbt_full'}
                for ii = 1:N
                    obs_ii = double(s_now(:, ii)');
                    obs19 = zeros(1, 19);
                    obs19(1:min(19, numel(obs_ii))) = obs_ii(1:min(19, numel(obs_ii)));
                    chosen_mcs = gbt_predict_best_mcs(policy, obs19, ref(ii), minC, maxC, lower(ptype));
                    cqiAll(ii) = chosen_mcs + 1;
                end
                act(t, :) = cqiAll - ref;
            case {'dq_res', 'dq_full'}
                for ii = 1:N
                    obs_ii = double(s_now(:, ii)');
                    obs19 = zeros(1, 19);
                    obs19(1:min(19, numel(obs_ii))) = obs_ii(1:min(19, numel(obs_ii)));
                    rem_bits_ii = max(0, Q.tx_rem(ii));
                    if isfield(env, 'mx_fullsize') && env.mx_fullsize                        % MX
                        obs19 = mx_obsfull(obs19, Q, ii, env); mxC13(ii) = obs19(13);        % MX
                    end                                                                      % MX
                    chosen_mcs = dq_best_mcs(policy, obs19, ref(ii), minC, maxC, lower(ptype), rem_bits_ii, env.total_RB, env.fixed_offset);
                    cqiAll(ii) = chosen_mcs + 1;
                end
                act(t, :) = cqiAll - ref;
            case 'mlpq_res'
                for ii = 1:N
                    obs_ii = double(s_now(:, ii)');
                    obs19 = zeros(1, 19);
                    obs19(1:min(19, numel(obs_ii))) = obs_ii(1:min(19, numel(obs_ii)));
                    rem_bits_ii = max(0, Q.tx_rem(ii));
                    chosen_mcs = mlpq_best_mcs(policy, obs19, ref(ii), minC, maxC, -3:-1, rem_bits_ii, env.total_RB, env.fixed_offset);
                    cqiAll(ii) = chosen_mcs + 1;
                    if size(mlpq_log, 1) < 2000, mlpq_log(end+1, :) = [obs19, ref(ii), rem_bits_ii, chosen_mcs]; end %#ok<AGROW>
                end
                act(t, :) = cqiAll - ref;
            case {'gbt_res_ack', 'gbt_full_ack'}
                for ii = 1:N
                    obs_ii = double(s_now(:, ii)');
                    obs19 = zeros(1, 19);
                    obs19(1:min(19, numel(obs_ii))) = obs_ii(1:min(19, numel(obs_ii)));
                    rem_bits_ii = max(0, Q.tx_rem(ii));
                    [chosen_mcs, p_hat_chosen] = gbt_ack_predict_best_mcs(policy, obs19, ref(ii), minC, maxC, lower(ptype), rem_bits_ii, env.total_RB);
                    cqiAll(ii) = chosen_mcs + 1;
                    p_hat_users(ii) = p_hat_chosen;
                end
                act(t, :) = cqiAll - ref;
            case {'log_explore', 'log_explore_r6b'}
                cqiAll = max(minC, min(maxC, ref - 2)); % Fixed-500 base for scheduling
                act(t, :) = cqiAll - ref;
            case 'rule'
                for ii = 1:N
                    obs_ii = double(s_now(:, ii)');
                    c_busy = (obs_ii(14) >= (1.0/8.0 - 1e-9));
                    c_slack = (round(obs_ii(12)) == 1 && obs_ii(11) <= 0.6);
                    c_drop = (5.0 * obs_ii(6) <= -1.0);
                    delta = ternary(c_busy || c_slack || c_drop, 1, 0);
                    tot_off = max(-4, min(2, -2 + delta));
                    cqiAll(ii) = max(minC, min(maxC, ref(ii) + tot_off));
                end
            case 'rule_cal'
                th = policy;
                for ii = 1:N
                    obs_ii = double(s_now(:, ii)');
                    c_busy = false;
                    if th.B > 0, c_busy = (obs_ii(14) >= (th.B / 8.0 - 1e-9)); end
                    c_slack = false;
                    if th.S > 0, c_slack = (round(obs_ii(12)) == 1 && obs_ii(11) <= th.S); end
                    c_drop = false;
                    if th.theta > 0, c_drop = (5.0 * obs_ii(6) <= -th.theta); end
                    delta = ternary(c_busy || c_slack || c_drop, 1, 0);
                    tot_off = max(-4, min(2, -2 + delta));
                    cqiAll(ii) = max(minC, min(maxC, ref(ii) + tot_off));
                end
            otherwise
                error('evalPolicy_v17: unknown ptype "%s"', ptype);
        end
        if useD2
            d2_lat = env.d2.samples_us(randi(env.d2.stream, numel(env.d2.samples_us)));
            if d2_lat > env.d2.budget_us
                cqiAll = max(minC, min(maxC, ref + env.fixed_offset));   % retransmissions reuse their stored MCS anyway
                d2_fallback = d2_fallback + 1;
            end
            d2_ttis = d2_ttis + 1;
        end
        sent = cqiAll;

        % P1: the per-user target fed into txStep_v17's OLLA step (empty =
        % env.olla_target for everyone, i.e. unchanged v10/v17-P0 physics).
        targVecForStep = [];
        if strcmpi(ptype, 'olla_target_class'), targVecForStep = tgo;
        elseif strcmpi(ptype, 'bandit_target'),  targVecForStep = bto;
        elseif targMode && any(strcmpi(ptype, {'a2c', 'a2c_v17', 'rand'})), targVecForStep = targVec;
        end

        genieAll = discretize(SINR_true(t, :), [env.CQI_thresholds(:).', Inf]);
        genieAll(isnan(genieAll)) = 1;
        genieAll = max(1, min(15, genieAll));
        cqi_err(t, :) = abs(cqiAll - genieAll);

        if useRTT
            rbFull = env.total_RB * ones(1, N);
            if isfield(env, 'sched_on_ref') && env.sched_on_ref
                potNew = tbsFromMCSandRB_v17(max(env.min_CQI, min(env.max_CQI, ref)) - 1, rbFull) * 1e-3;
            else
                potNew = tbsFromMCSandRB_v17(sent - 1, rbFull) * 1e-3;
            end
            pot = zeros(1, N);
            retxReady = any(H.proc_isRetx, 2)';
            hasFree = any(~H.proc_busy, 2)' & (Q.tx_rem > 0);
            elig = Q.has & (retxReady | hasFree);
            if isfield(env, 'mx_c2') && env.mx_c2                                            % MX
                elig = elig & ~((t - Q.arr) > userDeadline_v17(env, N) - env.harq_rtt);      % MX
            end                                                                              % MX
            for i = 1:N
                if ~elig(i), continue; end
                if retxReady(i)
                    p_retx = find(H.proc_isRetx(i, :), 1);
                    pot(i) = tbsFromMCSandRB_v17(H.proc_mcs(i, p_retx), env.total_RB) * 1e-3;
                else
                    pot(i) = potNew(i);
                end
            end
            dlv = inf(1, N); dlv(Q.has) = Q.dl(Q.has);
            rb = schedule_users_v17(env.scheduler, t, N, R_emas, pot, env.total_RB, dlv);
            rb(~elig) = 0;
            if isfield(env, 'mx_probe')                                                      % MX
                other = randi(mxS, [minC maxC], 1, N);                                       % MX
                if isfield(env, 'sched_on_ref') && env.sched_on_ref, pot2 = pot;             % MX
                else, pot2 = pot; new = elig & ~retxReady;                                   % MX
                    p2 = tbsFromMCSandRB_v17(other - 1, rbFull) * 1e-3; pot2(new) = p2(new); % MX
                end                                                                          % MX
                rb2 = schedule_users_v17(env.scheduler, t, N, R_emas, pot2, env.total_RB, dlv); rb2(~elig) = 0;  % MX
                late = (t - Q.arr) > userDeadline_v17(env, N) - env.harq_rtt;                % MX
                mxProbe = mxProbe + [1, ~isequal(rb, rb2), sum(rb > 0 & late)];              % MX
            end                                                                              % MX

            % Scheduled transmission rate recorded BEFORE transmission physics clear state
            sch_u = find(rb > 0);
            if any(strcmpi(ptype, {'log_explore', 'log_explore_r6b'})) && ~isempty(sch_u)
                for u = sch_u(:)'
                    if ~retxReady(u)
                        u_eps = rand(policy.s_exp);
                        u_off = rand(policy.s_exp);
                        if u_eps < 0.5
                            off_taken = -2;
                            explored = 0;
                        else
                            cand_7 = -4:2;
                            idx_off = min(7, floor(u_off * 7) + 1);
                            off_taken = cand_7(idx_off);
                            explored = 1;
                        end
                        sent(u) = max(minC, min(maxC, ref(u) + off_taken));
                        log_explored_u(u) = explored;
                        log_off_u(u) = off_taken;
                    end
                end
            end

            r_sched = zeros(1, N);
            if ~isempty(sch_u)
                if retxReady(sch_u)
                    p_retx = find(H.proc_isRetx(sch_u, :), 1);
                    r_sched(sch_u) = H.proc_tbs(sch_u, p_retx) * 1e-3;
                else
                    tx_mcs = max(0, min(14, sent(sch_u) - 1));
                    r_sched(sch_u) = tbsFromMCSandRB_v17(tx_mcs, rb(sch_u)) * 1e-3;
                end
            end
            if ~isempty(sch_u) && t > b0
                for u = sch_u(:)'
                    n_sch = n_sch + 1;
                    if n_sch > size(sch_log, 1)
                        sch_log = [sch_log; zeros(T, sch_log_width)];
                    end
                    sl_u = Q.dl(u) - t + 1;
                    is_retx_u = double(retxReady(u));
                    n_busy_u = sum(H.proc_busy(u, :));
                    act_u = act(t, u);
                    if wantR6Log
                        sch_log(n_sch, :) = [u, act_u, sl_u, is_retx_u, n_busy_u, delta_cur(u), clip_cur(u)];
                    else
                        sch_log(n_sch, :) = [u, act_u, sl_u, is_retx_u, n_busy_u];
                    end
                end
            end

            if isempty(U), uRow = []; else, uRow = U(t, :); end
            nsN = ns_count(nsN, sent, Q, rb, retxReady, env, t, b0);                      % NS
            if isfield(env, 'mx_fullsize') && env.mx_fullsize                                % MX
                for u = find(rb(:)' > 0 & ~retxReady(:)')                                   % MX
                    mx13(end+1, :) = [u, Q.arr(u), mxC13(u)];                                % MX
                end                                                                          % MX
            end                                                                              % MX
            [H, Q, bl1, isRetxTx] = harqTransmit_v17(sent, SINR_true(t, :), rb, H, Q, env, t, uRow);
            rcLog = mx_pktlog('tx', rcLog, H, Q, rb, isRetxTx, env, t);                          % RC

            if any(strcmpi(ptype, {'log_explore', 'log_explore_r6b'})) && ~isempty(sch_u) && t > b0
                isR6b = strcmpi(ptype, 'log_explore_r6b');
                for u = sch_u(:)'
                    if ~retxReady(u)
                        obs_raw = double(s_now(:, u)');
                        obs19 = zeros(1, 19);
                        obs19(1:min(19, numel(obs_raw))) = obs_raw(1:min(19, numel(obs_raw)));
                        bits_rem = max(0, Q.tx_rem(u));
                        tx_mcs = max(0, min(14, sent(u) - 1));
                        ack1 = double(uRow(u) > bl1(u));
                        ubits_taken = min(tbsFromMCSandRB_v17(tx_mcs, rb(u)), bits_rem);

                        cand_all = -4:2;
                        c_mcs = zeros(1, 7);
                        c_ubits = zeros(1, 7);
                        for ka = 1:7
                            cq_a = max(minC, min(maxC, ref(u) + cand_all(ka)));
                            mc_a = max(0, min(14, cq_a - 1));
                            tb_a = tbsFromMCSandRB_v17(mc_a, rb(u));
                            c_mcs(ka) = mc_a;
                            c_ubits(ka) = min(tb_a, bits_rem);
                        end

                        n_r1b_log = n_r1b_log + 1;
                        if n_r1b_log > size(r1b_log_buf, 1)
                            r1b_log_buf = [r1b_log_buf; zeros(T, r1b_log_width)];
                        end
                        row41 = [ ...
                            trace_id_val, t, u, obs19, log_off_u(u), tx_mcs, ack1, ubits_taken, ...
                            c_mcs, c_ubits, log_explored_u(u) ...
                        ];
                        if isR6b
                            % R6b analytic label ingredient (R6_fullaction_prereg.md
                            % Section 4): per-candidate success probability from the
                            % simulator's true SINR, exactly as HR1's c_psucc
                            % (evalPolicy_v17_hr.m, sinr_eff = SINR_true(t,u), no
                            % combining on a 1st transmission).
                            sinr_eff = SINR_true(t, u);
                            c_psucc = zeros(1, 7);
                            for ka = 1:7
                                c_psucc(ka) = 1 - estimateBLER_v17(sinr_eff, c_mcs(ka));
                            end
                            r1b_log_buf(n_r1b_log, :) = [row41, c_psucc];
                        else
                            r1b_log_buf(n_r1b_log, :) = row41;
                        end
                    end
                end
            end
            if any(strcmpi(ptype, {'gbt_res_ack', 'gbt_full_ack'})) && ~isempty(sch_u) && t > b0
                for u = sch_u(:)'
                    if ~retxReady(u)
                        tx_mcs = max(0, min(14, sent(u) - 1));
                        ack1 = double(uRow(u) > bl1(u));
                        n_r1b_deploy = n_r1b_deploy + 1;
                        if n_r1b_deploy > size(r1b_deploy_buf, 1)
                            r1b_deploy_buf = [r1b_deploy_buf; zeros(T, 4)];
                        end
                        r1b_deploy_buf(n_r1b_deploy, :) = [trace_id_val, tx_mcs, p_hat_users(u), ack1];
                    end
                end
            end

            if useDrain
                t_tx = t - env.harq_rtt;
                if t_tx >= 1 && t_tx <= T
                    tp(t_tx, :) = tp_ack;
                end
            else
                tp(t, :) = tp_ack;
            end
            bler(t, :) = bl1;
            fbUsers = ackEv | nackEv;
            if any(fbUsers)
                cn = 0.6 * cn + 0.4 * mean(double(nackEv(fbUsers)));
            else
                cn = 0.97 * cn;
            end
            nk(fbUsers)  = 0.7 * nk(fbUsers) + 0.3 * double(nackEv(fbUsers));
            nk(~fbUsers) = 0.95 * nk(~fbUsers);
            if useScheduledPF
                R_emas = (1 - ema) * R_emas + ema * r_sched;
            else
                R_emas = (1 - ema) * R_emas + ema * tp_ack;
            end
            ack8(fbUsers) = 0.8 * ack8(fbUsers) + 0.2 * double(ackEv(fbUsers));
            tsince(rb > 0) = 0;
            tsince(rb == 0) = tsince(rb == 0) + 1;
            offEma = 0.9 * offEma + 0.1 * off;
            emaO = 0.98 * emaO + 0.02 * obs_SINR(t, :);
            prevRef = ref;
        else
            rbFull = env.total_RB * ones(1, N);
            if isfield(env, 'sched_on_ref') && env.sched_on_ref
                % FILL FIX option: scheduler ranks users by the OLLA reference rate,
                % not by the link-adaptation decision (removes scheduler gaming)
                potNew = tbsFromMCSandRB_v17(max(env.min_CQI, min(env.max_CQI, ref)) - 1, rbFull) * 1e-3;
            else
                potNew = tbsFromMCSandRB_v17(sent - 1, rbFull) * 1e-3;
            end
            pot = potNew;
            if env.harq_on && any(H.pend)
                potRetx = tbsFromMCSandRB_v17(H.mcs, rbFull) * 1e-3;
                pot(H.pend) = potRetx(H.pend);
            end

            % Multi-user scheduling
            pot(~Q.has) = 0;
            dlv = inf(1, N); dlv(Q.has) = Q.dl(Q.has);  % T3 (PLAN_v17_replication.md): EDF plumbing
            rb = schedule_users_v17(env.scheduler, t, N, R_emas, pot, env.total_RB, dlv);
            rb(~Q.has) = 0;                       % v17: no data, no transmission

            % Scheduled transmission rate recorded BEFORE transmission physics clear state
            sch_u = find(rb > 0);
            r_sched = zeros(1, N);
            if ~isempty(sch_u)
                if env.harq_on && any(H.pend) && H.pend(sch_u)
                    r_sched(sch_u) = H.tbs(sch_u) * 1e-3;
                else
                    tx_mcs = max(0, min(14, sent(sch_u) - 1));
                    r_sched(sch_u) = tbsFromMCSandRB_v17(tx_mcs, rb(sch_u)) * 1e-3;
                end
            end
            if ~isempty(sch_u) && t > b0
                for u = sch_u(:)'
                    n_sch = n_sch + 1;
                    if n_sch > size(sch_log, 1)
                        sch_log = [sch_log; zeros(T, 5)];
                    end
                    sl_u = Q.dl(u) - t + 1;
                    is_retx_u = double(env.harq_on && H.pend(u));
                    n_busy_u = 0;
                    act_u = act(t, u);
                    sch_log(n_sch, :) = [u, act_u, sl_u, is_retx_u, n_busy_u];
                end
            end

            % Physics execution
            if isempty(U), uRow = []; else, uRow = U(t, :); end
            if isMultiOLLA
                [tpr, off_fast, off_slow, H, bl1, nEv] = ...
                    MultiOLLA_v17(sent, SINR_true(t, :), rb, off_fast, off_slow, H, env, alpha_vec, uRow);
                off = 0.5 * off_fast + 0.5 * off_slow;
            elseif useOLLA
                [tpr, off, H, bl1, nEv] = txStep_v17(sent, SINR_true(t, :), rb, off, H, env, uRow, targVecForStep);
            else
                [tpr, ~, H, bl1, nEv] = txStep_v17(sent, SINR_true(t, :), rb, zeros(1, N), H, env, uRow);
            end

            if isfield(env, 'useful_bits') && env.useful_bits && Q.on && isfield(Q, 'rem')
                tpr_useful = tpr;
                for ii = find(rb > 0)
                    if Q.has(ii)
                        tpr_useful(ii) = min(tpr(ii), max(0, Q.rem(ii)) * 1e-3);
                    else
                        tpr_useful(ii) = 0;
                    end
                end
                [Q, ~] = trafficPost_v17(Q, tpr_useful, t);
                tp(t, :) = tpr_useful;
            else
                [Q, ~] = trafficPost_v17(Q, tpr, t);
                tp(t, :) = tpr;
            end
            schd = rb > 0;
            if any(schd), cn = 0.6 * cn + 0.4 * mean(double(nEv(schd))); else, cn = 0.97 * cn; end
            emaO = 0.98 * emaO + 0.02 * obs_SINR(t, :);
            bler(t, :) = bl1;
            sched = rb > 0;
            nk(sched)  = 0.7 * nk(sched) + 0.3 * double(nEv(sched));
            nk(~sched) = 0.95 * nk(~sched);
            if useScheduledPF
                R_emas = (1 - ema) * R_emas + ema * r_sched;
            else
                R_emas = (1 - ema) * R_emas + ema * tpr;
            end
            % P4 trackers: ack8 (EMA ack-fraction proxy), tsince, offtrend EMA.
            ack8(sched) = 0.8 * ack8(sched) + 0.2 * double(~nEv(sched));
            tsince(sched) = 0; tsince(~sched) = tsince(~sched) + 1;
            offEma = 0.9 * offEma + 0.1 * off;
            prevRef = ref;
        end
    end

    if useDrain
        for t = T + 1 : T + env.harq_rtt
            if isMultiOLLA
                dd_slow = env.multi_olla_slow;
                du_slow = dd_slow * env.olla_target / (1 - env.olla_target);
                dd_fast = env.multi_olla_fast;
                du_fast = dd_fast * env.olla_target / (1 - env.olla_target);
                [H, Q, off_fast, ackEv, nackEv, dropEv, tp_ack, fbList] = harqFeedback_v17(H, Q, off_fast, env, t, du_fast, dd_fast);
                for fbi = 1:numel(fbList)
                    ui = fbList(fbi).user;
                    if fbList(fbi).is_ack
                        if fbList(fbi).nret > 0, off_slow(ui) = off_slow(ui) + 0.5 * du_slow;
                        else, off_slow(ui) = off_slow(ui) + du_slow; end
                    else
                        if fbList(fbi).nret > env.harq_max_retx || fbList(fbi).nret == 0
                            off_slow(ui) = off_slow(ui) - dd_slow;
                        else
                            off_slow(ui) = off_slow(ui) - 0.5 * dd_slow;
                        end
                    end
                end
                off = 0.5 * off_fast + 0.5 * off_slow;
            elseif useOLLA
                targ = env.olla_target;
                if targMode && any(strcmpi(ptype, {'a2c', 'a2c_v17', 'rand'})), targ = targVec;
                elseif strcmpi(ptype, 'olla_target_class'), targ = tgo;
                elseif strcmpi(ptype, 'bandit_target'), targ = bto;
                end
                if isscalar(targ), targ = targ * ones(1, N); end
                du = env.olla_step_down * targ ./ (1 - targ);
                dd = env.olla_step_down;
                [H, Q, off, ackEv, nackEv, dropEv, tp_ack, fbList] = harqFeedback_v17(H, Q, off, env, t, du, dd);
            else
                [H, Q, ~, ackEv, nackEv, dropEv, tp_ack, fbList] = harqFeedback_v17(H, Q, off, env, t, 0, 0);
            end
            rcLog = mx_pktlog('fb', rcLog, fbList, t);                                          % RC
            t_tx = t - env.harq_rtt;
            if t_tx >= 1 && t_tx <= T
                tp(t_tx, :) = tp_ack;
            end
        end
    end

    info = struct('okU', Q.okU, 'resU', Q.resU, 'sch_log', sch_log(1:n_sch, :));
    assert(W == 0, 'RC:warm', 'the log does not cover a warm-up segment');             % RC
    info.pkt = rcLog.P(1:rcLog.n, :); info.countFrom = Q.countFrom; info.T = T;                % RC
    info.ns = nsN;                                                                        % NS
    info.mx_probe = mxProbe;                                                              % MX
    info.mx_c13 = mx13;                                                                   % MX
    info.d2_fallback = d2_fallback; info.d2_ttis = d2_ttis;
    if strcmpi(ptype, 'mlpq_res'), info.mlpq_log = mlpq_log; end
    if any(strcmpi(ptype, {'log_explore', 'log_explore_r6b'}))
        info.r1b_log = r1b_log_buf(1:n_r1b_log, :);
    end
    if any(strcmpi(ptype, {'gbt_res_ack', 'gbt_full_ack'}))
        info.r1b_deploy = r1b_deploy_buf(1:n_r1b_deploy, :);
    end
    % Strip warm-up phase if applied
    if W > 0
        tp = tp(W+1:end, :);
        bler = bler(W+1:end, :);
        cqi_err = cqi_err(W+1:end, :);
        act = act(W+1:end, :);
    end
end


% =========================================================================
function chosen_mcs = gbt_predict_best_mcs(gbt_models, obs19, ref_u, minC, maxC, mode)
    cand_offsets = -4:2;
    if strcmp(mode, 'gbt_res')
        eval_indices = [2, 3, 4]; % candidate offsets -3, -2, -1 (base -2 +/- 1)
    else
        eval_indices = 1:7;       % all candidate offsets -4..+2
    end

    unique_mcs = [];
    mcs_q_sum = [];
    mcs_count = [];

    for idx = eval_indices
        off = cand_offsets(idx);
        cq = max(minC, min(maxC, ref_u + off));
        mc = max(0, min(14, cq - 1));

        q_pred = model_predict(gbt_models{idx}, obs19);

        pos = find(unique_mcs == mc, 1);
        if isempty(pos)
            unique_mcs = [unique_mcs, mc];
            mcs_q_sum  = [mcs_q_sum, q_pred];
            mcs_count  = [mcs_count, 1];
        else
            mcs_q_sum(pos) = mcs_q_sum(pos) + q_pred;
            mcs_count(pos) = mcs_count(pos) + 1;
        end
    end

    mean_q = mcs_q_sum ./ mcs_count;

    [sorted_mcs, sort_order] = sort(unique_mcs, 'ascend');
    sorted_q = mean_q(sort_order);

    max_val = -Inf;
    chosen_mcs = sorted_mcs(1);
    for k = 1:numel(sorted_mcs)
        if sorted_q(k) > max_val + 1e-12
            max_val = sorted_q(k);
            chosen_mcs = sorted_mcs(k);
        end
    end
end

% =========================================================================
function q = model_predict(model, x)
    q = model.baseline;
    trees = model.trees;
    n_t = numel(trees);
    for k = 1:n_t
        t = trees{k};
        idx = 1;
        while ~t.is_leaf(idx)
            if x(t.feat(idx)) <= t.th(idx)
                idx = t.left(idx);
            else
                idx = t.right(idx);
            end
        end
        q = q + t.val(idx);
    end
end

function out = ternary(cond, a, b)
    if cond, out = a; else, out = b; end
end

% =========================================================================
function [chosen_mcs, chosen_p_hat] = gbt_ack_predict_best_mcs(model, obs19, ref_u, minC, maxC, mode, bits_rem, n_rb)
    if strcmp(mode, 'gbt_res_ack')
        cand_offsets = -3:-1;
    else
        cand_offsets = -4:2;
    end

    cand_cqi = max(minC, min(maxC, ref_u + cand_offsets));
    cand_mcs = max(0, min(14, cand_cqi - 1));
    distinct_mcs = sort(unique(cand_mcs), 'ascend');

    max_q = -Inf;
    chosen_mcs = distinct_mcs(1);
    chosen_p_hat = 0;

    for k = 1:numel(distinct_mcs)
        mc = distinct_mcs(k);
        tb = tbsFromMCSandRB_v17(mc, n_rb);
        ub = min(tb, bits_rem);
        p_hat = gbt_predict_prob_val(model, [obs19, mc]);
        q = p_hat * ub;
        if q > max_q + 1e-12
            max_q = q;
            chosen_mcs = mc;
            chosen_p_hat = p_hat;
        end
    end
end

function p = gbt_predict_prob_val(model, x)
    raw = model.baseline;
    trees = model.trees;
    n_t = numel(trees);
    for k = 1:n_t
        t = trees{k};
        idx = 1;
        while ~t.is_leaf(idx)
            if x(t.feat(idx)) <= t.th(idx)
                idx = t.left(idx);
            else
                idx = t.right(idx);
            end
        end
        raw = raw + t.val(idx);
    end
    p = 1.0 / (1.0 + exp(-raw));
end

function chosen_mcs = dq_best_mcs(model, obs19, ref_u, minC, maxC, mode, bits_rem, n_rb, base_off)
% Amendment 15 section 4: argmax of the value model over the action set. Inputs per candidate:
% [obs19, delta, MCS, payload], delta = offset - base_off, payload = min(TBS(MCS, n_rb), B) by
% the same function as L0 (gbt_ack_predict_best_mcs). Candidates with the same MCS are merged;
% the merged candidate takes the offset with the smallest |delta| (ties: the lower offset).
% Ties in value go to the lower MCS (strict improvement, as L0).
    if strcmp(mode, 'dq_res'), cand_offsets = -3:-1; else, cand_offsets = -4:2; end
    cand_cqi = max(minC, min(maxC, ref_u + cand_offsets));
    cand_mcs = max(0, min(14, cand_cqi - 1));
    distinct_mcs = sort(unique(cand_mcs), 'ascend');
    max_q = -Inf; chosen_mcs = distinct_mcs(1);
    for k = 1:numel(distinct_mcs)
        mc = distinct_mcs(k);
        dl = cand_offsets(cand_mcs == mc) - base_off;
        [~, ix] = min(abs(dl) + 1e-6 * (dl > 0)); d = dl(ix);
        % merging rule (Amendment 15 r2 section 4): smallest |delta|, ties to the lower offset
        assert(abs(d) == min(abs(dl)) && d == min(dl(abs(dl) == abs(d))), 'D:merge', 'merging rule violated');
        ub = min(tbsFromMCSandRB_v17(mc, n_rb), bits_rem);
        q = dq_value(model, [obs19, d, mc, ub]);
        if q > max_q + 1e-12
            max_q = q; chosen_mcs = mc;
        end
    end
end

function v = dq_value(model, x)
% Raw prediction of an exported HistGradientBoostingRegressor (baseline + leaf values; no link).
    v = model.baseline;
    for k = 1:numel(model.trees)
        t = model.trees{k};
        idx = 1;
        while ~t.is_leaf(idx)
            if x(t.feat(idx)) <= t.th(idx), idx = t.left(idx); else, idx = t.right(idx); end
        end
        v = v + t.val(idx);
    end
end
