"""rs_stats.py -- Amendment 16 section 6: NR2-fix comparisons on Amendment 15's evaluation bank.

RS-H  (primary)   NR2-fix vs GBT-res-ACK (= L0-res) fits 1-4, Holm over 4: symmetric rule of Amendment 13
                  section 4 (ft_stats.eval_fit_family, classify_sym, family_verdict)
RS-S1 (secondary) NR2-fix vs NR2, paired by seed and trace: same rule, with the hierarchical interval
                  resampling seeds jointly (paired) and traces jointly
RS-S2 (secondary) NR2-fix vs Context-joint-500: NR2's frozen verdict rule (ft_stats.h3_verdict on
                  nr2_stats.seed_level)
RS-S3 (secondary) L2 restricted vs NR2-fix, draws 1-4, Holm over 4: symmetric rule (L2 in the
                  supervised slot)
Reported beside RS-H without a test: mean over the four fits of the gap (GBT-res-ACK minus RL) in
percentage points of on-time ratio, for NR2-fix and NR2, next to the fresh-trace bank's 2.46.

Inputs: Dataset/d/pertrace_d.csv (Amendment 15, unchanged) + Dataset/rs/pertrace_rs.csv
usage: python rs_stats.py [pertrace_d.csv] [pertrace_rs.csv] [out_dir] | --selftest
"""
import csv, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, os.path.join(REPO, 'paper', 'analysis'))
from nr2_stats import r1, holm, seed_level as nr2_seed_level   # frozen
from presub_stats import load_pertrace, get, check_pairing     # frozen
import ft_stats                                                # frozen (Amendment 13)

TS = 'D'
SEEDS = list(range(1, 11))
FT_GAP_PP = 2.46
B_HIER = ft_stats.B_HIER
BOOT_SEED = ft_stats.BOOT_SEED
WORDING = {
    'holds': "Retrained with the scheduled rate computed as in evaluation, residual A2C still lost to every training draw of the supervised learner; the gap was {x:.2f} percentage points, against {y:.2f} for the original policies on the same traces.",
    'fit-dependent': "Retrained with the corrected scheduled rate, residual A2C lost to some training draws of the supervised learner but not all; the original ranking depends partly on the training mismatch.",
    'does not replicate': "Retrained with the corrected scheduled rate, residual A2C no longer differed significantly from the supervised learner; the headline ranking does not survive the correction.",
    'reverses': "Retrained with the corrected scheduled rate, residual A2C beat the supervised learner for at least one training draw; the headline ranking reverses.",
}
VERDICT_MAP = {'holds on fresh traces': 'holds', 'fit-dependent': 'fit-dependent',
               'does not replicate': 'does not replicate', 'reverses': 'reverses', 'not run': 'not run'}


def merge(d_csv, rs_csv):
    P = load_pertrace(d_csv); Q = load_pertrace(rs_csv)
    for k, v in Q.items():
        assert k not in P, f'scheme {k} in both files'
        P[k] = v
    return P


def paired_hier_boot(A, B, B_rep=B_HIER, seed=BOOT_SEED):
    """As ft_stats.crossed_hier_boot, but A and B share seed and trace indices (paired by seed and trace)."""
    rng = np.random.default_rng(seed)
    S, T = A.shape
    hb = np.empty(B_rep)
    for b0 in range(0, B_rep, 500):
        m = min(500, B_rep - b0)
        si = rng.integers(0, S, size=(m, S)); ti = rng.integers(0, T, size=(m, T))
        ra = A[:, ti].mean(axis=2); rb = B[:, ti].mean(axis=2)
        a_b = ra[si, np.arange(m)[:, None]].mean(axis=1); b_b = rb[si, np.arange(m)[:, None]].mean(axis=1)
        hb[b0:b0 + m] = 100.0 * (a_b / b_b - 1.0)
    seeds_ahead = int(np.sum(A.mean(axis=1) > B.mean(axis=1)))
    return float(np.percentile(hb, 2.5)), float(np.percentile(hb, 97.5)), seeds_ahead, S


def s1_row(P):
    A = get(P, TS, 'NR2-fix', SEEDS); Bm = get(P, TS, 'NR2', SEEDS)
    if A is None or Bm is None:
        return []
    check_pairing(P, TS, ['NR2-fix', 'NR2'])
    r = r1(A.mean(axis=0), Bm.mean(axis=0)); hp = float(holm(np.array([r['p']]))[0])
    lo, hi, sa, ns = paired_hier_boot(A, Bm)
    v = ft_stats.classify_sym(r, hp, lo, hi)
    v = {'SUP-BEATS': 'NR2-BEATS', 'RL-BEATS': 'NR2-fix-BEATS'}.get(v, v)
    return [dict(family='RS-S1', comparison='NR2-fix vs NR2 (paired by seed and trace)', fit=0,
                 rl_ontime=float(A.mean()), cmp_ontime=float(Bm.mean()), **r, holm_p=hp,
                 hier95_lo=lo, hier95_hi=hi, seeds_ahead=sa, n_seeds=ns, verdict=v)]


def s2_row(P):
    A = get(P, TS, 'NR2-fix', SEEDS); cj = get(P, TS, 'Context-joint-500')
    if A is None or cj is None:
        return []
    check_pairing(P, TS, ['NR2-fix', 'Context-joint-500'])
    r = r1(A.mean(axis=0), cj); sl = nr2_seed_level(A, cj)
    return [dict(family='RS-S2', comparison='NR2-fix vs Context-joint-500', fit=0, rl_ontime=float(A.mean()),
                 cmp_ontime=float(cj.mean()), **r, holm_p=float(r['p']), hier95_lo=float(sl['hier95_lo']),
                 hier95_hi=float(sl['hier95_hi']), seeds_ahead=sl['seeds_above'], n_seeds=sl['n_seeds'],
                 verdict=ft_stats.h3_verdict(r, sl))]


def gap_pp(P, rl):
    A = get(P, TS, rl, SEEDS)
    if A is None:
        return float('nan')
    a = A.mean(axis=0)
    return float(np.mean([100.0 * (get(P, TS, f'L0-res-M1fit{k}').mean() - a.mean()) for k in ft_stats.FITS]))


def run(d_csv, rs_csv, out_dir):
    P = merge(d_csv, rs_csv)
    h = ft_stats.eval_fit_family(P, TS, 'NR2-fix', 'L0-res', 'RS-H')
    s3 = ft_stats.eval_fit_family(P, TS, 'NR2-fix', 'L2-res', 'RS-S3')
    s1 = s1_row(P); s2 = s2_row(P)
    vh = VERDICT_MAP[ft_stats.family_verdict([r['verdict'] for r in h])]
    v3 = ft_stats.family_verdict([r['verdict'] for r in s3])
    x, y = gap_pp(P, 'NR2-fix'), gap_pp(P, 'NR2')
    os.makedirs(out_dir, exist_ok=True)
    rows = h + s1 + s2 + s3
    keys = sorted({k for r in rows for k in r})
    with open(os.path.join(out_dir, 'rs_results.csv'), 'w', newline='') as fh:
        w = csv.DictWriter(fh, fieldnames=keys); w.writeheader(); w.writerows(rows)
    lines = [f'RS-H (primary, NR2-fix vs GBT-res-ACK fits 1-4): {vh}',
             'RS-S1 (NR2-fix vs NR2): ' + (s1[0]['verdict'] if s1 else 'not run'),
             'RS-S2 (NR2-fix vs Context-joint-500, NR2 rule): ' + (s2[0]['verdict'] if s2 else 'not run'),
             f'RS-S3 (L2 restricted vs NR2-fix, draws 1-4): {v3}',
             f'Gap (GBT-res-ACK minus RL, mean of 4 fits, pp): NR2-fix {x:.2f} | NR2 {y:.2f} | fresh-trace bank {FT_GAP_PP:.2f}',
             '', 'Wording (section 7): ' + (WORDING[vh].format(x=x, y=y) if vh in WORDING else 'incomplete'),
             '' if vh == 'holds' else 'Section 7: verdict is not "holds" -> abstract and conclusion must say so; headline restated around the corrected policies.']
    open(os.path.join(out_dir, 'rs_summary.txt'), 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
    return dict(H=vh, S1=s1[0]['verdict'] if s1 else None, S2=s2[0]['verdict'] if s2 else None, S3=v3, gap_fix=x, gap_nr2=y)


def selftest():
    import tempfile
    rng = np.random.default_rng(3); T = 500
    base = rng.uniform(0.4, 0.8, T)
    def write(dpath, rpath, fix_shift):
        with open(dpath, 'w', newline='') as fh:
            w = csv.writer(fh); w.writerow(['trace_set', 'scheme', 'seed', 'trace', 'value'])
            for k in ft_stats.FITS:
                for name, sh in (('L0-res', 0.0), ('L2-res', 0.0)):
                    for t in range(T): w.writerow([TS, f'{name}-M1fit{k}', 0, t + 1, base[t] + sh + rng.normal(0, 0.002)])
            for s in SEEDS:
                for t in range(T): w.writerow([TS, 'NR2', s, t + 1, base[t] - 0.025 + rng.normal(0, 0.01)])
            for t in range(T): w.writerow([TS, 'Context-joint-500', 0, t + 1, base[t] - 0.05 + rng.normal(0, 0.002)])
        with open(rpath, 'w', newline='') as fh:
            w = csv.writer(fh); w.writerow(['trace_set', 'scheme', 'seed', 'trace', 'value'])
            for s in SEEDS:
                for t in range(T): w.writerow([TS, 'NR2-fix', s, t + 1, base[t] + fix_shift + rng.normal(0, 0.01)])
    with tempfile.TemporaryDirectory() as td:
        dp, rp = os.path.join(td, 'd.csv'), os.path.join(td, 'r.csv')
        write(dp, rp, -0.025); v = run(dp, rp, td); assert v['H'] == 'holds' and v['S1'] == 'INCONCLUSIVE' and v['S2'] == 'CONFIRM', v
        write(dp, rp, 0.0); v = run(dp, rp, td); assert v['H'] == 'does not replicate' and v['S1'] == 'NR2-fix-BEATS', v
        write(dp, rp, 0.02); v = run(dp, rp, td); assert v['H'] == 'reverses' and v['S3'] == 'reverses', v
    print('rs_stats selftest PASS (holds, does not replicate, reverses; S1 paired, S2 NR2 rule, S3)')


if __name__ == '__main__':
    if len(sys.argv) > 1 and sys.argv[1] == '--selftest':
        selftest()
    else:
        ds = os.path.join(os.path.dirname(HERE), 'Dataset')
        a = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ds, 'd', 'pertrace_d.csv')
        b = sys.argv[2] if len(sys.argv) > 2 else os.path.join(ds, 'rs', 'pertrace_rs.csv')
        o = sys.argv[3] if len(sys.argv) > 3 else os.path.join(ds, 'rs')
        run(a, b, o); print(open(os.path.join(o, 'rs_summary.txt'), encoding='utf-8').read())
