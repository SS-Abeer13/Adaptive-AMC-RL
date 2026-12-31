"""ns_stats.py -- the offline learner without the remaining packet size
(paper/proposals/NS_hidden_packet_size_plan.md).

a17_stats.lq_family unchanged (Wilcoxon on paired traces, Holm within a family, 95 % bootstrap of the
relative margin). An extra check outside the deposited plan: it cannot confirm the main claim or replace a
frozen result.

usage: python ns_stats.py [--out DIR] | --selftest
"""
import argparse, csv, hashlib, os, sys, tempfile
import numpy as np
import scipy.io

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import a17_stats as A                                            # noqa: E402  frozen

NS = os.path.join(A.DS, 'ns')
PS = os.path.join(A.DS, 'ps')
RCDS = os.path.join(A.DS, 'rc')
A17 = os.path.join(A.DS, 'a17')
TS = 'LQM'
COUNTS = ('ACK', 'RX')
OLD = {'ACK': 'Rule', 'RX': 'Table-RX'}
FAMILIES = {'NS-1': 'ACK', 'NS-2': 'RX'}
PLAN = 'paper/proposals/NS_hidden_packet_size_plan.md'

WITH_LQ = {'behind': 'Without the remaining packet size, the offline learner delivered fewer packets on time.',
           'not settled': 'Hiding the remaining packet size had no consistent effect on the offline learner.',
           'ahead': 'Without the remaining packet size, the offline learner delivered more packets on time.'}
WITH_RULE = {'ahead': 'Without the remaining packet size, the offline learner still led over {r}.',
             'not settled': 'Without the remaining packet size, the offline learner had no consistent lead over {r}.',
             'behind': 'Without the remaining packet size, the offline learner delivered fewer packets on time than {r}.'}
NS3 = {'loss': 'The rule also lost on-time packets when it knew only the full packet size.',
       'no difference': 'For the rule, knowing the rest of the packet made no measurable difference beyond its full size.',
       'win': 'The rule that knew only the full packet size delivered more packets on time.'}


def comparators(count):
    return ['LQ', f'Nominal-table-{count}', f'Fit-table-{count}', f'Time-table-{count}', OLD[count]]


def label(rows):
    """ahead: all 4 draws win; behind: all 4 lose; else not settled."""
    k = {v: sum(r['verdict'] == v for r in rows) for v in ('win', 'loss', 'no difference')}
    lab = 'ahead' if k['win'] == len(rows) else 'behind' if k['loss'] == len(rows) else 'not settled'
    return lab, f"{k['win']} wins, {k['loss']} losses, {k['no difference']} undecided"


def won_lost(r, x, c):
    r.update(traces_won=int((x > c).sum()), traces_lost=int((x < c).sum()), traces=int(x.size))


def family_ns3(data):
    """Nominal-table against the Fit-table of the same version, one test per count, Holm over the two."""
    rows, pairs = [], []
    for count in COUNTS:
        P = data[count]
        names = [f'Nominal-table-{count}', f'Fit-table-{count}']
        A.check_pairing(P, TS, names)
        x, c = A.get(P, TS, names[0]), A.get(P, TS, names[1])
        rows.append(dict(family='NS-3', comparison=f'{names[0]} vs {names[1]}', point=TS, comparator=names[1], draw=0,
                         a_mean=float(x.mean()), b_mean=float(c.mean()), margin_pct=100.0 * (x.mean() / c.mean() - 1),
                         p=A.r1(x, c)['p']))
        pairs.append((x, c))
    for r, hp, (x, c) in zip(rows, A.holm(np.array([r['p'] for r in rows])), pairs):
        lo, hi = A.lq_margin_boot(x, c)
        r.update(holm_p=float(hp), ci95_lo=lo, ci95_hi=hi,
                 verdict='win' if hp < 0.05 and lo > 0 else 'loss' if hp < 0.05 and hi < 0 else 'no difference')
        won_lost(r, x, c)
    return rows


def analyse(data):
    """data: {'ACK': P, 'RX': P}, each with LQ-hid draws, the mean of the LQ draws as 'LQ' and the rules."""
    rows, lines, labels = [], [], []
    for fam, count in FAMILIES.items():
        P = data[count]
        r = A.lq_family(P, fam, 'LQ-hid', [(TS, c, None) for c in comparators(count)])
        for x in r:
            C = A.get(P, TS, x['comparator'])
            won_lost(x, A.get(P, TS, f"LQ-hid-M1fit{x['draw']}"), C)
        rows += r
        for comp in comparators(count):
            lab, n = label([x for x in r if x['comparator'] == comp])
            rule = 'the Table-RX' if comp == 'Table-RX' else 'the ' + comp.rsplit('-', 1)[0]
            text = WITH_LQ[lab] if comp == 'LQ' else WITH_RULE[lab].format(r=rule)
            labels.append(dict(family=fam, count=count, comparator=comp, label=lab, detail=n, sentence=text))
            lines.append(f'{fam} | {count} | against {comp}: {lab} ({n}). "{text}"')
    for count, r in zip(COUNTS, family_ns3(data)):
        rows.append(r)
        lab = r['verdict']
        labels.append(dict(family='NS-3', count=count, comparator=r['comparator'], label=lab, detail='', sentence=NS3[lab]))
        lines.append(f'NS-3 | {count} | {r["comparison"]}: {lab}. "{NS3[lab]}"')
    return rows, labels, lines


def check_list(folder, listname, names):
    """the hash list has exactly these files and every hash matches"""
    entries = [ln.split(' *') for ln in open(os.path.join(folder, listname), encoding='utf-8').read().split('\n') if ln.strip()]
    assert sorted(n.strip() for _, n in entries) == sorted(names), f'{listname}: not the expected files'
    for want, name in entries:
        got = hashlib.sha256(open(os.path.join(folder, name.strip()), 'rb').read()).hexdigest()
        assert got == want.strip(), f'{name}: hash differs'


def four(tag):
    return [f'pertrace_{n}_{tag}.csv' for n in ('orig', 'ack', 'rx')] + [f'side_{tag}.csv']


def lq_mean(P):
    """'LQ' = the mean of the 4 stored draws per trace"""
    names = [f'LQ-M1fit{k}' for k in A.DRAWS]
    A.check_pairing(P, TS, names)
    M = np.mean([A.get(P, TS, n) for n in names], axis=0)
    return dict(seeds=[0], traces=P[(TS, names[0])]['traces'], M=M[None])


def load_data():
    check_list(A17, 'pertrace_lqm.sha256', ['pertrace_lqm.csv', 'side_lqm.csv'])
    check_list(RCDS, 'rc_main.sha256', four('main'))
    check_list(RCDS, 'rc_rules.sha256', four('rules'))
    check_list(PS, 'ps_main.sha256', four('main'))
    check_list(NS, 'ns_main.sha256', four('main'))
    stored = {'ACK': A.load_all([os.path.join(A17, 'pertrace_lqm.csv')]),
              'RX': A.load_all([os.path.join(RCDS, 'pertrace_rx_main.csv'), os.path.join(RCDS, 'pertrace_rx_rules.csv')])}
    data = {}
    for count, stem in (('ACK', 'orig'), ('RX', 'rx')):
        P = dict(stored[count])
        ps = A.load_all([os.path.join(PS, f'pertrace_{stem}_main.csv')])
        ns = A.load_all([os.path.join(NS, f'pertrace_{stem}_main.csv')])
        P.update({k: v for k, v in ps.items() if k[1] in (f'Fit-rule-{count}', f'Fit-table-{count}', f'Time-table-{count}')})
        # both versions of the Nominal-table are kept for the means; the tests use the version of the count
        P.update({k: v for k, v in ns.items() if k[1].startswith(('LQ-hid-', 'Nominal-table-'))})
        P[(TS, 'LQ')] = lq_mean(P)
        P['every'] = {**ps, **ns}                       # every PS and NS scheme under this count
        data[count] = P
    return data


def frozen_tables():
    check_list(NS, 'ns_rules.sha256', ['ns_rules.mat'])
    z = scipy.io.loadmat(os.path.join(NS, 'ns_rules.mat'), squeeze_me=True, struct_as_record=False)['rules']
    return list(np.atleast_1d(z))


def fit_shares(path):
    """pooled share of the smallest fitting CQI per arm: untouched and partly sent packets"""
    acc = {}
    for r in csv.DictReader(open(path, newline='', encoding='utf-8')):
        arm = r['scheme'].split('-M1fit')[0]
        v = acc.setdefault(arm, np.zeros(4))
        v += [float(r[c]) for c in ('new_n', 'new_fit', 'part_n', 'part_fit')]
    return {a: (v[1] / v[0] if v[0] else float('nan'), v[3] / v[2] if v[2] else float('nan'), int(v[0]), int(v[2]))
            for a, v in acc.items()}


def mean(P, name):
    return float(np.mean(A.get(P, TS, name)))


def draws_mean(P, stem):
    return float(np.mean([mean(P, f'{stem}-M1fit{k}') for k in A.DRAWS]))


def descriptive(data, rules, shares):
    out = ['', 'Means, % (original on-time ratio | RX ratio):']
    names = ['LQ', 'LQ-hid', 'Nominal-table-ACK', 'Nominal-table-RX', 'Fit-table-ACK', 'Fit-table-RX',
             'Fit-rule-ACK', 'Fit-rule-RX', 'Time-table-ACK', 'Time-table-RX', 'Rule', 'Table-RX']
    for n in names:
        v = []
        for count in COUNTS:
            P = data[count]
            if n == 'LQ-hid':
                v.append(f'{100 * draws_mean(P, n):.2f}')
                continue
            src = P if (TS, n) in P else P['every']
            v.append(f'{100 * mean(src, n):.2f}' if (TS, n) in src else '-')
        out.append(f'{n} | {v[0]} | {v[1]}')
    for count in COUNTS:
        P = data[count]
        m = lambda n: 100 * mean(P, n)
        R = m(OLD[count])
        out += ['', f'2 x 2, {count} count, %:',
                'group | remaining size not used | remaining size used',
                f'Rules | {OLD[count]} {R:.2f}; Time-table {m("Time-table-" + count):.2f}; Nominal-table {m("Nominal-table-" + count):.2f}'
                f' | Fit-rule {m("Fit-rule-" + count):.2f}; Fit-table {m("Fit-table-" + count):.2f}',
                f'Offline learner | LQ-hid {100 * draws_mean(P, "LQ-hid"):.2f} | LQ {m("LQ"):.2f}']
    out += ['', 'Share of the lead that is left (R = Rule for ACK, Table-RX for RX):']
    for count in COUNTS:
        P = data[count]
        R = mean(P, OLD[count])
        learner = (draws_mean(P, 'LQ-hid') - R) / (mean(P, 'LQ') - R)
        rule = (mean(P, f'Nominal-table-{count}') - R) / (mean(P, f'Fit-table-{count}') - R)
        out.append(f'{count} | learner, (LQ-hid - R) / (LQ - R): {learner:.2f}')
        out.append(f'{count} | rule, (Nominal-table - R) / (Fit-table - R): {rule:.2f}')
    out += ['', 'Share sent with the smallest fitting CQI, open phase, % (untouched | partly sent) [decisions]:']
    for arm, (a, b, n, m_) in shares.items():
        out.append(f'{arm} | {100 * a:.2f} | {100 * b:.2f} | [{n} | {m_}]')
    out += ['', 'Frozen Nominal-tables (8 ranges of g x 4 age ranges), calibration scores and search ends:']
    for r in rules:
        out.append(f'{r.name} | calibration {100 * r.score:.3f} | ended {r.ended} | start kept {r.info.start_kept} | '
                   f'cells searched {r.info.searched} of 32 | table {np.asarray(r.x).tolist()}')
    return out


def cases_rows(rows):
    text = {'NS-1': (5, 'Learner without the remaining packet size; original count'),
            'NS-2': (5, 'Learner without the remaining packet size; RX count'),
            'NS-3': (2, 'Nominal-table against Fit-table; both counts')}
    return [dict(stage=f, description=d + '; extra check outside the deposited plan', cases=n, rows=n,
                 tests=sum(r['family'] == f for r in rows), prereg=PLAN, source='Optimized/v17x/Dataset/ns/ns_results.csv')
            for f, (n, d) in text.items()]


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
        side = os.path.join(d, 's')
        open(side, 'w').write('scheme,new_n,new_fit,part_n,part_fit\nX-M1fit1,3,1,0,0\nX-M1fit2,1,1,4,1\n')
        assert fit_shares(side)['X'] == (0.5, 0.25, 4, 4)
    rng = np.random.default_rng(3)
    base = rng.uniform(0.4, 0.8, 200)
    entry = lambda v: dict(seeds=[0], traces=list(range(1, 201)), M=v[None])
    noisy = lambda s=0.0: base + s + rng.normal(0, 0.004, 200)
    seen = {'learner': set(), 'rule': set()}
    for want, shift, want3, shift3 in (('ahead', -0.05, 'loss', -0.05), ('behind', 0.05, 'win', 0.05),
                                       ('not settled', 0.0, 'no difference', 0.0)):
        data = {}
        for count in COUNTS:
            P = {(TS, c): entry(noisy(shift)) for c in comparators(count)}
            fit = noisy()
            P[(TS, f'Fit-table-{count}')] = entry(fit)
            # no difference: identical values, so that the single test cannot pass by chance
            P[(TS, f'Nominal-table-{count}')] = entry(fit + shift3)
            if want != 'not settled':
                for c in ('LQ', OLD[count], f'Time-table-{count}'):
                    P[(TS, c)] = entry(noisy(shift))
            for k in A.DRAWS:                                # not settled: two draws far above, two far below
                P[(TS, f'LQ-hid-M1fit{k}')] = entry(noisy() if want != 'not settled' else base + (0.05 if k <= 2 else -0.05))
            if want != 'not settled':
                for c in ('Fit-table',):                     # the Fit-table is a comparator of NS-1 and NS-2 too
                    P[(TS, f'{c}-{count}')] = entry(noisy(shift))
                    P[(TS, f'Nominal-table-{count}')] = entry(P[(TS, f'{c}-{count}')]['M'][0] + shift3)
            data[count] = P
        rows, labels, _ = analyse(data)
        assert len(rows) == 42, len(rows)
        for x in labels:
            if x['family'] == 'NS-3':
                assert x['label'] == want3, (want3, x)
                seen['rule'].add(x['label'])
            elif not (want != 'not settled' and x['comparator'].startswith('Nominal')):
                assert x['label'] == want, (want, x)
                seen['learner'].add(x['label'])
        for count in COUNTS:                                 # the descriptive tables run on the same data
            data[count][(TS, f'Fit-rule-{count}')] = entry(noisy())
            data[count]['every'] = {}
        if want == 'ahead':
            fake = type('R', (), dict(name='Nominal-table-ACK', score=0.5, ended='by itself', x=np.zeros((8, 4)),
                                      info=type('I', (), dict(start_kept=1, searched=32))))
            text = descriptive(data, [fake], {'LQ-hid': (0.5, 0.25, 4, 4)})
            assert any(t.startswith('Offline learner |') for t in text) and len(cases_rows(rows)) == 3
    assert seen['learner'] == set(WITH_LQ) == set(WITH_RULE) and seen['rule'] == set(NS3), seen
    print('ns_stats selftest PASS: ahead, behind, not settled; loss, no difference, win; 42 tests; hash lists; shares')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default=NS)
    ap.add_argument('--selftest', action='store_true')
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    rules = frozen_tables()
    data = load_data()
    rows, labels, lines = analyse(data)
    shares = fit_shares(os.path.join(NS, 'side_main.csv'))
    shares.pop('Context-joint-500', None)
    text = ['Offline learner without the remaining packet size (extra check outside the deposited plan)', ''] \
        + lines + descriptive(data, rules, shares)
    os.makedirs(a.out, exist_ok=True)
    keys = ['family', 'comparison', 'point', 'comparator', 'draw', 'a_mean', 'b_mean', 'margin_pct', 'p', 'holm_p',
            'ci95_lo', 'ci95_hi', 'verdict', 'traces_won', 'traces_lost', 'traces']
    write_csv(os.path.join(a.out, 'ns_results.csv'), rows, keys)
    write_csv(os.path.join(a.out, 'ns_cases.csv'), cases_rows(rows),
              ['stage', 'description', 'cases', 'rows', 'tests', 'prereg', 'source'])
    open(os.path.join(a.out, 'ns_summary.txt'), 'w', encoding='utf-8', newline='\n').write('\n'.join(text) + '\n')
    print('\n'.join(text))


if __name__ == '__main__':
    main()
