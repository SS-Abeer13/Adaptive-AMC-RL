function cfg = a17_config()
% a17_config  Constants of Amendment 17 (paper/proposals/A17_review_controls_prereg.md).
% Single source for every A17 driver; nothing here is tuned.
    here = fileparts(mfilename('fullpath'));
    cfg.a17 = here;
    cfg.v17x = fileparts(here);
    cfg.v17 = fullfile(fileparts(cfg.v17x), 'v17');
    cfg.repo = fileparts(fileparts(cfg.v17x));
    cfg.ds = fullfile(cfg.v17x, 'Dataset');
    cfg.ck = fullfile(cfg.ds, 'ckpt');
    cfg.out = fullfile(cfg.ds, 'a17');
    cfg.d = fullfile(cfg.v17x, 'd');
    cfg.rs = fullfile(cfg.v17x, 'rs');
    prop = fullfile(cfg.repo, 'paper', 'proposals');
    cfg.prereg = fullfile(prop, 'A17_review_controls_prereg.md');
    cfg.freeze = fullfile(prop, 'FREEZE.sha256');
    cfg.objects = fullfile(prop, 'A17_objects.sha256');
    % Python. Tree fits: the pinned environment of review28 B2 (NumPy 2.3.5, scikit-learn 1.7.1),
    % used read-only (D:\miniconda of the Amendment 15 fits no longer exists; unit check 12
    % tests that this environment reproduces the stored L2-full model). Neural fits: a17/venv_a17.
    cfg.py_fit = fullfile(cfg.v17x, 'review28', 'venv_pinned', 'Scripts', 'python.exe');
    cfg.py_nn = fullfile(here, 'venv_a17', 'Scripts', 'python.exe');
    % ---- training recipes (sections 3, 6, 6a, 6c) ----
    cfg.seeds = 1:10;
    cfg.base_seed_res = 25042;     % NR2 / NR2-fix: seed = base + 200 + s
    cfg.base_seed_full = 27042;    % R6a
    cfg.ep = 3000;
    cfg.ep_rx2 = 6000;
    cfg.expl_eps = 0.5;
    cfg.draws = 1:4;
    % ---- validation traces (tuning and selection only) ----
    cfg.val.tr = 80000; cfg.val.crn = 81000; cfg.val.n = 10;
    % ---- section 6d: the three LQ banks; section 7: the reused control bank ----
    cfg.bank.main = struct('tr', 9000000, 'crn', 9100000, 'dec', 9200000);
    cfg.bank.g2   = struct('tr', 9300000, 'crn', 9310000, 'dec', 9320000);
    cfg.bank.g3   = struct('tr', 9400000, 'crn', 9410000, 'dec', 9420000);
    cfg.bank.ctrl = struct('tr', 8000000, 'crn', 8100000, 'dec', 8400000);   % Amendment 15 traces/CRN, new decision draws
    cfg.bank.n = 500;
    cfg.lat = 9500000;
    % Warm-up pass (LQ-W): the evaluator seeds its warm-up segment with
    % rng(100000 + 7*200 + 1000*meta.trace_id), which exceeds 2^32 for bank trace ids.
    % The warm pass therefore sets meta.trace_id = warm_id + j (seeds 9,702,400..10,201,400,
    % disjoint from every range in a17_assert_seeds). Not specified in the amendment.
    cfg.warm_id = 9600;
    cfg.warm_ttis = 200;
    % ---- section 6d, descriptive ----
    cfg.data_sizes = [50 125 250];
    cfg.budgets_us = [1000 500];
    cfg.n_lat_traces = 200;        % D2 protocol
    cfg.n_logcost = 100;
end
