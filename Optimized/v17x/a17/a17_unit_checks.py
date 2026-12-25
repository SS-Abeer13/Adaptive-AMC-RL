"""a17_unit_checks.py -- Python parts of the Amendment 17 unit checks (called by a17_unit_checks.m).
Nothing here writes into the repository.

usage: a17_unit_checks.py c6|c7|c12|c14 --tmp DIR        (c6, c12, c14: venv_pinned; c7: venv_a17)
       a17_unit_checks.py c10 --tmp DIR --net FILE.mat --log FILE.mat   (venv_a17)
"""
import argparse, filecmp, os, subprocess, sys, time
import numpy as np
import scipy.io as sio

HERE = os.path.dirname(os.path.abspath(__file__))
V17X = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(V17X, 'd'))
import train_d  # noqa: E402
import lq_fit   # noqa: E402


def run(script, *args):
    t0 = time.time()
    r = subprocess.run([sys.executable, os.path.join(HERE, script), *map(str, args)], capture_output=True, text=True)
    assert r.returncode == 0, r.stderr[-3000:]
    return time.time() - t0


def c6(a):
    """L1 without payload: 21 inputs; no exported tree uses column 22."""
    s = run('train_a17_trees.py', '--draw', 1, '--leaf', 31, '--iter', 300, '--out', a.tmp, '--tag', 'c6')
    m = sio.loadmat(os.path.join(a.tmp, 'c6_trees.mat'), squeeze_me=True, struct_as_record=False)
    trees = np.atleast_1d(m['trees_export'].trees)
    used = set()
    for t in trees:
        used |= set(np.atleast_1d(t.feat)[np.atleast_1d(t.is_leaf) == 0].tolist())
    import joblib
    n_in = joblib.load(os.path.join(a.tmp, 'c6.joblib')).n_features_in_
    ok = n_in == 21 and max(used) <= 21
    print(f'CHECK 6: model inputs {n_in}, {len(trees)} trees, highest column used {max(used)}, '
          f'columns used {len(used)}, pass {int(ok)} (fit {s:.1f} s)')
    assert ok


def c7(a):
    """NN and AL training: two runs give identical files."""
    files = []
    for r in ('r1', 'r2'):
        d = os.path.join(a.tmp, 'c7' + r)
        run('train_a17_nn.py', '--mode', 'N1', '--draw', 1, '--lr', 1e-3, '--wd', 1e-4, '--out', d, '--tag', 'n1', '--ntraces', 20, '--epochs', 3)
        run('train_a17_nn.py', '--mode', 'N2', '--draw', 1, '--lr', 1e-3, '--wd', 1e-4, '--K', '1,3', '--out', d, '--tag', 'n2', '--ntraces', 20, '--epochs', 3)
        run('train_a17_al.py', '--draw', 1, '--out', os.path.join(d, 'al.mat'), '--updates', 4000, '--every', 2000, '--ntraces', 20)
    names = sorted(os.listdir(os.path.join(a.tmp, 'c7r1')))
    assert names == sorted(os.listdir(os.path.join(a.tmp, 'c7r2')))
    same = [n for n in names if filecmp.cmp(os.path.join(a.tmp, 'c7r1', n), os.path.join(a.tmp, 'c7r2', n), shallow=False)]
    print(f'CHECK 7: {len(same)} of {len(names)} files byte-identical over two runs ({", ".join(names)}), pass {int(len(same) == len(names))}')
    assert len(same) == len(names)


def c10(a):
    """mlpq_res picks the same MCS as direct Python scoring of the same decisions."""
    import torch
    from train_a17_nn import Net
    from a17_torch import deterministic
    deterministic(1)
    m = sio.loadmat(a.net)
    net = Net(m['mu'].ravel().astype(np.float32), m['sd'].ravel().astype(np.float32))
    with torch.no_grad():
        for i, l in enumerate(net.layers, 1):
            l.weight.copy_(torch.from_numpy(np.ascontiguousarray(m[f'w{i}'], np.float32)))
            l.bias.copy_(torch.from_numpy(np.ascontiguousarray(m[f'b{i}'].ravel(), np.float32)))
    L = sio.loadmat(a.log)['mlpq_log']
    tbs, cmin, cmax = train_d.load_lut()
    X, ref, B, mcs = L[:, :19], L[:, 19].astype(np.int64), L[:, 20], L[:, 21].astype(np.int64)
    rows, d, mc, p = train_d.candidates(ref, B, train_d.OFFS['res'], tbs, cmin, cmax)
    q = net.predict(np.column_stack([X[rows], d, mc, p]))
    best, pick = np.full(len(L), -np.inf), np.full(len(L), -1)
    for k in range(len(rows)):                       # ascending MCS per decision, strict improvement
        i = rows[k]
        if q[k] > best[i] + 1e-12:
            best[i], pick[i] = q[k], mc[k]
    n_same = int((pick == mcs).sum())
    print(f'CHECK 10: {n_same} of {len(L)} decisions choose the same MCS ({len(rows)} candidates scored, '
          f'{len(np.unique(mcs))} distinct MCS chosen), pass {int(n_same == len(L) and len(L) >= 1000)}')
    assert n_same == len(L) >= 1000


def c12(a):
    """lq_fit.py on main draw 1 reproduces the stored L2-full model."""
    import joblib
    s = run('lq_fit.py', '--point', 'main', '--draw', 1, '--out', a.tmp, '--tag', 'c12')
    new = joblib.load(os.path.join(a.tmp, 'c12.joblib'))
    old = joblib.load(os.path.join(V17X, 'Dataset', 'd', 'eval_models', 'L2_full_draw1_leaf15_iter300_K5.joblib'))
    D = train_d.load_draw(1)
    X = np.column_stack([D['X'], D['delta'], D['mcs'], D['ub']])
    X = X[np.random.default_rng(0).choice(len(X), 1000, replace=False)]
    a_, b_ = new.predict(X), old.predict(X)
    def trees(f):
        m = sio.loadmat(f, squeeze_me=True, struct_as_record=False)['trees_export']
        return float(m.baseline), [(np.asarray(t.feat), np.asarray(t.th), np.asarray(t.val)) for t in np.atleast_1d(m.trees)]
    t1 = trees(os.path.join(a.tmp, 'c12_trees.mat'))
    t2 = trees(os.path.join(V17X, 'Dataset', 'd', 'eval_models', 'L2_full_draw1_leaf15_iter300_K5_trees.mat'))
    same_trees = t1[0] == t2[0] and len(t1[1]) == len(t2[1]) and all(all(np.array_equal(x, y) for x, y in zip(u, v)) for u, v in zip(t1[1], t2[1]))
    ok = np.array_equal(a_, b_)
    print(f'CHECK 12: predictions identical on {len(X)} rows = {int(ok)} (max abs difference {np.abs(a_ - b_).max():.3g}); '
          f'all {len(t1[1])} exported trees identical = {int(same_trees)}, pass {int(ok)} (fit {s:.1f} s)')
    assert ok


def c14(a):
    """G3 (and G2): logged MCS = MCS rebuilt from reference CQI, base offset and delta, every row."""
    tbs, cmin, cmax = train_d.load_lut()
    keep = dict(train_d.DRAWS)
    for point in ('g3', 'g2'):
        base = lq_fit.BASE[point]
        n = bad = 0
        deltas = set()
        train_d.DRAWS = {k: f'{point}_{k}' for k in range(1, 5)}
        for k in range(1, 5):
            D = train_d.load_draw(k)
            ref = train_d.ref_from_features(D['X'])
            mcs = np.clip(np.clip(ref + base + D['delta'].astype(np.int64), cmin, cmax) - 1, 0, 14)
            n += len(mcs); bad += int((mcs != D['mcs']).sum())
            deltas |= set(D['delta'].astype(int).tolist())
        label = 'CHECK 14' if point == 'g3' else 'CHECK 14 (extra, G2)'
        print(f'{label}: {point} base {base}, {n} rows, {bad} mismatches, delta range {min(deltas)}..{max(deltas)}, pass {int(bad == 0)}')
        assert bad == 0
    train_d.DRAWS = keep


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('check', choices=['c6', 'c7', 'c10', 'c12', 'c14'])
    ap.add_argument('--tmp', required=True)
    ap.add_argument('--net')
    ap.add_argument('--log')
    args = ap.parse_args()
    os.makedirs(args.tmp, exist_ok=True)
    globals()[args.check](args)
