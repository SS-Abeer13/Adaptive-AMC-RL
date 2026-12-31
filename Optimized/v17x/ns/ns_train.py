"""ns_train.py -- trains the four LQ-hid models and the four fits with nothing hidden, then tests 1 and 2
of the plan. Run with the pinned Python (review28/venv_pinned). Prints PASS or FAIL.

usage: ns_train.py [--test-only]
"""
import hashlib, os, subprocess, sys
import numpy as np
import scipy.io as sio
import joblib

HERE = os.path.dirname(os.path.abspath(__file__))
V17X = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import fit_hid as F  # noqa: E402

DS = os.path.join(V17X, 'Dataset')
OUT = os.path.join(DS, 'ns')
MODELS = os.path.join(OUT, 'models')
CHECK = os.path.join(OUT, 'check_fit')
STORED = os.path.join(DS, 'd', 'eval_models')


def stored_tag(k):
    return f'L2_full_draw{k}_leaf15_iter300_K5'


def sha(path):
    return hashlib.sha256(open(path, 'rb').read()).hexdigest()


def train():
    for hidden, folder, stem in (('13,14,16,22', MODELS, 'LQhid_draw'), ('none', CHECK, 'LQall_draw')):
        for k in (1, 2, 3, 4):
            subprocess.run([sys.executable, os.path.join(HERE, 'fit_hid.py'), '--draw', str(k), '--hide', hidden,
                            '--out', folder, '--tag', f'{stem}{k}'], check=True, stdout=subprocess.DEVNULL)
            print(f'trained {stem}{k}', flush=True)
    names = sorted(f'LQhid_draw{k}{s}' for k in (1, 2, 3, 4)
                   for s in ('.joblib', '_steps.joblib', '_trees.mat', '_meta.json'))
    with open(os.path.join(OUT, 'ns_models.sha256'), 'w', newline='\n') as f:
        for n in names:
            f.write(f'{sha(os.path.join(MODELS, n))} *{n}\n')


def same_array(a, b):
    return a.dtype == b.dtype and a.shape == b.shape and a.tobytes() == b.tobytes()


def test1():
    """nothing hidden reproduces the four stored LQ models"""
    want = {ln.split(' *')[1].strip(): ln.split(' *')[0]
            for ln in open(os.path.join(DS, 'd', 'eval_models.sha256')).read().split('\n') if ln.strip()}
    ok_all = True
    for k in (1, 2, 3, 4):
        name = stored_tag(k) + '_trees.mat'
        assert sha(os.path.join(STORED, name)) == want[name], f'stored model {name} does not match its hash'
        a = sio.loadmat(os.path.join(STORED, name))
        b = sio.loadmat(os.path.join(CHECK, f'LQall_draw{k}_trees.mat'))
        x, y = a['trees_export'][0, 0], b['trees_export'][0, 0]
        base = same_array(x['baseline'], y['baseline'])
        tx, ty = x['trees'].ravel(), y['trees'].ravel()
        trees = tx.size == ty.size == 300
        if trees:
            for s, t in zip(tx, ty):
                for fld in ('feat', 'th', 'left', 'right', 'val', 'is_leaf'):
                    trees = trees and same_tree(s, t, fld)
        pred = same_array(a['P_pred_sk'], b['P_pred_sk']) and same_array(a['X_equiv'], b['X_equiv'])
        diff = float(np.max(np.abs(a['P_pred_sk'] - b['P_pred_sk'])))
        ok = base and trees and pred
        ok_all &= ok
        print(f"test 1 draw {k}: baseline {base}, 300 trees identical {trees}, stored predictions identical {pred}"
              f" (max diff {diff:.3g}): {'PASS' if ok else 'FAIL'}")
    return ok_all


def same_tree(s, t, fld):
    u, v = np.asarray(s[fld]), np.asarray(t[fld])
    while u.dtype == object:
        u, v = np.asarray(u.ravel()[0]), np.asarray(v.ravel()[0])
    return same_array(u, v)


def test2():
    """no split on a hidden column; random numbers in the hidden columns change no prediction"""
    rng = np.random.default_rng(20261231)
    ok_all = True
    for k in (1, 2, 3, 4):
        models = joblib.load(os.path.join(MODELS, f'LQhid_draw{k}_steps.joblib'))
        final = joblib.load(os.path.join(MODELS, f'LQhid_draw{k}.joblib'))
        D = F.T.load_draw(k)
        X = F.inputs(D, F.HIDDEN)
        Y = X.copy()
        for c in F.HIDDEN:
            scale = 12000.0 if c == 22 else 1.0
            Y[:, c - 1] = rng.uniform(-2, 2, len(Y)) * scale
        used = set()
        for m in models + [final]:
            used |= set(F.split_columns(m))
        no_split = not (used & set(F.HIDDEN))
        same = len(models) == 5 and all(np.array_equal(m.predict(X), m.predict(Y)) for m in models + [final])
        last = np.array_equal(models[-1].predict(X), final.predict(X))
        ok = no_split and same and last
        ok_all &= ok
        print(f"test 2 draw {k}: no split on 13, 14, 16, 22 in 5 step models and the final one {no_split}; "
              f"random values change no prediction on {len(X)} rows {same}: {'PASS' if ok else 'FAIL'}")
    return ok_all


if __name__ == '__main__':
    if '--test-only' not in sys.argv:
        train()
    ok1 = test1()
    ok2 = test2()
    if not (ok1 and ok2):
        raise SystemExit(1)
