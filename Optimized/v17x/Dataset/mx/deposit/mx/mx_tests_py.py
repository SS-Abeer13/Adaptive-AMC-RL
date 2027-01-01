"""mx_tests_py.py -- the Python parts of the tests of MX. Prints PASS or FAIL.
  nosize DIR : no model of any K step of the four LQ-nosize learners splits on 13, 14, 16 or 22
  fullsize DIR : the same for the four LQ-fullsize learners and columns 14, 16, 22
  column13   : the training matrix of LQ-fullsize built from the trial log: column 13 of the inputs and of
               the successor inputs is the size in the size table / 12,000, every other column unchanged
  refit      : fitting on the whole of log r1b, read in two parts and joined as the refit rounds are,
               reproduces LQ-M1fit1 bit by bit
  big        : time of one fit on as many rows as the last refit round (about 340,000)
"""
import os, sys, time
import numpy as np
import scipy.io as sio
import joblib

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import mx_fit as X                                                    # noqa: E402
F, T = X.F, X.T
sys.path.insert(0, os.path.join(os.path.dirname(HERE), 'ns'))
import ns_train as N                                                  # noqa: E402


def report(name, ok):
    print(f"mx test {name:<90s} {'PASS' if ok else 'FAIL'}", flush=True)
    return ok


def nosize(folder):
    ok = True
    for k in (1, 2, 3, 4):
        steps = joblib.load(os.path.join(folder, f'LQnosize_draw{k}_steps.joblib'))
        used = set()
        for m in steps:
            used |= set(F.split_columns(m))
        ok &= len(steps) == 5 and not (used & set(F.HIDDEN))
    return report(f'4: no tree of any step of the four LQ-nosize models splits on 13, 14, 16, 22 ({os.path.basename(folder)})', ok)


def fullsize(folder):
    ok = True
    for k in (1, 2, 3, 4):
        steps = joblib.load(os.path.join(folder, f'LQfullsize_draw{k}_steps.joblib'))
        used = set()
        for m in steps:
            used |= set(F.split_columns(m))
        ok &= len(steps) == 5 and not (used & set(X.FULL_HIDDEN))
    return report(f'4: no tree of any step of the four LQ-fullsize models splits on 14, 16, 22 ({os.path.basename(folder)})', ok)


def column13():
    path = os.path.join(X.OUT, 'smoke', 'd1_log_trial.mat')
    e = sio.loadmat(os.path.join(X.OUT, 'smoke', 'trial_expected.mat'))
    want = lambda v: (v.reshape(-1) / 12000.0).astype(np.float32).astype(np.float64)
    D = X.load_file(path)
    E = X.arm_data(D, path, True)
    live = D['term'] == 0
    succ = lambda Q: np.where(live[:, None], Q['Xn'], Q['Xe'])
    rest = [c for c in range(19) if c != 12]
    ok = np.array_equal(E['X'][:, 12], want(e['pre'])) and np.array_equal(succ(E)[:, 12], want(e['succ']))
    ok &= np.array_equal(E['X'][:, rest], D['X'][:, rest]) and np.array_equal(succ(E)[:, rest], succ(D)[:, rest])
    return report(f'10: training inputs of LQ-fullsize: column 13 = table size, inputs and successors ({len(live)} rows)', bool(ok))


def part(D, sel):
    """rows of the traces in sel, with successor rows and trace numbers local to the part"""
    m = np.isin(D['trace'], sel)
    new = np.zeros(len(m), dtype=np.int64)
    new[m] = np.arange(1, m.sum() + 1)
    E = {k: v[m] for k, v in D.items()}
    E['nxt'] = np.where(E['nxt'] > 0, new[np.maximum(E['nxt'] - 1, 0)], 0)
    E['trace'] = E['trace'] - sel[0] + 1
    return E


def refit():
    D = X.load_file(os.path.join(X.D1, 'd1_log_r1b.mat'))
    J = X.concat([part(D, np.arange(1, 201)), part(D, np.arange(201, 501))])
    same = all(D[k].dtype == J[k].dtype and D[k].tobytes() == J[k].tobytes() for k in D)
    ok = report('7: log r1b read in two parts and joined equals the whole log, successors included', same)
    _, models = X.fit_data(J, ())
    a = sio.loadmat(os.path.join(N.STORED, N.stored_tag(1) + '_trees.mat'))['trees_export'][0, 0]
    b = T.export_trees(models[-1])
    same = np.float64(b['baseline']).tobytes() == a['baseline'].tobytes() and len(b['trees']) == a['trees'].size == 300
    if same:
        for s, t in zip(a['trees'].ravel(), b['trees']):
            for fld in ('feat', 'th', 'left', 'right', 'val', 'is_leaf'):
                u = np.asarray(s[fld])
                while u.dtype == object:
                    u = np.asarray(u.ravel()[0])
                same = same and u.ravel().tobytes() == np.asarray(t[fld]).ravel().tobytes()
    return report('7: the fit on the whole log r1b reproduces LQ-M1fit1 (baseline and 300 trees, bit by bit)', same) and ok


def big():
    D = X.load_file(os.path.join(X.D1, 'd1_log_r1b.mat'))
    J = X.concat([D] * 6)
    t0 = time.time()
    X.fit_data(J, ())
    print(f"mx timing largest fit: {len(J['r'])} rows, {time.time() - t0:.1f} s")


if __name__ == '__main__':
    if sys.argv[1] == 'big':
        big()
    else:
        mode = sys.argv[1]
        ok = {'nosize': lambda: nosize(sys.argv[2]), 'fullsize': lambda: fullsize(sys.argv[2]),
              'column13': column13, 'refit': refit}[mode]()
        if not ok:
            raise SystemExit(1)
