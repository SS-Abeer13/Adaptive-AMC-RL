function R = mx_per_trace(inf, j, g, bonus, mpen, sc, rpen, base_off)
% MX: the local function per_trace of d1/run_d1_relog.m, unchanged.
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
