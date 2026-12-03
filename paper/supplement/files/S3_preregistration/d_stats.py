"""d_stats.py -- Amendment 15 section 6: D1 comparisons and decision rules.

D1-P  L2 vs L1, restricted, draws 1-4 (primary)      rule of section 6
D1-S1 L2 vs NR2, restricted                           FT symmetric rule (ft_stats.eval_fit_family)
D1-S2 L1 vs L0, restricted                            rule of section 6
D1-S3 L2 vs L1, full actions                          rule of section 6
D1-S4 L2 vs RL-full, full actions                     FT symmetric rule
Rule of section 6, per draw, in this order: EQUIVALENT (90 % trace-level t-interval of the mean
difference inside [-0.5, +0.5] pp), HELPS (Holm-adjusted two-sided Wilcoxon p < 0.05 over the 4
draws and 95 % trace bootstrap interval of the mean difference above 0, 10,000 replicates), HURTS
(same, below 0), INCONCLUSIVE. Family: all four draws the same -> that verdict, else draw-dependent.

usage: python d_stats.py [Dataset/d/pertrace_d.csv] [out_dir] | --selftest
"""
import csv, os, sys
import numpy as np
from scipy import stats

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, os.path.join(REPO, 'paper', 'analysis'))
from nr2_stats import holm                         # frozen
from presub_stats import load_pertrace, get        # frozen
import ft_stats                                    # frozen (eval_fit_family, family_verdict)

TS = 'D'
MARGIN_PP = 0.5
B_BOOT = 10000
BOOT_SEED = 20261129
DRAWS = [1, 2, 3, 4]
WORDING = {
    'EQUIVALENT': "Trained on the same logs with the same inputs, a learner that plans with RL's discount was equivalent to its one-step twin within ±0.5 percentage points for every training draw. On these data, planning added nothing measurable.",
    'HELPS': "Trained on the same logs with the same inputs, a learner that plans with RL's discount beat its one-step twin for every training draw. On these data, planning adds value, so RL's deficit lies in how it learns, not in planning itself.",
    'HURTS': "Trained on the same logs with the same inputs, a learner that plans with RL's discount lost to its one-step twin for every training draw.",
    'INCONCLUSIVE': "The planning learner and its one-step twin did not differ significantly, and their difference could not be bounded within ±0.5 percentage points.",
    'draw-dependent': "Whether planning helped depended on the training draw; these data do not settle it.",
}
TITLE_OK = {'EQUIVALENT', 'HURTS'}


def boot_ci(d, B=B_BOOT, seed=BOOT_SEED):
    rng = np.random.default_rng(seed)
    n = len(d); m = np.empty(B)
    for b0 in range(0, B, 1000):
        k = min(1000, B - b0)
        m[b0:b0 + k] = d[rng.integers(0, n, size=(k, n))].mean(axis=1)
    return float(np.percentile(m, 2.5)), float(np.percentile(m, 97.5))


def sec6_family(P, a_name, b_name, family_id):
    """a vs b over draws 1-4 (a, b = '<learner>-<acts>'); differences in pp of on-time ratio."""
    rows = []
    for k in DRAWS:
        a = get(P, TS, f'{a_name}-M1fit{k}'); b = get(P, TS, f'{b_name}-M1fit{k}')
        if a is None or b is None:
            return []
        d = 100.0 * (a - b); n = len(d)
        se = d.std(ddof=1) / np.sqrt(n); q = stats.t.ppf(0.95, n - 1)
        p = 1.0 if np.all(d == 0) else stats.wilcoxon(a, b, zero_method='wilcox', correction=False, method='approx').pvalue
        lo, hi = boot_ci(d)
        rows.append(dict(family=family_id, comparison=f'{a_name} vs {b_name}', draw=k, n_traces=n, mean_diff_pp=d.mean(),
                         ci90_lo_pp=d.mean() - q * se, ci90_hi_pp=d.mean() + q * se, p=p, boot95_lo_pp=lo, boot95_hi_pp=hi))
    for r, hp in zip(rows, holm(np.array([r['p'] for r in rows]))):
        r['holm_p'] = float(hp)
        if r['ci90_lo_pp'] >= -MARGIN_PP and r['ci90_hi_pp'] <= MARGIN_PP:
            r['verdict'] = 'EQUIVALENT'
        elif hp < 0.05 and r['boot95_lo_pp'] > 0:
            r['verdict'] = 'HELPS'
        elif hp < 0.05 and r['boot95_hi_pp'] < 0:
            r['verdict'] = 'HURTS'
        else:
            r['verdict'] = 'INCONCLUSIVE'
    return rows


def family(rows):
    v = {r['verdict'] for r in rows}
    return v.pop() if len(v) == 1 and len(rows) == len(DRAWS) else 'draw-dependent'


def run(in_csv, out_dir):
    P = load_pertrace(in_csv)
    prim = sec6_family(P, 'L2-res', 'L1-res', 'D1-P')
    s2 = sec6_family(P, 'L1-res', 'L0-res', 'D1-S2')
    s3 = sec6_family(P, 'L2-full', 'L1-full', 'D1-S3')
    s1 = ft_stats.eval_fit_family(P, TS, 'NR2', 'L2-res', 'D1-S1')
    s4 = ft_stats.eval_fit_family(P, TS, 'RL-full', 'L2-full', 'D1-S4')
    fam = {'D1-P': family(prim), 'D1-S2': family(s2), 'D1-S3': family(s3),
           'D1-S1': ft_stats.family_verdict([r['verdict'] for r in s1]),
           'D1-S4': ft_stats.family_verdict([r['verdict'] for r in s4])}
    os.makedirs(out_dir, exist_ok=True)
    allrows = prim + s1 + s2 + s3 + s4
    keys = sorted({k for r in allrows for k in r})
    with open(os.path.join(out_dir, 'd1_results.csv'), 'w', newline='') as fh:
        w = csv.DictWriter(fh, fieldnames=keys); w.writeheader(); w.writerows(allrows)
    v = fam['D1-P']
    lines = [f'{f}: {fam[f]}' for f in ('D1-P', 'D1-S1', 'D1-S2', 'D1-S3', 'D1-S4')]
    lines += ['', 'Wording (section 7, selected by D1-P): ' + WORDING[v],
              'Title rule: ' + ('"Is Reinforcement Learning Necessary for Link Adaptation?" allowed' if v in TITLE_OK
                                else 'keep "How Much Does Deep RL Add to Deadline-Aware Link Adaptation? A Comparator-Ladder Study"')]
    open(os.path.join(out_dir, 'd1_summary.txt'), 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
    return fam, allrows


def selftest():
    import tempfile
    rng = np.random.default_rng(1)
    T = 500
    base = rng.uniform(0.4, 0.8, T)
    def write(path, l2_shift):
        with open(path, 'w', newline='') as fh:
            w = csv.writer(fh); w.writerow(['trace_set', 'scheme', 'seed', 'trace', 'value'])
            for k in DRAWS:
                for name, shift in (('L0-res', -0.01), ('L1-res', 0.0), ('L2-res', l2_shift), ('L0-full', 0.0), ('L1-full', 0.0), ('L2-full', l2_shift)):
                    for t in range(T):
                        w.writerow([TS, f'{name}-M1fit{k}', 0, t + 1, base[t] + shift + rng.normal(0, 0.002)])
            for name in ('NR2', 'RL-full'):
                for s in range(1, 11):
                    for t in range(T):
                        w.writerow([TS, name, s, t + 1, base[t] - 0.02 + rng.normal(0, 0.01)])
    with tempfile.TemporaryDirectory() as td:
        f = os.path.join(td, 'p.csv')
        write(f, 0.0); fam, _ = run(f, td); assert fam['D1-P'] == 'EQUIVALENT', fam
        write(f, 0.02); fam, _ = run(f, td); assert fam['D1-P'] == 'HELPS', fam
        write(f, -0.02); fam, _ = run(f, td); assert fam['D1-P'] == 'HURTS', fam
        assert fam['D1-S2'] == 'HELPS', fam      # L1 above L0 by 1 pp
    print('d_stats selftest PASS (EQUIVALENT, HELPS, HURTS, family rule, FT families run)')


if __name__ == '__main__':
    if len(sys.argv) > 1 and sys.argv[1] == '--selftest':
        selftest()
    else:
        cfg_in = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(HERE), 'Dataset', 'd', 'pertrace_d.csv')
        out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(os.path.dirname(HERE), 'Dataset', 'd')
        fam, _ = run(cfg_in, out)
        print(open(os.path.join(out, 'd1_summary.txt'), encoding='utf-8').read())
