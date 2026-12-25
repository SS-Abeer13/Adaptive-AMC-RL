"""lq_fit.py -- Amendment 17 section 6d: LQ (L2-full, 15 leaves, 300 trees, K = 5) fitted on one stored
exploration log, by d/train_d.py itself (imported, not copied). Only the log name, the point's base
offset and, for the data-size refits, the number of leading traces are changed.

usage: lq_fit.py --point main|g2|g3 --draw 1..4 [--ntraces N] --out DIR --tag NAME
"""
import argparse, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), 'd'))
import train_d  # noqa: E402

SETTINGS = dict(leaf=15, iter=300, K=5)          # Amendment 15, Dataset/d/tuning.csv, L2 full
BASE = {'main': -2, 'g2': -2, 'g3': -3}
_load = train_d.load_draw


def prefix(D, n):
    """Rows of traces 1..n. Rows are ordered by trace and successors stay in their trace, so
    next_row (1-based, global) stays valid for a prefix."""
    keep = D['trace'] <= n
    m = int(keep.sum())
    assert keep[:m].all() and not keep[m:].any(), 'rows are not ordered by trace'
    assert D['nxt'][:m].max() <= m
    return {k: v[:m] for k, v in D.items()}


def configure(point, ntraces=None):
    train_d.BASE_OFF = BASE[point]
    if point != 'main':
        train_d.DRAWS = {k: f'{point}_{k}' for k in range(1, 5)}
    if ntraces:
        train_d.load_draw = lambda k: prefix(_load(k), ntraces)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--point', choices=list(BASE), required=True)
    ap.add_argument('--draw', type=int, choices=[1, 2, 3, 4], required=True)
    ap.add_argument('--ntraces', type=int, default=None)
    ap.add_argument('--out', required=True)
    ap.add_argument('--tag', required=True)
    a = ap.parse_args()
    configure(a.point, a.ntraces)
    sys.argv = ['train_d.py', '--learner', 'L2', '--draw', str(a.draw), '--actions', 'full',
                '--leaf', str(SETTINGS['leaf']), '--iter', str(SETTINGS['iter']), '--K', str(SETTINGS['K']),
                '--out', a.out, '--tag', a.tag]
    train_d.main()


if __name__ == '__main__':
    main()
