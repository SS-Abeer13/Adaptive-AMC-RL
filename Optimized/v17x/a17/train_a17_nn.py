"""train_a17_nn.py -- Amendment 17 section 5 (NQ): neural value models on the same logs.
(128, 96) ReLU network, Adam, batch 256, squared error; inputs = L1's [19 features, delta, MCS,
payload] standardised on the training log; early stopping on 10 % of the traces (at most 200 epochs,
patience 10, best weights restored); seed = draw number. N1: target R. N2: L2's target and
bootstrapping (d/train_d.py, restricted action set), each iteration warm-started from the previous one.

usage: train_a17_nn.py --mode N1|N2 --draw 1..4 --lr R --wd R [--K 5,10,20] --out DIR --tag NAME
                       [--ntraces N] [--epochs N]
N2 writes NAME_K<k> for every k in --K (the K = 5 model is the first five iterations of a longer run).
"""
import argparse, json, os, sys
import numpy as np
import torch

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), 'd'))
import train_d  # noqa: E402
from lq_fit import prefix  # noqa: E402
from a17_torch import deterministic, save_mat, weights  # noqa: E402

HIDDEN = (128, 96)
BATCH = 256
MAX_EPOCHS = 200
PATIENCE = 10
HOLD = 0.10


class Net:
    """The network with fixed standardisation; .predict(X) as the tree models have it (for train_d.max_q)."""

    def __init__(self, mu, sd):
        self.mu, self.sd = mu, sd
        self.layers = [torch.nn.Linear(22, HIDDEN[0]), torch.nn.Linear(HIDDEN[0], HIDDEN[1]), torch.nn.Linear(HIDDEN[1], 1)]
        self.seq = torch.nn.Sequential(self.layers[0], torch.nn.ReLU(), self.layers[1], torch.nn.ReLU(), self.layers[2])

    def z(self, X):
        return torch.from_numpy((np.asarray(X, np.float32) - self.mu) / self.sd)

    def predict(self, X):
        with torch.no_grad():
            Z = self.z(X)
            return np.concatenate([self.seq(Z[i:i + 65536]).numpy()[:, 0] for i in range(0, len(Z), 65536)]).astype(np.float64)


def fit(net, Z, y, tr, va, lr, wd, gen, max_epochs):
    """One regression fit with early stopping; returns (epochs run, best held-out MSE)."""
    opt = torch.optim.Adam(net.seq.parameters(), lr=lr, weight_decay=wd)
    y = torch.from_numpy(y.astype(np.float32))
    best, best_state, bad, ep = np.inf, None, 0, 0
    for ep in range(1, max_epochs + 1):
        order = tr[torch.randperm(len(tr), generator=gen)]
        for i in range(0, len(order), BATCH):
            b = order[i:i + BATCH]
            opt.zero_grad()
            torch.mean((net.seq(Z[b])[:, 0] - y[b]) ** 2).backward()
            opt.step()
        with torch.no_grad():
            mse = float(torch.mean((net.seq(Z[va])[:, 0] - y[va]) ** 2))
        if mse < best:
            best, bad = mse, 0
            best_state = {k: v.clone() for k, v in net.seq.state_dict().items()}
        else:
            bad += 1
            if bad >= PATIENCE:
                break
    net.seq.load_state_dict(best_state)
    return ep, best


def export(net, X, path, meta):
    n = min(1000, len(X))
    save_mat(path + '_net.mat', dict(mu=net.mu[None, :], sd=net.sd[None, :], X_equiv=X[:n], P_pred=net.predict(X[:n]),
                                     **weights(net.layers)))
    json.dump(meta, open(path + '_meta.json', 'w'), indent=1)
    print(json.dumps(meta))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--mode', choices=['N1', 'N2'], required=True)
    ap.add_argument('--draw', type=int, choices=[1, 2, 3, 4], required=True)
    ap.add_argument('--lr', type=float, required=True)
    ap.add_argument('--wd', type=float, required=True)
    ap.add_argument('--K', default='1')
    ap.add_argument('--out', required=True)
    ap.add_argument('--tag', required=True)
    ap.add_argument('--ntraces', type=int, default=None)
    ap.add_argument('--epochs', type=int, default=MAX_EPOCHS)
    a = ap.parse_args()
    Ks = sorted(int(k) for k in a.K.split(',')) if a.mode == 'N2' else [1]
    deterministic(a.draw)
    gen = torch.Generator().manual_seed(a.draw)
    tbs, cmin, cmax = train_d.load_lut()
    D = train_d.load_draw(a.draw)
    if a.ntraces:
        D = prefix(D, a.ntraces)
    X = np.column_stack([D['X'], D['delta'], D['mcs'], D['ub']]).astype(np.float32)
    mu = X.mean(axis=0, dtype=np.float64).astype(np.float32)
    sd = X.std(axis=0, dtype=np.float64).astype(np.float32)
    sd[sd == 0] = 1.0
    traces = np.unique(D['trace'])
    held = np.random.default_rng(a.draw).permutation(traces)[:max(1, int(round(HOLD * len(traces))))]
    is_va = np.isin(D['trace'], held)
    tr = torch.from_numpy(np.flatnonzero(~is_va))
    va = torch.from_numpy(np.flatnonzero(is_va))

    net = Net(mu, sd)
    Z = net.z(X)
    R = D['r'] + D['rgap']
    if a.mode == 'N2':
        live = D['term'] == 0
        nx = D['nxt'][live] - 1
        Xs = np.where(live[:, None], D['Xn'], D['Xe'])
        Bs = np.empty(len(R)); Bs[live] = D['B'][nx]; Bs[~live] = D['Be'][~live]
        disc = np.where(live, D['disc'], D['de'])
        ref_s = train_d.ref_from_features(Xs)
    os.makedirs(a.out, exist_ok=True)
    log = []
    for k in range(1, max(Ks) + 1):
        y = R.copy()
        if a.mode == 'N2' and k > 1:
            y += disc * train_d.max_q(net, Xs, ref_s, Bs, train_d.OFFS['res'], tbs, cmin, cmax)
        ep, mse = fit(net, Z, y, tr, va, a.lr, a.wd, gen, a.epochs)
        log.append(dict(iteration=k, epochs=ep, held_mse=mse))
        if k in Ks:
            tag = a.tag if a.mode == 'N1' else f'{a.tag}_K{k}'
            export(net, X, os.path.join(a.out, tag),
                   dict(tag=tag, learner=a.mode, draw=a.draw, lr=a.lr, wd=a.wd, K=k, rows=int(len(X)),
                        held_traces=int(len(held)), fits=list(log), torch=torch.__version__, numpy=np.__version__,
                        python=sys.version.split()[0]))


if __name__ == '__main__':
    main()
