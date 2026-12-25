"""a17_torch.py -- shared settings of the two PyTorch learners (NQ, AL): CPU, float32, one thread,
deterministic algorithms, and .mat files whose bytes do not depend on the clock."""
import numpy as np
import scipy.io as sio
import torch


def deterministic(seed):
    torch.set_num_threads(1)
    torch.set_num_interop_threads(1)
    torch.use_deterministic_algorithms(True)
    torch.set_default_dtype(torch.float32)
    torch.manual_seed(seed)


def save_mat(path, obj):
    """scipy.io.savemat with the creation time removed from the 116-byte header text."""
    sio.savemat(path, obj)
    with open(path, 'r+b') as f:
        f.write(b'MATLAB 5.0 MAT-file, Amendment 17'.ljust(116))


def weights(layers):
    """(w1, b1, w2, b2, w3, b3) of three torch Linear layers, biases as column vectors."""
    out = {}
    for i, l in enumerate(layers, 1):
        out[f'w{i}'] = l.weight.detach().numpy().astype(np.float32).copy()
        out[f'b{i}'] = l.bias.detach().numpy().astype(np.float32).reshape(-1, 1).copy()
    return out
