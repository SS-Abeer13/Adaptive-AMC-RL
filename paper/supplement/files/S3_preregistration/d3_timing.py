"""d3_timing.py -- Amendment 15 section 8, D3 (descriptive): decision time of the exact bounded
scheduled-user scoring of L0 (fit 1, restricted and full, ONNX Runtime) against all-users scoring.

Protocol (A3c, as review28/timing_pct.py): pinned libraries (NumPy 2.3.5, ONNX Runtime 1.27.0,
scikit-learn 1.7.1; asserted), HIGH_PRIORITY_CLASS, single thread, timer floor subtracted;
three rounds of 30,000 TTIs per N, the all-users and bounded versions alternated.
Inputs: N = 10 replays the scheduler states of d3_states_N10.mat (d3_dump.m, calibration traces
60001-60020); N = 50 and 100 use the T-GBT generator (review28/timing_pct.py:construct_s_now_1frame)
on calibration seeds 60001 + N, redrawn per TTI from a pool of 1,000 states, all users eligible.
Before timing, every state is decided by both versions; same user and MCS is asserted (and, at
N = 10, equality with the user and MCS recorded by MATLAB).
Outputs: Dataset/d/d3_timing.csv, Dataset/d/d3_raw_N{N}.npz, and d/d2_samples.mat (section 8, D2).

usage: python d3_timing.py [--smoke]
"""
import os, sys
os.environ.update(OMP_NUM_THREADS='1', OPENBLAS_NUM_THREADS='1', MKL_NUM_THREADS='1',
                  VECLIB_MAXIMUM_THREADS='1', NUMEXPR_NUM_THREADS='1')
import argparse, csv, importlib.util, time
import numpy as np
import scipy.io as sio
import psutil, joblib, sklearn
import onnxruntime as ort

HERE = os.path.dirname(os.path.abspath(__file__))
V17X = os.path.dirname(HERE)
DS = os.path.join(V17X, 'Dataset')
OFFS = {'res': np.array([-3, -2, -1]), 'full': np.array([-4, -3, -2, -1, 0, 1, 2])}
PINS = {'numpy': '2.3.5', 'onnxruntime': '1.27.0', 'sklearn': '1.7.1'}

_spec = importlib.util.spec_from_file_location('timing_pct', os.path.join(V17X, 'review28', 'timing_pct.py'))
TP = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(TP)   # build_onnx_from_hgbt, construct_s_now_1frame


def lut():
    rows = list(csv.DictReader(open(os.path.join(HERE, 'tbs_lut.csv'), newline='')))
    return np.array([float(r['tbs_total_rb']) for r in rows]), int(rows[0]['min_cqi']), int(rows[0]['max_cqi'])


TBS, CMIN, CMAX = lut()


class Scorer:
    def __init__(self):
        clf = joblib.load(os.path.join(DS, 'r1b_model.joblib'))
        o = ort.SessionOptions(); o.intra_op_num_threads = 1; o.inter_op_num_threads = 1
        o.execution_mode = ort.ExecutionMode.ORT_SEQUENTIAL
        self.sess = ort.InferenceSession(TP.build_onnx_from_hgbt(clf), o, providers=['CPUExecutionProvider'])

    def p(self, X):
        return self.sess.run(None, {'X': X})[1][:, 1]


def best_mcs(sc, obs, ref, B, users, offs):
    """L0's rule (evalPolicy_presub.m:gbt_ack_predict_best_mcs) for the given users, one batch."""
    cq = np.clip(ref[users, None] + offs[None, :], CMIN, CMAX)
    mc = np.clip(cq - 1, 0, 14)
    X = np.empty((len(users) * len(offs), 20), dtype=np.float32)
    X[:, :19] = np.repeat(obs[users], len(offs), axis=0)
    X[:, 19] = mc.ravel()
    p = sc.p(X).reshape(len(users), len(offs))
    out = np.empty(len(users), dtype=np.int64)
    for i in range(len(users)):
        best, bq = None, -np.inf
        for m in sorted(set(mc[i].tolist())):            # distinct MCS ascending; strict improvement
            j = int(np.where(mc[i] == m)[0][0])
            q = p[i, j] * min(TBS[m], B[users[i]])
            if q > bq + 1e-12:
                best, bq = m, q
        out[i] = best
    return out


def decide_all(sc, s, offs):
    N = len(s['ref']); pot = np.where(s['retx'], s['pot'], 0.0)
    new = np.where(s['elig'] & ~s['retx'])[0]
    mcs = np.full(N, -1)
    if len(new):
        mcs[new] = best_mcs(sc, s['obs'], s['ref'], s['B'], new, offs)
        pot[new] = TBS[mcs[new]] * 1e-3
    u = int(np.argmax(pot / np.maximum(s['R'], 0.1)))
    return u, int(mcs[u]), len(new)


def decide_bounded(sc, s, offs):
    N = len(s['ref']); metric = np.full(N, -np.inf)
    rt = np.where(s['elig'] & s['retx'])[0]
    metric[rt] = s['pot'][rt] / np.maximum(s['R'][rt], 0.1)
    new = np.where(s['elig'] & ~s['retx'])[0]
    mx = np.clip(np.clip(s['ref'][new] + offs.max(), CMIN, CMAX) - 1, 0, 14)
    ubm = TBS[mx] * 1e-3 / np.maximum(s['R'][new], 0.1)
    order = new[np.argsort(-ubm, kind='stable')]
    ub_of = dict(zip(new.tolist(), ubm.tolist()))
    mcs = np.full(N, -1); n = 0
    for i in order:
        if ub_of[int(i)] < metric.max():
            break
        mcs[i] = best_mcs(sc, s['obs'], s['ref'], s['B'], np.array([i]), offs)[0]; n += 1
        metric[i] = TBS[mcs[i]] * 1e-3 / max(s['R'][i], 0.1)
    u = int(np.argmax(metric))
    return u, int(mcs[u]), n


def states_N10(mode):
    m = sio.loadmat(os.path.join(HERE, 'd3_states_N10.mat'), squeeze_me=True, struct_as_record=False)
    out = []
    for r in np.atleast_1d(m[mode]):
        out.append(dict(obs=np.asarray(r.obs, np.float32), ref=np.asarray(r.ref, np.int64).ravel(),
                        B=np.asarray(r.B, float).ravel(), R=np.asarray(r.R, float).ravel(),
                        elig=np.asarray(r.elig, bool).ravel(), retx=np.asarray(r.retx, bool).ravel(),
                        pot=np.asarray(r.pot, float).ravel(), u_all=int(r.u_all) - 1, mcs_all=int(r.mcs_all)))
    return out


def states_gen(N, n_pool=1000):
    rng = np.random.RandomState(60001 + N)
    out = []
    for _ in range(n_pool):
        ref = rng.randint(1, 16, size=N).astype(np.int32)
        obs_SINR = rng.randn(N).astype(np.float32) * 8.0 + 10.0
        nk = rng.rand(N).astype(np.float32) * 0.2
        H_pend = (rng.rand(N) > 0.5).astype(np.float32)
        H_nret = rng.randint(0, 4, size=N).astype(np.float32)
        r_ema = rng.rand(N).astype(np.float32) * 50.0
        sl = rng.randint(1, 11, size=N).astype(np.float32)
        busy = rng.randint(0, 5, size=N).astype(np.float32)
        B = rng.randint(500, 10000, size=N).astype(np.float64)
        ctx = np.zeros((N, 3), np.float32); ctx[:, 0] = 1.0
        obs = TP.construct_s_now_1frame(ref, ref.copy(), obs_SINR, obs_SINR.copy(), obs_SINR.copy(), np.zeros(N, np.float32),
                                        nk, H_pend, H_nret, r_ema, sl, busy, ctx, N)
        out.append(dict(obs=obs, ref=ref.astype(np.int64), B=B, R=r_ema.astype(float), elig=np.ones(N, bool),
                        retx=np.zeros(N, bool), pot=np.zeros(N), u_all=None, mcs_all=None))
    return out


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('--smoke', action='store_true'); a = ap.parse_args()
    vers = dict(numpy=np.__version__, onnxruntime=ort.__version__, sklearn=sklearn.__version__)
    if not a.smoke:
        assert vers == PINS, f'pinned libraries required: {vers} != {PINS}'
    try:
        psutil.Process().nice(psutil.HIGH_PRIORITY_CLASS); prio = 'HIGH_PRIORITY_CLASS'
    except Exception as e:
        prio = f'default ({e})'
    sc = Scorer()
    n_tti, rounds, Ns = (200, 1, [10, 50]) if a.smoke else (30000, 3, [10, 50, 100])
    t_noise = np.empty(n_tti)
    for k in range(n_tti):
        t0 = time.perf_counter_ns(); t_noise[k] = (time.perf_counter_ns() - t0) / 1000.0
    floor = float(np.median(t_noise))
    rows, d2 = [], {}
    for N in Ns:
        for mode, offs in OFFS.items():
            S = states_N10(f'gbt_{mode}_ack') if N == 10 else states_gen(N, 100 if a.smoke else 1000)
            if a.smoke:
                S = S[:100]
            # correctness pass (section 8: 100 % same user and MCS, asserted)
            nsc = []
            for s in S:
                ua, ma, _ = decide_all(sc, s, offs); ub, mb, n = decide_bounded(sc, s, offs)
                assert (ua, ma) == (ub, mb), f'D3: bounded variant differs (N={N}, {mode})'
                if s['u_all'] is not None:
                    assert (ua, ma) == (s['u_all'], s['mcs_all']), f'D3: differs from MATLAB (N={N}, {mode})'
                nsc.append(n)
            raw = {'all': [], 'bnd': []}
            for r in range(rounds):
                for var in (('all', 'bnd') if r % 2 == 0 else ('bnd', 'all')):
                    f = decide_all if var == 'all' else decide_bounded
                    for k in range(min(500, n_tti)):
                        f(sc, S[k % len(S)], offs)                       # warm-up
                    t = np.empty(n_tti)
                    for k in range(n_tti):
                        s = S[k % len(S)]
                        t0 = time.perf_counter_ns(); f(sc, s, offs); t[k] = (time.perf_counter_ns() - t0) / 1000.0
                    raw[var].append(t - floor)
            for var in ('all', 'bnd'):
                t = np.concatenate(raw[var])
                rows.append(dict(N=N, actions=mode, version=var, samples=len(t), median_us=np.median(t),
                                 p99_us=np.percentile(t, 99), share_le_1000us=np.mean(t <= 1000), share_le_500us=np.mean(t <= 500),
                                 mean_users_scored=(np.mean(nsc) if var == 'bnd' else np.mean([np.sum(s['elig'] & ~s['retx']) for s in S])),
                                 priority=prio, **vers))
                if N == 10:
                    d2[f'l0{mode}_{var}'] = t
            if not a.smoke:
                np.savez_compressed(os.path.join(DS, 'd', f'd3_raw_N{N}_{mode}.npz'), all=np.array(raw['all']), bnd=np.array(raw['bnd']), floor=floor)
            print(f'D3 N={N} {mode}: {len(S)} states, bounded == all-users in 100 % (asserted); mean users scored {np.mean(nsc):.2f}')
    if a.smoke:
        print('D3 smoke: code runs (no numbers reported)'); return
    os.makedirs(os.path.join(DS, 'd'), exist_ok=True)
    with open(os.path.join(DS, 'd', 'd3_timing.csv'), 'w', newline='') as fh:
        w = csv.DictWriter(fh, fieldnames=list(rows[0].keys())); w.writeheader(); w.writerows(rows)
    # D2 latency samples (section 8): RL = pooled pinned B2 samples; L0 all-users = pooled pinned B2
    # samples; L0 bounded = the D3 samples above (N = 10). All in microseconds, floor subtracted.
    b2 = [np.load(os.path.join(V17X, 'review28', 'raw', f'timing_raw_pinned_r{r}.npz')) for r in (1, 2, 3)]
    sub = lambda z, k: z[k] - float(np.median(z['noise']))
    out = dict(rl=np.concatenate([sub(z, 'nr2_a2c_numpy') for z in b2]),
               l0res_all=np.concatenate([sub(z, 'gbt_res_onnx') for z in b2]),
               l0full_all=np.concatenate([sub(z, 'gbt_full_onnx') for z in b2]),
               l0res_bnd=d2['l0res_bnd'], l0full_bnd=d2['l0full_bnd'])
    sio.savemat(os.path.join(HERE, 'd2_samples.mat'), out)
    print('D3: d3_timing.csv and d2_samples.mat written')


if __name__ == '__main__':
    main()
