function run_d1_relog(which, n_calib, save_out)
% run_d1_relog  D1 prep (P1): re-run the R1b/R1c exploration logging on the SAME
% calibration seeds and exploration rule, with evalPolicy_d1log.m (record-only copy of
% evalPolicy_presub.m), and add per decision: packet id, offset delta, useful bits
% credited, the RL trainer's per-decision reward, next state of the same user, and
% the packet's final on-time outcome. No evaluation traces, no training.
%   which   : 'all' or a cell array of log names ('r1b', 'm1_2', ..., 'g3_4')
%   n_calib : traces per log (500 = as stored)
%   save_out: write d1/logs/d1_log_<name>.mat (default true; false = check only, as the log gate of
%             Amendment 15 section 9, d/d_gates.m)
% Acceptance: X_feat, mcs_taken, ack1 equal the stored log row for row (exact).
    if nargin < 3, save_out = true; end
    here = fileparts(mfilename('fullpath'));
    v17x = fileparts(here); v17 = fullfile(fileparts(v17x), 'v17');
    addpath(v17); addpath(fullfile(v17, 'headroom')); addpath(fullfile(v17x, 'g6'));
    addpath(fullfile(v17x, 'nr1')); addpath(v17x); addpath(here);
    v17_setup;
    tag = 'M1_dl_rtt8'; ov = C.(tag); o = base; fn = fieldnames(ov);
    for k = 1:numel(fn), o.(fn{k}) = ov.(fn{k}); end
    data = load(fullfile(v17, 'Dataset', sprintf('results_v17_%s.mat', tag)));
    env_M1 = data.results.env;
    ck = fullfile(v17x, 'Dataset', 'ckpt');

    % --- environments, built exactly as stage_r1b_ack.m:30-33 and stage_r1c.m:64-67, 134-184 ---
    eM1 = env_M1; eM1.base_rule_force = 'fixed'; eM1.fixed_offset = -2;
    [eM1, ~] = selectBaseRule_v17n(eM1, 2, o.simTime);
    s2 = load(fullfile(ck, 'g10', 'calib_single_G2_hi_d10.mat'));
    s3 = load(fullfile(ck, 'g10', 'calib_single_G3_lo_d18.mat'));
    eG2 = s2.out.env; eG2.base_rule_force = 'fixed'; eG2.fixed_offset = s2.out.fixed_offset;
    eG2 = selectBaseRule_v17n(eG2, 2, 1000);
    eG3 = s3.out.env; eG3.base_rule_force = 'fixed'; eG3.fixed_offset = s3.out.fixed_offset;
    eG3 = selectBaseRule_v17n(eG3, 2, 1000);
    assert(s2.out.fixed_offset == -2 && s3.out.fixed_offset == -3);

    % --- the 12 stored logs: name, env, base offset, trace / CRN / exploration seed bases, stored file ---
    L = {};
    L(end+1, :) = {'r1b',  eM1, -2, 600000, 610000, 3050000, fullfile(ck, 'r1b_ack', 'calib_log_r1b.mat')};
    m1r = [620000 630000 3060000; 640000 650000 3070000; 660000 670000 3080000];
    for k = 2:4
        L(end+1, :) = {sprintf('m1_%d', k), eM1, -2, m1r(k-1, 1), m1r(k-1, 2), m1r(k-1, 3), ...
                       fullfile(ck, 'r1c', sprintf('calib_log_m1_%d.mat', k))}; %#ok<AGROW>
    end
    for k = 1:4
        L(end+1, :) = {sprintf('g2_%d', k), eG2, -2, 4100000 + 1000*(k-1), 4200000 + 1000*(k-1), 4300000 + 1000*(k-1), ...
                       fullfile(ck, 'r1c', sprintf('calib_log_g2_%d.mat', k))}; %#ok<AGROW>
    end
    for k = 1:4
        L(end+1, :) = {sprintf('g3_%d', k), eG3, -3, 4400000 + 1000*(k-1), 4500000 + 1000*(k-1), 4600000 + 1000*(k-1), ...
                       fullfile(ck, 'r1c', sprintf('calib_log_g3_%d.mat', k))}; %#ok<AGROW>
    end
    if ischar(which) && strcmpi(which, 'all'), sel = 1:size(L, 1);
    else, sel = find(ismember(L(:, 1), which)); end

    outdir = fullfile(here, 'logs'); if ~exist(outdir, 'dir'), mkdir(outdir); end
    for li = sel(:)'
        [name, env, base_off, trb, crb, exb, stored] = L{li, :};
        t0 = tic;
        D = relog_one(env, o, n_calib, trb, crb, exb, base_off);
        % ---- acceptance: exact row-for-row equality with the stored log ----
        S = load(stored, 'X_feat', 'mcs_taken', 'ack1', 'trace_id', 'n_total');
        nS = double(S.n_total);
        if n_calib < 500   % smoke: compare the prefix of the stored log
            nS = sum(S.trace_id <= n_calib);
        end
        ok_n = size(D.X_feat, 1) == nS;
        ok_x = ok_n && isequal(D.X_feat, S.X_feat(1:nS, :));
        ok_m = ok_n && isequal(D.mcs_taken, S.mcs_taken(1:nS));
        ok_a = ok_n && isequal(D.ack1, S.ack1(1:nS));
        ok_t = ok_n && isequal(D.trace_id, S.trace_id(1:nS));
        fprintf('ACCEPT %s: rows %d vs stored %d | X_feat %d | mcs_taken %d | ack1 %d | trace_id %d | %.0f s\n', ...
            name, size(D.X_feat, 1), nS, ok_x, ok_m, ok_a, ok_t, toc(t0));
        if ~(ok_x && ok_m && ok_a && ok_t)
            error('D1:relog_mismatch', 'Re-log %s does not reproduce the stored log', name);
        end
        D.source = struct('name', name, 'stored_log', stored, 'tr_base', trb, 'crn_base', crb, 'exp_base', exb, ...
                          'base_offset', base_off, 'n_calib', n_calib, 'gamma', env.gamma, 'ontime_bonus', env.ontime_bonus, ...
                          'miss_pen', env.miss_pen, 'shape_c', env.shape_c, 'resid_pen', env.resid_pen, ...
                          'pkt_bits', env.pkt_bits, 'pkt_deadline', env.pkt_deadline);
        if n_calib == 500 && save_out
            save(fullfile(outdir, sprintf('d1_log_%s.mat', name)), '-struct', 'D', '-v7');
        end
    end
end

% =========================================================================
function D = relog_one(env, o, n_calib, trb, crb, exb, base_off)
    g = env.gamma; bonus = env.ontime_bonus; mpen = env.miss_pen; sc = env.shape_c; rpen = env.resid_pen;
    C = cell(n_calib, 1);
    for j = 1:n_calib
        % seeds and calls exactly as stage_r1b_ack.m:94-110 / stage_r1c.m:214-228
        rng(trb + j, 'twister');
        [Strue, ~, meta] = generateChannel_v17(o.simTime, env);
        obsS = cqiFeedback_v17(Strue, env, meta.delays);
        meta.trace_id = j;
        rng(crb + j, 'twister');
        U = rand(o.simTime, env.N);
        pol = struct(); pol.s_exp = RandStream('twister', 'Seed', exb + j);
        pol.trace_id = j; pol.base_offset = base_off;
        [~, ~, ~, ~, inf] = evalPolicy_d1log('log_explore', pol, Strue, obsS, env, meta, U);
        C{j} = per_trace(inf, j, g, bonus, mpen, sc, rpen, base_off);
    end
    D = vertcat_struct(C);
end

% =========================================================================
function R = per_trace(inf, j, g, bonus, mpen, sc, rpen, base_off)
    lg = inf.r1b_log; d1 = inf.d1;
    n = size(lg, 1);
    assert(size(d1.dec, 1) == n && all(d1.dec(:, 1) == (1:n)'), 'decision table out of step');
    assert(all(d1.dec(:, 2) == lg(:, 2) & d1.dec(:, 3) == lg(:, 3)), 'decision t/u mismatch');
    t = lg(:, 2); u = lg(:, 3);
    R.trace_id  = int32(lg(:, 1));
    R.t = int32(t); R.u = int16(u);
    R.pkt_id    = int32(d1.dec(:, 4));            % arrival TTI of the packet = packet id within (trace, user)
    R.X_feat    = single(lg(:, 4:22));
    R.off_taken = int8(lg(:, 23));
    R.delta     = int8(lg(:, 23) - base_off);     % offset relative to the cell's base offset
    R.mcs_taken = int8(lg(:, 24));
    R.ack1      = int8(lg(:, 25));
    R.explored  = int8(lg(:, 41));
    R.bits_pre    = single(d1.dec(:, 5));         % B: bits of the packet not yet sent, read before the decision (as L0 reads it)
    R.useful_bits = single(d1.dec(:, 6));         % min(TBS, B) = bits credited on ACK

    % ---- feedback credits per decision id (DeepA2C_Shared_v17.m:241-266, RTT path) ----
    % The trainer's episode ends at T (Ttot = W + simTime, W = 0, :165-166); feedback that the
    % evaluator's drain delivers after T never reaches it, so it is excluded from the reward
    % (kept separately in r_fb_after_end).
    fb = d1.fb; r_fb = zeros(n, 1); r_late = zeros(n, 1); cred = zeros(n, 1); n_rounds = zeros(n, 1);
    for k = 1:size(fb, 1)
        did = fb(k, 3); if did <= 0, continue; end
        if fb(k, 1) > d1.T
            r_late(did) = r_late(did) + bonus * fb(k, 6) + (fb(k, 4) == 1) * sc * (fb(k, 8) - g * fb(k, 9));
            continue;
        end
        r = bonus * fb(k, 6);                                  % completed -> ontime_bonus
        if fb(k, 4) == 1
            r = r + sc * (fb(k, 8) - g * fb(k, 9));            % ACK -> shape_c * (rf_pre - gamma * rf_post)
            cred(did) = cred(did) + fb(k, 5);
        end
        r_fb(did) = r_fb(did) + r; n_rounds(did) = n_rounds(did) + 1;
    end
    R.credited_bits = single(cred);
    r_dev = -rpen * abs(double(R.delta));                      % DeepA2C_Shared_v17.m:482-484

    % ---- deadline misses: charged to the user's most recent scheduled entry (lastIdx, :290-299);
    %      before any entry they go to pendR, i.e. the user's next entry (:498-499) ----
    sch = d1.sch;                                              % [t, u, is_retx, dec_id], every scheduled entry
    ent_r = zeros(size(sch, 1), 1);
    st = struct('fb_credits', 0, 'fb_after_end', 0, 'miss', size(d1.miss, 1), 'miss_pendR', 0, 'miss_lost', 0);
    st.fb_credits = sum(fb(:, 3) > 0 & fb(:, 1) <= d1.T); st.fb_after_end = sum(fb(:, 3) > 0 & fb(:, 1) > d1.T);
    for k = 1:size(d1.miss, 1)
        tm = d1.miss(k, 1); um = d1.miss(k, 2);
        idx = find(sch(:, 2) == um & sch(:, 1) < tm, 1, 'last');
        if isempty(idx)
            idx = find(sch(:, 2) == um & sch(:, 1) >= tm, 1, 'first');      % pendR: the user's next entry
            if isempty(idx), st.miss_lost = st.miss_lost + 1; else, st.miss_pendR = st.miss_pendR + 1; end
        end
        if ~isempty(idx), ent_r(idx) = ent_r(idx) - mpen; end
    end
    % entry rewards: decision entries get dev + feedback + their misses; retransmission entries only misses
    % (the trainer also charges resid_pen*|delta| on retransmission entries for an action it ignores;
    %  that action does not exist under the logging policy, so it is set to 0 here)
    r_own = r_dev + r_fb;
    for k = 1:size(sch, 1)
        if sch(k, 4) > 0, r_own(sch(k, 4)) = r_own(sch(k, 4)) + ent_r(k); end
    end
    R.r_dev = single(r_dev); R.r_fb = single(r_fb); R.r_fb_after_end = single(r_late);
    R.reward = single(r_own);                                  % the trainer's reward for this decision's own entry

    % ---- successor: the same user's next decision; retransmission entries in between ----
    nxt = zeros(n, 1); ngap = zeros(n, 1); r_gap = zeros(n, 1);
    for uu = unique(u)'
        rows = find(u == uu);
        e_u = find(sch(:, 2) == uu);                           % this user's entries in time order
        for a = 1:numel(rows)
            i = rows(a);
            ei = find(sch(e_u, 4) == i, 1); assert(~isempty(ei));
            if a < numel(rows), en = find(sch(e_u, 4) == rows(a+1), 1); nxt(i) = rows(a+1);
            else, en = numel(e_u) + 1; end
            gap = e_u(ei+1:en-1);                              % retransmission entries before the next decision
            ngap(i) = numel(gap);
            r_gap(i) = sum(ent_r(gap) .* g.^((1:numel(gap))'));
        end
    end
    R.n_retx_entries = int16(ngap);                            % next decision is ngap+1 scheduled entries later
    R.r_retx_disc = single(r_gap);                             % sum_k gamma^k * reward of those retx entries
    R.terminal = int8(nxt == 0);
    R.next_row = int32(nxt);                                   % row within this trace's block (0 = terminal)
    Xn = nan(n, 19, 'single'); Xn(nxt > 0, :) = R.X_feat(nxt(nxt > 0), :);
    R.X_next = Xn;
    R.disc_next = single(g .^ (ngap + 1));
    % last decision of each user (Amendment 15 r2, section 3): bootstrapped, as in the trainer, from
    % the user's state at the end of the trace; discount gamma^(retransmission entries after it + 1),
    % per scheduled entry as in the trainer's return chain (same rule as disc_next)
    assert(~isempty(d1.Xend), 'end-of-trace state not recorded');
    Xe = nan(n, 19, 'single'); Be = nan(n, 1, 'single'); de = nan(n, 1, 'single');
    last = find(nxt == 0);
    for i = last(:)'
        Xe(i, :) = single(d1.Xend(1:19, u(i))'); Be(i) = single(d1.Bend(u(i))); de(i) = single(g ^ (ngap(i) + 1));
    end
    R.X_end = Xe; R.bits_end = Be; R.disc_end = de;

    % ---- final packet outcome: completed (as counted by okU) = 1, expired = 0, still open at the end = NaN ----
    on = nan(n, 1);
    done = fb(fb(:, 6) == 1, [2 10]); miss = d1.miss(:, [2 3]);
    for i = 1:n
        if any(done(:, 1) == u(i) & done(:, 2) == R.pkt_id(i)), on(i) = 1;
        elseif any(miss(:, 1) == u(i) & miss(:, 2) == R.pkt_id(i)), on(i) = 0; end
    end
    R.pkt_ontime = single(on);
    % per-trace counters, stored on the trace's first row (column sums give totals)
    f = fieldnames(st); for q = 1:numel(f), R.(['stat_' f{q}]) = [st.(f{q}); zeros(n - 1, 1)]; end
end

% =========================================================================
function D = vertcat_struct(C)
    f = fieldnames(C{1}); D = struct();
    off = 0;
    for k = 1:numel(C)
        C{k}.next_row(C{k}.next_row > 0) = C{k}.next_row(C{k}.next_row > 0) + off;   % global row index
        off = off + numel(C{k}.t);
    end
    for q = 1:numel(f)
        D.(f{q}) = vertcat(cellfun(@(c) c.(f{q}), C, 'UniformOutput', false));
        D.(f{q}) = vertcat(D.(f{q}){:});
    end
end
