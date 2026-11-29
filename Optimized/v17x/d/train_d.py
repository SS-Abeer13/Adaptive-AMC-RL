"""train_d.py -- Amendment 15 (paper/proposals/D_experiments_prereg.md, sections 3-4): learners L1, L2.

L1: one-step value, target = the decision's own reward (`reward` column of the re-log).
L2: fitted-Q iteration, y = reward + disc_next * max_a' Q(x', a') * (1 - terminal), Q_0 = 0, K iterations.
Both: sklearn HistGradientBoostingRegressor, fixed random_state, inputs [19 features, delta, MCS, payload],
payload = min(TBS(MCS, N_RB), B) from tbs_lut.csv (generated and asserted by d_make_lut.m).
Action set for the max in L2 and at decision time: restricted (offsets -3..-1) or full (-4..+2);
candidates with the same MCS are merged (smallest |delta|, ties to the lower offset); value ties go to
the lower MCS -- the same rule as evalPolicy_d.m:dq_best_mcs.

usage: python train_d.py --learner L1|L2 --draw 1..4 --actions res|full --leaf N --iter N
                         [--lr 0.1] [--K N] --out DIR [--tag NAME]
"""
import argparse, csv, hashlib, json, os, sys
import numpy as np
import scipy.io as sio
import joblib
import sklearn
from sklearn.ensemble import HistGradientBoostingRegressor

HERE = os.path.dirname(os.path.abspath(__file__))
LOGS = os.path.join(os.path.dirname(HERE), 'd1', 'logs')
DRAWS = {1: 'r1b', 2: 'm1_2', 3: 'm1_3', 4: 'm1_4'}
OFFS = {'res': [-3, -2, -1], 'full': [-4, -3, -2, -1, 0, 1, 2]}
BASE_OFF = -2
RANDOM_STATE = 0


def load_lut():
    rows = list(csv.DictReader(open(os.path.join(HERE, 'tbs_lut.csv'), newline='')))
    tbs = np.array([float(r['tbs_total_rb']) for r in rows])
    assert [int(r['mcs']) for r in rows] == list(range(15))
    return tbs, int(rows[0]['min_cqi']), int(rows[0]['max_cqi'])


def load_draw(k):
    m = sio.loadmat(os.path.join(LOGS, f'd1_log_{DRAWS[k]}.mat'), squeeze_me=False)
    col = lambda n: np.asarray(m[n]).reshape(-1)
    D = dict(X=np.asarray(m['X_feat'], dtype=np.float64), delta=col('delta').astype(np.float64),
             mcs=col('mcs_taken').astype(np.float64), ub=col('useful_bits').astype(np.float64),
             r=col('reward').astype(np.float64), Xn=np.asarray(m['X_next'], dtype=np.float64),
             disc=col('disc_next').astype(np.float64), term=col('terminal').astype(np.int64),
             nxt=col('next_row').astype(np.int64), B=col('bits_pre').astype(np.float64),
             trace=col('trace_id').astype(np.int64))
    n = D['X'].shape[0]
    assert D['X'].shape[1] == 19 and all(len(D[c]) == n for c in ('delta', 'mcs', 'ub', 'r', 'disc', 'term', 'nxt', 'B'))
    assert np.all((D['nxt'] == 0) == (D['term'] == 1))
    return D


def candidates(ref, B, offs, tbs, cmin, cmax):
    """Per row: list of (delta, mcs, payload) after merging, ascending MCS."""
    ref = np.asarray(ref, dtype=np.int64)
    cqi = np.clip(ref[:, None] + np.array(offs)[None, :], cmin, cmax)
    mcs = np.clip(cqi - 1, 0, 14)
    out_d, out_m, out_p, out_row = [], [], [], []
    for i in range(len(ref)):
        for mc in sorted(set(mcs[i].tolist())):
            dl = np.array([o - BASE_OFF for o, mm in zip(offs, mcs[i]) if mm == mc])
            d = dl[np.argmin(np.abs(dl) + 1e-6 * (dl > 0))]
            out_d.append(d); out_m.append(mc); out_p.append(min(tbs[mc], B[i])); out_row.append(i)
    return np.array(out_row), np.array(out_d, float), np.array(out_m, float), np.array(out_p, float)


def ref_from_features(X):
    ref = X[:, 0] * 15.0                       # feature 1 = reference CQI / 15 (stateFeat_v17.m)
    r = np.round(ref)
    assert np.max(np.abs(ref - r)) < 1e-4, 'reference CQI not recoverable from feature 1'
    return r.astype(np.int64)


def max_q(model, Xn, ref_n, B_n, offs, tbs, cmin, cmax):
    rows, d, mc, p = candidates(ref_n, B_n, offs, tbs, cmin, cmax)
    q = model.predict(np.column_stack([Xn[rows], d, mc, p]))
    best = np.full(len(ref_n), -np.inf)
    # strict improvement in ascending MCS order = ties to the lower MCS; the max value is what matters here
    np.maximum.at(best, rows, q)
    return best


def export_trees(model):
    trees = []
    for pred in model._predictors:
        nd = pred[0].nodes
        trees.append({'feat': nd['feature_idx'].astype(np.int32) + 1, 'th': nd['num_threshold'].astype(np.float64),
                      'left': nd['left'].astype(np.int32) + 1, 'right': nd['right'].astype(np.int32) + 1,
                      'val': nd['value'].astype(np.float64), 'is_leaf': nd['is_leaf'].astype(np.uint8)})
    return {'baseline': float(np.ravel(model._baseline_prediction)[0]), 'trees': trees}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--learner', choices=['L1', 'L2'], required=True)
    ap.add_argument('--draw', type=int, choices=[1, 2, 3, 4], required=True)
    ap.add_argument('--actions', choices=['res', 'full'], required=True)
    ap.add_argument('--leaf', type=int, required=True)
    ap.add_argument('--iter', type=int, required=True)
    ap.add_argument('--lr', type=float, default=0.1)
    ap.add_argument('--K', type=int, default=1)
    ap.add_argument('--out', required=True)
    ap.add_argument('--tag', default=None)
    a = ap.parse_args()
    if a.learner == 'L1':
        a.K = 1
    tbs, cmin, cmax = load_lut()
    D = load_draw(a.draw)
    X = np.column_stack([D['X'], D['delta'], D['mcs'], D['ub']])
    # payload of the taken action from the LUT must equal the logged useful bits
    assert np.array_equal(np.minimum(tbs[D['mcs'].astype(int)], D['B']), D['ub']), 'payload mismatch with the log'
    live = D['term'] == 0
    nx = D['nxt'][live] - 1
    assert np.array_equal(D['trace'][live], D['trace'][nx]), 'successor crosses a trace'
    Xn, ref_n, B_n = D['Xn'][live], ref_from_features(D['Xn'][live]), D['B'][nx]
    assert np.array_equal(Xn.astype(np.float32), D['X'][nx].astype(np.float32))
    params = dict(loss='squared_error', max_iter=a.iter, learning_rate=a.lr, max_leaf_nodes=a.leaf,
                  early_stopping=False, random_state=RANDOM_STATE)
    model = None
    for k in range(a.K):
        y = D['r'].copy()
        if a.learner == 'L2' and model is not None:
            y[live] += D['disc'][live] * max_q(model, Xn, ref_n, B_n, OFFS[a.actions], tbs, cmin, cmax)
        model = HistGradientBoostingRegressor(**params).fit(X, y)
    tag = a.tag or f'{a.learner}_{a.actions}_draw{a.draw}_leaf{a.leaf}_iter{a.iter}_K{a.K}'
    os.makedirs(a.out, exist_ok=True)
    jl = os.path.join(a.out, tag + '.joblib')
    joblib.dump(model, jl)
    sha = hashlib.sha256(open(jl, 'rb').read()).hexdigest()
    n_eq = min(1000, X.shape[0])
    sio.savemat(os.path.join(a.out, tag + '_trees.mat'),
                {'trees_export': export_trees(model), 'X_equiv': X[:n_eq], 'P_pred_sk': model.predict(X[:n_eq]), 'sha256': sha})
    meta = dict(tag=tag, learner=a.learner, draw=a.draw, log=DRAWS[a.draw], actions=a.actions, K=a.K, rows=int(X.shape[0]),
                params=params, sha256=sha, sklearn=sklearn.__version__, numpy=np.__version__, python=sys.version.split()[0])
    json.dump(meta, open(os.path.join(a.out, tag + '_meta.json'), 'w'), indent=1)
    print(json.dumps(meta))


if __name__ == '__main__':
    main()
