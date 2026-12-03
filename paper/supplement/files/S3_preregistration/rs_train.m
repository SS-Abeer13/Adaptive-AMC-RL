function rs_train(mode, seeds)
% rs_train  Amendment 16 sections 3-4: trains NR2-fix seeds with rs/DeepA2C_Shared_v17_rsfix.m, or
% (mode 'repro') NR2 seed 1 again with the UNCHANGED frozen trainer (reproducibility gate, section 4).
% Section 4 is a HARD STOP and the recipe proof: mode 'fix' refuses to start unless mode 'repro' ran
% through this file and reproduced the stored NR2 seed 1 bit for bit; mode 'repro' saves and reports
% the result either way and errors on a mismatch.
% Recipe = NR2's (stage_nr2.m:24-53, 296-315): env rs_env, seed = 25042 + 200 + s, 3000 episodes,
% scheme_name / seed_idx as stage_nr2.m:300-302, the trainer's own checkpoint selection on validation
% traces 80001-80010. After training, the result is asserted field by field against the stored NR2
% checkpoint of the same seed: network layers and learnable sizes, learning-curve and validation-
% curve lengths, output fields.
%   mode 'repro' : seed 1, frozen trainer -> Dataset/rs/ckpt/train_repro_seed_1.mat (needs the freeze); run FIRST
%   mode 'fix'   : seeds (default 1:10) -> Dataset/rs/ckpt/train_fix_seed_<s>.mat   (needs the freeze AND a
%                  bit-identical section 4 gate)
%   mode 'smoke' : seed 1 with the fix, 2 episodes, nothing saved, no freeze check
    cfg = rs_config(); [env, o] = rs_env(cfg); addpath(cfg.d);
    if nargin < 2, seeds = cfg.seeds; end
    if strcmp(mode, 'smoke'), n_ep = 2; seeds = 1; else, n_ep = cfg.ep_deep; rs_require_freeze(cfg); end
    assert(any(strcmp(mode, {'fix', 'repro', 'smoke'})), 'RS:mode', 'unknown mode %s', mode);
    if strcmp(mode, 'repro'), seeds = 1; end
    cdir = fullfile(cfg.out, 'ckpt'); if ~exist(cdir, 'dir'), mkdir(cdir); end
    if strcmp(mode, 'fix'), section4_passed(cdir); end   % section 4 hard stop
    for s = seeds
        e = env; e.scheme_name = 'Deep A2C v17 (non-oracle base)'; e.seed_idx = s;
        seed = cfg.base_seed + 200 + s;
        t0 = tic;
        if strcmp(mode, 'repro')
            [a2c, critic, lc, ent, abest, ~, bestEp, valc, trainInfo] = DeepA2C_Shared_v17(o.simTime, n_ep, seed, e);
        else
            [a2c, critic, lc, ent, abest, ~, bestEp, valc, trainInfo] = DeepA2C_Shared_v17_rsfix(o.simTime, n_ep, seed, e);
        end
        el = toc(t0);
        late = 0; if isstruct(trainInfo) && isfield(trainInfo, 'late_credit_frac'), late = trainInfo.late_credit_frac; end
        out = struct('a2c', a2c, 'critic', critic, 'lc', lc, 'ent', ent, 'abest', abest, 'bestEp', bestEp, 'valc', valc, 'late_credit_frac', late);
        % ---- recipe check against the stored NR2 checkpoint of this seed ----
        S = load(fullfile(cfg.ck, 'nr2', sprintf('train_seed_%d.mat', s)));
        assert(isequal(sort(fieldnames(out)), sort(fieldnames(S.out))), 'RS:recipe', 'output fields differ');
        for net = {'a2c', 'critic', 'abest'}
            L1 = out.(net{1}).Learnables; L2 = S.out.(net{1}).Learnables;
            assert(isequal(L1.Layer, L2.Layer) && isequal(L1.Parameter, L2.Parameter), 'RS:recipe', '%s layers differ', net{1});
            for k = 1:height(L1), assert(isequal(size(L1.Value{k}), size(L2.Value{k})), 'RS:recipe', '%s size differs', net{1}); end
        end
        if ~strcmp(mode, 'smoke')
            assert(numel(out.lc) == numel(S.out.lc) && numel(out.valc) == numel(S.out.valc), 'RS:recipe', 'curve lengths differ');
        end
        fprintf('RS %s seed %d (seed %d): %d episodes in %.1f s; recipe check PASS\n', mode, s, seed, n_ep, el);
        if strcmp(mode, 'smoke'), continue; end
        if strcmp(mode, 'repro')
            same = bits_equal(out.a2c, S.out.a2c) && bits_equal(out.critic, S.out.critic) && bits_equal(out.abest, S.out.abest);
            fprintf('RS REPRODUCIBILITY GATE (section 4): frozen trainer, seed 1, bit-identical to stored NR2 seed 1 = %d\n', same);
            f = fullfile(cdir, 'train_repro_seed_1.mat'); repro_identical = same; save(f, 'out', 'el', 'repro_identical');
            fid = fopen(fullfile(cdir, 'RS_ckpt.sha256'), 'a'); fprintf(fid, '%s *train_repro_seed_1.mat\n', d_sha256(f)); fclose(fid);
            assert(same, 'RS:gate4', ['SECTION 4 GATE FAILED: the rebuilt recipe with the unchanged trainer does not reproduce ' ...
                'the stored NR2 seed 1 bit for bit. STOP: NR2-fix is not trained; report the mismatch.']);
            continue
        else
            f = fullfile(cdir, sprintf('train_fix_seed_%d.mat', s)); save(f, 'out', 'el');
        end
        fid = fopen(fullfile(cdir, 'RS_ckpt.sha256'), 'a'); [~, nm, ex] = fileparts(f);
        fprintf(fid, '%s *%s\n', d_sha256(f), [nm ex]); fclose(fid);   % rs_gates 'ckpt'
    end
end

function section4_passed(cdir)
% The section 4 gate must have run through rs_train('repro') and been bit-identical; the saved result
% is re-checked against the stored NR2 seed 1 here, so a stale or edited file cannot pass.
    f = fullfile(cdir, 'train_repro_seed_1.mat');
    assert(exist(f, 'file') == 2, 'RS:gate4', 'SECTION 4 HARD STOP: run rs_train(''repro'') first (%s missing)', f);
    R = load(f); cfg = rs_config(); S = load(fullfile(cfg.ck, 'nr2', 'train_seed_1.mat'));
    ok = R.repro_identical && bits_equal(R.out.a2c, S.out.a2c) && bits_equal(R.out.critic, S.out.critic) && bits_equal(R.out.abest, S.out.abest);
    assert(ok, 'RS:gate4', 'SECTION 4 HARD STOP: NR2 seed 1 was not reproduced bit for bit; NR2-fix is not trained');
    fprintf('RS section 4 gate: PASSED (NR2 seed 1 reproduced bit for bit); NR2-fix training may start\n');
end

function y = bits_equal(n1, n2)
    L1 = n1.Learnables; L2 = n2.Learnables; y = true;
    for k = 1:height(L1)
        v1 = extractdata(L1.Value{k}); v2 = extractdata(L2.Value{k});
        y = y && isequal(class(v1), class(v2)) && isequal(typecast(v1(:), 'uint32'), typecast(v2(:), 'uint32'));
    end
end
