"""Makes the logged evaluator copies from the frozen files. Only insertions, each at a unique anchor.
usage: python rc_make_copies.py   (writes evalPolicy_rc.m, evalPolicy_g6rc.m and their .diff)"""
import difflib, os
HERE = os.path.dirname(os.path.abspath(__file__))
V17X = os.path.dirname(HERE)

HEAD = ('% RC (receiver-side counting check, paper/proposals/RC_receiver_count_plan.md): copy of\n'
        '% {src} with a passive per-packet log in info.pkt. Only insertions, marked RC.\n')


def make(src, name, old_name):
    s = open(os.path.join(V17X, src), 'rb').read().decode('utf-8').replace('\r\n', '\n')

    def after(anchor, add, count=1):
        nonlocal s
        assert s.count(anchor) == count, (src, anchor, s.count(anchor))
        s = s.replace(anchor, anchor + add)

    def before(anchor, add, count=1):
        nonlocal s
        assert s.count(anchor) == count, (src, anchor, s.count(anchor))
        s = s.replace(anchor, add + anchor)

    first = s.split('\n', 1)[0]
    assert old_name in first
    s = first.replace(old_name, name) + '\n' + HEAD.format(src=src) + s.split('\n', 1)[1]
    after('    H = harqInit_v17(N, env);\n',
          "    assert(isfield(env, 'harq_rtt') && env.harq_rtt > 0, 'RC:rtt', 'the log needs delayed feedback');   % RC\n"
          "    rcLog = rc_pktlog('init', N);                                                        % RC\n")
    before('        [Q, H] = trafficPre_v17(Q, t, env, H);\n',
           "        rcLog = rc_pktlog('fb', rcLog, fbList, t);                                              % RC\n")
    after('        [Q, H] = trafficPre_v17(Q, t, env, H);\n',
          "        rcLog = rc_pktlog('arrive', rcLog, Q, t);                                               % RC\n")
    after('            [H, Q, bl1, isRetxTx] = harqTransmit_v17(sent, SINR_true(t, :), rb, H, Q, env, t, uRow);\n',
          "            rcLog = rc_pktlog('tx', rcLog, H, Q, rb, isRetxTx, env, t);                          % RC\n")
    before('            t_tx = t - env.harq_rtt;\n            if t_tx >= 1 && t_tx <= T\n                tp(t_tx, :) = tp_ack;\n            end\n        end\n    end\n',
           "            rcLog = rc_pktlog('fb', rcLog, fbList, t);                                          % RC\n")
    i = s.index("    info = struct('okU', Q.okU")
    j = s.index('\n', i) + 1
    s = s[:j] + ("    assert(W == 0, 'RC:warm', 'the log does not cover a warm-up segment');             % RC\n"
                 "    info.pkt = rcLog.P(1:rcLog.n, :); info.countFrom = Q.countFrom; info.T = T;                % RC\n") + s[j:]
    open(os.path.join(HERE, name + '.m'), 'w', newline='\n', encoding='utf-8').write(s)
    a = open(os.path.join(V17X, src), 'rb').read().decode('utf-8').replace('\r\n', '\n').splitlines(True)
    b = s.splitlines(True)
    d = ''.join(difflib.unified_diff(a, b, src, 'rc/' + name + '.m', n=1))
    removed = [ln for ln in d.splitlines() if ln.startswith('-') and not ln.startswith('---')]
    assert len(removed) == 1, removed      # only the function line (renamed)
    open(os.path.join(HERE, name + '.diff'), 'w', newline='\n', encoding='utf-8').write(d)
    print(name, 'written')


make('a17/evalPolicy_a17.m', 'evalPolicy_rc', 'evalPolicy_a17')
make('g6/evalPolicy_v17_g6.m', 'evalPolicy_g6rc', 'evalPolicy_v17_g6')
