function cfg = d_config()
% d_config  Constants of Amendment 15 (paper/proposals/D_experiments_prereg.md). Single source
% for every D-stage driver; nothing here is tuned.
    here = fileparts(mfilename('fullpath'));
    cfg.d = here;
    cfg.v17x = fileparts(here);
    cfg.v17 = fullfile(fileparts(cfg.v17x), 'v17');
    cfg.repo = fileparts(fileparts(cfg.v17x));
    cfg.ds = fullfile(cfg.v17x, 'Dataset');
    cfg.ck = fullfile(cfg.ds, 'ckpt');
    cfg.out = fullfile(cfg.ds, 'd');
    cfg.logs = fullfile(cfg.v17x, 'd1', 'logs');
    cfg.prereg = fullfile(cfg.repo, 'paper', 'proposals', 'D_experiments_prereg.md');
    cfg.freeze = fullfile(cfg.repo, 'paper', 'proposals', 'FREEZE.sha256');
    cfg.objects = fullfile(cfg.repo, 'paper', 'proposals', 'D_objects.sha256');
    % Python: the interpreter of the R1b/R1c fits (scikit-learn 1.7.1, NumPy 2.3.5) for L1/L2;
    % the pinned timing environment of review28 B2 for D3.
    cfg.py_fit = 'D:\miniconda\python.exe';
    cfg.py_time = fullfile(cfg.v17x, 'review28', 'venv_pinned', 'Scripts', 'python.exe');
    % ---- Section 3: training draws (main scenario re-logs) ----
    cfg.draws = {'r1b', 'm1_2', 'm1_3', 'm1_4'};
    % ---- Section 4: action sets (absolute CQI offsets), base offset, grid ----
    cfg.base_off = -2;
    cfg.offs.res = -3:-1;            % base +/- 1
    cfg.offs.full = -4:2;
    cfg.grid.max_leaf_nodes = [15 31];
    cfg.grid.max_iter = [100 300];
    cfg.grid.learning_rate = 0.05;    % fixed, as L0 (train_r1b_ack.py:50-58) -- r2 section 4
    cfg.grid.min_samples_leaf = 40;   % fixed, as L0
    cfg.grid.K = [5 10 20];          % L2 only
    cfg.tie_pp = 0.1;                % selection: within 0.1 pp of the best, prefer simpler
    % L0's own setting (300 trees, 31 leaves, lr 0.05, min_samples_leaf 40) must be a grid point (r2 section 4)
    assert(any(cfg.grid.max_iter == 300) && any(cfg.grid.max_leaf_nodes == 31) && ...
           cfg.grid.learning_rate == 0.05 && cfg.grid.min_samples_leaf == 40, 'D:grid', 'L0 setting not in the grid');
    cfg.random_state = 0;
    % ---- validation traces (trainer's checkpoint selection, DeepA2C_Shared_v17.m:1116-1129) ----
    cfg.val.tr = 80000; cfg.val.crn = 81000; cfg.val.n = 10;
    % ---- Section 5: evaluation bank ----
    cfg.bank.tr = 8000000; cfg.bank.crn = 8100000; cfg.bank.dec = 8200000; cfg.bank.lat = 8300000; cfg.bank.n = 500;
    % decision-draw slot s in rng(bank.dec + 100 j + s), s <= 99
    cfg.slot.nr2 = 1:10; cfg.slot.rlfull = 11:20;
    cfg.slot.L0res = 21:24; cfg.slot.L0full = 25:28;
    cfg.slot.L1res = 31:34; cfg.slot.L1full = 35:38;
    cfg.slot.L2res = 41:44; cfg.slot.L2full = 45:48;
    cfg.slot.ctxj = 50;
    % ---- Section 6 ----
    cfg.eq_margin_pp = 0.5;
    % ---- Section 8 ----
    cfg.d2.budgets_us = [1000 500];
    cfg.d2.n_traces = 200;           % r2 section 8: traces 1-200 of the bank
end
