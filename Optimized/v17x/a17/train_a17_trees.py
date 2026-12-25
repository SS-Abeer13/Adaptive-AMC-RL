"""train_a17_trees.py -- Amendment 17 section 4 (PA): L1 without the payload input.
Inputs [19 features, delta, MCS] (21 columns), target and hyper-parameters as L1 of d/train_d.py
(imported). The export keeps 1-based column indices; no tree may use column 22 (payload), which the
evaluator still passes.

usage: train_a17_trees.py --draw 1..4 --leaf N --iter N --out DIR --tag NAME [--ntraces N]
"""
import argparse, hashlib, json, os, sys
import numpy as np
import scipy.io as sio
import joblib
import sklearn
from sklearn.ensemble import HistGradientBoostingRegressor

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), 'd'))
import train_d  # noqa: E402
from lq_fit import prefix  # noqa: E402


def max_feature(trees):
    return max(int(t['feat'][t['is_leaf'] == 0].max()) for t in trees['trees'] if (t['is_leaf'] == 0).any())


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--draw', type=int, choices=[1, 2, 3, 4], required=True)
    ap.add_argument('--leaf', type=int, required=True)
    ap.add_argument('--iter', type=int, required=True)
    ap.add_argument('--ntraces', type=int, default=None)
    ap.add_argument('--out', required=True)
    ap.add_argument('--tag', required=True)
    a = ap.parse_args()
    D = train_d.load_draw(a.draw)
    if a.ntraces:
        D = prefix(D, a.ntraces)
    X = np.column_stack([D['X'], D['delta'], D['mcs']])
    assert X.shape[1] == 21
    R = D['r'] + D['rgap']
    params = dict(loss='squared_error', max_iter=a.iter, learning_rate=train_d.LR, max_leaf_nodes=a.leaf,
                  min_samples_leaf=train_d.MIN_SAMPLES_LEAF, early_stopping=False, random_state=train_d.RANDOM_STATE)
    model = HistGradientBoostingRegressor(**params).fit(X, R)
    trees = train_d.export_trees(model)
    mf = max_feature(trees)
    assert model.n_features_in_ == 21 and mf <= 21, f'a tree uses column {mf}'
    os.makedirs(a.out, exist_ok=True)
    jl = os.path.join(a.out, a.tag + '.joblib')
    joblib.dump(model, jl)
    sha = hashlib.sha256(open(jl, 'rb').read()).hexdigest()
    n_eq = min(1000, X.shape[0])
    X22 = np.column_stack([X[:n_eq], D['ub'][:n_eq]])
    sio.savemat(os.path.join(a.out, a.tag + '_trees.mat'),
                {'trees_export': trees, 'X_equiv': X22, 'P_pred_sk': model.predict(X[:n_eq]), 'sha256': sha})
    meta = dict(tag=a.tag, learner='L1np', draw=a.draw, rows=int(X.shape[0]), inputs=21, max_column_used=mf,
                params=params, sha256=sha, sklearn=sklearn.__version__, numpy=np.__version__, python=sys.version.split()[0])
    json.dump(meta, open(os.path.join(a.out, a.tag + '_meta.json'), 'w'), indent=1)
    print(json.dumps(meta))


if __name__ == '__main__':
    main()
