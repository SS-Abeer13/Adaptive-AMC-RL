# Reproducibility facts (B5, B6) — review response, 28 Nov 2026

Static reading of the code and of stored files; no runs. Paths are relative to `Optimized/` unless they start with `paper/`.

## B5.1 The 19 observable features (state tier O)

The supervised learners use the first 19 rows of the same state vector as the RL policy:

> `v17x/evalPolicy_presub.m:310-312`: `s_now = stateFeat_v17(env.state_tier, ref, dRef, obs_SINR(t, :), dS, off, slope4, nk, H, speeds(t, :), burstObsM(t, :), delays, R_emas, ctx, featExtra_v17(env, X));`
> `v17x/evalPolicy_presub.m:492-493` (and `:501-502` for the ACK learners): `obs19 = zeros(1, 19); obs19(1:min(19, numel(obs_ii))) = obs_ii(1:min(19, numel(obs_ii)));`

The stored M1 environment has `state_tier = 'O'`, `feat_extra = {'slack', 'harqx'}`, `sched_list = {'pf','rr','eq'}`, `scheduler = 'pf'` (read from `v17/Dataset/results_v17_M1_dl_rtt8.mat`, `results.env`).

Tier O drops true speed, the true burst flag and the true feedback delay:

> `v17/stateFeat_v17.m:15-20`: `% Tier O (observable Tier-B): drops the simulator-only features (true speed, ground-truth burst flag, true feedback delay).` ... `extra = [slope4 / 5; nk; double(H.pend); H.nret / 3; r_norm];` ... `S = single([base; extra; xtra; ctx]);`

| # | Feature | Normalisation | Source |
|---|---|---|---|
| 1 | reference CQI `ref` (OLLA-corrected, from reported SINR) | /15 | `v17/stateFeat_v17.m:6` |
| 2 | change of reference CQI `dRef`, clipped to [min_delta, max_delta] | /5 | `:7`; `v17x/evalPolicy_presub.m:304` |
| 3 | reported (delayed, noisy) SINR `obs` | /30 | `:8` |
| 4 | 1-TTI change of reported SINR `dS` | /5 | `:9`; `evalPolicy_presub.m:305` |
| 5 | OLLA offset `off` | /5 | `:10` |
| 6 | 4-TTI slope of reported SINR `slope4` | /5 | `:19`; `evalPolicy_presub.m:306-307` |
| 7 | NACK average `nk` (EMA of per-user NACK events) | — | `:19` |
| 8 | HARQ pending flag `H.pend` | 0/1 | `:19` |
| 9 | retransmission count `H.nret` | /3 | `:19` |
| 10 | PF rate average, normalised by the cell maximum `r_norm` | /max | `:17-19` |
| 11 | deadline slack `min(sl, Dm)/Dm` | /deadline | `v17/featExtra_v17.m:24-27` |
| 12 | packet-present flag `has` | 0/1 | `featExtra_v17.m:28` |
| 13 | remaining-bits fraction `rf` | /pkt_bits | `featExtra_v17.m:29`; `v17/slackOf_v17.m:8` |
| 14 | busy-HARQ-process fraction | /nproc | `featExtra_v17.m:33,56` |
| 15 | retransmission-ready flag | 0/1 | `featExtra_v17.m:34,57` |
| 16 | in-flight bits / packet size | /pkt_bits | `featExtra_v17.m:35-46,58` |
| 17-19 | scheduler one-hot (pf, rr, eq) | 0/1 | `v17x/evalPolicy_presub.m:130-131`; `v5/schedContext_v5.m:12-16` |

Count: 5 base (`stateFeat_v17.m:6-10`) + 5 tier-O extra (`:19`) + 3 (`slack`) + 3 (`harqx`) (`v17/nExtra_v17.m:8-9`) + 3 context rows = 19. Features 17-19 are constant under PF evaluation (`[1 0 0]`), so 16 rows carry information. The supervised learners use the current frame only. The RL actor stacks three frames (57 inputs).

## B5.2 Useful bits in the supervised decision

**ACK-trained learners (GBT-res-ACK, GBT-full-ACK), the paper's main comparator:**

> `v17x/evalPolicy_presub.m:952-953`: `cand_cqi = max(minC, min(maxC, ref_u + cand_offsets)); cand_mcs = max(0, min(14, cand_cqi - 1));`
> `v17x/evalPolicy_presub.m:962-965`: `tb = tbsFromMCSandRB_v17(mc, n_rb); ub = min(tb, bits_rem); p_hat = gbt_predict_prob_val(model, [obs19, mc]); q = p_hat * ub;`
> `v17x/evalPolicy_presub.m:503-504`: `rem_bits_ii = max(0, Q.tx_rem(ii));` ... `gbt_ack_predict_best_mcs(policy, obs19, ref(ii), minC, maxC, lower(ptype), rem_bits_ii, env.total_RB);`

So q(MCS) = p̂(ACK | obs19, MCS) × min(TBS(MCS, total RBs), remaining bits of the head-of-line packet). The argmax is over distinct MCS values, with ties broken towards the lower MCS (`:956-970`, strict `q > max_q + 1e-12` on an ascending list).

- Candidate offsets: −3…−1 for `gbt_res_ack` and −4…+2 for `gbt_full_ack` (`:946-950`).
- The TBS uses all `env.total_RB`, as the scheduler gives the whole band to one user per TTI.

**`gbt_predict_best_mcs` (simulator-label learners GBT-res, GBT-full, R1).** This function contains no useful-bits term. It scores each candidate offset with a regressor whose label already contains it.

> `v17x/evalPolicy_presub.m:889-893`: `off = cand_offsets(idx); cq = max(minC, min(maxC, ref_u + off)); mc = max(0, min(14, cq - 1)); q_pred = model_predict(gbt_models{idx}, obs19);`
> `v17x/evalPolicy_presub.m:907-917`: candidates that map to the same MCS are averaged; argmax over ascending MCS, strict `>` with 1e-12.

The label is defined in the HR1 instrumented evaluator:

> `v17/headroom/evalPolicy_v17_hr.m:10`: `candidate MCS and candidate p_success(a) = 1 - estimateBLER_v17(SINR_true(t,u), mcs(a)).`

The useful-bits factor is the same `min(TBS, remaining bits)` as in transmission:

> `v17/harqTransmit_v17.m:47-50`: `tbs = tbsFromMCSandRB_v17(mcs, rb(i)); if Q.on && isfield(Q, 'tx_rem') useful_bits = min(tbs, max(0, Q.tx_rem(i)));`

The label logs `ubits_act` and `p_success_actual` (`evalPolicy_v17_hr.m:247`).

## B5.3 MCS clipping at the table edges

`minC = env.min_CQI = 1`, `maxC = env.max_CQI = 15` (`v17/defaultEnv_v17.m:74-75`; `v17x/evalPolicy_presub.m:23`). Every controller clips its CQI to [1, 15] before transmission, and the transmitted MCS is clipped to [0, 14]:

> `v17/harqTransmit_v17.m:44` (new transmission, all controllers): `mcs = max(0, min(14, sent(i) - 1));`
> `v17/harqTransmit_v17.m:31` (retransmission): reuses the stored MCS (`mcs = H.proc_mcs(i, p);`), so no re-clipping.

| Controller | Clipping line (`v17x/evalPolicy_presub.m` unless stated) |
|---|---|
| Baseline / OLLA / warm OLLA / OLLA tuned | `cqiAll = ref` (`:365`); `ref` is clipped in `v17/baseCQI_v17.m:10`: `cqi = max(env.min_CQI, min(env.max_CQI, q));` |
| Multi-OLLA | `baseCQI_v17` (`:370`); offsets clipped to ±olla_off_lim (`v17/MultiOLLA_v17.m:35-36`) |
| Fixed | `:372` `cqiAll = max(minC, min(maxC, ref + env.fixed_offset));` |
| Fixed (online) | `:385` |
| FixedPU (class) | `:388` |
| RL residual (A2C) | `:402` `cqiAll = max(minC, min(maxC, preclip));` (training: same clip in `v17/DeepA2C_Shared_v17.m`) |
| PPO / offset A2C / ensemble / GRU | `:410`, `:417`, `:425`, `:431-433`, `:440` |
| Bandit / context table / combined table | `:442`, `:444`, `:456` |
| Target-class OLLA / target bandit / random | `:472` and target path |
| GBT-res / GBT-full | `:890-891` (per candidate) |
| GBT-res-ACK / GBT-full-ACK | `:952-953` (per candidate) |
| Designed rule / calibrated rule | `:510`, `:520`, `:534` |

Consequence: at the table edges several candidate offsets can map to the same MCS. The supervised learners merge them (`:900-905`, `:954`). The RL residual's actions become equivalent there; R6 logged a clipped share of 0.003 % (`Dataset/presub/r6/r6_actions.csv`, `clip_share`).

## B5.4 Pairing of block-error draws across controllers

- **Common random numbers per trace.** One uniform per (TTI, user):
  > `v17x/stage_nr2.m:173`: `rng(o.crn_seed_base + j); U = rand(o.simTime, env_M1.N);`
- **Every controller's evaluation passes row t of the same U to the transmit function:**
  > `v17x/evalPolicy_presub.m:629-630`: `if isempty(U), uRow = []; else, uRow = U(t, :); end` / `[H, Q, bl1, isRetxTx] = harqTransmit_v17(sent, SINR_true(t, :), rb, H, Q, env, t, uRow);`
  > `v17x/evalPolicy_presub.m:770-773` (Multi-OLLA path): same `uRow`, passed to `MultiOLLA_v17`.
- **The draw is used for whatever that user transmits in that TTI:**
  > `v17/harqTransmit_v17.m:14-18`: `if nargin < 8 || isempty(u) ui = rand(1, numel(idx)); else ui = u(idx); end`
  > `v17/harqTransmit_v17.m:33-34` (retransmission): `bl = estimateBLER_v17(effS, mcs); ok = (ui(k) > bl);`
  > `v17/harqTransmit_v17.m:45,54` (new transmission): `bl = estimateBLER_v17(Strue_row(i), mcs);` ... `ok = (ui(k) > bl);`

**What this pairs.** The pairing is per (trace, TTI, user) slot, not per packet or per transmission. Two controllers that schedule the same user in the same TTI share the draw, even if one sends a new transmission and the other a retransmission. A user scheduled by only one controller consumes a draw the other never uses. Once schedules or HARQ states differ, the paired draws apply to different decisions. The CRN then removes channel, traffic and TTI-level noise common to both controllers, but not the transmission-level noise.

- Channel and traffic are identical across controllers (`generateChannel_v17`, `cqiFeedback_v17` at `v17x/stage_nr2.m:170-171`, seeded by trace).
- Training does not use U: `v17/DeepA2C_Shared_v17.m:416` passes `[]`, so `ui = rand(...)`.

## B6 Fixed's share of the original policy's gain over cold OLLA (Table VIII)

Table VIII (`paper/manuscript/sec_appendix.tex:32-49`, "Original RL policy against the original comparators") gives on-time ratios from `paper/manuscript/numbers.tex`:

- original RL policy (M1, primary): `\NMonePctPrim` = 61.26 %
- Fixed: `\NMonePctFixed` = 60.14 %
- OLLA (cold): `\NMonePctOLLA` = 54.72 %

Fixed share of the gain over cold OLLA = (60.14 − 54.72) / (61.26 − 54.72) = 5.42 / 6.54 = **82.9 %** (expected about 83 %: **confirmed**).

Cross-check with the table's relative margins (`\NMonePrimOLLAMar` = +11.96 %, `\NMonePrimFixedMar` = +1.87 %): (1.1196 / 1.0187 − 1) / 0.1196 = **82.8 %**. Same result within rounding.

## Plan item D1: do the exploration logs support fitted-Q iteration?

**No.** The stored logs contain neither the next state nor a per-decision reward. They also lack the TTI index and the user index that would be needed to rebuild transitions.

| Log | Stored fields (h5py read) | Saved at |
|---|---|---|
| R1b, `Dataset/ckpt/r1b_ack/calib_log_r1b.mat` | `X_feat` (19 × 56 771, float32), `mcs_taken`, `ack1`, `explored`, `trace_id`, `n_total` | `v17x/stage_r1b_ack.m:145`: `save(calib_mat, 'X_feat', 'mcs_taken', 'ack1', 'trace_id', 'explored', 'n_total', '-v7.3');` |
| R1c, `Dataset/ckpt/r1c/calib_log_{m1_2..4, g2_1..4, g3_1..4}.mat` | same six fields (for example `calib_log_m1_2.mat`: `X_feat` 19 × 56 728) | `v17x/stage_r1c.m:255`: same `save(...)` |
| R6b re-log, `Dataset/ckpt/r6b/r6b_calib_log.mat` | `X_feat` (19 × 56 771), `Y` (7 × 56 771, candidate labels), `trace_id`, `n_total` | `v17x/stage_r6_fullaction.m:375`: `save(calib_mat, 'X_feat', 'Y', 'trace_id', 'n_total', '-v7.3');` |

The evaluator's in-memory buffer was richer, but it was not saved:

> `v17x/stage_r1b_ack.m:117`: `log_data = inf.r1b_log; % [trace_id, t, u, obs1..19, off_taken, tx_mcs, ack1, ubits_taken, c_mcs(7), c_ubits(7), explored]` (41 columns, `v17x/evalPolicy_presub.m:179`)

With `t`, `u` and `ubits_taken`, a per-decision reward (`ack1 × ubits_taken`) and the next state (the next row with the same `trace_id` and `u`) could be built. The stored files keep only `trace_id`, the 19 features, the MCS and the ACK.

**What D1 needs:** a re-log of the calibration traces with the full 41-column buffer plus the next-state features. The logging policy is deterministic given its streams (`rng(3050000 + j)`); `log_explore_r6b` already reproduces the R1b log row for row, per `evalPolicy_presub.m:174-176`. So this is possible with an exactness check against the stored rows, on calibration traces only.
