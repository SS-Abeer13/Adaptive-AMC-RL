"""fit_hid.py -- NS (paper/proposals/NS_hidden_packet_size_plan.md section 2): the stored LQ fit with some
inputs hidden. d/train_d.py is imported; the steps of its main() for L2 are repeated, with one more
argument --hide (1-based columns of the 22 inputs). A hidden column is set to 0 in every matrix that
reaches the model: the training inputs and the successor inputs of every step of the K-step target.

Settings are those of the stored LQ and cannot be changed: full action set, 15 leaves, 300 trees, K = 5,
learning rate 0.05, at least 40 samples per leaf, random state 0, base offset -2.

usage: fit_hid.py --draw 1..4 --hide 13,14,16,22|none --out DIR --tag NAME
Writes <tag>.joblib, <tag>_steps.joblib (the models of all K steps), <tag>_trees.mat, <tag>_meta.json.
"""
import argparse, hashlib, json, os, sys
import numpy as np
import scipy.io as sio
import joblib
import sklearn
from sklearn.ensemble import HistGradientBoostingRegressor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), 'd'))
import train_d as T  # noqa: E402

LEAF, ITER, K = 15, 300, 5
HIDDEN = (13, 14, 16, 22)


def hide(M, cols):
    """set the hidden columns (1-based) of an input matrix to 0, in place"""
    for c in cols:
        M[:, c - 1] = 0.0
    return M


def inputs(D, cols):
    """training inputs [19 features, delta, MCS, payload] with the hidden columns at 0"""
    return hide(np.column_stack([D['X'], D['delta'], D['mcs'], D['ub']]), cols)


def max_q(model, Xn, ref_n, B_n, tbs, cmin, cmax, cols):
    """train_d.max_q with the hidden columns of the candidate matrix at 0"""
    rows, d, mc, p = T.candidates(ref_n, B_n, T.OFFS['full'], tbs, cmin, cmax)
    q = model.predict(hide(np.column_stack([Xn[rows], d, mc, p]), cols))
    best = np.full(len(ref_n), -np.inf)
    np.maximum.at(best, rows, q)
    return best


def fit(draw, cols):
    """returns (training inputs, models of all K steps)"""
    assert T.BASE_OFF == -2 and T.LR == 0.05 and T.MIN_SAMPLES_LEAF == 40 and T.RANDOM_STATE == 0
    tbs, cmin, cmax = T.load_lut()
    D = T.load_draw(draw)
    X = inputs(D, cols)
    assert np.array_equal(np.minimum(tbs[D['mcs'].astype(int)], D['B']), D['ub']), 'payload mismatch with the log'
    R = D['r'] + D['rgap']
    live = D['term'] == 0
    nx = D['nxt'][live] - 1
    assert np.array_equal(D['trace'][live], D['trace'][nx]), 'successor crosses a trace'
    assert np.array_equal(D['Xn'][live].astype(np.float32), D['X'][nx].astype(np.float32))
    assert not np.isnan(D['Xe'][~live]).any() and not np.isnan(D['de'][~live]).any(), 'X_end missing for a last decision'
    Xs = np.where(live[:, None], D['Xn'], D['Xe'])
    Bs = np.empty(len(R)); Bs[live] = D['B'][nx]; Bs[~live] = D['Be'][~live]
    disc = np.where(live, D['disc'], D['de'])
    ref_s = T.ref_from_features(Xs)
    params = dict(loss='squared_error', max_iter=ITER, learning_rate=T.LR, max_leaf_nodes=LEAF,
                  min_samples_leaf=T.MIN_SAMPLES_LEAF, early_stopping=False, random_state=T.RANDOM_STATE)
    models = []
    for _ in range(K):
        y = R.copy()
        if models:
            y += disc * max_q(models[-1], Xs, ref_s, Bs, tbs, cmin, cmax, cols)
        models.append(HistGradientBoostingRegressor(**params).fit(X, y))
    return X, models


def split_columns(model):
    """1-based input columns used by any split of the model"""
    used = set()
    for pred in model._predictors:
        nd = pred[0].nodes
        used |= set((nd['feature_idx'][nd['is_leaf'] == 0] + 1).tolist())
    return sorted(int(c) for c in used)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--draw', type=int, choices=[1, 2, 3, 4], required=True)
    ap.add_argument('--hide', required=True, help="13,14,16,22 or none")
    ap.add_argument('--out', required=True)
    ap.add_argument('--tag', required=True)
    a = ap.parse_args()
    cols = () if a.hide == 'none' else tuple(int(c) for c in a.hide.split(','))
    assert cols in ((), HIDDEN), 'only the hidden set of the plan, or none'
    X, models = fit(a.draw, cols)
    model = models[-1]
    os.makedirs(a.out, exist_ok=True)
    jl = os.path.join(a.out, a.tag + '.joblib')
    joblib.dump(model, jl)
    joblib.dump(models, os.path.join(a.out, a.tag + '_steps.joblib'))
    sha = hashlib.sha256(open(jl, 'rb').read()).hexdigest()
    n_eq = min(1000, X.shape[0])
    sio.savemat(os.path.join(a.out, a.tag + '_trees.mat'),
                {'trees_export': T.export_trees(model), 'X_equiv': X[:n_eq], 'P_pred_sk': model.predict(X[:n_eq]), 'sha256': sha})
    meta = dict(tag=a.tag, learner='L2', draw=a.draw, log=T.DRAWS[a.draw], actions='full', K=K, hidden=list(cols),
                rows=int(X.shape[0]), params=models[-1].get_params(), sha256=sha, sklearn=sklearn.__version__,
                numpy=np.__version__, python=sys.version.split()[0])
    meta['params'] = {k: meta['params'][k] for k in ('loss', 'max_iter', 'learning_rate', 'max_leaf_nodes',
                                                    'min_samples_leaf', 'early_stopping', 'random_state')}
    json.dump(meta, open(os.path.join(a.out, a.tag + '_meta.json'), 'w'), indent=1)
    print(json.dumps(meta))


if __name__ == '__main__':
    main()
