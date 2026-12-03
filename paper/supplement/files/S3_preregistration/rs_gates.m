function rs_gates(which)
% rs_gates  Amendment 16 gates, hard stop on any failure.
%   'trainer' : section 3, corrected trainer = frozen trainer + RS fix, nothing else
%   'ckpt'    : the 10 NR2-fix checkpoints (and the reproduced seed 1) match the hashes written at
%               training time (Dataset/rs/ckpt/RS_ckpt.sha256, committed before the bank is opened)
%   'repro'   : section 5, Amendment 15's REPRO gate (d_gates 'repro'), plus NR2-fix seed 1 on
%               traces 1-20 of the NR2 set identical through rs_run1 (evalPolicy_d) and the frozen
%               evalPolicy_presub.m path
%   'all'     : all of the above
    if nargin < 1, which = 'all'; end
    cfg = rs_config(); addpath(cfg.d); [~, ~] = rs_env(cfg);
    if any(strcmpi(which, {'trainer', 'all'})), rs_check_trainer(cfg); end
    if any(strcmpi(which, {'ckpt', 'all'})), ckpt_gate(cfg); end
    if any(strcmpi(which, {'repro', 'all'})), d_gates('repro'); fix_repro(cfg, 20); end
end

function ckpt_gate(cfg)
    cdir = fullfile(cfg.out, 'ckpt'); man = fullfile(cdir, 'RS_ckpt.sha256');
    assert(exist(man, 'file') == 2, 'RS:ckpt', 'missing %s', man);
    L = strsplit(strtrim(fileread(man)), newline); n = 0;
    for k = 1:numel(L)
        t = strsplit(strtrim(L{k})); h = t{1}; f = fullfile(cdir, strtrim(strrep(t{2}, '*', '')));
        assert(strcmp(d_sha256(f), h), 'RS:ckpt', 'hash mismatch: %s', f); n = n + 1;
    end
    for s = cfg.seeds, assert(contains(fileread(man), sprintf('train_fix_seed_%d.mat', s)), 'RS:ckpt', 'seed %d not listed', s); end
    fprintf('RS CKPT gate PASS: %d checkpoints match RS_ckpt.sha256\n', n);
end

function fix_repro(cfg, n)
    dcfg = d_config(); [env, o] = d_env(dcfg); b0 = min(env.burn_in, o.simTime - 1);
    S1 = load(fullfile(cfg.out, 'ckpt', 'train_fix_seed_1.mat')); pol = S1.out.a2c;
    for j = 1:n
        rng(1000000 + j, 'twister'); [S, ~, meta] = generateChannel_v17(o.simTime, env);
        obsS = cqiFeedback_v17(S, env, meta.delays); meta.trace_id = j;
        rng(1010000 + j, 'twister'); U = rand(o.simTime, env.N);
        sd = 1020000 + 100*j + 10*8 + 1;
        v1 = rs_run1(sd, pol, S, obsS, env, meta, U, b0);
        rng(sd); [tp, ~, ~, ~, inf] = evalPolicy_presub('a2c_v17', pol, S, obsS, env, meta, U);
        [~, ~, v2] = userMetric_v17(env, tp, inf, b0);
        assert(v1 == v2, 'RS:repro', 'NR2-fix seed 1 trace %d: rs_eval path %.17g vs frozen path %.17g', j, v1, v2);
    end
    fprintf('RS REPRO PASS: NR2-fix seed 1 identical on traces 1-%d through rs_eval and the frozen path\n', n);
end
