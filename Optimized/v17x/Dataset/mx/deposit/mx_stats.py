"""mx_stats.py -- MX (paper/proposals/MX_mixed_sizes_plan.md): the 130 tests, labels, sentences, the title rule,
the descriptive tables and the cases. Nothing here is tuned.

The test of one comparison is that of a17_stats (paired Wilcoxon r1, Holm within a family, 95 % bootstrap
interval lq_margin_boot), imported unchanged. The one difference from a17_stats.lq_family: where both sides
have four versions, version k is compared with version k.

usage: python mx_stats.py [--out DIR] | --selftest        (inputs: Optimized/v17x/Dataset/mx)
"""
import argparse, csv, hashlib, json, os, sys, tempfile
import numpy as np
from scipy import stats

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import a17_stats as A                                                 # noqa: E402

ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
DS = os.path.join(ROOT, 'Optimized', 'v17x', 'Dataset', 'mx')
PLAN = 'paper/proposals/MX_mixed_sizes_plan.md'
DRAWS = [1, 2, 3, 4]
SEEDS = list(range(1, 11))
BANKS = ('MX', 'MXU', 'B')
MARGIN_PP = 0.5
N_TESTS = {'MX-1': 16, 'MX-2': 32, 'MX-U': 16, 'FR-1': 24, 'FR-2': 2, 'SC': 24, 'OL': 16}


def v(stem):
    """a side with four versions"""
    return lambda k: f'{stem}-M1fit{k}'


def one(name):
    """a side with one version"""
    return lambda k: name


def lq(suffix=''):
    return lambda k: f'LQ-M1fit{k}{suffix}'


# (key, bank, first side, second side, versions, equivalence reported, name of the second side in a sentence)
def cells():
    c = {f: [] for f in N_TESTS}

    def add(fam, key, bank, a, b, draws=DRAWS, eq=False, name=None, seeds=False):
        c[fam].append(dict(key=key, bank=bank, a=a, b=b, draws=draws, eq=eq, name=name, seeds=seeds))

    for fam, bank in (('MX-1', 'MX'), ('MX-U', 'MXU')):
        add(fam, 'a', bank, v('Size-table'), v('CQI-table'), name='the CQI-table')
        add(fam, 'b', bank, v('LQ-fullsize'), v('LQ-nosize'), name='the learner without the packet size')
        add(fam, 'c', bank, v('LQ-all'), v('Fit-table'), eq=True, name='the Fit-table')
        add(fam, 'd', bank, v('LQ-nosize'), v('CQI-table'), eq=True, name='the CQI-table')
    add('MX-2', 'e', 'MX', v('Fit-table'), v('Size-table'), name='the rules')
    add('MX-2', 'f', 'MX', v('LQ-all'), v('LQ-fullsize'), name='the learners')
    add('MX-2', 'g', 'MX', v('Fit-table'), v('CQI-table'))
    add('MX-2', 'h', 'MX', v('LQ-all'), v('LQ-nosize'))
    for r in ('Fit-rule', 'Size-table', 'Calibrated-table', 'Fixed'):
        add('MX-2', r, 'MX', v('LQ-all'), v(r) if r == 'Size-table' else one(r))
    for comp, eq, name in (('Fit-rule-ACK', True, 'the Fit-rule'), ('Fit-table-ACK', True, 'the Fit-table'),
                           ('CQI-table', True, 'the CQI-table'), ('Nominal-table-ACK', True, 'the Nominal-table'),
                           ('Context-joint-500', False, 'the combined table'),
                           ('OLLA-wide', False, 're-tuned OLLA with the wider grid')):
        add('FR-1', comp, 'B', lq(), one(comp), eq=eq, name=name)
    add('FR-2', 'CQI-table vs Context-joint-500', 'B', one('CQI-table'), one('Context-joint-500'), draws=[1])
    add('FR-2', 'Fit-table vs CQI-table', 'B', one('Fit-table-ACK'), one('CQI-table'), draws=[1])
    for s in ('C1', 'C2'):
        for comp in ('Fit-rule-ACK', 'CQI-table', 'Context-joint-500'):
            add('SC', f'{s} {comp}', 'B', lq(f'@{s}'), one(f'{comp}@{s}'))
    for arm in ('Refit-500', 'Refit-3000'):
        add('OL', f'{arm} vs LQ', 'B', v(arm), lq())
        add('OL', f'{arm} vs EXF', 'B', v(arm), one('EXF'), seeds=True)
    return c


# ---------------------------------------------------------------- data
def sha(path):
    return hashlib.sha256(open(path, 'rb').read()).hexdigest()


def check_hashes(ds):
    for bank in BANKS:
        lst = os.path.join(ds, f'mx_{bank}.sha256')
        lines = [ln for ln in open(lst).read().split('\n') if ln.strip()]
        assert len(lines) == 4, f'{lst}: expected 4 files'
        for ln in lines:
            h, name = ln.split(None, 1)
            name = os.path.basename(name.lstrip('*').strip().replace('\\', '/'))
            assert sha(os.path.join(ds, name)) == h, f'{name} does not match its hash'


def load_means(path):
    """{(bank, scheme, seed): array over traces 1..n}"""
    raw = {}
    with open(path, newline='') as fh:
        for r in csv.DictReader(fh):
            raw.setdefault((r['trace_set'], r['scheme'], int(r['seed'])), {})[int(r['trace'])] = float(r['value'])
    out = {}
    for key, d in raw.items():
        assert sorted(d) == list(range(1, len(d) + 1)), f'{key}: traces missing'
        out[key] = np.array([d[j] for j in range(1, len(d) + 1)])
    return out


def load(ds):
    P = {}
    for stem in ('orig', 'arr'):
        P[stem] = {}
        for bank in BANKS:
            P[stem].update(load_means(os.path.join(ds, f'pertrace_{stem}_{bank}.csv')))
    return P


def arr(P, bank, name, seeds=False):
    if seeds:
        return np.vstack([P[(bank, name, s)] for s in SEEDS])
    return P[(bank, name, 0)]


# ---------------------------------------------------------------- tests
def family(P, fam, spec):
    rows, data = [], []
    for c in spec:
        for k in c['draws']:
            a = arr(P, c['bank'], c['a'](k))
            B = arr(P, c['bank'], c['b'](k), c['seeds'])
            b = B.mean(axis=0) if B.ndim == 2 else B
            assert a.shape == b.shape, f'{fam} {c["key"]}: sides differ in length'
            rows.append(dict(family=fam, key=c['key'], bank=c['bank'], first=c['a'](k), second=c['b'](k), draw=k,
                             a_mean=float(a.mean()), b_mean=float(b.mean()),
                             margin_pct=float(100.0 * (a.mean() / b.mean() - 1)),
                             diff_pp=float(100.0 * (a - b).mean()), p=float(A.r1(a, b)['p']),
                             traces_won=int(np.sum(a > b)), traces_lost=int(np.sum(a < b)), traces=len(a)))
            data.append((a, B, b, c))
    assert len(rows) == N_TESTS[fam], f'{fam}: {len(rows)} tests, planned {N_TESTS[fam]}'
    for r, hp, (a, B, b, c) in zip(rows, A.holm(np.array([r['p'] for r in rows])), data):
        lo, hi = A.lq_margin_boot(a, B)
        r.update(holm_p=float(hp), ci95_lo=lo, ci95_hi=hi,
                 verdict='win' if hp < 0.05 and lo > 0 else 'loss' if hp < 0.05 and hi < 0 else 'no difference')
        if c['eq']:
            d = 100.0 * (a - b)
            q = stats.t.ppf(0.95, len(d) - 1) * d.std(ddof=1) / np.sqrt(len(d))
            r.update(ci90_lo_pp=float(d.mean() - q), ci90_hi_pp=float(d.mean() + q),
                     equivalent=bool(d.mean() - q >= -MARGIN_PP and d.mean() + q <= MARGIN_PP))
    return rows


def label(rows):
    w = [r['verdict'] for r in rows]
    if all(x == 'win' for x in w):
        return 'ahead'
    if all(x == 'loss' for x in w):
        return 'behind'
    return 'not settled'


def counts(rows):
    w = [r['verdict'] for r in rows]
    return w.count('win'), w.count('loss'), w.count('no difference')


def rule_sentence(lab, name):
    return {'ahead': f'The learner delivered more packets on time than {name}.',
            'behind': f'{name[0].upper() + name[1:]} delivered more packets on time than the learner.',
            'not settled': f'The learner had no consistent lead over {name}.'}[lab]


def ab_sentence(a, b):
    if a == 'ahead' and b == 'ahead':
        return 'With packets of mixed sizes, knowing the packet size helped both the rules and the learners.'
    if a == 'ahead':
        return f'With packets of mixed sizes, knowing the packet size helped the rules; for the learners, the effect was {b}.'
    if b == 'ahead':
        return f'With packets of mixed sizes, knowing the packet size helped the learners; for the rules, the effect was {a}.'
    return 'With packets of mixed sizes, knowing the packet size had no consistent advantage.'


def unsent_sentence(lab, who):
    return {'ahead': f'Knowing how much of the packet was still unsent helped {who} further.',
            'behind': f'Knowing how much of the packet was still unsent did not help {who}; it cost on-time packets.',
            'not settled': f'Knowing how much of the packet was still unsent had no consistent effect on {who}.'}[lab]


BOTH = 'measures the full size and the unsent rest together'
EQUIV = 'The two were equivalent within half a percentage point.'
OL_YES = ('A learner of the same kind as the offline learner, trained on its own operation, beat the actor-critic; '
          'the gap is not a matter of learning from logs.')
OL_NO = 'The refit learner had no consistent lead over the actor-critic.'


def analyse(P):
    """P: means of the original on-time ratio. Returns (rows, labels, lines)."""
    spec = cells()
    assert sum(N_TESTS.values()) == 130
    rows, labels, lines = [], {}, []
    for fam, cs in spec.items():
        R = family(P, fam, cs)
        rows += R
        for c in cs:
            mine = [r for r in R if r['key'] == c['key']]
            lab = label(mine)
            labels[(fam, c['key'])] = lab
            w, l, n = counts(mine)
            eq = c['eq'] and all(r['equivalent'] for r in mine)
            lines.append(f"{fam} | {c['key']} | {mine[0]['first']} against {mine[0]['second']}: {lab} "
                         f"({w} wins, {l} losses, {n} undecided)" + ('; equivalent within 0.5 points' if eq else ''))
            if (fam in ('MX-1', 'MX-U') and c['key'] in 'cd') or fam == 'FR-1':
                lines.append(f'    "{rule_sentence(lab, c["name"])}"' + (f' "{EQUIV}"' if eq else ''))
            if fam == 'MX-2' and c['key'] in ('e', 'f'):
                lines.append(f'    "{unsent_sentence(lab, c["name"])}"')
            if fam == 'MX-2' and c['key'] in ('g', 'h'):
                lines.append(f'    ({BOTH})')
            if fam == 'OL' and c['key'] == 'Refit-3000 vs EXF':
                lines.append(f'    "{OL_YES if lab == "ahead" else OL_NO}"')
        if fam in ('MX-1', 'MX-U'):
            s = ab_sentence(labels[(fam, 'a')], labels[(fam, 'b')])
            labels[(fam, 'ab')] = s
            lines.append(f'{fam} | (a) and (b): "{s}"')
    title = labels[('MX-1', 'a')] == 'ahead' and labels[('MX-1', 'b')] == 'ahead'
    labels['title'] = title
    lines.append(f"Title: the words \"the role of the packet size\" {'stay' if title else 'do not stay'} in the title.")
    assert len(rows) == 130
    return rows, labels, lines


# ---------------------------------------------------------------- descriptive
def versions_boot(P, bank, a, b):
    """95 % interval of 100 (mean first / mean second - 1), resampling traces and the four versions together"""
    X = np.vstack([arr(P, bank, a(k)) for k in DRAWS])
    Y = np.vstack([arr(P, bank, b(k)) for k in DRAWS])
    rng = np.random.default_rng(A.BOOT_SEED)
    T, out = X.shape[1], np.empty(A.B)
    for b0 in range(0, A.B, 500):
        m = min(500, A.B - b0)
        ti = rng.integers(0, T, size=(m, T))
        vi = rng.integers(0, 4, size=(m, 4))
        row = np.arange(m)[:, None]
        x = X[:, ti].mean(axis=2)[vi, row].mean(axis=1)
        y = Y[:, ti].mean(axis=2)[vi, row].mean(axis=1)
        out[b0:b0 + m] = 100.0 * (x / y - 1.0)
    return float(np.percentile(out, 2.5)), float(np.percentile(out, 97.5))


def descriptive(ds, Pall):
    P, Q = Pall['orig'], Pall['arr']
    lines = ['', 'Descriptive, no test', '', 'Means, % (original on-time ratio | count on arrival):']
    for bank in BANKS:
        names = list(dict.fromkeys(k[1] for k in P if k[0] == bank))
        for n in names:
            x = np.mean([P[k].mean() for k in P if k[:2] == (bank, n)])
            y = np.mean([Q[k].mean() for k in Q if k[:2] == (bank, n)])
            lines.append(f'{bank} | {n} | {100 * x:.2f} | {100 * y:.2f}')
    lines += ['', 'Interval of (a) to (h) resampling traces and versions together (margin, %):']
    for fam, keys in (('MX-1', 'abcd'), ('MX-2', 'efgh'), ('MX-U', 'abcd')):
        for c in [c for c in cells()[fam] if len(c['key']) == 1 and c['key'] in keys]:
            lo, hi = versions_boot(P, c['bank'], c['a'], c['b'])
            lines.append(f"{fam} | {c['key']} | {lo:+.2f} to {hi:+.2f}")
    lines += ['', 'Goodput (Mbit/s), first-transmission error, weakest user (% on arrival):']
    for bank in BANKS:
        acc = {}
        with open(os.path.join(ds, f'pertrace_side_{bank}.csv'), newline='') as fh:
            for r in csv.DictReader(fh):
                acc.setdefault(r['scheme'], []).append((float(r['goodput']), float(r['bler1']), float(r['worst_rx'])))
        for n, x in acc.items():
            g, b, w = np.nanmean(np.array(x), axis=0)
            lines.append(f'{bank} | {n} | {g:.3f} | {b:.4f} | {100 * w:.2f}')
    lines += ['', 'On-time ratio by packet size, %, common packet set (at the ACK | on arrival):']
    for bank in ('MX', 'MXU'):
        acc = {}
        with open(os.path.join(ds, f'pertrace_bysize_{bank}.csv'), newline='') as fh:
            for r in csv.DictReader(fh):
                s = acc.setdefault((r['scheme'], int(r['size'])), np.zeros(3))
                s += (int(r['packets']), int(r['ontime_ack']), int(r['ontime_arr']))
        for (n, z), (p, a, c) in acc.items():
            lines.append(f'{bank} | {n} | {z} bits | {100 * a / p:.2f} | {100 * c / p:.2f} | {int(p)} packets')
    lines += ['', 'Learning curve of the refit learner, ten validation traces, % (run: rounds 1..30):']
    for k in DRAWS:
        f = os.path.join(ds, 'refit', f'curve_run{k}.csv')
        if os.path.exists(f):
            with open(f, newline='') as fh:
                lines.append(f'run {k}: ' + ' '.join(f"{100 * float(r['value']):.2f}" for r in csv.DictReader(fh)))
    f = os.path.join(ds, 'mx_rules.json')
    if os.path.exists(f):
        lines += ['', 'Frozen settings (calibration score, how the search ended, setting):']
        for r in json.load(open(f)):
            lines.append(f"{r['job']} | {100 * r['score']:.3f} | {r['ended']} | {json.dumps(r['x'])}")
    return lines


def cases_rows(source='Optimized/v17x/Dataset/mx/mx_results.csv'):
    desc = {'MX-1': 'Mixed packet sizes, primary: rules and learners with and without the packet size',
            'MX-2': 'Mixed packet sizes: further rules', 'MX-U': 'Packet sizes no controller has seen',
            'FR-1': 'Original scenario, new traces: the learner against rules', 'FR-2': 'Original scenario, new traces: rules',
            'SC': 'Two scheduler checks', 'OL': 'The refit learner, collecting its own data'}
    spec = cells()
    return [dict(stage=f, description=desc[f], cases=len(spec[f]), rows=N_TESTS[f], tests=N_TESTS[f],
                 prereg=PLAN, source=source) for f in N_TESTS]


def write(path, rows):
    keys = list(dict.fromkeys(k for r in rows for k in r))
    with open(path, 'w', newline='') as fh:
        w = csv.DictWriter(fh, fieldnames=keys)
        w.writeheader()
        w.writerows(rows)


# ---------------------------------------------------------------- self-test
def synthetic(shift, T=120, seed=1):
    """means of every scheme around a common trace effect; shift: {(bank, stem): offset}"""
    rng = np.random.default_rng(seed)
    base = rng.uniform(0.5, 0.8, size=T)
    names = {'MX': {s for c in cells()['MX-1'] + cells()['MX-2'] for f in (c['a'], c['b']) for s in map(f, DRAWS)},
             'MXU': {s for c in cells()['MX-U'] for f in (c['a'], c['b']) for s in map(f, DRAWS)},
             'B': {s for fam in ('FR-1', 'FR-2', 'SC', 'OL') for c in cells()[fam] for f in (c['a'], c['b'])
                   for s in map(f, DRAWS)}}
    P = {}
    for bank, ns in names.items():
        for n in sorted(ns):
            stem = n.split('-M1fit')[0] + (n[n.index('@'):] if '@' in n and '-M1fit' in n else '')
            for s in (SEEDS if n == 'EXF' else [0]):
                P[(bank, n, s)] = base + shift.get((bank, stem), 0.0) + rng.normal(0, 0.002, size=T)
    return P


def selftest():
    A.B = 300
    seen_labels, seen_ab, seen_unsent = set(), set(), set()
    eq_seen = False
    cases = {
        'all equal': {},
        'both ahead': {('MX', 'Size-table'): 0.02, ('MX', 'LQ-fullsize'): 0.02, ('MX', 'Fit-table'): 0.04,
                       ('MX', 'LQ-all'): 0.04, ('B', 'Refit-3000'): 0.02, ('MXU', 'LQ-all'): -0.02},
        'rules only': {('MX', 'Size-table'): 0.02, ('MX', 'LQ-fullsize'): -0.02, ('MX', 'LQ-all'): -0.04, ('B', 'LQ'): 0.02},
        'learners only': {('MX', 'LQ-fullsize'): 0.02, ('MX', 'LQ-all'): 0.02, ('B', 'LQ'): -0.02},
    }
    for name, shift in cases.items():
        P = synthetic(shift)
        rows, labels, lines = analyse(P)
        assert len(rows) == 130 and all(sum(r['family'] == f for r in rows) == n for f, n in N_TESTS.items())
        seen_unsent |= {ln.strip() for ln in lines if 'still unsent' in ln}
        seen_labels |= {v_ for k, v_ in labels.items() if k != 'title' and k[1] != 'ab'}
        seen_ab.add(labels[('MX-1', 'ab')])
        eq_seen |= any('equivalent within' in ln for ln in lines)
        if name == 'both ahead':
            assert labels['title'] and any(OL_YES in ln for ln in lines)
        else:
            assert not labels['title'] and any(OL_NO in ln for ln in lines)
        # against one fixed comparator the test equals a17_stats.lq_family
        Pq = {('B', n, 0): P[('B', n, 0)] for n in [f'LQ-M1fit{k}' for k in DRAWS] + ['OLLA-wide']}
        tmp = os.path.join(tempfile.mkdtemp(), 'p.csv')
        with open(tmp, 'w', newline='') as fh:
            fh.write('trace_set,scheme,seed,trace,value\n')
            for (ts, n, s), x in Pq.items():
                for j, val in enumerate(x, 1):
                    fh.write(f'{ts},{n},{s},{j},{val:.17g}\n')
        ref = A.lq_family(A.load_pertrace(tmp), 'x', 'LQ', [('B', 'OLLA-wide', None)])
        mine = family({**P}, 'FR-1', cells()['FR-1'])
        mine = [r for r in mine if r['key'] == 'OLLA-wide']
        for a, b in zip(ref, mine):
            assert a['p'] == b['p'] and a['ci95_lo'] == b['ci95_lo'] and a['ci95_hi'] == b['ci95_hi']
    assert seen_labels == {'ahead', 'behind', 'not settled'}, seen_labels
    assert len(seen_ab) == 4, seen_ab
    assert eq_seen
    assert len(seen_unsent) == 6, seen_unsent
    for lab in ('ahead', 'behind', 'not settled'):
        assert rule_sentence(lab, 'the Fit-table')
    assert len(cases_rows()) == 7 and sum(r['tests'] for r in cases_rows()) == 130
    print('mx_stats self-test PASS: 130 tests in 7 families; every label, all four (a)/(b) sentences, all six '
          'unsent-rest sentences, both title outcomes, both refit sentences and the equivalence sentence reached')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default=DS)
    ap.add_argument('--selftest', action='store_true')
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    check_hashes(DS)
    Pall = load(DS)
    rows, labels, lines = analyse(Pall['orig'])
    lines += descriptive(DS, Pall)
    write(os.path.join(a.out, 'mx_results.csv'), rows)
    write(os.path.join(a.out, 'mx_cases.csv'), cases_rows())
    with open(os.path.join(a.out, 'mx_summary.txt'), 'w', encoding='utf-8', newline='\n') as fh:
        fh.write('\n'.join(lines) + '\n')
    print('\n'.join(lines))


if __name__ == '__main__':
    main()
