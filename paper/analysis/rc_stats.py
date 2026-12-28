"""rc_stats.py -- receiver-side counting check (paper/proposals/RC_receiver_count_plan.md).

The test of the main claim, unchanged (a17_stats.lq_family: Wilcoxon on paired traces, Holm within a
family, 95 % bootstrap of the relative margin, hierarchical for RF and EXF), on the RX ratio.
An extra check outside the deposited plan: it cannot confirm the main claim or replace a frozen result.

usage: python rc_stats.py [--out DIR] | --selftest
"""
import argparse, csv, hashlib, os, re, sys, tempfile
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import a17_stats as A                                            # noqa: E402  frozen

DS = os.path.join(A.DS, 'rc')
NAMES = {'OLLA-tuned': 're-tuned OLLA', 'Context-joint-500': 'the combined table', 'Combined': 'the combined table',
         'RF': 'online RL with the same actions', 'EXF': 'online RL with more exploration',
         'Fixed-RX': 'the re-searched fixed offset', 'OLLA-RX': 'the re-searched OLLA', 'Table-RX': 'the re-searched table'}
POINT = {'G2': ' at the higher load', 'G3': ' at the longer deadline', 'LQM': ''}
SENTENCE = {
    'holds': 'The offline learner also led when a packet counted as soon as it reached the user.',
    'partly': 'When a packet counted as soon as it reached the user, the offline learner led against [named] but not against [named].',
    'does not hold': 'The advantage of the offline learner depended on counting packets at the ACK.'}


def families(table_included):
    rules = [('LQM', c, None) for c in ('Fixed-RX', 'OLLA-RX') + (('Table-RX',) if table_included else ())]
    return {
        'RC-1': [('LQM', 'OLLA-tuned', None), ('LQM', 'Context-joint-500', None), ('LQM', 'RF', A.SEEDS), ('LQM', 'EXF', A.SEEDS)],
        'RC-2': rules,
        'RC-3': [(p, c, None) for p in ('G2', 'G3') for c in ('OLLA-tuned', 'Combined')]}


def verdict(rows):
    """holds: every test won; partly: some won; does not hold: none. A comparator is named as led
    against only if all four draws are won; the others are listed with the number of draws won."""
    cells = list(dict.fromkeys((r['point'], r['comparator']) for r in rows))
    k = {c: sum(r['verdict'] == 'win' for r in rows if (r['point'], r['comparator']) == c) for c in cells}
    n = sum(k.values())
    label = 'holds' if n == len(rows) else 'partly' if n else 'does not hold'
    name = lambda c: NAMES[c[1]] + POINT[c[0]]
    text = SENTENCE[label]
    if label == 'partly':
        won = ', '.join(name(c) for c in cells if k[c] == 4) or 'no comparator for every draw'
        rest = ', '.join(f'{name(c)} ({k[c]} of 4 draws won)' for c in cells if k[c] < 4)
        text = text.replace('[named]', won, 1).replace('[named]', rest, 1)
    return label, f'{n} of {len(rows)} tests won', text


def add_traces_won(P, rows, cells):
    """report only: paired traces on which the learner's draw is above, and below, the comparator
    (mean over its seeds). Changes no test."""
    seeds_of = {(ts, comp): seeds for ts, comp, seeds in cells}
    for r in rows:
        seeds = seeds_of[(r['point'], r['comparator'])]
        C = A.get(P, r['point'], r['comparator'], seeds) if seeds else A.get(P, r['point'], r['comparator'])
        c = C.mean(axis=0) if C.ndim == 2 else C
        x = A.get(P, r['point'], f"LQ-M1fit{r['draw']}")
        r.update(traces_won=int((x > c).sum()), traces_lost=int((x < c).sum()), traces=int(x.size))


def analyse(P, table_included):
    rows, lines = [], ['Receiver-side counting check (extra check outside the deposited plan)', '']
    for fam, cells in families(table_included).items():
        r = A.lq_family(P, fam, 'LQ', cells)
        add_traces_won(P, r, cells)
        rows += r
        label, count, text = verdict(r)
        lines += [f'{fam}: {label} ({count}; {len(r)} tests)', f'  "{text}"']
    if not table_included:
        lines += ['', 'RC-2 has 8 tests: the table search was left out by the decision recorded in the plan.']
    return rows, lines


def check_hashes(tag, ds=None):
    """the list of a bank has exactly its four files and every hash matches"""
    ds = ds or DS
    lines = [ln for ln in open(os.path.join(ds, f'rc_{tag}.sha256'), encoding='utf-8').read().split('\n') if ln.strip()]
    want_names = {f'pertrace_{n}_{tag}.csv' for n in ('orig', 'ack', 'rx')} | {f'side_{tag}.csv'}
    entries = [ln.split(' *') for ln in lines]
    assert len(entries) == 4 and {n.strip() for _, n in entries} == want_names, f'{tag}: the list is not the four files'
    for want, name in entries:
        got = hashlib.sha256(open(os.path.join(ds, name.strip()), 'rb').read()).hexdigest()
        assert got == want, f'{name}: hash differs'


def selftest_hashes():
    with tempfile.TemporaryDirectory() as d:
        names = [f'pertrace_{n}_x.csv' for n in ('orig', 'ack', 'rx')] + ['side_x.csv']
        lines = []
        for n in names:
            open(os.path.join(d, n), 'w').write(n)
            lines.append(hashlib.sha256(n.encode()).hexdigest() + ' *' + n)

        def ok(entries):
            open(os.path.join(d, 'rc_x.sha256'), 'w').write('\n'.join(entries) + '\n')
            try:
                check_hashes('x', d)
                return True
            except AssertionError:
                return False
        assert ok(lines)
        assert not ok(lines[:3]) and not ok(lines[:3] + lines[:1]) and not ok(lines + lines[:1])
        open(os.path.join(d, 'side_x.csv'), 'a').write('x')
        assert not ok(lines)


def means(path):
    """mean over traces, seeds and draws of every column, per arm"""
    acc = {}
    for r in csv.DictReader(open(path, newline='', encoding='utf-8')):
        arm = re.sub(r'-M1fit\d$', '', r['scheme'])
        for c, v in r.items():
            if c not in ('trace_set', 'scheme', 'seed', 'trace'):
                acc.setdefault((arm, c), []).append(float(v))
    return {k: float(np.mean(v)) for k, v in acc.items()}


def descriptive():
    out = ['', 'Means over traces (and seeds or draws). on time: original metric, ACK and RX on the common set.',
           'pass | scheme | on time orig % | ACK % | RX % | goodput | first-tx error % | worst user RX % | RX packets needing retx %']
    for tag in ('main', 'rules', 'g2', 'g3'):
        m = {n: means(os.path.join(DS, f'pertrace_{n}_{tag}.csv')) for n in ('orig', 'ack', 'rx')}
        s = means(os.path.join(DS, f'side_{tag}.csv'))
        for arm in sorted({k[0] for k in m['rx']}, key=lambda a: -m['rx'][(a, 'value')]):
            v = [100 * m[n][(arm, 'value')] for n in ('orig', 'ack', 'rx')]
            out.append(f"{tag} | {arm} | {v[0]:.2f} | {v[1]:.2f} | {v[2]:.2f} | {s[(arm, 'goodput')]:.3f} | "
                       f"{100 * s[(arm, 'bler1')]:.2f} | {100 * s[(arm, 'worst_rx')]:.2f} | {100 * s[(arm, 'retx_share')]:.2f}")
    return out


def write_out(out, rows, lines):
    os.makedirs(out, exist_ok=True)
    keys = ['family', 'comparison', 'point', 'comparator', 'draw', 'a_mean', 'b_mean', 'margin_pct', 'p', 'holm_p',
            'ci95_lo', 'ci95_hi', 'verdict', 'traces_won', 'traces_lost', 'traces']
    with open(os.path.join(out, 'rc_results.csv'), 'w', newline='') as fh:
        w = csv.DictWriter(fh, keys); w.writeheader(); w.writerows(rows)
    open(os.path.join(out, 'rc_summary.txt'), 'w', encoding='utf-8', newline='\n').write('\n'.join(lines) + '\n')


def selftest():
    selftest_hashes()
    A.B = 1000
    rng = np.random.default_rng(3)
    base = rng.uniform(0.4, 0.8, 200)
    want = {'holds': -0.05, 'does not hold': 0.05}
    for label, shift in list(want.items()) + [('partly', None)]:
        P = {}
        for fam, cells in families(True).items():
            for i, (ts, comp, seeds) in enumerate(cells):
                d = shift if shift is not None else (-0.05 if i == 0 else 0.0)
                S = len(seeds) if seeds else 1
                M = np.array([base + d + rng.normal(0, 0.005, 200) for _ in range(S)])
                P[(ts, comp)] = dict(seeds=list(seeds) if seeds else [0], traces=list(range(1, 201)), M=M)
                for k in A.DRAWS:
                    P[(ts, f'LQ-M1fit{k}')] = dict(seeds=[0], traces=list(range(1, 201)),
                                                  M=(base + rng.normal(0, 0.005, 200))[None])
        rows, lines = analyse(P, True)
        assert len(rows) == 16 + 12 + 16, len(rows)
        got = [ln for ln in lines if ln.startswith('RC-')]
        assert all(f': {label} (' in ln for ln in got), got
        assert '[named]' not in ' '.join(lines)
    print('rc_stats selftest PASS: holds, partly and does not hold reached; 16 + 12 + 16 tests; hash lists')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default=DS)
    ap.add_argument('--selftest', action='store_true')
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    tags = ('main', 'rules', 'g2', 'g3')
    for t in tags:
        check_hashes(t)
    P = A.load_all([os.path.join(DS, f'pertrace_rx_{t}.csv') for t in tags])
    rows, lines = analyse(P, ('LQM', 'Table-RX') in P)
    write_out(a.out, rows, lines + descriptive())
    print('\n'.join(lines + descriptive()))


if __name__ == '__main__':
    main()
