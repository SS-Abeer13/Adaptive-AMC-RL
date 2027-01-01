"""mx_fit.py -- MX (paper/proposals/MX_mixed_sizes_plan.md): the learners. ns/fit_hid.fit (the steps of
d/train_d.py for L2, settings of the stored LQ: 15 leaves, 300 trees, K = 5) is called unchanged; only the
log it reads is set here. Run with the pinned Python (review28/venv_pinned).

usage: mx_fit.py mx                   the eight learners of part A from Dataset/mx/logs/d1_log_mx_<k>.mat
       mx_fit.py refit RUN ROUND      the model of a refit run after ROUND rounds, from all its logs
"""
import hashlib, json, os, sys
import numpy as np
import scipy.io as sio
import joblib
import sklearn

HERE = os.path.dirname(os.path.abspath(__file__))
V17X = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(V17X, 'ns'))
import fit_hid as F                                                   # noqa: E402
T = F.T

OUT = os.path.join(V17X, 'Dataset', 'mx')
LOGS = os.path.join(OUT, 'logs')
MODELS = os.path.join(OUT, 'models')
D1 = T.LOGS
LOAD_STORED = T.load_draw
ARMS = (('LQsize', ()), ('LQnosize', F.HIDDEN))


def load_file(path):
    """train_d.load_draw on any log file"""
    logs, draws = T.LOGS, T.DRAWS
    folder, name = os.path.split(path)
    assert name.startswith('d1_log_') and name.endswith('.mat')
    T.LOGS, T.DRAWS = folder, {0: name[len('d1_log_'):-len('.mat')]}
    try:
        return LOAD_STORED(0)
    finally:
        T.LOGS, T.DRAWS = logs, draws


def concat(parts):
    """logs one after the other: successor rows shifted, trace numbers made unique"""
    out, row, trace = {k: [] for k in parts[0]}, 0, 0
    for D in parts:
        E = dict(D)
        E['nxt'] = np.where(D['nxt'] > 0, D['nxt'] + row, 0)
        E['trace'] = D['trace'] + trace
        row += len(D['r'])
        trace += int(D['trace'].max())
        for k in out:
            out[k].append(E[k])
    return {k: np.concatenate(v, axis=0) for k, v in out.items()}


def fit_data(D, cols):
    """F.fit on a data dict"""
    keep = T.load_draw
    T.load_draw = lambda _: D
    try:
        return F.fit(1, cols)
    finally:
        T.load_draw = keep


def save(X, models, folder, tag, extra, steps=True):
    model = models[-1]
    os.makedirs(folder, exist_ok=True)
    jl = os.path.join(folder, tag + '.joblib')
    joblib.dump(model, jl)
    if steps:
        joblib.dump(models, os.path.join(folder, tag + '_steps.joblib'))
    sha = hashlib.sha256(open(jl, 'rb').read()).hexdigest()
    n_eq = min(1000, X.shape[0])
    sio.savemat(os.path.join(folder, tag + '_trees.tmp.mat'),
                {'trees_export': T.export_trees(model), 'X_equiv': X[:n_eq], 'P_pred_sk': model.predict(X[:n_eq]),
                 'sha256': sha})
    os.replace(os.path.join(folder, tag + '_trees.tmp.mat'), os.path.join(folder, tag + '_trees.mat'))
    meta = dict(tag=tag, learner='L2', actions='full', K=F.K, rows=int(X.shape[0]), sha256=sha,
                sklearn=sklearn.__version__, numpy=np.__version__, python=sys.version.split()[0], **extra)
    json.dump(meta, open(os.path.join(folder, tag + '_meta.json'), 'w'), indent=1)
    print(f'{tag}: {X.shape[0]} rows, done', flush=True)


def fit_mx():
    for k in (1, 2, 3, 4):
        D = load_file(os.path.join(LOGS, f'd1_log_mx_{k}.mat'))
        for arm, cols in ARMS:
            X, models = fit_data(D, cols)
            save(X, models, MODELS, f'{arm}_draw{k}', dict(log=f'mx_{k}', hidden=list(cols)))


def fit_trial():
    """models from 20 trial traces, for the tests and timing before the logs exist"""
    D = load_file(os.path.join(OUT, 'smoke', 'd1_log_trial.mat'))
    for arm, cols in ARMS:
        X, models = fit_data(D, cols)
        for k in (1, 2, 3, 4):
            save(X, models, os.path.join(OUT, 'smoke', 'models'), f'{arm}_draw{k}', dict(log='trial', hidden=list(cols)))


def fit_refit(run, rnd):
    files = [os.path.join(LOGS, f'd1_log_rf{run}_{m:02d}.mat') for m in range(1, rnd + 1)]
    D = concat([load_file(f) for f in files])
    X, models = fit_data(D, ())
    save(X, models, os.path.join(OUT, 'refit', f'run{run}'), f'round{rnd:02d}', dict(run=run, round=rnd), steps=False)


if __name__ == '__main__':
    assert sklearn.__version__ == '1.7.1' and np.__version__ == '2.3.5', 'pinned environment only'
    if sys.argv[1] == 'mx':
        fit_mx()
    elif sys.argv[1] == 'trial':
        fit_trial()
    elif sys.argv[1] == 'refit':
        fit_refit(int(sys.argv[2]), int(sys.argv[3]))
    else:
        raise SystemExit('unknown job')
