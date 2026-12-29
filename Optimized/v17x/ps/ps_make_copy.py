"""Makes evalPolicy_ps.m from rc/evalPolicy_rc.m: three new cases in the switch that sets cqiAll, insertions only.
usage: python ps_make_copy.py   (writes evalPolicy_ps.m and evalPolicy_ps.diff)"""
import difflib, os
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = 'rc/evalPolicy_rc.m'
a = open(os.path.join(os.path.dirname(HERE), SRC), 'rb').read().decode('utf-8').replace('\r\n', '\n')
s = a
first, rest = s.split('\n', 1)
assert 'evalPolicy_rc' in first
s = (first.replace('evalPolicy_rc', 'evalPolicy_ps') + '\n'
     + '% PS (packet-size rules, paper/proposals/PS_packet_size_rule_plan.md): copy of rc/evalPolicy_rc.m with\n'
     + '% three new cases (fitrule, fittab, timetab). Only insertions, marked PS. act holds the code of ps_offsets.\n'
     + rest)
anchor = "            case 'olla_target_class'\n                cqiAll = ref;\n"
assert s.count(anchor) == 1
add = ''.join("            case '%s'                                                                    %% PS\n"
              "                [psOff, act(t, :)] = ps_offsets('%s', env, ref, Q, H, delays, speeds, t);  %% PS\n"
              "                cqiAll = max(minC, min(maxC, ref + psOff));                              %% PS\n" % (k, k)
              for k in ('fitrule', 'fittab', 'timetab'))
s = s.replace(anchor, add + anchor)
open(os.path.join(HERE, 'evalPolicy_ps.m'), 'w', newline='\n', encoding='utf-8').write(s)
d = ''.join(difflib.unified_diff(a.splitlines(True), s.splitlines(True), SRC, 'ps/evalPolicy_ps.m', n=1))
removed = [ln for ln in d.splitlines() if ln.startswith('-') and not ln.startswith('---')]
assert len(removed) == 1, removed      # only the function line (renamed)
open(os.path.join(HERE, 'evalPolicy_ps.diff'), 'w', newline='\n', encoding='utf-8').write(d)
print('evalPolicy_ps written')
