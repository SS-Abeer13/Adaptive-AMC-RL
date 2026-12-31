"""Makes evalPolicy_ns.m from ps/evalPolicy_ps.m, insertions only: one new case (nomtab) and three passive
lines that count the share of the smallest fitting CQI (ns_count).
usage: python ns_make_copy.py   (writes evalPolicy_ns.m and evalPolicy_ns.diff)"""
import difflib, os
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = 'ps/evalPolicy_ps.m'
a = open(os.path.join(os.path.dirname(HERE), SRC), 'rb').read().decode('utf-8').replace('\r\n', '\n')
first, rest = a.split('\n', 1)
assert 'evalPolicy_ps' in first
s = (first.replace('evalPolicy_ps', 'evalPolicy_ns') + '\n'
     + '% NS (paper/proposals/NS_hidden_packet_size_plan.md): copy of ps/evalPolicy_ps.m with one new case\n'
     + '% (nomtab) and a passive count in info.ns (ns_count). Only insertions, marked NS.\n'
     + rest)


def before(anchor, add):
    global s
    assert s.count(anchor) == 1, anchor
    s = s.replace(anchor, add + anchor)


before("            case 'olla_target_class'\n                cqiAll = ref;\n",
       "            case 'nomtab'                                                                    % NS\n"
       "                [nsOff, act(t, :)] = ns_offsets(env, ref, Q, t);                          % NS\n"
       "                cqiAll = max(minC, min(maxC, ref + nsOff));                              % NS\n")
before("    ema = 0.05;\n    nk = zeros(1, N);\n",
       "    nsN = zeros(1, 4);                                                                    % NS\n")
before("            [H, Q, bl1, isRetxTx] = harqTransmit_v17(sent, SINR_true(t, :), rb, H, Q, env, t, uRow);\n",
       "            nsN = ns_count(nsN, sent, Q, rb, retxReady, env, t, b0);                      % NS\n")
before("    info.d2_fallback = d2_fallback; info.d2_ttis = d2_ttis;\n",
       "    info.ns = nsN;                                                                        % NS\n")
open(os.path.join(HERE, 'evalPolicy_ns.m'), 'w', newline='\n', encoding='utf-8').write(s)
d = ''.join(difflib.unified_diff(a.splitlines(True), s.splitlines(True), SRC, 'ns/evalPolicy_ns.m', n=1))
removed = [ln for ln in d.splitlines() if ln.startswith('-') and not ln.startswith('---')]
assert len(removed) == 1, removed      # only the function line (renamed)
open(os.path.join(HERE, 'evalPolicy_ns.diff'), 'w', newline='\n', encoding='utf-8').write(d)
print('evalPolicy_ns written')
