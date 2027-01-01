"""mx_make_copy.py -- makes the MX copies from frozen files, each change at a unique anchor, with a diff file.
  ns/evalPolicy_ns.m      -> evalPolicy_mx.m      (evaluator)
  d1/evalPolicy_d1log.m   -> evalPolicy_mxlog.m   (logger)
  v17/trafficPre_v17.m    -> mx_trafficPre.m
  rc/rc_pktlog.m          -> mx_pktlog.m
  d1/run_d1_relog.m       -> mx_per_trace.m, mx_vertcat.m (its two local functions, unchanged)
usage: python mx_make_copy.py
"""
import difflib, os
HERE = os.path.dirname(os.path.abspath(__file__))
V17X = os.path.dirname(HERE)
V17 = os.path.join(os.path.dirname(V17X), 'v17')
PLAN = 'paper/proposals/MX_mixed_sizes_plan.md'


def read(path):
    return open(path, 'rb').read().decode('utf-8').replace('\r\n', '\n')


class Copy:
    def __init__(self, src, old, new, note):
        self.src, self.new = src, new
        self.a = read(src)
        first, rest = self.a.split('\n', 1)
        assert old in first, (old, first)
        self.s = f'{first.replace(old, new)}\n% MX ({PLAN}): copy of {os.path.basename(src)}; {note}\n{rest}'

    def _count(self, anchor, count):
        assert self.s.count(anchor) == count, (self.src, anchor, self.s.count(anchor), count)

    def after(self, anchor, add, count=1):
        self._count(anchor, count)
        self.s = self.s.replace(anchor, anchor + add)

    def before(self, anchor, add, count=1):
        self._count(anchor, count)
        self.s = self.s.replace(anchor, add + anchor)

    def swap(self, old, new, count=1):
        self._count(old, count)
        self.s = self.s.replace(old, new)

    def append(self, text):
        self.s = self.s.rstrip('\n') + '\n\n' + text

    def write(self):
        open(os.path.join(HERE, self.new + '.m'), 'w', newline='\n', encoding='utf-8').write(self.s)
        d = ''.join(difflib.unified_diff(self.a.splitlines(True), self.s.splitlines(True),
                                         os.path.basename(self.src), 'mx/' + self.new + '.m', n=1))
        open(os.path.join(HERE, self.new + '.diff'), 'w', newline='\n', encoding='utf-8').write(d)
        print(self.new, 'written')


# ---------------- traffic: the size of each packet comes from env.mx_sizes
c = Copy(os.path.join(V17, 'trafficPre_v17.m'), 'trafficPre_v17', 'mx_trafficPre',
         'the size of a new packet is env.mx_sizes(user, packet number) when that table is set.')
c.swap('            Q.rem(i) = env.pkt_bits;\n',
       '            Q.npk(i) = Q.npk(i) + 1;                                                      % MX\n'
       '            if isfield(env, \'mx_sizes\'), Q.size(i) = env.mx_sizes(i, Q.npk(i)); else, Q.size(i) = env.pkt_bits; end   % MX\n'
       '            Q.rem(i) = Q.size(i);\n')
c.swap("if isfield(Q, 'tx_rem'), Q.tx_rem(i) = env.pkt_bits; end", "if isfield(Q, 'tx_rem'), Q.tx_rem(i) = Q.size(i); end")
c.write()

# ---------------- packet log: completion at this packet's size; three more columns
c = Copy(os.path.join(V17X, 'rc', 'rc_pktlog.m'), 'rc_pktlog', 'mx_pktlog',
         'completion at the size of this packet; columns 10 to 12 hold size, decoded bits, acknowledged bits.')
c.swap("L = struct('P', nan(256, 9),", "L = struct('P', nan(256, 12),")
c.swap('L.P = [L.P; nan(256, 9)]', 'L.P = [L.P; nan(256, 12)]')
c.swap('L.P(L.n, :) = [u, t, Q.dl(u) - t + 1, NaN, NaN, 0, 0, NaN, 0];',
       'L.P(L.n, :) = [u, t, Q.dl(u) - t + 1, NaN, NaN, 0, 0, NaN, 0, Q.size(u), 0, 0];')
c.swap('                    if L.bits(u) >= env.pkt_bits\n',
       '                    L.P(k, 11) = L.bits(u);                                     % MX\n'
       '                    if L.bits(u) >= L.P(k, 10)\n')
c.before('                if fbList(i).completed\n',
         '                if fbList(i).is_ack                                             % MX\n'
         '                    kk = L.cur(fbList(i).user); L.P(kk, 12) = L.P(kk, 12) + fbList(i).bits;   % MX\n'
         '                end                                                             % MX\n')
c.write()

# ---------------- evaluator
c = Copy(os.path.join(V17X, 'ns', 'evalPolicy_ns.m'), 'evalPolicy_ns', 'evalPolicy_mx',
         'mixed packet sizes, three table rules, the late-packet switch env.mx_c2 and a passive probe.')
c.after('    Q = trafficInit_v17(env, N, W + min(env.burn_in, T - W - 1));\n',
        '    Q = mx_qinit(Q, env, N);                                                              % MX\n'
        '    mxProbe = [0 0 0]; if isfield(env, \'mx_probe\'), mxS = RandStream(\'twister\', \'Seed\', env.mx_probe); end   % MX\n'
        '    mxC13 = nan(1, N); mx13 = zeros(0, 3);                                                % MX\n')
c.swap('[Q, H] = trafficPre_v17(Q, t, env, H);', '[Q, H] = mx_trafficPre(Q, t, env, H);')
c.swap('rc_pktlog(', 'mx_pktlog(', count=c.s.count('rc_pktlog('))
c.before("            case 'olla_target_class'\n                cqiAll = ref;\n",
         ''.join("            case '%s'                                                                     %% MX\n"
                 "                [mxOff, act(t, :)] = mx_offsets('%s', env, ref, Q, delays, speeds, H, t);  %% MX\n"
                 "                cqiAll = max(minC, min(maxC, ref + mxOff));                                %% MX\n" % (k, k)
                 for k in ('cqitab', 'sizetab', 'calib36')))
c.after('            elig = Q.has & (retxReady | hasFree);\n',
        "            if isfield(env, 'mx_c2') && env.mx_c2                                            % MX\n"
        '                elig = elig & ~((t - Q.arr) > userDeadline_v17(env, N) - env.harq_rtt);      % MX\n'
        '            end                                                                              % MX\n')
c.after('            rb(~elig) = 0;\n',
        "            if isfield(env, 'mx_probe')                                                      % MX\n"
        '                other = randi(mxS, [minC maxC], 1, N);                                       % MX\n'
        "                if isfield(env, 'sched_on_ref') && env.sched_on_ref, pot2 = pot;             % MX\n"
        '                else, pot2 = pot; new = elig & ~retxReady;                                   % MX\n'
        '                    p2 = tbsFromMCSandRB_v17(other - 1, rbFull) * 1e-3; pot2(new) = p2(new); % MX\n'
        '                end                                                                          % MX\n'
        "                rb2 = schedule_users_v17(env.scheduler, t, N, R_emas, pot2, env.total_RB, dlv); rb2(~elig) = 0;  % MX\n"
        '                late = (t - Q.arr) > userDeadline_v17(env, N) - env.harq_rtt;                % MX\n'
        '                mxProbe = mxProbe + [1, ~isequal(rb, rb2), sum(rb > 0 & late)];              % MX\n'
        '            end                                                                              % MX\n')
c.before('                    chosen_mcs = dq_best_mcs(policy, obs19, ref(ii), minC, maxC, lower(ptype), rem_bits_ii, env.total_RB, env.fixed_offset);\n',
         "                    if isfield(env, 'mx_fullsize') && env.mx_fullsize                        % MX\n"
         '                        obs19 = mx_obsfull(obs19, Q, ii, env); mxC13(ii) = obs19(13);        % MX\n'
         '                    end                                                                      % MX\n')
c.before('            [H, Q, bl1, isRetxTx] = harqTransmit_v17(sent, SINR_true(t, :), rb, H, Q, env, t, uRow);\n',
         "            if isfield(env, 'mx_fullsize') && env.mx_fullsize                                % MX\n"
         '                for u = find(rb(:)\' > 0 & ~retxReady(:)\')                                   % MX\n'
         '                    mx13(end+1, :) = [u, Q.arr(u), mxC13(u)];                                % MX\n'
         '                end                                                                          % MX\n'
         '            end                                                                              % MX\n')
c.after('    info.ns = nsN;                                                                        % NS\n',
        '    info.mx_probe = mxProbe;                                                              % MX\n'
        '    info.mx_c13 = mx13;                                                                   % MX\n')
c.write()

# ---------------- logger: sizes, shaping with this packet's size, optional model control
s = read(os.path.join(V17X, 'ns', 'evalPolicy_ns.m'))
dq = s[s.index('function chosen_mcs = dq_best_mcs'):]
c = Copy(os.path.join(V17X, 'd1', 'evalPolicy_d1log.m'), 'evalPolicy_d1log', 'evalPolicy_mxlog',
         'mixed packet sizes; with policy.model the model controls the link and the random offsets replace half of its choices.')
c.after('    Q = trafficInit_v17(env, N, W + min(env.burn_in, T - W - 1));\n',
        '    Q = mx_qinit(Q, env, N);                                                              % MX\n'
        '    mxBase = -2 * ones(1, N);                                                             % MX\n')
c.swap('= trafficPre_v17(Q, t, env, H);', '= mx_trafficPre(Q, t, env, H);')
c.after('                cqiAll = max(minC, min(maxC, ref - 2)); % Fixed-500 base for scheduling\n',
        "                if isfield(policy, 'model')                                                   % MX\n"
        '                    for ii = 1:N                                                              % MX\n'
        '                        obs_ii = double(s_now(:, ii)\'); obs19 = zeros(1, 19);                 % MX\n'
        '                        obs19(1:min(19, numel(obs_ii))) = obs_ii(1:min(19, numel(obs_ii)));   % MX\n'
        "                        mc = dq_best_mcs(policy.model, obs19, ref(ii), minC, maxC, 'dq_full', max(0, Q.tx_rem(ii)), env.total_RB, -2);   % MX\n"
        '                        cand = -4:2; cm = max(0, min(14, max(minC, min(maxC, ref(ii) + cand)) - 1));   % MX\n'
        '                        dl = cand(cm == mc) + 2; [~, ix] = min(abs(dl) + 1e-6 * (dl > 0));    % MX\n'
        '                        mxBase(ii) = dl(ix) - 2; cqiAll(ii) = mc + 1;                         % MX\n'
        '                    end                                                                       % MX\n'
        '                end                                                                           % MX\n')
c.swap('                            off_taken = -2;\n', '                            off_taken = mxBase(u);                                  % MX\n')
c.swap('rf_pre = max(0, Q.rem(ui) + tb) / env.pkt_bits;', 'rf_pre = max(0, Q.rem(ui) + tb) / Q.size(ui);')
c.swap('rf_post = max(0, Q.rem(ui)) / env.pkt_bits;', 'rf_post = max(0, Q.rem(ui)) / Q.size(ui);')
c.after('    Q = mx_qinit(Q, env, N);                                                              % MX\n'
        '    mxBase = -2 * ones(1, N);                                                             % MX\n',
        '    mxSizeDec = zeros(0, 1); mxSizeEnd = [];                                              % MX\n')
c.after('                d1_Xend = double(s_now); d1_Bend = max(0, Q.tx_rem);\n',
        '                mxSizeEnd = double(Q.has) .* Q.size;                                          % MX\n')
c.after('                    if ~retxReady(u) && t > b0, d1_next = d1_next + 1; d1_ids(u) = d1_next; end\n',
        '                    if ~retxReady(u) && t > b0, mxSizeDec(d1_next, 1) = Q.size(u); end        % MX\n')
c.after("                         'Xend', d1_Xend, 'Bend', d1_Bend);\n",
        '        info.mx_size = struct(\'dec\', mxSizeDec, \'end\', mxSizeEnd);                           % MX\n')
assert 'function chosen_mcs = dq_best_mcs' not in c.s
c.append(dq)
c.write()

# ---------------- the two local functions of the re-logging driver, as files
s = read(os.path.join(V17X, 'd1', 'run_d1_relog.m'))
sep = '\n% =========================================================================\n'
parts = s.split(sep)
for name, head, new in (('per_trace', 'function R = per_trace(', 'mx_per_trace'),
                        ('vertcat_struct', 'function D = vertcat_struct(', 'mx_vertcat')):
    body = [p for p in parts if p.startswith(head)]
    assert len(body) == 1
    body = body[0].replace(f' = {name}(', f' = {new}(', 1)
    first, rest = body.split('\n', 1)
    open(os.path.join(HERE, new + '.m'), 'w', newline='\n', encoding='utf-8').write(
        f'{first}\n% MX: the local function {name} of d1/run_d1_relog.m, unchanged.\n{rest.rstrip()}\n')
    print(new, 'written')
