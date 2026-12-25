"""a17_stats.py -- Amendment 17 (paper/proposals/A17_review_controls_prereg.md) sections 8-9.

All comparisons, verdicts, wording rows and the headline rule. 116 tests (60 primary, 56 secondary).
The symmetric rule (ft_stats) and the equivalence rule (d_stats.sec6_family) are imported.

Inputs (per-trace CSV: trace_set, scheme, seed, trace, value):
  Dataset/d/pertrace_d.csv, Dataset/rs/pertrace_rs.csv                (stored, trace_set D)
  Dataset/a17/pertrace_{ctrl,lqm,lqw,g2,g3}.csv                       (trace_set D, LQM, LQW, G2, G3)
usage: python a17_stats.py [--out DIR] | --selftest
"""
import argparse, csv, os, sys, tempfile
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
V17X = os.path.join(ROOT, 'Optimized', 'v17x')
DS = os.path.join(V17X, 'Dataset')
PREREG = os.path.join(ROOT, 'paper', 'proposals', 'A17_review_controls_prereg.md')
for p in (HERE, os.path.join(V17X, 'd'), os.path.join(V17X, 'rs')):
    if p not in sys.path:
        sys.path.insert(0, p)

from nr2_stats import r1, holm                                   # noqa: E402  frozen
from presub_stats import load_pertrace, get, check_pairing       # noqa: E402  frozen
import ft_stats                                                  # noqa: E402  frozen (Amendment 13)
import d_stats                                                   # noqa: E402  Amendment 15
import rs_stats                                                  # noqa: E402  Amendment 16 (paired bootstrap)

DRAWS = [1, 2, 3, 4]
SEEDS = list(range(1, 11))
NR_SEEDS = list(range(1, 6))
B = 10000
BOOT_SEED = 20261225
N_TESTS = dict(primary=60, secondary=56)

# display names used inside the wording rows
NAMES = {'OLLA-tuned': 're-tuned OLLA', 'OLLA': 'OLLA', 'Context-joint-500': 'the combined table',
         'Combined': 'the combined table', 'RF': 'corrected RL-full', 'EXF': 'corrected RL-full with exploration',
         'NR-G10': 'the NR-G10 policy'}
POINT = {'G2': 'the higher load', 'G3': 'the longer deadline'}

WORDING = {
    ('LQ-H1', 'confirmed'): "On fresh traces, fitted-Q trained on logged feedback beat re-tuned OLLA, the best calibrated rule and online RL with the same actions, for every training draw.",
    ('LQ-H1', 'partly confirmed'): "On fresh traces, fitted-Q trained on logged feedback beat [named comparators] for every training draw, but not [named comparators].",
    ('LQ-H1', 'not confirmed'): "On fresh traces, the advantage of fitted-Q over the comparators was not confirmed.",
    ('LQ-H2', 'confirmed'): "Fitted per operating point, it also beat re-tuned OLLA and the combined table at a higher load and at a longer deadline.",
    ('LQ-H2', 'partly confirmed'): "At the other operating points it beat [named comparators and points] for every training draw, but not [the rest].",
    ('LQ-H2', 'not confirmed'): "The advantage was not confirmed at the other operating points.",
    ('RF-H', 'holds'): "Retrained with the corrected trainer, RL-full still lost to every training draw of the full supervised learner.",
    ('RF-H', 'fit-dependent'): "Retrained with the corrected trainer, RL-full lost to some training draws of the full supervised learner but not all.",
    ('RF-H', 'does not replicate'): "Retrained with the corrected trainer, RL-full no longer lost to the full supervised learner; the action-set result rests on the training fault.",
    ('PA-H', 'EQUIVALENT'): "Without the payload input, the one-step value learner was equivalent to its twin within ±0.5 points for every training draw; the learner does not need the hand-built payload term.",
    ('PA-H', 'HURTS'): "Without the payload input, the one-step value learner lost to its twin for every training draw; part of the learners' advantage comes from the hand-built payload term.",
    ('PA-H', 'HELPS'): "Without the payload input, the one-step value learner beat its twin for every training draw.",
    ('PA-H', 'draw-dependent'): "Whether the payload input helped depended on the training draw; these data do not settle it.",
    ('NQ-H', 'learner wins'): "Neural networks trained on the same logs also beat RL; the advantage is not specific to gradient-boosted trees.",
    ('NQ-H', 'draw-dependent'): "Neural networks trained on the same logs did not consistently beat RL; part of the advantage may come from the tree models.",
    ('NQ-H', 'RL wins'): "RL beat neural networks trained on the same logs; the learners' advantage depends on the tree models.",
    ('RX-H', 'holds'): "Without its prior towards the base rule, and with twice the training, residual A2C still lost to every training draw of the supervised learner.",
    ('RX-H', 'partial'): "Without its prior, residual A2C lost to some training draws of the supervised learner but not all.",
    ('RX-H', 'closes'): "Without its prior towards the base rule, residual A2C no longer lost to the supervised learner; the headline ranking depends on the RL prior.",
    ('EX-H', 'holds'): "Trained online with the logs' exploration rate, residual A2C still lost to every training draw of the supervised learner.",
    ('EX-H', 'fit-dependent'): "Trained online with the logs' exploration rate, residual A2C lost to some training draws of the supervised learner but not all.",
    ('EX-H', 'does not replicate'): "Trained online with the logs' exploration rate, residual A2C no longer lost to the supervised learner; the gap depends on exploration.",
    ('AL-H', 'learner wins'): "RL's own actor, trained offline on the learners' logs, beat the same actor trained online.",
    ('AL-H', 'draw-dependent'): "RL's own actor, trained offline on the learners' logs, did not consistently beat the same actor trained online.",
    ('AL-H', 'RL wins'): "RL's own actor did worse when trained offline on the learners' logs than when trained online.",
}
# labels that share a wording row
SHARED = {('RF-H', 'reverses'): 'does not replicate', ('EX-H', 'reverses'): 'does not replicate',
          ('PA-H', 'INCONCLUSIVE'): 'draw-dependent', ('NQ-H', 'no difference'): 'draw-dependent',
          ('AL-H', 'no difference'): 'draw-dependent', ('RX-H', 'reverses'): 'closes'}


# ---------------------------------------------------------------- rules
def lq_margin_boot(lq, comp, b=None):
    """95 % interval of 100 (mean LQ / mean comparator - 1). comp 1-D: trace bootstrap; comp
    (seeds, traces): hierarchical over seeds and traces, the trace sample shared with LQ."""
    b = b or B
    rng = np.random.default_rng(BOOT_SEED)
    T = len(lq)
    out = np.empty(b)
    for b0 in range(0, b, 500):
        m = min(500, b - b0)
        ti = rng.integers(0, T, size=(m, T))
        l = lq[ti].mean(axis=1)
        if comp.ndim == 1:
            c = comp[ti].mean(axis=1)
        else:
            S = comp.shape[0]
            si = rng.integers(0, S, size=(m, S))
            c = comp[:, ti].mean(axis=2)[si, np.arange(m)[:, None]].mean(axis=1)
        out[b0:b0 + m] = 100.0 * (l / c - 1.0)
    return float(np.percentile(out, 2.5)), float(np.percentile(out, 97.5))


def lq_family(P, fam, learner, cells):
    """cells: list of (trace_set, comparator, seeds or None). Holm over all draws x cells."""
    rows, data = [], []
    for ts, comp, seeds in cells:
        C = get(P, ts, comp, seeds) if seeds else get(P, ts, comp)
        assert C is not None, f'{fam}: {comp} missing in {ts}'
        names = [f'{learner}-M1fit{k}' for k in DRAWS]
        check_pairing(P, ts, names + [comp])
        for k, n in zip(DRAWS, names):
            x = get(P, ts, n)
            c = C.mean(axis=0) if C.ndim == 2 else C
            r = r1(x, c)
            rows.append(dict(family=fam, comparison=f'{learner} vs {comp}', point=ts, comparator=comp, draw=k,
                             a_mean=float(x.mean()), b_mean=float(c.mean()), margin_pct=100.0 * (x.mean() / c.mean() - 1), p=r['p']))
            data.append((x, C))
    for r, hp, (x, C) in zip(rows, holm(np.array([r['p'] for r in rows])), data):
        lo, hi = lq_margin_boot(x, C)
        r.update(holm_p=float(hp), ci95_lo=lo, ci95_hi=hi,
                 verdict='win' if hp < 0.05 and lo > 0 else 'loss' if hp < 0.05 and hi < 0 else 'no difference')
    return rows


def lq_label(rows):
    """confirmed: every draw beats every comparator; partly: no loss and at least one comparator
    beaten by every draw; else not confirmed. Returns (label, beaten cells, other cells)."""
    cells = list(dict.fromkeys((r['point'], r['comparator']) for r in rows))
    won = [c for c in cells if all(r['verdict'] == 'win' for r in rows if (r['point'], r['comparator']) == c)]
    rest = [c for c in cells if c not in won]
    if not rest:
        return 'confirmed', won, rest
    if won and not any(r['verdict'] == 'loss' for r in rows):
        return 'partly confirmed', won, rest
    return 'not confirmed', won, rest


def rsh_label(rows):
    """RF-H, EX-H: labels of RS-H (Amendment 16 section 6)."""
    v = ft_stats.family_verdict([r['verdict'] for r in rows])
    return 'holds' if v == 'holds on fresh traces' else v


def learner_label(rows):
    """NQ-H, AL-H."""
    v = [r['verdict'] for r in rows]
    assert len(v) == 4
    if 'RL-BEATS' in v:
        return 'RL wins'
    if all(o == 'SUP-BEATS' for o in v):
        return 'learner wins'
    return 'draw-dependent' if 'SUP-BEATS' in v else 'no difference'


def rx_label(rows):
    arms = {a: [r['verdict'] for r in rows if r['comparison'].startswith(a + ' ')] for a in ('RX1', 'RX2')}
    assert all(len(v) == 4 for v in arms.values())
    if any('RL-BEATS' in v for v in arms.values()):
        return 'reverses'
    if any('SUP-BEATS' not in v for v in arms.values()):
        return 'closes'
    if all(o == 'SUP-BEATS' for v in arms.values() for o in v):
        return 'holds'
    return 'partial'


def rx_family(P):
    """RX1 and RX2 vs L0 restricted fits 1-4, symmetric rule, Holm over 8."""
    rows, data = [], []
    for arm in ('RX1', 'RX2'):
        A = get(P, 'D', arm, SEEDS)
        assert A is not None, f'RX-H: {arm} missing'
        names = [f'L0-res-M1fit{k}' for k in DRAWS]
        check_pairing(P, 'D', [arm] + names)
        a = A.mean(axis=0)
        for k, n in zip(DRAWS, names):
            x = get(P, 'D', n)
            rows.append(dict(family='RX-H', comparison=f'{arm} vs L0-res', fit=k, rl_ontime=float(a.mean()),
                             cmp_ontime=float(x.mean()), **r1(a, x)))
            data.append((A, x))
    for r, hp, (A, x) in zip(rows, holm(np.array([r['p'] for r in rows])), data):
        lo, hi, sa, ns = ft_stats.crossed_hier_boot(A, x)
        r.update(holm_p=float(hp), hier95_lo=lo, hier95_hi=hi, seeds_ahead=sa, n_seeds=ns,
                 verdict=ft_stats.classify_sym(r, hp, lo, hi))
    return rows


def rf_s1(P):
    A = get(P, 'D', 'RF', SEEDS); Bm = get(P, 'D', 'RL-full', SEEDS)
    check_pairing(P, 'D', ['RF', 'RL-full'])
    r = r1(A.mean(axis=0), Bm.mean(axis=0)); hp = float(holm(np.array([r['p']]))[0])
    lo, hi, sa, ns = rs_stats.paired_hier_boot(A, Bm)
    v = ft_stats.classify_sym(r, hp, lo, hi)
    v = {'SUP-BEATS': 'R6a-BEATS', 'RL-BEATS': 'RF-BEATS'}.get(v, v)
    return [dict(family='RF-S1', comparison='RF vs RL-full (paired by seed and trace)', fit=0, rl_ontime=float(A.mean()),
                 cmp_ontime=float(Bm.mean()), **r, holm_p=hp, hier95_lo=lo, hier95_hi=hi, seeds_ahead=sa, n_seeds=ns, verdict=v)]


def seed_mean_family(P, fam, arms, ref, b=None):
    """EX-S1, RX-S1: difference of seed means (pp), hierarchical bootstrap over seeds and traces in
    both arms (seeds of the two arms drawn independently, traces shared); p: two-sided Wilcoxon on the
    trace-level seed means; Holm over the arms."""
    b = b or B
    rows, data = [], []
    R = get(P, 'D', ref, SEEDS)
    for arm in arms:
        A = get(P, 'D', arm, SEEDS)
        assert A is not None and R is not None
        check_pairing(P, 'D', [arm, ref])
        r = r1(A.mean(axis=0), R.mean(axis=0))
        rows.append(dict(family=fam, comparison=f'{arm} vs {ref}', a_mean=float(A.mean()), b_mean=float(R.mean()),
                         mean_diff_pp=100.0 * float(A.mean() - R.mean()), p=r['p']))
        data.append(A)
    for r, hp, A in zip(rows, holm(np.array([r['p'] for r in rows])), data):
        rng = np.random.default_rng(BOOT_SEED)
        (SA, T), SR = A.shape, R.shape[0]
        out = np.empty(b)
        for b0 in range(0, b, 500):
            m = min(500, b - b0)
            ti = rng.integers(0, T, size=(m, T))
            sa = rng.integers(0, SA, size=(m, SA)); sr = rng.integers(0, SR, size=(m, SR))
            ma = A[:, ti].mean(axis=2)[sa, np.arange(m)[:, None]].mean(axis=1)
            mr = R[:, ti].mean(axis=2)[sr, np.arange(m)[:, None]].mean(axis=1)
            out[b0:b0 + m] = 100.0 * (ma - mr)
        lo, hi = float(np.percentile(out, 2.5)), float(np.percentile(out, 97.5))
        r.update(holm_p=float(hp), ci95_lo_pp=lo, ci95_hi_pp=hi,
                 verdict='higher' if hp < 0.05 and lo > 0 else 'lower' if hp < 0.05 and hi < 0 else 'no difference')
    return rows


# ---------------------------------------------------------------- wording
def name_list(cells, points):
    out = [NAMES.get(c, c) + (f' at {POINT[ts]}' if points else '') for ts, c in cells]
    return out[0] if len(out) == 1 else ', '.join(out[:-1]) + ' and ' + out[-1]


def wording(fam, label, won=None, rest=None):
    text = WORDING[(fam, SHARED.get((fam, label), label))]
    if label == 'partly confirmed':
        if fam == 'LQ-H1':
            text = text.replace('[named comparators]', name_list(won, False), 1).replace('[named comparators]', name_list(rest, False), 1)
        else:
            text = text.replace('[named comparators and points]', name_list(won, True)).replace('[the rest]', name_list(rest, True))
    return text


def headline(v, rest_h1):
    lines = []
    if v['LQ-H1'] == 'confirmed':
        lines.append('Title and abstract may present the log-trained learner as the winning method.')
    elif v['LQ-H1'] == 'partly confirmed':
        lines.append('The abstract names the comparators not beaten: ' + name_list(rest_h1, False) + '.')
    else:
        lines.append('Keep the comparator-ladder framing of revision 2.')
    lines.append('"Best" means best among the tested schemes (DELUXE, SALAD and most published OLLA variants are not run).')
    if v['AL-H'] == 'learner wins' and v['EX-H'] == 'holds' and v['RX-H'] == 'holds':
        lines.append('The paper may name logged, offline training as the cause of the gap.')
    else:
        lines.append('The cause of the gap stays open.')
    weak = [f for f in ('RF-H', 'EX-H', 'RX-H') if v[f] != 'holds'] + ([] if v['NQ-H'] == 'learner wins' else ['NQ-H'])
    if weak:
        lines.append('The abstract and the conclusion must state the outcome of ' + ', '.join(weak) + '; no sentence may claim more than its row.')
    return lines


# ---------------------------------------------------------------- run
def analyse(P):
    rows, v, extra = {}, {}, {}
    main_cells = [('LQM', 'OLLA-tuned', None), ('LQM', 'Context-joint-500', None), ('LQM', 'RF', SEEDS), ('LQM', 'EXF', SEEDS)]
    op_cells = [(ts, c, None) for ts in ('G2', 'G3') for c in ('OLLA-tuned', 'Combined')]
    rows['LQ-H1'] = lq_family(P, 'LQ-H1', 'LQ', main_cells)
    rows['LQ-H2'] = lq_family(P, 'LQ-H2', 'LQ', op_cells)
    rows['LQ-S1'] = lq_family(P, 'LQ-S1', 'L1-full', main_cells)
    rows['LQ-S2'] = lq_family(P, 'LQ-S2', 'LQ', [(ts, 'NR-G10', NR_SEEDS) for ts in ('G2', 'G3')])
    rows['LQ-W'] = lq_family(P, 'LQ-W', 'LQ', [('LQW', 'OLLA', None), ('LQW', 'OLLA-tuned', None)])
    for f in ('LQ-H1', 'LQ-H2', 'LQ-S1', 'LQ-S2', 'LQ-W'):
        v[f], won, rest = lq_label(rows[f])
        extra[f] = (won, rest)
    fit = lambda rl, sup, f: ft_stats.eval_fit_family(P, 'D', rl, sup, f)
    rows['RF-H'] = fit('RF', 'L0-full', 'RF-H')
    rows['RF-S1'] = rf_s1(P)
    rows['PA-H'] = d_stats.sec6_family(P, 'L1np-res', 'L1-res', 'PA-H')
    rows['PA-S1'] = fit('NR2-fix', 'L1np-res', 'PA-S1')
    rows['PA-S2'] = d_stats.sec6_family(P, 'L1np-full', 'L1-full', 'PA-S2')
    rows['NQ-H'] = fit('NR2-fix', 'N1-res', 'NQ-H')
    rows['NQ-S1'] = d_stats.sec6_family(P, 'N1-res', 'L1-res', 'NQ-S1')
    rows['NQ-S2'] = fit('NR2-fix', 'N2-res', 'NQ-S2')
    rows['RX-H'] = rx_family(P)
    rows['EX-H'] = fit('EX', 'L0-res', 'EX-H')
    rows['EX-S1'] = seed_mean_family(P, 'EX-S1', ['EX'], 'NR2-fix')
    rows['AL-H'] = fit('NR2-fix', 'AL-res', 'AL-H')
    rows['AL-S1'] = d_stats.sec6_family(P, 'AL-res', 'L0-res', 'AL-S1')
    rows['RX-S1'] = seed_mean_family(P, 'RX-S1', ['RX1', 'RX2'], 'NR2-fix')
    v['RF-H'] = rsh_label(rows['RF-H']); v['EX-H'] = rsh_label(rows['EX-H'])
    v['PA-H'] = d_stats.family(rows['PA-H'])
    for f in ('PA-S2', 'NQ-S1', 'AL-S1'):
        v[f] = d_stats.family(rows[f])
    v['NQ-H'] = learner_label(rows['NQ-H']); v['AL-H'] = learner_label(rows['AL-H'])
    for f in ('PA-S1', 'NQ-S2'):
        v[f] = learner_label(rows[f])
    v['RX-H'] = rx_label(rows['RX-H'])
    for f in ('RF-S1', 'EX-S1'):
        v[f] = rows[f][0]['verdict']
    v['RX-S1'] = ' / '.join(r['verdict'] for r in rows['RX-S1'])
    primary = ['LQ-H1', 'LQ-H2', 'RF-H', 'PA-H', 'NQ-H', 'RX-H', 'EX-H', 'AL-H']
    n = dict(primary=sum(len(rows[f]) for f in primary), secondary=sum(len(rows[f]) for f in rows if f not in primary))
    assert n == N_TESTS, f'test count {n} != {N_TESTS}'
    words = {f: wording(f, v[f], *extra.get(f, ())) for f in primary}
    return rows, v, words, headline(v, extra['LQ-H1'][1])


def write_out(out, rows, v, words, head):
    os.makedirs(out, exist_ok=True)
    allrows = [r for f in rows for r in rows[f]]
    keys = list(dict.fromkeys(k for r in allrows for k in r))
    with open(os.path.join(out, 'a17_results.csv'), 'w', newline='') as fh:
        w = csv.DictWriter(fh, fieldnames=keys); w.writeheader(); w.writerows(allrows)
    lines = [f'{f}: {v[f]}' for f in rows] + ['', 'Wording (section 9):'] + [f'  {f}: {words[f]}' for f in words] \
            + ['', 'Headline rule:'] + ['  ' + h for h in head]
    open(os.path.join(out, 'a17_summary.txt'), 'w', encoding='utf-8').write('\n'.join(lines) + '\n')


def load_all(paths):
    P = {}
    for f in paths:
        for k, val in load_pertrace(f).items():
            assert k not in P, f'{k} appears in two files'
            P[k] = val
    return P


# ---------------------------------------------------------------- self-test (synthetic data only)
NEEDED = {'LQ-H1': {'confirmed', 'partly confirmed', 'not confirmed'}, 'LQ-H2': {'confirmed', 'partly confirmed', 'not confirmed'},
          'RF-H': {'holds', 'fit-dependent', 'does not replicate', 'reverses'},
          'EX-H': {'holds', 'fit-dependent', 'does not replicate', 'reverses'},
          'PA-H': {'EQUIVALENT', 'HELPS', 'HURTS', 'INCONCLUSIVE', 'draw-dependent'},
          'NQ-H': {'learner wins', 'draw-dependent', 'no difference', 'RL wins'},
          'AL-H': {'learner wins', 'draw-dependent', 'no difference', 'RL wins'},
          'RX-H': {'holds', 'partial', 'closes', 'reverses'}}


def synthetic(path, sc, T=200):
    """One scenario. Every scheme = common trace effect + shift + small noise; sc gives the shifts
    (levels relative to the base) of the compared schemes, per draw where they are learners."""
    rng = np.random.default_rng(11)
    base = rng.uniform(0.4, 0.8, T)
    rows = []

    def add(ts, name, seed, shift, sd):
        x = base + shift + rng.normal(0, sd, T) if np.isscalar(sd) else base + shift + sd
        rows.extend([ts, name, seed, t + 1, x[t]] for t in range(T))

    def seeded(ts, name, shift, n=10):
        for s in range(1, n + 1):
            add(ts, name, s, shift, 0.002)

    def draws(ts, name, shifts, sd=0.002):
        for k in DRAWS:
            add(ts, f'{name}-M1fit{k}', 0, shifts[k - 1], sd)

    zero = [0.0] * 4
    draws('LQM', 'LQ', zero); draws('LQM', 'L1-full', zero); draws('LQW', 'LQ', zero)
    add('LQM', 'OLLA-tuned', 0, sc['h1'][0], 0.002); add('LQM', 'Context-joint-500', 0, sc['h1'][1], 0.002)
    seeded('LQM', 'RF', sc['h1'][2]); seeded('LQM', 'EXF', sc['h1'][3])
    add('LQW', 'OLLA', 0, -0.03, 0.002); add('LQW', 'OLLA-tuned', 0, -0.03, 0.002)
    for i, ts in enumerate(('G2', 'G3')):
        draws(ts, 'LQ', zero)
        add(ts, 'OLLA-tuned', 0, sc['h2'][2 * i], 0.002); add(ts, 'Combined', 0, sc['h2'][2 * i + 1], 0.002)
        seeded(ts, 'NR-G10', -0.03, 5)
    draws('D', 'L0-res', zero); draws('D', 'L0-full', zero); draws('D', 'L1-res', zero); draws('D', 'L1-full', zero)
    seeded('D', 'NR2-fix', -0.03); seeded('D', 'RL-full', -0.03)
    seeded('D', 'RF', sc['rf']); seeded('D', 'EX', sc['ex']); seeded('D', 'RX1', sc['rx'][0]); seeded('D', 'RX2', sc['rx'][1])
    if sc.get('pa') == 'noisy':     # mean difference near 0.5 pp with large spread: INCONCLUSIVE in every draw
        for k in DRAWS:
            z = rng.normal(0, 0.05, T); z -= z.mean()
            add('D', f'L1np-res-M1fit{k}', 0, 0.005, z)
    else:
        draws('D', 'L1np-res', sc['pa'])
    draws('D', 'L1np-full', zero)
    for name, key in (('N1-res', 'nq'), ('AL-res', 'al')):
        draws('D', name, [-0.03 + d for d in sc[key]])
    draws('D', 'N2-res', zero)
    with open(path, 'w', newline='') as fh:
        w = csv.writer(fh); w.writerow(['trace_set', 'scheme', 'seed', 'trace', 'value']); w.writerows(rows)


def selftest():
    global B
    B = 1000
    ft_stats.crossed_hier_boot.__defaults__ = (B, ft_stats.BOOT_SEED)
    rs_stats.paired_hier_boot.__defaults__ = (B, rs_stats.BOOT_SEED)
    spec = open(PREREG, encoding='utf-8').read()
    for key, text in WORDING.items():
        assert f'"{text}"' in spec, f'wording row {key} is not the amendment text'
    win, lose, tie = [-0.03] * 4, [0.03] * 4, [0.0] * 4
    # shifts are relative to the learners' level; comparators below it (-0.03) are beaten
    S = [dict(h1=win, h2=win, rf=-0.03, ex=-0.03, rx=[-0.03, -0.03], pa=tie, nq=[.03] * 4, al=[.03] * 4),
         dict(h1=[-.03, -.03, 0, 0], h2=[-.03, -.03, 0, 0], rf=0.0, ex=0.0, rx=[0.0, -0.03], pa=[.02] * 4, nq=[0.0] * 4, al=[0.0] * 4),
         dict(h1=lose, h2=lose, rf=0.03, ex=0.03, rx=[0.03, -0.03], pa=[-.02] * 4, nq=[-.03] * 4, al=[-.03] * 4),
         dict(h1=tie, h2=tie, rf='mixed', ex='mixed', rx='mixed', pa='noisy', nq=[.03, .03, 0, 0], al=[.03, .03, 0, 0]),
         dict(h1=win, h2=win, rf=-0.03, ex=-0.03, rx=[-0.03, -0.03], pa=[0.02, 0, 0, 0], nq=[.03] * 4, al=[.03] * 4)]
    seen = {f: set() for f in NEEDED}
    with tempfile.TemporaryDirectory() as td:
        for i, sc in enumerate(S):
            f = os.path.join(td, f's{i}.csv')
            mixed = sc['rf'] == 'mixed'
            if mixed:       # RL between the fits: two fits above, two level with RL
                sc = dict(sc, rf=0.0, ex=0.0, rx=[0.0, 0.0])
            synthetic(f, sc)
            if mixed:
                lines = open(f).read().splitlines()
                out = [lines[0]]
                for ln in lines[1:]:
                    ts, name, seed, t, val = ln.split(',')
                    if ts == 'D' and name in ('L0-res-M1fit1', 'L0-res-M1fit2', 'L0-full-M1fit1', 'L0-full-M1fit2'):
                        val = repr(float(val) + 0.03)
                    out.append(','.join((ts, name, seed, t, val)))
                open(f, 'w').write('\n'.join(out) + '\n')
            rows, v, words, head = analyse(load_all([f]))
            write_out(os.path.join(td, f'o{i}'), rows, v, words, head)
            for fam in NEEDED:
                seen[fam].add(v[fam])
            assert not any('[' in w for w in words.values()), words
            print(f'scenario {i}: ' + ', '.join(f'{fam}={v[fam]}' for fam in NEEDED))
    missing = {f: NEEDED[f] - seen[f] for f in NEEDED if NEEDED[f] - seen[f]}
    assert not missing, f'labels never triggered: {missing}'
    print(f'a17_stats selftest PASS: every verdict label of the 8 primary families triggered; '
          f'{N_TESTS["primary"]} primary + {N_TESTS["secondary"]} secondary = {sum(N_TESTS.values())} tests; '
          f'{len(WORDING)} wording rows match the amendment text')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default=os.path.join(DS, 'a17'))
    ap.add_argument('--selftest', action='store_true')
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    files = [os.path.join(DS, 'd', 'pertrace_d.csv'), os.path.join(DS, 'rs', 'pertrace_rs.csv')] \
        + [os.path.join(DS, 'a17', f'pertrace_{t}.csv') for t in ('ctrl', 'lqm', 'lqw', 'g2', 'g3')]
    write_out(a.out, *analyse(load_all(files)))
    print(open(os.path.join(a.out, 'a17_summary.txt'), encoding='utf-8').read())


if __name__ == '__main__':
    main()
