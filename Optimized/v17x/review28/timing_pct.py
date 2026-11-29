"""timing_pct.py -- review28 B2: per-TTI timing percentiles (copy of ft/tgbt_b_timing.py).
Changes vs the original: runs as export / worker / drive / aggregate modes (see main);
times only N = 10; NR2 A2C full policy step (A3c NumPy harness,
copied from run_a3c.py) plus GBT-res-ACK and GBT-full-ACK on ONNX Runtime; saves raw
samples to review28/timing_raw.npz; writes Dataset/review28/timing_pct.csv; does not
touch tgbt_timing.txt. Equivalence check kept for the ONNX runtime only; the ONNX
model is built from r1b_trees.mat and checked against the vectorized NumPy trees,
because r1b_model.joblib needs scikit-learn 1.7.1 (installed: 1.9.0).

Original docstring follows.

(Descriptive, added after seeing T-GBT scikit-learn overhead.)

Benchmarks the exact fit-1 trees (r1b_model.joblib / r1b_trees.mat) across 3 runtimes:
  (a) ONNX Runtime (TreeEnsembleClassifier, single-threaded ORT_SEQUENTIAL)
  (b) Vectorized NumPy tree traversal of exported trees (trees_export)
  (c) Treelite GTIL (compiled C++ tree inference, nthread=1)

Protocol (identical to A3c):
  - Single-threaded (OMP=1, MKL=1, OPENBLAS=1, ORT intra=inter=1, Treelite nthread=1)
  - HIGH_PRIORITY_CLASS
  - Empty-loop timer noise floor subtracted
  - Equivalence checked on 10,000 calibration feature rows x all candidate MCS values
    (GBT-res-ACK: 30,000 rows; GBT-full-ACK: 70,000 rows) -> max |dp| <= 1e-6 and 100% MCS match
  - Timed for N in {10, 50, 100} users per TTI (all N users x K candidates per TTI)
  - Appends section 'T-GBT-b (descriptive, added after T-GBT)' to tgbt_timing.txt
"""
import os
import sys

os.environ["OMP_NUM_THREADS"] = "1"
os.environ["OPENBLAS_NUM_THREADS"] = "1"
os.environ["MKL_NUM_THREADS"] = "1"
os.environ["VECLIB_MAXIMUM_THREADS"] = "1"
os.environ["NUMEXPR_NUM_THREADS"] = "1"

import time
import argparse
import json
import subprocess
import psutil
import h5py
import numpy as np
import scipy.io as sio
import onnx
from onnx import helper, TensorProto
try:
    import joblib
except ImportError:
    joblib = None
import onnxruntime as ort

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
DATASET_DIR = os.path.join(REPO_ROOT, "Optimized", "v17x", "Dataset")
TGBT_TXT = os.path.join(DATASET_DIR, "ft", "tgbt_timing.txt")


def construct_s_now_1frame(ref_in, prevRef_in, obs_in, prev_obs_in, obs_4_in, off_in,
                           nk_in, H_pend_in, H_nret_in, r_ema_in, sl_in, busy_cnt_in, ctx_in, N, Dm=10.0):
    """Build the 19-feature current-frame matrix (N x 19)."""
    dRef = np.clip(ref_in - prevRef_in, -3, 3)
    dS = obs_in - prev_obs_in
    slope4 = (obs_in - obs_4_in) * 0.25
    r_max = np.max(r_ema_in)
    r_norm = r_ema_in / r_max if r_max > 1e-6 else np.zeros_like(r_ema_in)

    s_now = np.empty((N, 19), dtype=np.float32)
    s_now[:, 0] = ref_in / 15.0
    s_now[:, 1] = dRef / 5.0
    s_now[:, 2] = obs_in / 30.0
    s_now[:, 3] = dS / 5.0
    s_now[:, 4] = off_in / 5.0
    s_now[:, 5] = slope4 / 5.0
    s_now[:, 6] = nk_in
    s_now[:, 7] = H_pend_in
    s_now[:, 8] = H_nret_in / 3.0
    s_now[:, 9] = r_norm
    s_now[:, 10] = np.minimum(sl_in, Dm) / Dm
    s_now[:, 11] = 1.0
    s_now[:, 12] = 0.0
    s_now[:, 13] = busy_cnt_in / 8.0
    s_now[:, 14] = 0.0
    s_now[:, 15] = 0.0
    s_now[:, 16:19] = ctx_in
    return s_now


def build_onnx_from_hgbt(clf):
    """Build ONNX TreeEnsembleClassifier directly from HistGradientBoostingClassifier._predictors."""
    nodes_treeids = []
    nodes_nodeids = []
    nodes_featureids = []
    nodes_values = []
    nodes_hitrates = []
    nodes_modes = []
    nodes_truenodeids = []
    nodes_falsenodeids = []
    nodes_missing = []

    target_treeids = []
    target_nodeids = []
    target_ids = []
    target_weights = []

    for tid, pred in enumerate(clf._predictors):
        nodes = pred[0].nodes
        n_nodes = len(nodes)
        for nid in range(n_nodes):
            nd = nodes[nid]
            nodes_treeids.append(tid)
            nodes_nodeids.append(nid)
            nodes_hitrates.append(1.0)
            if nd['is_leaf']:
                nodes_featureids.append(0)
                nodes_values.append(0.0)
                nodes_modes.append('LEAF')
                nodes_truenodeids.append(0)
                nodes_falsenodeids.append(0)
                nodes_missing.append(0)
                target_treeids.append(tid)
                target_nodeids.append(nid)
                target_ids.append(0)
                target_weights.append(float(nd['value']))
            else:
                nodes_featureids.append(int(nd['feature_idx']))
                nodes_values.append(float(nd['num_threshold']))
                nodes_modes.append('BRANCH_LEQ')
                nodes_truenodeids.append(int(nd['left']))
                nodes_falsenodeids.append(int(nd['right']))
                nodes_missing.append(1 if bool(nd['missing_go_to_left']) else 0)

    base_val = float(np.ravel(clf._baseline_prediction)[0])
    node = helper.make_node(
        'TreeEnsembleClassifier',
        inputs=['X'],
        outputs=['label', 'probabilities'],
        domain='ai.onnx.ml',
        base_values=[base_val],
        class_ids=target_ids,
        class_nodeids=target_nodeids,
        class_treeids=target_treeids,
        class_weights=target_weights,
        classlabels_int64s=[0, 1],
        nodes_falsenodeids=nodes_falsenodeids,
        nodes_featureids=nodes_featureids,
        nodes_hitrates=nodes_hitrates,
        nodes_missing_value_tracks_true=nodes_missing,
        nodes_modes=nodes_modes,
        nodes_nodeids=nodes_nodeids,
        nodes_treeids=nodes_treeids,
        nodes_truenodeids=nodes_truenodeids,
        nodes_values=nodes_values,
        post_transform='LOGISTIC',
    )
    graph = helper.make_graph(
        [node],
        'hgbt_r1b',
        [helper.make_tensor_value_info('X', TensorProto.FLOAT, [None, 20])],
        [
            helper.make_tensor_value_info('label', TensorProto.INT64, [None]),
            helper.make_tensor_value_info('probabilities', TensorProto.FLOAT, [None, 2]),
        ],
    )
    model = helper.make_model(
        graph,
        ir_version=9,
        opset_imports=[
            helper.make_opsetid('', 13),
            helper.make_opsetid('ai.onnx.ml', 1),
        ],
    )
    onnx.checker.check_model(model)
    return model.SerializeToString()


class VectorizedNumpyTrees:
    """Vectorized NumPy tree traversal of exported trees (trees_export from r1b_trees.mat)."""
    def __init__(self, trees_mat_path):
        m = sio.loadmat(trees_mat_path)
        te = m['trees_export'][0, 0]
        self.baseline = float(te['baseline'][0, 0])
        trees_raw = te['trees'][0]
        self.n_trees = len(trees_raw)
        max_nodes = max(len(t['is_leaf'][0, 0].ravel()) for t in trees_raw)

        self.feat = np.zeros((self.n_trees, max_nodes), dtype=np.int32)
        self.th = np.zeros((self.n_trees, max_nodes), dtype=np.float64)
        self.left = np.zeros((self.n_trees, max_nodes), dtype=np.int32)
        self.right = np.zeros((self.n_trees, max_nodes), dtype=np.int32)
        self.val = np.zeros((self.n_trees, max_nodes), dtype=np.float64)
        self.is_leaf = np.ones((self.n_trees, max_nodes), dtype=bool)
        self.max_depth = 0

        for ti, tr_obj in enumerate(trees_raw):
            tr = tr_obj[0, 0]
            isl = tr['is_leaf'].ravel().astype(bool)
            n = len(isl)
            self.is_leaf[ti, :n] = isl
            self.feat[ti, :n] = np.clip(tr['feat'].ravel().astype(np.int32) - 1, 0, 19)
            self.th[ti, :n] = tr['th'].ravel().astype(np.float64)
            lf = tr['left'].ravel().astype(np.int32) - 1
            rt = tr['right'].ravel().astype(np.int32) - 1
            # For leaves, self-loop so vectorized traversal stays at leaf
            arange_n = np.arange(n, dtype=np.int32)
            self.left[ti, :n] = np.where(isl, arange_n, lf)
            self.right[ti, :n] = np.where(isl, arange_n, rt)
            self.val[ti, :n] = tr['val'].ravel().astype(np.float64)

        self.tree_idx = np.arange(self.n_trees, dtype=np.int32)[None, :]  # (1, T)
        # Compute exact max depth
        self.max_depth = 31  # max_leaf_nodes=31 => worst-case depth <= 30

    def predict_proba_1(self, X):
        # X: (M, 20)
        M = X.shape[0]
        idx = np.zeros((M, self.n_trees), dtype=np.int32)
        row_idx = np.arange(M, dtype=np.int32)[:, None]
        for _ in range(self.max_depth):
            isl = self.is_leaf[self.tree_idx, idx]
            if np.all(isl):
                break
            f = self.feat[self.tree_idx, idx]
            go_left = X[row_idx, f] <= self.th[self.tree_idx, idx]
            idx = np.where(isl, idx, np.where(go_left, self.left[self.tree_idx, idx], self.right[self.tree_idx, idx]))
        raw = self.baseline + self.val[self.tree_idx, idx].sum(axis=1)
        return 1.0 / (1.0 + np.exp(-raw))


def run_decision(score_fn, s_now, ref_in, bits_rem, offsets, tbs_lut, dtype=np.float32):
    N = len(ref_in)
    K = len(offsets)
    cand_cqi = np.clip(ref_in[:, None] + offsets[None, :], 1, 15)
    cand_mcs = np.clip(cand_cqi - 1, 0, 14)

    X_cand = np.empty((N * K, 20), dtype=dtype)
    X_cand[:, :19] = np.repeat(s_now, K, axis=0)
    X_cand[:, 19] = cand_mcs.ravel()

    p_hat = score_fn(X_cand).reshape(N, K)
    tb = tbs_lut[cand_mcs]
    ub = np.minimum(tb, bits_rem[:, None])
    q = p_hat * ub
    best_k = np.argmax(q, axis=1)
    return cand_mcs[np.arange(N), best_k], p_hat


def build_onnx_from_trees_export(trees_mat_path):
    """review28: same TreeEnsembleClassifier as build_onnx_from_hgbt, built from the exported
    fit-1 trees (r1b_trees.mat), because r1b_model.joblib needs scikit-learn 1.7.1."""
    te = sio.loadmat(trees_mat_path)['trees_export'][0, 0]
    base_val = float(te['baseline'][0, 0])
    a = {k: [] for k in ['tid', 'nid', 'feat', 'val', 'mode', 'tr', 'fa', 'miss']}
    tt, tn, tw = [], [], []
    for tid, tr_obj in enumerate(te['trees'][0]):
        tr = tr_obj[0, 0]
        isl = tr['is_leaf'].ravel().astype(bool)
        feat = tr['feat'].ravel().astype(int) - 1
        th = tr['th'].ravel().astype(float)
        lf = tr['left'].ravel().astype(int) - 1
        rt = tr['right'].ravel().astype(int) - 1
        val = tr['val'].ravel().astype(float)
        for nid in range(len(isl)):
            a['tid'].append(tid); a['nid'].append(nid)
            if isl[nid]:
                a['feat'].append(0); a['val'].append(0.0); a['mode'].append('LEAF')
                a['tr'].append(0); a['fa'].append(0); a['miss'].append(0)
                tt.append(tid); tn.append(nid); tw.append(float(val[nid]))
            else:
                a['feat'].append(int(feat[nid])); a['val'].append(float(th[nid])); a['mode'].append('BRANCH_LEQ')
                a['tr'].append(int(lf[nid])); a['fa'].append(int(rt[nid])); a['miss'].append(0)
    node = helper.make_node('TreeEnsembleClassifier', inputs=['X'], outputs=['label', 'probabilities'],
        domain='ai.onnx.ml', base_values=[base_val], class_ids=[0] * len(tt), class_nodeids=tn,
        class_treeids=tt, class_weights=tw, classlabels_int64s=[0, 1],
        nodes_falsenodeids=a['fa'], nodes_featureids=a['feat'], nodes_hitrates=[1.0] * len(a['tid']),
        nodes_missing_value_tracks_true=a['miss'], nodes_modes=a['mode'], nodes_nodeids=a['nid'],
        nodes_treeids=a['tid'], nodes_truenodeids=a['tr'], nodes_values=a['val'], post_transform='LOGISTIC')
    graph = helper.make_graph([node], 'hgbt_r1b',
        [helper.make_tensor_value_info('X', TensorProto.FLOAT, [None, 20])],
        [helper.make_tensor_value_info('label', TensorProto.INT64, [None]),
         helper.make_tensor_value_info('probabilities', TensorProto.FLOAT, [None, 2])])
    model = helper.make_model(graph, ir_version=9,
        opset_imports=[helper.make_opsetid('', 13), helper.make_opsetid('ai.onnx.ml', 1)])
    onnx.checker.check_model(model)
    return model.SerializeToString()


def a3c_construct_state(ref_in, prevRef_in, obs_in, prev_obs_in, obs_4_in, off_in, nk_in, H_pend_in,
                        H_nret_in, r_ema_in, sl_in, busy_cnt_in, ctx_in, hist_in, N, Dm=10.0):
    """Verbatim from run_a3c.py (NR2 state construction, 57 x N with 3-frame history)."""
    dRef = np.clip(ref_in - prevRef_in, -3, 3)
    dS = obs_in - prev_obs_in
    slope4 = (obs_in - obs_4_in) * 0.25
    r_max = np.max(r_ema_in)
    r_norm = r_ema_in / r_max if r_max > 1e-6 else np.zeros_like(r_ema_in)
    base = np.vstack([ref_in / 15.0, dRef / 5.0, obs_in / 30.0, dS / 5.0, off_in / 5.0])
    tier_o = np.vstack([slope4 / 5.0, nk_in, H_pend_in.astype(np.float32), H_nret_in / 3.0, r_norm])
    slack_cues = np.vstack([np.minimum(sl_in, Dm) / Dm, np.ones(N, dtype=np.float32), np.zeros(N, dtype=np.float32)])
    harqx_cues = np.vstack([busy_cnt_in / 8.0, np.zeros(N, dtype=np.float32), np.zeros(N, dtype=np.float32)])
    s_now = np.vstack([base, tier_o, slack_cues, harqx_cues, ctx_in])
    hist_in[:, :, 2] = hist_in[:, :, 1]
    hist_in[:, :, 1] = hist_in[:, :, 0]
    hist_in[:, :, 0] = s_now
    return hist_in.transpose(0, 2, 1).reshape(57, N)


def pct_row(label, t_raw, noise_med, ref_median):
    t = t_raw - noise_med
    med = float(np.median(t))
    return {
        "scheme": label, "n_users": 10, "samples": len(t),
        "median_us": med,
        "p95_us": float(np.percentile(t, 95)),
        "p99_us": float(np.percentile(t, 99)),
        "p99_9_us": float(np.percentile(t, 99.9)),
        "share_le_1000us": float(np.mean(t <= 1000.0)),
        "share_le_500us": float(np.mean(t <= 500.0)),
        "ref_median_us": ref_median,
        "median_dev_pct": 100.0 * (med - ref_median) / ref_median,
    }


HERE = os.path.dirname(os.path.abspath(__file__))
RAW_DIR = os.path.join(HERE, "raw")
ONNX_PATH = os.path.join(RAW_DIR, "gbt_fit1_original_route.onnx")
OUT_DIR = os.path.join(DATASET_DIR, "review28")
TREES_MAT = os.path.join(DATASET_DIR, "ckpt", "r1b_ack", "r1b_trees.mat")
REF = {"NR2 A2C (A3c NumPy)": 180.30, "GBT-res-ACK (ONNX Runtime)": 611.10,
       "GBT-full-ACK (ONNX Runtime)": 996.60}   # Dataset/ft/tgbt_timing.txt, N = 10
KEYS = [("NR2 A2C (A3c NumPy)", "nr2_a2c_numpy"), ("GBT-res-ACK (ONNX Runtime)", "gbt_res_onnx"),
        ("GBT-full-ACK (ONNX Runtime)", "gbt_full_onnx")]
TBS_LUT = np.array([1376, 1736, 2216, 2856, 3624, 4392, 5160, 6200, 7224,
                    8248, 9528, 10680, 12216, 13536, 15264], dtype=np.float64)
RES_OFF = np.array([-3, -2, -1], dtype=np.int32)
FULL_OFF = np.array([-4, -3, -2, -1, 0, 1, 2], dtype=np.int32)


def versions():
    import platform, sklearn
    return {"python": platform.python_version(), "numpy": np.__version__, "scikit_learn": sklearn.__version__,
            "onnxruntime": ort.__version__, "onnx": onnx.__version__}


def ort_session(onnx_bytes):
    o = ort.SessionOptions()
    o.intra_op_num_threads = 1
    o.inter_op_num_threads = 1
    o.execution_mode = ort.ExecutionMode.ORT_SEQUENTIAL
    return ort.InferenceSession(onnx_bytes, o, providers=['CPUExecutionProvider'])


def calib_rows(n=10000):
    calib_mat = os.path.join(DATASET_DIR, "ckpt", "r1b_ack", "calib_log_r1b.mat")
    try:
        cmat = sio.loadmat(calib_mat)
    except Exception:
        with h5py.File(calib_mat, 'r') as f:
            cmat = {k: np.array(f[k]) for k in f.keys()}
    X = np.asarray(cmat['X_feat'], dtype=np.float64)
    if X.shape[1] != 19 and X.shape[0] == 19:
        X = X.T
    X = X[:n]
    return X, np.clip(np.round(X[:, 0] * 15.0).astype(np.int32), 1, 15), np.full(n, 5000.0)


def mode_export():
    """Pinned env only: original route (saved sklearn model -> build_onnx_from_hgbt), checked
    against sklearn as tgbt_b_timing.py did; also compares the r1b_trees.mat route of run 0."""
    clf = joblib.load(os.path.join(DATASET_DIR, "r1b_model.joblib"))
    onx = build_onnx_from_hgbt(clf)
    sess = ort_session(onx)
    sess_tr = ort_session(build_onnx_from_trees_export(TREES_MAT))
    X, ref, bits = calib_rows()
    lines = []
    for name, offs in [("GBT-res-ACK", RES_OFF), ("GBT-full-ACK", FULL_OFF)]:
        m_sk, p_sk = run_decision(lambda Z: clf.predict_proba(Z)[:, 1], X, ref, bits, offs, TBS_LUT, dtype=np.float64)
        m_o, p_o = run_decision(lambda Z: sess.run(None, {'X': Z})[1][:, 1], X.astype(np.float32), ref, bits, offs, TBS_LUT, dtype=np.float32)
        m_t, p_t = run_decision(lambda Z: sess_tr.run(None, {'X': Z})[1][:, 1], X.astype(np.float32), ref, bits, offs, TBS_LUT, dtype=np.float32)
        dp, mm = float(np.max(np.abs(p_sk - p_o))), 100.0 * float(np.mean(m_sk == m_o))
        dt_, mt = float(np.max(np.abs(p_o - p_t))), 100.0 * float(np.mean(m_o == m_t))
        lines.append(f"{name}: original-route ONNX vs sklearn max|dp| = {dp:.3e}, MCS match = {mm:.2f}% | "
                     f"trees-route ONNX vs original-route ONNX max|dp| = {dt_:.3e}, MCS match = {mt:.2f}%")
        assert dp <= 1e-6 and mm == 100.0
    os.makedirs(RAW_DIR, exist_ok=True)
    with open(ONNX_PATH, "wb") as f:
        f.write(onx)
    print("\n".join(lines))
    with open(os.path.join(RAW_DIR, "export_check.txt"), "w", encoding="utf-8") as f:
        f.write(json.dumps(versions()) + "\n" + "\n".join(lines) + "\n")


def mode_worker(env_label, rnd, n_ttis):
    try:
        psutil.Process().nice(psutil.HIGH_PRIORITY_CLASS)
        prio = "HIGH_PRIORITY_CLASS"
    except Exception as e:
        prio = f"Default ({e})"
    N = 10
    with open(ONNX_PATH, "rb") as f:
        sess = ort_session(f.read())
    score_onnx = lambda X: sess.run(None, {'X': X})[1][:, 1]
    # quick per-env check of the shared model against the exported-tree reference
    np_trees = VectorizedNumpyTrees(TREES_MAT)
    X, ref_c, bits_c = calib_rows(2000)
    for offs in (RES_OFF, FULL_OFF):
        m_r, p_r = run_decision(np_trees.predict_proba_1, X, ref_c, bits_c, offs, TBS_LUT, dtype=np.float64)
        m_o, p_o = run_decision(score_onnx, X.astype(np.float32), ref_c, bits_c, offs, TBS_LUT, dtype=np.float32)
        assert np.max(np.abs(p_r - p_o)) <= 1e-6 and np.all(m_r == m_o)
    del np_trees

    n_warm_gbt, n_warm_a3c = 500, 1000
    for _ in range(n_warm_a3c):
        t0 = time.perf_counter_ns(); _ = (time.perf_counter_ns() - t0)
    t_noise = np.empty(n_ttis)
    for it in range(n_ttis):
        t0 = time.perf_counter_ns()
        t_noise[it] = (time.perf_counter_ns() - t0) / 1000.0
    raw = {"noise": t_noise}

    # NR2 A2C full policy step, A3c NumPy harness (inputs as run_a3c.py, seed 42 + N)
    mat = sio.loadmat(os.path.join(DATASET_DIR, "a3b_export.mat"))
    W = mat['Wa_nr2'][0, 0]
    w1, b1, w2, b2, w3, b3 = (W[k].astype(np.float32) for k in ('w1', 'b1', 'w2', 'b2', 'w3', 'b3'))
    delta_act = np.array([-1, 0, 1], dtype=np.int32); base_off = -2
    rng = np.random.RandomState(42 + N)
    ref = rng.randint(0, 16, size=N).astype(np.int32); prevRef = ref.copy()
    obs_SINR = rng.randn(N).astype(np.float32) * 8.0 + 10.0; prev_obs = obs_SINR.copy(); obs_4 = obs_SINR.copy()
    off = np.zeros(N, dtype=np.float32)
    nk = rng.rand(N).astype(np.float32) * 0.2
    H_pend = rng.rand(N) > 0.5
    H_nret = rng.randint(0, 4, size=N).astype(np.float32)
    speeds = rng.rand(N).astype(np.float32) * 30.0
    delays = rng.randint(1, 9, size=N).astype(np.float32)
    r_ema = rng.rand(N).astype(np.float32) * 50.0
    Q_dl = rng.randint(1, 11, size=N).astype(np.float32)
    busy_cnt = rng.randint(0, 5, size=N).astype(np.int32)
    ack = rng.rand(N) > 0.1
    ctx = np.zeros((3, N), dtype=np.float32); ctx[0, :] = 1.0
    histS = np.zeros((19, N, 3), dtype=np.float32)
    sl = Q_dl - 1.0 + 1.0

    def a2c_step():
        S = a3c_construct_state(ref, prevRef, obs_SINR, prev_obs, obs_4, off, nk, H_pend, H_nret, r_ema, sl, busy_cnt, ctx, histS, N)
        h1 = np.maximum(0.0, w1 @ S + b1)
        h2 = np.maximum(0.0, w2 @ h1 + b2)
        logits = w3 @ h2 + b3
        a = np.argmax(logits, axis=0)
        return np.clip(ref + base_off + delta_act[a], 0, 15)

    for _ in range(n_warm_a3c):
        a2c_step()
    t = np.empty(n_ttis)
    for it in range(n_ttis):
        t0 = time.perf_counter_ns(); a2c_step()
        t[it] = (time.perf_counter_ns() - t0) / 1000.0
    raw["nr2_a2c_numpy"] = t

    # GBT (inputs as tgbt_b_timing.py, seed 60001 + N)
    rng = np.random.RandomState(60001 + N)
    ref = rng.randint(1, 16, size=N).astype(np.int32); prevRef = ref.copy()
    obs_SINR = rng.randn(N).astype(np.float32) * 8.0 + 10.0; prev_obs = obs_SINR.copy(); obs_4 = obs_SINR.copy()
    off = np.zeros(N, dtype=np.float32)
    nk = rng.rand(N).astype(np.float32) * 0.2
    H_pend = (rng.rand(N) > 0.5).astype(np.float32)
    H_nret = rng.randint(0, 4, size=N).astype(np.float32)
    r_ema = rng.rand(N).astype(np.float32) * 50.0
    sl = rng.randint(1, 11, size=N).astype(np.float32)
    busy_cnt = rng.randint(0, 5, size=N).astype(np.float32)
    bits_rem = rng.randint(500, 10000, size=N).astype(np.float64)
    ctx = np.zeros((N, 3), dtype=np.float32); ctx[:, 0] = 1.0
    for key, offs in [("gbt_res_onnx", RES_OFF), ("gbt_full_onnx", FULL_OFF)]:
        def step():
            s = construct_s_now_1frame(ref, prevRef, obs_SINR, prev_obs, obs_4, off, nk, H_pend, H_nret, r_ema, sl, busy_cnt, ctx, N)
            return run_decision(score_onnx, s, ref, bits_rem, offs, TBS_LUT, dtype=np.float32)
        for _ in range(n_warm_gbt):
            step()
        t = np.empty(n_ttis)
        for it in range(n_ttis):
            t0 = time.perf_counter_ns(); step()
            t[it] = (time.perf_counter_ns() - t0) / 1000.0
        raw[key] = t

    os.makedirs(RAW_DIR, exist_ok=True)
    np.savez_compressed(os.path.join(RAW_DIR, f"timing_raw_{env_label}_r{rnd}.npz"), **raw,
                        versions=json.dumps(versions()), priority=prio, env=env_label, round=rnd,
                        note="raw per-TTI wall time in us, N = 10, before noise subtraction")
    print(env_label, rnd, prio, {k: round(float(np.median(v)), 2) for k, v in raw.items()})


def mode_drive(py_pinned, py_current, n_ttis, rounds):
    order = []
    for r in range(1, rounds + 1):
        order += [("pinned", py_pinned, r), ("current", py_current, r)]
    for env_label, py, r in order:
        t0 = time.strftime("%Y-%m-%d %H:%M:%S")
        subprocess.run([py, os.path.abspath(__file__), "worker", "--env", env_label, "--round", str(r),
                        "--n", str(n_ttis)], check=True)
        print("done", env_label, r, "started", t0, flush=True)


def pct(t):
    return {"median_us": float(np.median(t)), "p95_us": float(np.percentile(t, 95)),
            "p99_us": float(np.percentile(t, 99)), "p99_9_us": float(np.percentile(t, 99.9)),
            "share_le_1000us": float(np.mean(t <= 1000.0)), "share_le_500us": float(np.mean(t <= 500.0))}


def fmt(v):
    return v if isinstance(v, str) else str(v) if isinstance(v, int) else f"{v:.4f}"


def mode_aggregate(rounds):
    pooled, round_rows, vers = {}, [], {}
    for env_label in ("pinned", "current"):
        for r in range(1, rounds + 1):
            z = np.load(os.path.join(RAW_DIR, f"timing_raw_{env_label}_r{r}.npz"))
            vers[env_label] = json.loads(str(z["versions"]))
            nm = float(np.median(z["noise"]))
            for label, key in KEYS:
                t = z[key] - nm
                pooled.setdefault((env_label, label), []).append(t)
                round_rows.append({"env": env_label, "round": r, "scheme": label, "samples": len(t),
                                   "noise_median_us": nm, "median_us": float(np.median(t)),
                                   "ref_median_us": REF[label],
                                   "median_dev_pct": 100.0 * (float(np.median(t)) - REF[label]) / REF[label]})
    os.makedirs(OUT_DIR, exist_ok=True)
    cols = ["scheme", "env", "n_users", "samples", "median_us", "p95_us", "p99_us", "p99_9_us",
            "share_le_1000us", "share_le_500us", "python", "numpy", "scikit_learn", "onnxruntime", "onnx",
            "ref_median_us", "median_dev_pct"]
    with open(os.path.join(OUT_DIR, "timing_pct.csv"), "w", encoding="utf-8", newline="") as f:
        f.write(",".join(cols) + "\n")
        for label, _ in KEYS:
            for env_label in ("pinned", "current"):
                t = np.concatenate(pooled[(env_label, label)])
                row = {"scheme": label, "env": env_label, "n_users": 10, "samples": len(t), **pct(t),
                       **vers[env_label], "ref_median_us": REF[label]}
                row["median_dev_pct"] = 100.0 * (row["median_us"] - REF[label]) / REF[label]
                f.write(",".join(fmt(row[c]) for c in cols) + "\n")
    cols2 = ["env", "round", "scheme", "samples", "noise_median_us", "median_us", "ref_median_us", "median_dev_pct"]
    with open(os.path.join(OUT_DIR, "timing_rounds.csv"), "w", encoding="utf-8", newline="") as f:
        f.write(",".join(cols2) + "\n")
        for row in round_rows:
            f.write(",".join(fmt(row[c]) for c in cols2) + "\n")
    print(open(os.path.join(OUT_DIR, "timing_pct.csv")).read())
    print(open(os.path.join(OUT_DIR, "timing_rounds.csv")).read())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["export", "worker", "drive", "aggregate"])
    ap.add_argument("--env"); ap.add_argument("--round", type=int)
    ap.add_argument("--n", type=int, default=30000); ap.add_argument("--rounds", type=int, default=3)
    ap.add_argument("--py-pinned"); ap.add_argument("--py-current")
    a = ap.parse_args()
    if a.mode == "export":
        mode_export()
    elif a.mode == "worker":
        mode_worker(a.env, a.round, a.n)
    elif a.mode == "drive":
        mode_drive(a.py_pinned, a.py_current, a.n, a.rounds)
    else:
        mode_aggregate(a.rounds)


if __name__ == "__main__":
    main()
