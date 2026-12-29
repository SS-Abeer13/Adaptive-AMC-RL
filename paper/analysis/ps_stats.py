"""ps_stats.py -- rules that know the packet size (paper/proposals/PS_packet_size_rule_plan.md).

The test of the main claim, unchanged (a17_stats.lq_family: Wilcoxon on paired traces, Holm within a
family, 95 % bootstrap of the relative margin): the stored learner against the new rules. An extra check
outside the deposited plan: it cannot confirm the main claim or replace a frozen result.

usage: python ps_stats.py [--out DIR] | --selftest
"""
import argparse, csv, hashlib, os, sys, tempfile
import numpy as np
import scipy.io

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import a17_stats as A                                            # noqa: E402  frozen
import rc_stats as RC                                            # noqa: E402  add_traces_won, means

PS = os.path.join(A.DS, 'ps')
RCDS = os.path.join(A.DS, 'rc')
A17 = os.path.join(A.DS, 'a17')
RULES = {'main': ('Fit-rule', 'Fit-table', 'Time-table'), 'G2': ('Fit-rule', 'Fit-table'), 'G3': ('Fit-rule', 'Fit-table')}
TS = {'main': 'LQM', 'G2': 'G2', 'G3': 'G3'}
BEST_OLD = {('main', 'ACK'): ('LQM', 'Rule'), ('main', 'RX'): ('LQM', 'Table-RX'),
            ('G2', 'ACK'): ('G2', 'Combined'), ('G2', 'RX'): ('G2', 'Combined'),
            ('G3', 'ACK'): ('G3', 'Combined'), ('G3', 'RX'): ('G3', 'Combined')}
SENTENCE = {'learner ahead': 'The offline learner also led over {r}.',
            'not settled': 'The offline learner had no consistent lead over {r}.',
            'rule ahead': '{R} delivered more packets on time than the offline learner.'}
FAMILIES = {'PS-1': ('ACK', ('main',)), 'PS-2': ('RX', ('main',)),
            'PS-3': ('ACK', ('G2', 'G3')), 'PS-4': ('RX', ('G2', 'G3'))}


def cells(family):
    count, points = FAMILIES[family]
    return [(TS[p], f'{r}-{count}', None) for p in points for r in RULES[p]]


def label(rows):
    """learner ahead: all 4 draws win; rule ahead: all 4 lose; else not settled."""
    k = {v: sum(r['verdict'] == v for r in rows) for v in ('win', 'loss', 'no difference')}
    lab = 'learner ahead' if k['win'] == len(rows) else 'rule ahead' if k['loss'] == len(rows) else 'not settled'
    return lab, f"{k['win']} wins, {k['loss']} losses, {k['no difference']} undecided"


def analyse(data):
    """data: {'ACK': P, 'RX': P}, each holding the learner and the new rules of that count."""
    rows, lines, labels = [], [], []
    for fam, (count, points) in FAMILIES.items():
        c = cells(fam)
        r = A.lq_family(data[count], fam, 'LQ', c)
        RC.add_traces_won(data[count], r, c)
        rows += r
        for ts, comp, _ in c:
            mine = [x for x in r if x['point'] == ts and x['comparator'] == comp]
            lab, n = label(mine)
            name = 'the ' + comp.rsplit('-', 1)[0]
            point = 'main' if ts == 'LQM' else ts
            text = SENTENCE[lab].format(r=name, R=name[0].upper() + name[1:])
            labels.append(dict(family=fam, count=count, point=point, rule=comp, label=lab, detail=n, sentence=text))
            lines.append(f'{fam} | {count} | {point} | {comp}: {lab} ({n}). "{text}"')
    return rows, labels, lines


def check_list(folder, listname, names):
    """the hash list has exactly these files and every hash matches"""
    entries = [ln.split(' *') for ln in open(os.path.join(folder, listname), encoding='utf-8').read().split('\n') if ln.strip()]
    assert sorted(n.strip() for _, n in entries) == sorted(names), f'{listname}: not the expected files'
    for want, name in entries:
        got = hashlib.sha256(open(os.path.join(folder, name.strip()), 'rb').read()).hexdigest()
        assert got == want.strip(), f'{name}: hash differs'


def stored_files():
    """the stored learner and RL values, after checking their hashes"""
    orig, rx = [], []
    for t in ('lqm', 'g2', 'g3'):
        check_list(A17, f'pertrace_{t}.sha256', [f'pertrace_{t}.csv', f'side_{t}.csv'])
        orig.append(os.path.join(A17, f'pertrace_{t}.csv'))
    for t in ('main', 'rules', 'g2', 'g3'):
        check_list(RCDS, f'rc_{t}.sha256', [f'pertrace_{n}_{t}.csv' for n in ('orig', 'ack', 'rx')] + [f'side_{t}.csv'])
        rx.append(os.path.join(RCDS, f'pertrace_rx_{t}.csv'))
    return orig, rx


def load_data():
    orig, rx = stored_files()
    data = {'ACK': A.load_all(orig), 'RX': A.load_all(rx)}
    every = {'ACK': {}, 'RX': {}}                       # every new rule under both counts
    for t in ('main', 'g2', 'g3'):
        check_list(PS, f'ps_{t}.sha256', [f'pertrace_{n}_{t}.csv' for n in ('orig', 'ack', 'rx')] + [f'side_{t}.csv'])
        for count, stem in (('ACK', 'orig'), ('RX', 'rx')):
            new = A.load_all([os.path.join(PS, f'pertrace_{stem}_{t}.csv')])
            every[count].update({k: v for k, v in new.items() if k[1].endswith(('-ACK', '-RX'))
                                 and k[1].split('-')[0] in ('Fit', 'Time')})
    for count in ('ACK', 'RX'):
        data[count].update({k: v for k, v in every[count].items() if k[1].endswith('-' + count)})
    return data, every


def frozen_rules():
    check_list(PS, 'ps_rules.sha256', ['ps_rules.mat'])
    z = scipy.io.loadmat(os.path.join(PS, 'ps_rules.mat'), squeeze_me=True, struct_as_record=False)['rules']
    return list(np.atleast_1d(z))


def arm_means(P, ts):
    """mean over traces (and seeds or draws) per scheme of one trace set"""
    acc = {}
    for (t, name), v in P.items():
        if t == ts:
            arm = name.split('-M1fit')[0]
            acc.setdefault(arm, []).append(float(np.mean(v['M'])))
    return {k: float(np.mean(v)) for k, v in acc.items()}


def descriptive(data, every, rules):
    orig, rx = stored_files()      # the rules re-searched in RC also count under the original ratio here
    stored = {'ACK': A.load_all(orig + [os.path.join(RCDS, 'pertrace_orig_rules.csv')]), 'RX': A.load_all(rx)}
    out = ['', 'Means, % (original on-time ratio | RX ratio):']
    for p, ts in TS.items():
        m = {c: {**arm_means(stored[c], ts), **arm_means(every[c], ts)} for c in ('ACK', 'RX')}
        for arm in sorted(set(m['ACK']) | set(m['RX']), key=lambda a: -m['ACK'].get(a, 0)):
            v = [f"{100 * m[c][arm]:.2f}" if arm in m[c] else '-' for c in ('ACK', 'RX')]
            out.append(f"{p} | {arm} | {v[0]} | {v[1]}")
    out += ['', 'Share of the old lead closed, (new - best old rule) / (LQ - best old rule):']
    for (p, count), (ts, old) in BEST_OLD.items():
        m = arm_means(data[count], ts)
        for r in RULES[p]:
            name = f'{r}-{count}'
            out.append(f"{p} | {count} | {name} against {old}: {(m[name] - m[old]) / (m['LQ'] - m[old]):.2f}")
    out += ['', 'Best new rule (highest calibration score) against RF, EXF and L1-full, main: margin % [95 %]:']
    for count in ('ACK', 'RX'):
        mine = [r for r in rules if r.point == 'main' and r.ver == count.lower()]
        best = max(mine, key=lambda r: r.score).name
        P = data[count]
        x = A.get(P, 'LQM', best)
        x = x.mean(axis=0) if x.ndim == 2 else x
        l1 = np.mean([A.get(P, 'LQM', f'L1-full-M1fit{k}').reshape(-1) for k in A.DRAWS], axis=0)
        for comp, C in (('RF', A.get(P, 'LQM', 'RF', A.SEEDS)), ('EXF', A.get(P, 'LQM', 'EXF', A.SEEDS)), ('L1-full', l1)):
            lo, hi = A.lq_margin_boot(x, C)
            out.append(f'{count} | {best} against {comp}: {100 * (x.mean() / C.mean() - 1):.2f} [{lo:.2f}, {hi:.2f}]')
    out += ['', 'Frozen settings, calibration scores and share of q_fit in the open phase (evaluation):']
    share = {}
    for t in ('main', 'g2', 'g3'):
        for (arm, col), v in RC.means(os.path.join(PS, f'side_{t}.csv')).items():
            if col == 'qfit_share':
                share[(t, arm)] = v
    for r in rules:
        x = np.asarray(r.x)
        out.append(f'{r.point} | {r.name} | calibration {100 * r.score:.3f} | ended {r.ended} | '
                   f'q_fit share {100 * share[(r.point, r.name)]:.2f} | setting {x.tolist()}')
    return out


def cases_rows(rows):
    return [dict(stage=f, description=f'Stored learner against rules that know the packet size; {FAMILIES[f][0]} count; '
                 'extra check outside the deposited plan', cases=len(cells(f)), rows=len(cells(f)),
                 tests=sum(r['family'] == f for r in rows), prereg='paper/proposals/PS_packet_size_rule_plan.md',
                 source='Optimized/v17x/Dataset/ps/ps_results.csv') for f in FAMILIES]


def write_csv(path, rows, keys):
    with open(path, 'w', newline='', encoding='utf-8') as fh:
        w = csv.DictWriter(fh, keys, lineterminator='\n'); w.writeheader(); w.writerows(rows)


def selftest():
    A.B = 1000
    with tempfile.TemporaryDirectory() as d:
        open(os.path.join(d, 'a'), 'w').write('a')
        open(os.path.join(d, 'l'), 'w').write(hashlib.sha256(b'a').hexdigest() + ' *a\n')
        check_list(d, 'l', ['a'])
        for bad in (['a', 'b'], []):
            try:
                check_list(d, 'l', bad); raise SystemExit('hash list check missed a wrong list')
            except AssertionError:
                pass
    rng = np.random.default_rng(3)
    base = rng.uniform(0.4, 0.8, 200)
    for want, shift in (('learner ahead', -0.05), ('rule ahead', 0.05), ('not settled', 0.0)):
        data = {}
        for count in ('ACK', 'RX'):
            P = {}
            for fam, (c, _) in FAMILIES.items():
                if c != count:
                    continue
                for ts, comp, _s in cells(fam):
                    P[(ts, comp)] = dict(seeds=[0], traces=list(range(1, 201)), M=(base + shift + rng.normal(0, 0.004, 200))[None])
                    for k in A.DRAWS:
                        v = base + rng.normal(0, 0.004, 200)
                        if want == 'not settled':                    # two draws far above, two far below
                            v = base + (0.05 if k <= 2 else -0.05)
                        P[(ts, f'LQ-M1fit{k}')] = dict(seeds=[0], traces=list(range(1, 201)), M=v[None])
            data[count] = P
        rows, labels, _ = analyse(data)
        assert len(rows) == 12 + 12 + 16 + 16, len(rows)
        assert all(x['label'] == want for x in labels), (want, labels[0])
    print('ps_stats selftest PASS: learner ahead, rule ahead and not settled reached; 56 tests; hash lists')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default=PS)
    ap.add_argument('--selftest', action='store_true')
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    rules = frozen_rules()
    data, every = load_data()
    rows, labels, lines = analyse(data)
    text = ['Rules that know the packet size (extra check outside the deposited plan)', ''] + lines + descriptive(data, every, rules)
    os.makedirs(a.out, exist_ok=True)
    keys = ['family', 'comparison', 'point', 'comparator', 'draw', 'a_mean', 'b_mean', 'margin_pct', 'p', 'holm_p',
            'ci95_lo', 'ci95_hi', 'verdict', 'traces_won', 'traces_lost', 'traces']
    write_csv(os.path.join(a.out, 'ps_results.csv'), rows, keys)
    write_csv(os.path.join(a.out, 'ps_cases.csv'), cases_rows(rows),
              ['stage', 'description', 'cases', 'rows', 'tests', 'prereg', 'source'])
    open(os.path.join(a.out, 'ps_summary.txt'), 'w', encoding='utf-8', newline='\n').write('\n'.join(text) + '\n')
    print('\n'.join(text))


if __name__ == '__main__':
    main()
