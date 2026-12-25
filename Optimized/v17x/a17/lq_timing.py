"""lq_timing.py -- Amendment 17 section 6d (descriptive): decision time of LQ (draw 1) with exact
bounded scheduled-user scoring, D3's protocol (d/d3_timing.py, imported). Only the candidate scorer
changes: LQ is a regressor on [19 features, delta, MCS, payload].

usage: python lq_timing.py [--smoke]          (venv_pinned: NumPy 2.3.5, ORT 1.27.0, sklearn 1.7.1)
"""
import argparse, csv, importlib.util, os, time
HERE = os.path.dirname(os.path.abspath(__file__))
V17X = os.path.dirname(HERE)
_spec = importlib.util.spec_from_file_location('d3_timing', os.path.join(V17X, 'd', 'd3_timing.py'))
D3 = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(D3)     # sets single-thread env first

import numpy as np                      # noqa: E402
import scipy.io as sio                  # noqa: E402
import joblib, psutil, onnxruntime as ort, sklearn   # noqa: E402
from onnx import TensorProto, helper    # noqa: E402

OUT = os.path.join(V17X, 'Dataset', 'a17')
BASE_OFF = -2
L2_FULL = os.path.join(V17X, 'Dataset', 'd', 'eval_models', 'L2_full_draw1_leaf15_iter300_K5.joblib')


def onnx_regressor(model):
    """ONNX TreeEnsembleRegressor of a HistGradientBoostingRegressor (identity link)."""
    a = {k: [] for k in ('nodes_treeids', 'nodes_nodeids', 'nodes_featureids', 'nodes_values', 'nodes_modes',
                         'nodes_truenodeids', 'nodes_falsenodeids', 'target_treeids', 'target_nodeids',
                         'target_ids', 'target_weights')}
    for t, pred in enumerate(model._predictors):
        nd = pred[0].nodes
        for i, n in enumerate(nd):
            leaf = bool(n['is_leaf'])
            a['nodes_treeids'].append(t); a['nodes_nodeids'].append(i)
            a['nodes_featureids'].append(0 if leaf else int(n['feature_idx']))
            a['nodes_values'].append(0.0 if leaf else float(n['num_threshold']))
            a['nodes_modes'].append('LEAF' if leaf else 'BRANCH_LEQ')
            a['nodes_truenodeids'].append(0 if leaf else int(n['left']))
            a['nodes_falsenodeids'].append(0 if leaf else int(n['right']))
            if leaf:
                a['target_treeids'].append(t); a['target_nodeids'].append(i)
                a['target_ids'].append(0); a['target_weights'].append(float(n['value']))
    node = helper.make_node('TreeEnsembleRegressor', ['X'], ['y'], domain='ai.onnx.ml', n_targets=1,
                            base_values=[float(np.ravel(model._baseline_prediction)[0])], **a)
    graph = helper.make_graph([node], 'lq', [helper.make_tensor_value_info('X', TensorProto.FLOAT, [None, model.n_features_in_])],
                              [helper.make_tensor_value_info('y', TensorProto.FLOAT, [None, 1])])
    m = helper.make_model(graph, opset_imports=[helper.make_opsetid('', 17), helper.make_opsetid('ai.onnx.ml', 3)])
    m.ir_version = 8
    return m.SerializeToString()


class LQScorer:
    def __init__(self, path):
        self.model = joblib.load(path)
        o = ort.SessionOptions(); o.intra_op_num_threads = 1; o.inter_op_num_threads = 1
        o.execution_mode = ort.ExecutionMode.ORT_SEQUENTIAL
        self.sess = ort.InferenceSession(onnx_regressor(self.model), o, providers=['CPUExecutionProvider'])

    def q(self, X):
        return self.sess.run(None, {'X': X})[0][:, 0]


def best_mcs(sc, obs, ref, B, users, offs):
    """evalPolicy_d.m:dq_best_mcs for the given users, one batch."""
    cq = np.clip(ref[users, None] + offs[None, :], D3.CMIN, D3.CMAX)
    mc = np.clip(cq - 1, 0, 14)
    rows, owner, mcs = [], [], []
    for i, u in enumerate(users):
        for m in sorted(set(mc[i].tolist())):
            dl = offs[mc[i] == m] - BASE_OFF
            d = dl[np.argmin(np.abs(dl) + 1e-6 * (dl > 0))]
            rows.append((d, m, min(D3.TBS[m], B[u]))); owner.append(i); mcs.append(m)
    X = np.empty((len(rows), 22), dtype=np.float32)
    X[:, :19] = obs[users][owner]
    X[:, 19:] = np.array(rows, dtype=np.float32)
    q = sc.q(X)
    out = np.empty(len(users), dtype=np.int64); bq = np.full(len(users), -np.inf)
    for k, (i, m) in enumerate(zip(owner, mcs)):      # ascending MCS per user; strict improvement
        if q[k] > bq[i] + 1e-12:
            out[i], bq[i] = m, q[k]
    return out


D3.best_mcs = best_mcs          # D3.decide_all / decide_bounded then score with LQ


def check_onnx(sc, S):
    X = []
    for s in S:
        for u in range(len(s['ref'])):
            m = int(np.clip(s['ref'][u] - 3, 0, 14))
            X.append(np.r_[s['obs'][u], 0.0, m, min(D3.TBS[m], s['B'][u])])
        if len(X) >= 1000:
            break
    X = np.array(X[:1000], dtype=np.float32)
    d = np.abs(sc.q(X) - sc.model.predict(X.astype(np.float64))).max()
    assert len(X) == 1000 and d <= 1e-4, f'ONNX differs from scikit-learn: {d} on {len(X)} rows'
    print(f'ONNX vs scikit-learn on {len(X)} rows: max abs difference {d:.2e}')


def main():
    ap = argparse.ArgumentParser(); ap.add_argument('--smoke', action='store_true'); a = ap.parse_args()
    vers = dict(numpy=np.__version__, onnxruntime=ort.__version__, sklearn=sklearn.__version__)
    assert vers == D3.PINS, f'pinned libraries required: {vers} != {D3.PINS}'
    psutil.Process().nice(psutil.HIGH_PRIORITY_CLASS)
    sc = LQScorer(L2_FULL)
    offs = D3.OFFS['full']
    n_tti, rounds, Ns = (200, 1, [10, 50]) if a.smoke else (30000, 3, [10, 50, 100])
    t_noise = np.empty(n_tti)
    for k in range(n_tti):
        t0 = time.perf_counter_ns(); t_noise[k] = (time.perf_counter_ns() - t0) / 1000.0
    floor = float(np.median(t_noise))
    rows, d2 = [], None
    for N in Ns:
        S = D3.states_N10('gbt_full_ack') if N == 10 else D3.states_gen(N, 100 if a.smoke else 1000)
        if a.smoke:
            S = S[:100]
        check_onnx(sc, S)
        nsc = []
        for s in S:
            ua, ma, _ = D3.decide_all(sc, s, offs); ub, mb, n = D3.decide_bounded(sc, s, offs)
            assert (ua, ma) == (ub, mb), f'bounded variant differs (N={N})'
            nsc.append(n)
        raw = []
        for _ in range(rounds):
            for k in range(min(500, n_tti)):
                D3.decide_bounded(sc, S[k % len(S)], offs)
            t = np.empty(n_tti)
            for k in range(n_tti):
                s = S[k % len(S)]
                t0 = time.perf_counter_ns(); D3.decide_bounded(sc, s, offs); t[k] = (time.perf_counter_ns() - t0) / 1000.0
            raw.append(t - floor)
        t = np.concatenate(raw)
        rows.append(dict(N=N, scheme='LQ', version='bnd', samples=len(t), median_us=np.median(t), p99_us=np.percentile(t, 99),
                         share_le_1000us=np.mean(t <= 1000), share_le_500us=np.mean(t <= 500),
                         mean_users_scored=np.mean(nsc), **vers))
        if N == 10:
            d2 = t
        print(f'LQ timing N={N}: bounded == all-users on {len(S)} states (asserted)')
    if a.smoke:
        print('lq_timing smoke: code runs (no numbers reported)'); return
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, 'lq_timing.csv'), 'w', newline='') as fh:
        w = csv.DictWriter(fh, fieldnames=list(rows[0].keys())); w.writeheader(); w.writerows(rows)
    sio.savemat(os.path.join(OUT, 'd2_lq_samples.mat'), dict(lq_bnd=d2))


if __name__ == '__main__':
    main()
