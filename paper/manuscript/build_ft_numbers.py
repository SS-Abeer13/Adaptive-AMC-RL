#!/usr/bin/env python3
"""Generate ft_numbers.tex from the stored S-EOT, D-PF, D-RS, S-SYM, FT, T-GBT and review28 outputs.

Usage (from paper/manuscript):
    python build_ft_numbers.py ../../Optimized/v17x/Dataset ft_numbers.tex

Every macro is read from a result file; nothing is typed by hand.
"""
import csv, re, sys, os, hashlib

root = sys.argv[1] if len(sys.argv) > 1 else '../../Optimized/v17x/Dataset'
P = lambda *a: os.path.join(root, *a)
SRC = {}

def read(path, enc='utf-8'):
    raw = open(path, 'rb').read()
    SRC[os.path.relpath(path, root).replace(os.sep, '/')] = hashlib.sha256(raw).hexdigest()   # '/' on every platform
    if raw[:2] in (b'\xff\xfe', b'\xfe\xff'):
        return raw.decode('utf-16')
    return raw.decode(enc)

def num(x, dp=2, sign=False):
    v = float(x)
    s = f'{abs(v):.{dp}f}'
    if v < 0:
        return r'\ensuremath{-}' + s
    return ('+' if sign else '') + s

def intsep(x):
    s = f'{int(round(float(x))):d}'
    return s if len(s) < 4 else s[:-3] + r'\,' + s[-3:]

M = {}

# ---------- FT (as run = primary; resolved = secondary) ----------
def rows(path):
    return list(csv.DictReader(read(path).splitlines()))
prim = rows(P('ft', 'ft_primary.csv'))
res = rows(P('ft', 'out_resolved', 'ft_primary.csv'))
h1 = [r for r in prim if r['family'] == 'FT-H1']
h2 = [r for r in prim if r['family'] == 'FT-H2']
h3 = [r for r in prim if r['family'] == 'FT-H3'][0]
assert len(h1) == 4 and len(h2) == 4
assert all(r['verdict'] == 'SUP-BEATS' for r in h1 + h2)
loss = lambda rs: sorted(-float(r['margin_pct']) for r in rs)
M['NFtResLossMin'], M['NFtResLossMax'] = num(loss(h1)[0]), num(loss(h1)[-1])
M['NFtFullLossMin'], M['NFtFullLossMax'] = num(loss(h2)[0]), num(loss(h2)[-1])
M['NFtHierUpperMax'] = num(max(float(r['hier95_hi']) for r in h1 + h2))
M['NFtSeedsAheadMax'] = str(max(int(r['seeds_ahead']) for r in h1 + h2))
M['NFtCtxJMar'] = num(h3['margin_pct'])
M['NFtCtxJHierLo'], M['NFtCtxJHierHi'] = num(h3['hier95_lo']), num(h3['hier95_hi'])
M['NFtCtxJSeeds'] = h3['seeds_ahead']
assert h3['verdict'] == 'CONFIRM'
# ---------- rung 1 for the policy under test (rev2): FT-S2 on the fresh-trace bank ----------
sec = {r['comparison']: r for r in rows(P('ft', 'ft_secondary.csv')) if r['family'] == 'FT-S2'}
for tag, name in (('Olla', 'NR2 vs OLLA'), ('OllaTuned', 'NR2 vs OLLA-tuned-500')):
    r_ = sec[name]
    assert r_['verdict'] == 'RL-BEATS' and r_['n_seeds'] == '10'
    M[f'NFt{tag}Mar'] = num(r_['margin_pct'])
    M[f'NFt{tag}HierLo'], M[f'NFt{tag}HierHi'] = num(r_['hier95_lo']), num(r_['hier95_hi'])
    M[f'NFt{tag}Seeds'] = r_['seeds_ahead']
# OLLA bars of Fig. 2 (confirmation traces). OLLA is deterministic; checked against table_nr2.csv.
_nr2 = {r['comparator']: float(r['margin_pct']) for r in rows(P('table_nr2.csv'))}
_sch = {r['scheme']: r for r in rows(P('ft', 'ft_schemes.csv'))}
for tag, name, row in (('Olla', 'olla', 'OLLA'), ('OllaTuned', 'olla_tuned500', 'OLLA-tuned-500')):
    v_ = float(_sch[name]['nr2_ontime'])
    assert abs(100 * (0.6201 / v_ - 1) - _nr2[row]) < 0.02, (name, v_, _nr2[row])
    M[f'NConfOnt{tag}'] = f'{v_:.4f}'
r3 = [r for r in res if r['family'] == 'FT-H3'][0]
M['NFtResolvedCtxJMar'] = num(r3['margin_pct'])
assert all(a['verdict'] == b['verdict'] for a, b in zip(prim, res))
sch = {r['scheme']: r for r in rows(P('ft', 'ft_schemes.csv'))}
M['NFtOntNRtwo'] = f"{float(sch['NR2']['ft_ontime']):.4f}"
M['NFtOntRLfull'] = f"{float(sch['RL-full']['ft_ontime']):.4f}"
for kind, tag in (('res', 'Res'), ('full', 'Full')):
    v = [float(sch[f'GBT-{kind}-ACK-M1fit{k}']['ft_ontime']) for k in range(1, 5)]
    M[f'NFtOnt{tag}Mean'] = f'{sum(v)/4:.4f}'
    M[f'NFtOnt{tag}Min'], M[f'NFtOnt{tag}Max'] = f'{min(v):.4f}', f'{max(v):.4f}'
# ---------- B1 (review28): per-draw paired differences on the fresh-trace bank ----------
WORD = ['One', 'Two', 'Three', 'Four']
rl = {'res': float(sch['NR2']['ft_ontime']), 'full': float(sch['RL-full']['ft_ontime'])}
pp_res = []
for kind, tag, fam in (('res', 'Res', h1), ('full', 'Full', h2)):
    for k in range(1, 5):
        cmp_ = float(sch[f'GBT-{kind}-ACK-M1fit{k}']['ft_ontime'])
        r = [x for x in fam if int(x['fit']) == k][0]
        mar = 100 * (rl[kind] - cmp_) / cmp_
        assert abs(mar - float(r['margin_pct'])) < 0.005, (kind, k, mar, r['margin_pct'])
        pp = 100 * (rl[kind] - cmp_)
        if kind == 'res':
            pp_res.append(pp)
        w = WORD[k - 1]
        M[f'NFt{tag}Draw{w}Pp'] = num(pp)
        M[f'NFt{tag}Draw{w}Mar'] = num(r['margin_pct'])
        M[f'NFt{tag}Draw{w}Lo'], M[f'NFt{tag}Draw{w}Hi'] = num(r['hier95_lo']), num(r['hier95_hi'])
        M[f'NFt{tag}Draw{w}Seeds'] = r['seeds_ahead']
gap = -sum(pp_res) / 4
assert abs(gap - 100 * (float(M['NFtOntResMean']) - float(M['NFtOntNRtwo']))) < 0.01
M['NFtResGapPp'] = num(gap)
M['NFtResGapPerK'] = str(int(round(10 * gap)))

# ---------- B4, B8 (review28): affected RL runs, literature coding ----------
drs_runs = read(P('review28', 'drs_affected_runs.txt'))
t = re.search(r'Total:\s*(\d+) policy groups,\s*(\d+) trained policies', drs_runs)
M['NDrsGroups'], M['NDrsPolicies'] = t.group(1), t.group(2)
lit = rows(P('review28', 'lit_coding.csv'))
cnt = {d: sum(r['decision'] == d for r in lit) for d in ('yes', 'partial', 'no', 'unclear')}
assert len(lit) == 24 and (cnt['yes'], cnt['partial'], cnt['no'], cnt['unclear']) == (0, 3, 13, 8), cnt
M['NLitNoAbs'] = str(sum(r['decision'] == 'no' and not r['read_depth'].startswith('full text') for r in lit))

# ---------- Amendments 15-16 (stages D and RS): second fresh bank, 500 traces ----------
import statistics as _st
from collections import defaultdict as _dd
_pt = _dd(lambda: _dd(dict))
for _f in (P('d', 'pertrace_d.csv'), P('rs', 'pertrace_rs.csv')):
    for r in rows(_f):
        _pt[r['scheme']][int(r['seed'])][int(r['trace'])] = float(r['value'])
def _ont(s):
    sd = _pt[s]; T = sorted(next(iter(sd.values())))
    assert len(T) == 500, (s, len(T))
    return _st.mean(_st.mean(sd[k][t] for k in sd) for t in T)
def _ontfam(stem):
    return _st.mean(_ont(f'{stem}-M1fit{k}') for k in range(1, 5))
ONT = {'NRtwo': _ont('NR2'), 'Fix': _ont('NR2-fix'), 'RLfull': _ont('RL-full'), 'CtxJ': _ont('Context-joint-500'),
       'Lzero': _ontfam('L0-res'), 'Lone': _ontfam('L1-res'), 'Ltwo': _ontfam('L2-res'),
       'LzeroFull': _ontfam('L0-full'), 'LoneFull': _ontfam('L1-full'), 'LtwoFull': _ontfam('L2-full')}
for k, v in ONT.items():
    M[f'NDOnt{k}'] = num(v, 4)
for k in ('NRtwo', 'Fix'):
    M[f'NDGap{k}Lzero'] = num(100 * (ONT['Lzero'] - ONT[k]))
M['NDGapNRtwoLtwo'] = num(100 * (ONT['Ltwo'] - ONT['NRtwo']))
M['NDGapRLfullLtwoFull'] = num(100 * (ONT['LtwoFull'] - ONT['RLfull']))
rsum = read(P('rs', 'rs_summary.txt'))
g = re.search(r'NR2-fix ([\d.]+) \| NR2 ([\d.]+)', rsum)
assert (M['NDGapFixLzero'], M['NDGapNRtwoLzero']) == (g.group(1), g.group(2)), (M['NDGapFixLzero'], g.groups())
M['NDGapPerKFix'] = str(int(round(1000 * (ONT['Lzero'] - ONT['Fix']))))

d1 = rows(P('d', 'd1_results.csv'))
fam = lambda f: [r for r in d1 if r['family'] == f]
P1 = sorted(fam('D1-P'), key=lambda r: int(r['draw']))
assert [r['comparison'] for r in P1] == ['L2-res vs L1-res'] * 4
for r, w in zip(P1, WORD):
    M[f'NDonePDraw{w}'] = num(r['mean_diff_pp'], 2, sign=True)
    M[f'NDonePDraw{w}Lo'], M[f'NDonePDraw{w}Hi'] = num(r['ci90_lo_pp'], 2, sign=True), num(r['ci90_hi_pp'], 2, sign=True)
pv = [float(r['mean_diff_pp']) for r in P1]
M['NDonePMin'], M['NDonePMax'] = num(min(pv), 2, sign=True), num(max(pv), 2, sign=True)
M['NDonePHelps'] = str(sum(r['verdict'] == 'HELPS' for r in P1))
M['NDonePEquiv'] = str(sum(r['verdict'] == 'EQUIVALENT' for r in P1))
assert 'D1-P: draw-dependent' in read(P('d', 'd1_summary.txt'))
for f, tag in (('D1-S2', 'STwo'), ('D1-S3', 'SThree')):
    v = [float(r['mean_diff_pp']) for r in fam(f)]
    M[f'NDone{tag}Min'], M[f'NDone{tag}Max'] = num(min(v)), num(max(v))
for f, tag in (('D1-S1', 'SOne'), ('D1-S4', 'SFour')):
    v = [abs(float(r['margin_pct'])) for r in fam(f)]
    assert all(r['verdict'] == 'SUP-BEATS' and r['seeds_ahead'] == '0' for r in fam(f))
    M[f'NDone{tag}MarMin'], M[f'NDone{tag}MarMax'] = num(min(v)), num(max(v))

rsr = rows(P('rs', 'rs_results.csv'))
H = [r for r in rsr if r['family'] == 'RS-H']
assert len(H) == 4 and all(r['verdict'] == 'SUP-BEATS' and r['seeds_ahead'] == '0' for r in H)
v = [abs(float(r['margin_pct'])) for r in H]
M['NRsHMarMin'], M['NRsHMarMax'] = num(min(v)), num(max(v))
M['NRsHUpperMax'] = num(max(float(r['hier95_hi']) for r in H))
s1 = [r for r in rsr if r['family'] == 'RS-S1'][0]
M['NRsSOneMar'], M['NRsSOneSeeds'] = num(s1['margin_pct']), s1['seeds_ahead']
M['NRsSOneHierLo'], M['NRsSOneHierHi'] = num(s1['hier95_lo']), num(s1['hier95_hi'], 2, sign=True)
s2 = [r for r in rsr if r['family'] == 'RS-S2'][0]
M['NRsSTwoMar'], M['NRsSTwoSeeds'] = num(s2['margin_pct']), s2['seeds_ahead']

D2N = {'NR2 (10 seeds)': 'Rl', 'L0 res, all-users (4 draws)': 'ResAll', 'L0 res, bounded (4 draws)': 'ResBnd',
       'L0 full, all-users (4 draws)': 'FullAll', 'L0 full, bounded (4 draws)': 'FullBnd'}
for r in rows(P('d', 'd2_table.csv')):
    t = D2N[r['scheme']]
    M[f'NDtwo{t}No'] = num(r['ontime_no_latency'], 4)
    M[f'NDtwo{t}Ms'] = num(r['ontime_1000us'], 4)
    M[f'NDtwo{t}Half'] = num(r['ontime_500us'], 4)
    M[f'NDtwo{t}FbMs'] = num(100 * float(r['fallback_1000us']), 2)
    M[f'NDtwo{t}FbHalf'] = num(100 * float(r['fallback_500us']), 1)
M['NDtwoResBndCostHalf'] = num(100 * (float(M['NDtwoResBndNo']) - float(M['NDtwoResBndHalf'])))

NW = {'10': 'Ten', '50': 'Fifty', '100': 'Hundred'}
for r in rows(P('d', 'd3_timing.csv')):
    t = f"NDthree{'Res' if r['actions'] == 'res' else 'Full'}{'All' if r['version'] == 'all' else 'Bnd'}{NW[r['N']]}"
    M[t + 'Med'] = intsep(r['median_us']); M[t + 'Pnn'] = intsep(r['p99_us'])
    M[t + 'Slot'] = num(100 * float(r['share_le_1000us']), 1)
    M[t + 'Users'] = num(r['mean_users_scored'], 2)
M['NDthreeResBndSlotMin'] = num(min(float(M[f'NDthreeResBnd{w}Slot']) for w in NW.values()), 1)

# ---------- review of 3 Dec: earlier RL designs, failed pre-registered predictions, the NR2 ensemble ----------
M['NEnsNRtwo'] = re.search(r'ENS_NR2\|ontime=([\d.]+)', read(P('REPORT_nr2.txt'))).group(1)
reg = rows(P('..', '..', 'case_registry.csv'))
v11 = [r for r in reg if r['version'] == 'v11']
M['NVelevenCases'] = str(len({r['case_id'] for r in v11}))
M['NVelevenWins'] = str(sum(r['win'] == '1' for r in v11))
assert M['NVelevenWins'] == '0'
r12 = [r for r in reg if r['version'] == 'v12' and r['tag'] == 'R1_pf'][0]
M['NVtwelveFixedMar'] = num(r12['margin_vs_best_rule_pct'], 2, sign=True)
r13 = [r for r in reg if r['version'] == 'v13' and r['tag'] == 'X1_pf' and 'ensemble' in r['rl_scheme']][0]
assert r13['win'] == '0'
M['NVthirteenEnsMar'] = num(r13['margin_vs_best_rule_pct'], 2, sign=True)

m = re.search(r'exposed_pct=([\d.]+)%', read(P('ft', 'ft_exposure.txt')))
M['NFtExposed'] = num(m.group(1))

# ---------- S-EOT ----------
eot = read(P('eot', 'eot_summary.txt'))
shifts = [abs(float(x)) for x in re.findall(r'\|\s*([+-]?[\d.]+) pp\s*\|', eot)]
assert shifts and all(l.strip().endswith('| no') for l in eot.splitlines() if l.count('|') >= 6 and not l.startswith('Format'))
M['NEotMaxShift'] = num(max(shifts))
g = re.search(r'R1b GBT-res-ACK fit 1 vs NR2\s*\|\s*([+-][\d.]+)%\s*\|\s*([+-][\d.]+)%', eot)
M['NEotResFitOneAsrun'], M['NEotResFitOneResolved'] = num(g.group(1)), num(g.group(2))
exp = [float(x) for x in re.findall(r'\|\s*([\d.]+)%\s*$', read(P('eot', 'exposure_table.txt')), re.M)]
M['NEotExpMin'], M['NEotExpMax'] = num(min(exp)), num(max(exp))

# ---------- D-RS ----------
drs = read(P('eot', 'diag_rsched_retx.txt'))
M['NDrsShare'] = num(100*float(re.search(r'share_diff_rsched=([\d.]+)', drs).group(1)))
M['NDrsUserChange'] = num(100*float(re.search(r'share_pf_user_change=([\d.]+)', drs).group(1)))

# ---------- D-PF ----------
dpf = read(P('eot', 'pf_diag_M4_detail.txt'))
def dpf_row(case, mode, comp):
    block = dpf.split(case)[1]
    if 'M 2' in case or case.startswith('M4'):
        pass
    sec = block.split('Mode: ' + mode)[1]
    line = [l for l in sec.splitlines() if l.strip().startswith(comp + ' ') or l.strip().startswith(comp + '\t')][0]
    mm = re.search(r'margin=\s*([+-][\d.]+)%.*\[\s*([+-][\d.]+),\s*([+-][\d.]+)\].*Holm p=([\d.e+-]+)\s*\|\s*(.+)$', line)
    return mm.groups()
m4 = dpf.split('M2 (DL RTT 0)')[0]; m2 = dpf.split('M2 (DL RTT 0)')[1]
def row(text, mode, comp):
    sec = text.split('Mode: ' + mode)[1].split('Mode:')[0]
    line = [l for l in sec.splitlines() if re.match(r'\s*' + re.escape(comp) + r'\s*\|', l)][0]
    return re.search(r'margin=\s*([+-][\d.]+)%.*\[\s*([+-][\d.]+),\s*([+-][\d.]+)\].*Holm p=([\d.e+-]+)\s*\|\s*(.+)$', line).groups()
a = row(m4, 'acked', 'Fixed'); s = row(m4, 'scheduled', 'Fixed'); o = row(m4, 'acked', 'OLLA')
M['NDpfMfourSchedFixedMar'] = num(s[0], sign=True)
M['NDpfMfourAckFixedMar'], M['NDpfMfourAckFixedLo'], M['NDpfMfourAckFixedHi'] = num(a[0], sign=True), num(a[1], sign=True), num(a[2], sign=True)
M['NDpfMfourAckOllaMar'] = num(o[0], sign=True)
c = row(m2, 'acked', 'Context')
M['NDpfMtwoAckCtxMar'], M['NDpfMtwoAckCtxHolm'] = num(c[0], sign=True), f'{float(c[3]):.2f}'
assert a[4].strip() == 'BEATS' and o[4].strip() == 'LOSES' and c[4].strip().startswith('TIE')

# ---------- S-SYM ----------
ss = read(P('ft', 'ssym_summary.txt'))
t = re.search(r'Total comparisons checked:\s*(\d+)\s*\|\s*Directional verdict changes under symmetric rule:\s*(\d+)', ss)
M['NSsymN'], M['NSsymChanged'] = t.group(1), t.group(2)

# ---------- T-GBT (scikit-learn) and T-GBT-b (compiled) ----------
tg = read(P('ft', 'tgbt_timing.txt'))
part_a, part_b = tg.split('T-GBT-b (descriptive')[0], tg.split('T-GBT-b (descriptive')[1]
def trow(text, n, label):
    sec = text.split(f'N = {n} Users')[1].split('--- N =')[0]
    line = [l for l in sec.splitlines() if l.startswith(label)][0]
    f = [x.strip() for x in line.split('|')]
    return f
r = trow(part_a, 10, 'GBT-res-ACK (fit 1)'); M['NTgbtSkResMed'] = intsep(r[1])
r = trow(part_a, 10, 'NR2 A2C (A3c NumPy)'); M['NTgbtRlMed'] = intsep(r[1]); M['NTgbtRlPnine'] = intsep(r[2])
r = trow(part_b, 10, 'GBT-res-ACK (ONNX Runtime)')
M['NTgbtOnnxResMed'], M['NTgbtOnnxResPnine'] = intsep(r[1]), intsep(r[2]); M['NTgbtOnnxResSlot'] = num(r[3].rstrip('%'), 1)
r = trow(part_b, 10, 'GBT-full-ACK (ONNX Runtime)')
M['NTgbtOnnxFullMed'] = intsep(r[1]); M['NTgbtOnnxFullSlot'] = num(r[3].rstrip('%'), 1)
r = trow(part_b, 50, 'GBT-res-ACK (ONNX Runtime)'); M['NTgbtOnnxResMedFifty'] = intsep(r[1])
assert 'MCS match = 100.00%' in part_b

# ---------- B2 (review28): timing re-run, pinned and current libraries, three alternating rounds ----------
tp = {(r['scheme'], r['env']): r for r in rows(P('review28', 'timing_pct.csv'))}
tr = rows(P('review28', 'timing_rounds.csv'))
SCH = [('Rl', 'NR2 A2C (A3c NumPy)', 'NR2 A2C (A3c NumPy)', part_a),
       ('Res', 'GBT-res-ACK (ONNX Runtime)', 'GBT-res-ACK (ONNX Runtime)', part_b),
       ('Full', 'GBT-full-ACK (ONNX Runtime)', 'GBT-full-ACK (ONNX Runtime)', part_b)]
soft = []
for tag, key, label, part in SCH:
    pin, cur = tp[(key, 'pinned')], tp[(key, 'current')]
    st = trow(part, 10, label)
    st_med = float(st[1])
    assert abs(st_med - float(pin['ref_median_us'])) < 0.01, (tag, st_med, pin['ref_median_us'])
    M[f'NTimTab{tag}Stored'] = intsep(st_med)
    M[f'NTimTab{tag}Pin'], M[f'NTimTab{tag}Cur'] = intsep(pin['median_us']), intsep(cur['median_us'])
    M[f'NTimTab{tag}PnnPin'], M[f'NTimTab{tag}PnnCur'] = intsep(pin['p99_9_us']), intsep(cur['p99_9_us'])
    M[f'NTimTab{tag}SlotPin'] = num(100 * float(pin['share_le_1000us']), 2)
    M[f'NTimTab{tag}SlotCur'] = num(100 * float(cur['share_le_1000us']), 2)
    rmed = [float(r['median_us']) for r in tr if r['scheme'] == key]
    assert len(rmed) == 6
    M[f'NTim{tag}RoundLo'], M[f'NTim{tag}RoundHi'] = intsep(min(rmed)), intsep(max(rmed))
    soft.append(100 * abs(float(cur['median_us']) - float(pin['median_us'])) / float(pin['median_us']))
    if tag != 'Rl':
        slot = [float(st[3].rstrip('%')), 100 * float(pin['share_le_1000us']), 100 * float(cur['share_le_1000us'])]
        M[f'NTim{tag}SlotLo'], M[f'NTim{tag}SlotHi'] = num(min(slot), 1), num(max(slot), 1)
M['NTimTabRlSlotStored'] = num(re.match(r'([\d.]+)%', trow(part_a, 10, 'NR2 A2C (A3c NumPy)')[3]).group(1), 1)
M['NTimTabResSlotStored'] = num(trow(part_b, 10, 'GBT-res-ACK (ONNX Runtime)')[3].rstrip('%'), 2)
M['NTimTabFullSlotStored'] = num(trow(part_b, 10, 'GBT-full-ACK (ONNX Runtime)')[3].rstrip('%'), 2)
M['NTimRlPinDev'] = num(abs(float(tp[(SCH[0][1], 'pinned')]['median_dev_pct'])), 1)
gdev = [abs(float(tp[(k, 'pinned')]['median_dev_pct'])) for _, k, _, _ in SCH[1:]]
M['NTimGbtPinDevLo'], M['NTimGbtPinDevHi'] = num(min(gdev), 1), num(max(gdev), 1)
assert float(M['NTimRlPinDev']) <= 5.0 and min(gdev) > 5.0   # (a): RL reproduces, the tree learners do not
M['NTimSoftMax'] = num(max(soft), 1)
spread = [100 * (max(v) - min(v)) / min(v) for v in
          ([float(r['median_us']) for r in tr if r['scheme'] == k] for _, k, _, _ in SCH)]
M['NTimRoundSpreadMax'] = str(int(round(max(spread))))
for env in ('pinned', 'current'):
    for rnd in ('1', '2', '3'):
        med = {r['scheme']: float(r['median_us']) for r in tr if r['env'] == env and r['round'] == rnd}
        assert med[SCH[0][1]] < min(med[SCH[1][1]], med[SCH[2][1]])   # RL fastest in every round
M['NTimVerPinNumpy'], M['NTimVerPinOrt'] = tp[(SCH[0][1], 'pinned')]['numpy'], tp[(SCH[0][1], 'pinned')]['onnxruntime']
M['NTimVerCurNumpy'], M['NTimVerCurOrt'] = tp[(SCH[0][1], 'current')]['numpy'], tp[(SCH[0][1], 'current')]['onnxruntime']
nper = {int(r['samples']) for r in tr}
assert len(nper) == 1
M['NTimDecisionsRound'] = intsep(nper.pop())
for tag, key, _, _ in SCH:   # pinned re-run percentiles, for the timing table
    M[f'NTimTab{tag}PnfPin'] = intsep(tp[(key, 'pinned')]['p95_us'])
    M[f'NTimTab{tag}PnnnPin'] = intsep(tp[(key, 'pinned')]['p99_us'])

# ---------- B3 (review28): per-packet retransmission shares, traces 1-100 of NR2, G2, G3 ----------
rx = rows(P('review28', 'retx_shares.csv'))
assert {r['set'] for r in rx} == {'NR2', 'G2', 'G3'}, {r['set'] for r in rx}
for r in rx:
    assert abs(float(r['sum_of_shares']) - 1.0) < 1e-6
def after(r):   # share of delivered packets that needed at least one retransmission
    d = [float(r[f'share_deliv_retx{k}']) for k in range(4)]
    return 100 * sum(d[1:]) / sum(d)
short = [r for r in rx if r['set'] in ('NR2', 'G2')]   # deadline of the main scenario: one retransmission fits
G3 = [r for r in rx if r['set'] == 'G3']               # longer deadline: two fit
M['NRetxAfterMax'] = num(max(after(r) for r in short))
M['NRetxGthreeAfterLo'] = str(int(round(min(after(r) for r in G3))))
M['NRetxGthreeAfterHi'] = str(int(round(max(after(r) for r in G3))))
assert all(float(r['share_deliv_retx2']) + float(r['share_deliv_retx3']) == 0 for r in short)
two = sum(round(int(r['n_packets']) * (float(r['share_deliv_retx2']) + float(r['share_deliv_retx3']))) for r in G3)
M['NRetxGthreeTwoN'] = intsep(two)
M['NRetxGthreePackets'] = intsep(sum(int(r['n_packets']) for r in G3))
M['NRetxPackets'] = intsep(sum(int(r['n_packets']) for r in rx))
main = {r['scheme']: r for r in rx if r['set'] == 'NR2'}
for tag, name in (('Open', 'Open-loop CQI'), ('Rl', 'RL (NR2 A2C; 10 seeds)'),
                  ('Res', 'GBT-res-ACK (4 fits)'), ('Full', 'GBT-full-ACK (4 fits)')):
    M[f'NRetxMiss{tag}'] = num(100 * float(main[name]['share_missed']), 1)
nack = [100 * float(r['share_missed_after_nack']) / float(r['share_missed']) for r in main.values()]
M['NRetxMissNackLo'], M['NRetxMissNackHi'] = str(int(round(min(nack)))), str(int(round(max(nack))))

out = ['% generated by build_ft_numbers.py -- do not edit']
for k, v in sorted(SRC.items()):
    out.append(f'% source {k} sha256 {v}')
for k in sorted(M):
    assert re.fullmatch(r'N[A-Za-z]+', k), k
    out.append(f'\\newcommand{{\\{k}}}{{{M[k]}}}')
text = '\n'.join(out) + '\n'
if len(sys.argv) > 2:
    with open(sys.argv[2], 'w', encoding='utf-8', newline='\n') as fh:
        fh.write(text)
else:
    sys.stdout.write(text)
