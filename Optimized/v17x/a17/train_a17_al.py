"""train_a17_al.py -- Amendment 17 section 6b (AL): an actor-critic trained on the logs.
Data: L2's logs, reward R, discounts and successor states (d/train_d.py). Actor (128, 96, 3 logits),
bias 3 on delta = 0, inputs = the 19 current-frame features. Critic (128, 96, 7), one output per
logged offset (delta -2..+4), y = R + disc * sum_a pi(a|x') Qbar(x', a) over delta {-1, 0, +1};
Qbar is a target copy, rate 0.005. Actor loss -sum_a pi(a|x) Q(x, a) - 0.001 H(pi). Adam 3e-4 (actor)
and 1e-3 (critic), gradient norm clipped at 5, batch 256, 100,000 updates, seed = draw number.
Every 2,000 updates the actor is stored; al_export.m selects on the validation traces.

usage: train_a17_al.py --draw 1..4 --out FILE.mat [--updates N] [--every N] [--ntraces N]
"""
import argparse, os, sys
import numpy as np
import torch

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), 'd'))
import train_d  # noqa: E402
from lq_fit import prefix  # noqa: E402
from a17_torch import deterministic, save_mat, weights  # noqa: E402

BATCH, TAU, ENT, LR_A, LR_C, CLIP = 256, 0.005, 0.001, 3e-4, 1e-3, 5.0
ALLOWED = [1, 2, 3]                # critic outputs of delta -1, 0, +1 (output index = delta + 2)


def mlp(n_out, gen):
    layers = [torch.nn.Linear(19, 128), torch.nn.Linear(128, 96), torch.nn.Linear(96, n_out)]
    for l in layers:                # Glorot uniform, zero bias (MATLAB fullyConnectedLayer defaults)
        torch.nn.init.xavier_uniform_(l.weight, generator=gen)
        torch.nn.init.zeros_(l.bias)
    return layers, torch.nn.Sequential(layers[0], torch.nn.ReLU(), layers[1], torch.nn.ReLU(), layers[2])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--draw', type=int, choices=[1, 2, 3, 4], required=True)
    ap.add_argument('--out', required=True)
    ap.add_argument('--updates', type=int, default=100000)
    ap.add_argument('--every', type=int, default=2000)
    ap.add_argument('--ntraces', type=int, default=None)
    a = ap.parse_args()
    deterministic(a.draw)
    gen = torch.Generator().manual_seed(a.draw)
    D = train_d.load_draw(a.draw)
    if a.ntraces:
        D = prefix(D, a.ntraces)
    live = D['term'] == 0
    X = torch.from_numpy(D['X'].astype(np.float32))
    Xs = torch.from_numpy(np.where(live[:, None], D['Xn'], D['Xe']).astype(np.float32))
    disc = torch.from_numpy(np.where(live, D['disc'], D['de']).astype(np.float32))
    R = torch.from_numpy((D['r'] + D['rgap']).astype(np.float32))
    assert np.all((D['delta'] >= -2) & (D['delta'] <= 4)) and not torch.isnan(Xs).any()
    act = torch.from_numpy((D['delta'] + 2).astype(np.int64))

    al, actor = mlp(3, gen)
    with torch.no_grad():
        al[2].bias[1] = 3.0
    cl, critic = mlp(7, gen)
    _, target = mlp(7, gen)
    target.load_state_dict(critic.state_dict())
    oa = torch.optim.Adam(actor.parameters(), lr=LR_A)
    oc = torch.optim.Adam(critic.parameters(), lr=LR_C)
    ck, steps = [], []
    n = len(R)
    for u in range(1, a.updates + 1):
        i = torch.randint(n, (BATCH,), generator=gen)
        with torch.no_grad():
            pn = torch.softmax(actor(Xs[i]), dim=1)
            y = R[i] + disc[i] * (pn * target(Xs[i])[:, ALLOWED]).sum(dim=1)
        oc.zero_grad()
        torch.mean((critic(X[i]).gather(1, act[i, None])[:, 0] - y) ** 2).backward()
        torch.nn.utils.clip_grad_norm_(critic.parameters(), CLIP)
        oc.step()
        with torch.no_grad():
            q = critic(X[i])[:, ALLOWED]
        lp = torch.log_softmax(actor(X[i]), dim=1)
        p = lp.exp()
        loss = -(p * q).sum(dim=1).mean() - ENT * (-(p * lp).sum(dim=1)).mean()
        oa.zero_grad()
        loss.backward()
        torch.nn.utils.clip_grad_norm_(actor.parameters(), CLIP)
        oa.step()
        with torch.no_grad():
            for t, c in zip(target.parameters(), critic.parameters()):
                t.mul_(1 - TAU).add_(c, alpha=TAU)
        if u % a.every == 0 or u == a.updates:
            with torch.no_grad():
                logits = actor(X[:1000]).numpy().astype(np.float64)
            ck.append(dict(weights(al), logits=logits))
            steps.append(u)
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    stack = {k: np.stack([c[k] for c in ck], axis=-1) for k in ck[0]}
    save_mat(a.out, dict(stack, steps=np.array(steps, float), X_equiv=X[:1000].numpy().astype(np.float64),
                         draw=float(a.draw)))
    print(f'AL draw {a.draw}: {a.updates} updates, {len(steps)} checkpoints -> {a.out}')


if __name__ == '__main__':
    main()
