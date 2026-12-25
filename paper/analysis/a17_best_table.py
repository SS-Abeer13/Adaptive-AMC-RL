"""a17_best_table.py -- Amendment 17 section 7a: the last network and the validation-best network of
each RL arm beside the learner draws of section 8, and the rule "Binding on the text". Descriptive:
no test, no verdict. The verdicts that say which draw beat a last network are a17_stats.analyse's.

Rule, per arm and comparison: if the validation-best mean reaches or passes the mean of any learner
draw that beat the last network, the abstract and the conclusion say so. For RF or EXF against LQ the
learner is then not called the winner over online RL. For NR2-fix against AL, or EX, RX1 or RX2
against L0, the cause of the gap then stays open.

usage: python a17_best_table.py [--out DIR] | --selftest
"""
import argparse, csv, os, sys, tempfile
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import a17_stats as A                    # noqa: E402
from presub_stats import get             # noqa: E402  frozen

NOT_WINNER = 'the learner is not called the winner over online RL'
OPEN = 'the cause of the gap stays open'
SAY = 'the abstract and the conclusion say so'
NONE_BEAT, NOT_REACHED = 'no draw beat the last network', 'not reached'

# (bank, arm, comparisons of section 8 as (family, learner))
ARMS = [('LQM', 'RF', [('LQ-H1', 'LQ'), ('LQ-S1', 'L1-full')]),
        ('LQM', 'EXF', [('LQ-H1', 'LQ'), ('LQ-S1', 'L1-full')]),
        ('D', 'NR2-fix', [('PA-S1', 'L1np-res'), ('NQ-H', 'N1-res'), ('NQ-S2', 'N2-res'), ('AL-H', 'AL-res')]),
        ('D', 'RF', [('RF-H', 'L0-full')]),
        ('D', 'EX', [('EX-H', 'L0-res')]),
        ('D', 'RX1', [('RX-H', 'L0-res')]),
        ('D', 'RX2', [('RX-H', 'L0-res')])]
# the comparisons with a further consequence
FURTHER = {('LQM', 'RF', 'LQ-H1'): NOT_WINNER, ('LQM', 'EXF', 'LQ-H1'): NOT_WINNER,
           ('D', 'NR2-fix', 'AL-H'): OPEN, ('D', 'EX', 'EX-H'): OPEN,
           ('D', 'RX1', 'RX-H'): OPEN, ('D', 'RX2', 'RX-H'): OPEN}
STATUSES = {NONE_BEAT, NOT_REACHED, SAY, f'{SAY}; {NOT_WINNER}', f'{SAY}; {OPEN}'}


def beaten_by(rows, bank, arm, family):
    """Learner draws that beat the last network of this arm in this family."""
    if family.startswith('LQ'):
        return sorted(r['draw'] for r in rows[family] if r['point'] == bank and r['comparator'] == arm and r['verdict'] == 'win')
    return sorted(r['fit'] for r in rows[family] if r['comparison'].startswith(arm + ' ') and r['verdict'] == 'SUP-BEATS')


def bind(bank, arm, family, beat, draw_means, best_mean):
    """(status, draws reached). draw_means: {draw: mean}."""
    if not beat:
        return NONE_BEAT, []
    reached = [k for k in beat if best_mean >= draw_means[k]]
    if not reached:
        return NOT_REACHED, []
    further = FURTHER.get((bank, arm, family))
    return (f'{SAY}; {further}' if further else SAY), reached


def table(P, Pb):
    """P: the files a17_stats reads; Pb: the two validation-best files."""
    rows = A.analyse(P)[0]
    out = []
    for bank, arm, comparisons in ARMS:
        last = get(P, bank, arm, A.SEEDS)
        best = get(Pb, bank, arm + '-best', A.SEEDS)
        assert last is not None and best is not None, f'{arm} missing in {bank}'
        assert P[(bank, arm)]['traces'] == Pb[(bank, arm + '-best')]['traces'], f'{arm} {bank}: traces differ'
        for family, learner in comparisons:
            means = {k: float(get(P, bank, f'{learner}-M1fit{k}').mean()) for k in A.DRAWS}
            beat = beaten_by(rows, bank, arm, family)
            status, reached = bind(bank, arm, family, beat, means, float(best.mean()))
            out.append(dict(bank=bank, arm=arm, family=family, learner=learner,
                            last_mean=float(last.mean()), best_mean=float(best.mean()),
                            **{f'draw{k}_mean': means[k] for k in A.DRAWS},
                            draws_beating_last=' '.join(map(str, beat)), draws_reached=' '.join(map(str, reached)),
                            status=status))
    return out


def summary(tab):
    lines = [f"{r['bank']:4s} {r['arm']:8s} last {100 * r['last_mean']:6.2f}  val-best {100 * r['best_mean']:6.2f}  "
             f"{r['learner']:9s} " + ' '.join(f"{100 * r[f'draw{k}_mean']:6.2f}" for k in A.DRAWS)
             + f"  [{r['family']}] beat: {r['draws_beating_last'] or '-'}; reached: {r['draws_reached'] or '-'}; {r['status']}"
             for r in tab]
    said = [f"{r['arm']} against {r['learner']} ({r['family']})" for r in tab if r['status'].startswith(SAY)]
    lines += ['', 'Binding on the text (section 7a):']
    lines += [f'  {SAY[0].upper() + SAY[1:]}: ' + '; '.join(said) + '.'] if said else ['  Nothing binds.']
    for c in (NOT_WINNER, OPEN):
        if any(r['status'].endswith(c) for r in tab):
            lines.append(f'  {c[0].upper() + c[1:]}.')
    return lines


def write_out(out, tab):
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, 'a17_best_table.csv'), 'w', newline='') as fh:
        w = csv.DictWriter(fh, fieldnames=list(tab[0])); w.writeheader(); w.writerows(tab)
    open(os.path.join(out, 'a17_best_table.txt'), 'w', encoding='utf-8').write('\n'.join(summary(tab)) + '\n')


def selftest():
    # 1. the rule itself, for every arm and comparison of section 8
    means = {1: 0.50, 2: 0.60, 3: 0.70, 4: 0.80}
    for bank, arm, comparisons in ARMS:
        for family, _ in comparisons:
            further = FURTHER.get((bank, arm, family))
            caught = f'{SAY}; {further}' if further else SAY
            assert bind(bank, arm, family, [], means, 0.99) == (NONE_BEAT, [])
            assert bind(bank, arm, family, [2, 3, 4], means, 0.59) == (NOT_REACHED, [])      # above a draw that did not beat it
            assert bind(bank, arm, family, [2, 3, 4], means, 0.60) == (caught, [2])          # reaches
            assert bind(bank, arm, family, [2, 3, 4], means, 0.75) == (caught, [2, 3])       # passes
    assert set(FURTHER) <= {(b, a, f) for b, a, c in ARMS for f, _ in c}
    # 2. the whole path on synthetic files
    A.B = 1000
    A.ft_stats.crossed_hier_boot.__defaults__ = (A.B, A.ft_stats.BOOT_SEED)
    A.rs_stats.paired_hier_boot.__defaults__ = (A.B, A.rs_stats.BOOT_SEED)
    win, lose, tie = [-0.03] * 4, [0.03] * 4, [0.0] * 4
    sc_win = dict(h1=win, h2=win, rf=-0.03, ex=-0.03, rx=[-0.03, -0.03], pa=tie, nq=[.03] * 4, al=[.03] * 4)
    sc_lose = dict(h1=lose, h2=lose, rf=0.03, ex=0.03, rx=[0.03, 0.03], pa=[-.02] * 4, nq=[-.03] * 4, al=[-.03] * 4)
    low, high = -0.03, 0.01          # validation-best level below / above the learners' level
    cases = [('win', sc_win, {'RF': low, 'EXF': low, 'NR2-fix': low, 'D-RF': low, 'EX': low, 'RX1': low, 'RX2': low}),
             ('caught', sc_win, {'RF': low, 'EXF': high, 'NR2-fix': high, 'D-RF': high, 'EX': low, 'RX1': high, 'RX2': low}),
             ('lose', sc_lose, {'RF': high, 'EXF': high, 'NR2-fix': high, 'D-RF': high, 'EX': high, 'RX1': high, 'RX2': high})]
    seen = set()
    with tempfile.TemporaryDirectory() as td:
        for name, sc, lv in cases:
            f = os.path.join(td, name + '.csv')
            A.synthetic(f, sc)
            P = A.load_all([f])
            base = np.random.default_rng(11).uniform(0.4, 0.8, 200)      # the trace effect of A.synthetic
            fb = os.path.join(td, name + '_best.csv')
            with open(fb, 'w', newline='') as fh:
                w = csv.writer(fh); w.writerow(['trace_set', 'scheme', 'seed', 'trace', 'value'])
                for bank, arm, _ in ARMS:
                    shift = lv['D-RF' if (bank, arm) == ('D', 'RF') else arm]
                    for s in A.SEEDS:
                        w.writerows([bank, arm + '-best', s, t + 1, base[t] + shift] for t in range(200))
            tab = table(P, A.load_all([fb]))
            write_out(os.path.join(td, name), tab)
            got = {(r['bank'], r['arm'], r['family']): r['status'] for r in tab}
            seen |= set(got.values())
            text = '\n'.join(summary(tab))
            if name == 'win':
                assert set(got.values()) == {NOT_REACHED} and 'Nothing binds' in text, got
            if name == 'caught':
                assert got[('LQM', 'EXF', 'LQ-H1')] == f'{SAY}; {NOT_WINNER}' and got[('LQM', 'EXF', 'LQ-S1')] == SAY
                assert got[('LQM', 'RF', 'LQ-H1')] == NOT_REACHED
                assert got[('D', 'NR2-fix', 'AL-H')] == f'{SAY}; {OPEN}' and got[('D', 'NR2-fix', 'NQ-H')] == SAY
                assert got[('D', 'RF', 'RF-H')] == SAY and got[('D', 'RX1', 'RX-H')] == f'{SAY}; {OPEN}'
                assert got[('D', 'EX', 'EX-H')] == NOT_REACHED and got[('D', 'RX2', 'RX-H')] == NOT_REACHED
                assert NOT_WINNER[1:] in text and OPEN[1:] in text
            if name == 'lose':
                # the synthetic L1-np and N2 stay above NR2-fix in this scenario; nothing else beats RL
                still = {('D', 'NR2-fix', 'PA-S1'), ('D', 'NR2-fix', 'NQ-S2')}
                assert all(v == (SAY if k in still else NONE_BEAT) for k, v in got.items()), got
                assert NOT_WINNER[1:] not in text and OPEN[1:] not in text
    assert seen <= STATUSES and {NONE_BEAT, NOT_REACHED, SAY, f'{SAY}; {NOT_WINNER}', f'{SAY}; {OPEN}'} == seen, STATUSES - seen
    print(f'a17_best_table selftest PASS: all {len(STATUSES)} branches of the binding rule triggered, '
          f'{sum(len(c) for _, _, c in ARMS)} arm comparisons')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default=os.path.join(A.DS, 'a17'))
    ap.add_argument('--selftest', action='store_true')
    a = ap.parse_args()
    if a.selftest:
        return selftest()
    d = os.path.join(A.DS, 'a17')
    files = [os.path.join(A.DS, 'd', 'pertrace_d.csv'), os.path.join(A.DS, 'rs', 'pertrace_rs.csv')] \
        + [os.path.join(d, f'pertrace_{t}.csv') for t in ('ctrl', 'lqm', 'lqw', 'g2', 'g3')]
    best = [os.path.join(d, f'pertrace_best_{t}.csv') for t in ('lqm', 'ctrl')]
    tab = table(A.load_all(files), A.load_all(best))
    write_out(a.out, tab)
    print('\n'.join(summary(tab)))


if __name__ == '__main__':
    main()
