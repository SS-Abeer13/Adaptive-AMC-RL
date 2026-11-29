# Facts for Amendment 15 (D-experiments prep), 29 Nov 2026

Read-only facts and prep results. No training of any frozen learner, no validation or evaluation trace. Every quote is file:line in the repository at commit time (`Optimized/v17/` = v17, `Optimized/v17x/` = v17x).

## Acceptance lines

| Check | Result |
|---|---|
| P1 re-log (final run, with B and trainer-episode attribution): `X_feat`, `mcs_taken`, `ack1`, `trace_id` equal the stored logs row for row | **PASS, 12/12 exact.** r1b 56,771; m1_2 56,728; m1_3 56,927; m1_4 57,024; g2_1–4 60,135 / 59,762 / 59,914 / 60,179; g3_1–4 49,174 / 49,108 / 49,641 / 48,927 rows |
| Log gate (§9): the four main-scenario re-logs reproduce the stored logs | **PASS** (the r1b and m1_2–4 rows above) |
| D3 (P2 decision): exact bounded variant B gives the all-users user and MCS | **PASS, 100 %.** Calibration traces 60001–60020: 3,038 TTIs (restricted) and 2,855 (full). Mean users scored 1.08 / 1.20, against 1.77 / 1.64 eligible new transmissions |
| D3 dump and Python harness: the Python bounded and all-users decisions agree with each other and with MATLAB's recorded choice | **PASS** on all smoke states |
| REPRO gate (§9) through `d/evalPolicy_d.m`: traces 1–20 of the NR2 set, exact, for L0 ×8, NR2 ×10 and Context-joint-500 | **PASS, 380/380 exact** (traces 1–20 × 19 schemes), 1,059 s |
| Seed gate (§5): D bank, CRN, decision draws and latency stream disjoint from every range in use | **PASS** (list in (d)) |
| Objects gate (§2): `D_objects.sha256`, 41 objects | **PASS** (41 verified) |
| Freeze guard | Refuses tuning, evaluation and D2 until the amendment and code are in `FREEZE.sha256` (as intended) |
| Smoke tests | L1/L2 train (draw 1, 2 trees, K = 2) and decide on calibration traces 600001–600002; D2 runs; D3 timing runs in the pinned environment. Numbers are not reported. |

Variant V (rank users by the base-rule MCS, then score the winner) is recorded as a fact only: same user and MCS in 95.0 % (restricted) and 91.2 % (full) of TTIs on the same traces.

## (a) RL reward and discount

- **Discount:** `env.gamma = 0.95; % Discount factor` (v17/defaultEnv_v17.m:81), read as `gamma = env.gamma;` (v17/DeepA2C_Shared_v17.m:34).
- **Reward kind and constants:**
  - `'reward_kind', 'ontime_shaped', 'shape_c', 0.5` (v17/v17_setup.m:27);
  - `env.ontime_bonus = 1.0` and `env.miss_pen = 1.0` (v17/defaultEnv_v17.m:151–152);
  - `'resid_pen', 0.02` (v17/v17_setup.m:18).
  - The stored NR2 environment has these values (checked field by field in `d/d_env.m`).
- **Per decision, RTT path** (v17/DeepA2C_Shared_v17.m):
  1. **At transmission:** `rI = rI - env.resid_pen * abs(delta(selIdx));` (:482–484).
  2. **At HARQ feedback, credited by the decision's id:**
     - completed packet → `r_del = env.ontime_bonus;` (:248–250);
     - on ACK → `r_del = r_del + shape_c * (rf_pre - gamma * rf_post);` with `rf_pre = max(0, Q.rem(ui) + tb_bits) / env.pkt_bits` and `rf_post = max(0, Q.rem(ui)) / env.pkt_bits` (:255–258);
     - added to the decision's buffer entry, or to `pendR` if that entry was already flushed (:261–266).
  3. **At a deadline miss:** `bufR(lastIdx(i)) - env.miss_pen`, or `pendR` if the user has no live entry (:290–299). `pendR` is added to the user's next entry: `rI = rI + pendR(selIdx);` (:499).
  - Decision ids are given only to first transmissions: `if ~retxReady(i), dec_counter = dec_counter + 1; ...` (:408–414).
- **Returns:** `G_j = r_j + gamma * G_{next scheduled j of same user}`, a semi-MDP over the scheduled entries of each user. Retransmission entries stay in the chain but are masked out of the policy gradient (:116–125).
- **How often a credit is deferred via `pendR`:**
  - **During an episode, never, by construction.** An episode has `simTime = 200` TTIs (v17/v17_setup.m:13) and `W = 0` (`train_warm_ttis`; :165). PF serves at most one user per TTI. The flush rule is `flushAt = n_step * N * 2;` = 200 (:127), and it is checked before the TTI's entries are added. So the buffer cannot reach 200 entries inside an episode, and no credit finds its entry flushed. The trainer's own counter agrees: `late_credit_frac` = 0 for all 10 NR2 seeds (`Dataset/ckpt/nr2/train_seed_*.mat`, field `out.late_credit_frac`).
  - **On the 12 re-logs:** 0 of 215,987 misses go to `pendR`. Every miss has an earlier entry of its user, since entries are recorded from t = 1, as the trainer buffers them.
  - **Credits after the episode end:** the trainer never sees these, because the episode is truncated at T and bootstrapped from the post-episode state (:610–611). The evaluator's drain delivers them, so the re-log excludes them from `reward` and keeps them in `r_fb_after_end`. Over the 12 logs: 32,210 of 558,994 feedback credits. In the four main logs: 9,937, touching 7,721 decisions.
- **Re-log reward** (`d1/run_d1_relog.m:per_trace`): the trainer's attribution to the decision's own entry is `reward = r_dev + r_fb + misses charged to that entry`.
  - Rewards of retransmission entries before the user's next decision are kept in `r_retx_disc` (Σ γ^k r_k), with `n_retx_entries`.
  - The trainer's `resid_pen` on retransmission entries (an action it ignores) has no counterpart under the logging policy and is set to 0.

## (b) Exploration rule and calibration seeds (R1b / R1c)

- **Rule** (v17x/evalPolicy_presub.m:580–595): for each scheduled first transmission, `u_eps = rand(policy.s_exp)` and `u_off = rand(policy.s_exp)`.
  - If `u_eps < 0.5`: `off_taken = -2`.
  - Otherwise: `off_taken = cand_7(min(7, floor(u_off * 7) + 1))` with `cand_7 = -4:2`.
  - So ε = 0.5, uniform over 7 offsets.
- **Default action in every cell:** `cqiAll = max(minC, min(maxC, ref - 2));` (:510) and `off_taken = -2` (:586). `pol.base_offset` is set by the callers but never read by the evaluator, so G3 (base −3) also logs with default −2.
- **Seeds:**
  - **R1b** (main scenario, draw 1): traces `600000 + j`, CRN `610000 + j`, exploration `RandStream('twister', 'Seed', 3050000 + j)`, j = 1…500 (v17x/stage_r1b_ack.m:80–82, 94–106). These are the G6 calibration traces (v17x/stage_g6a.m:26–27).
  - **R1c M1 draws 2–4:** bases (620000, 630000, 3060000), (640000, 650000, 3070000), (660000, 670000, 3080000) (v17x/stage_r1c.m:69–73).
  - **R1c G2 draws 1–4:** 4100000 / 4200000 / 4300000 + 1000(k − 1).
  - **R1c G3 draws 1–4:** 4400000 / 4500000 / 4600000 + 1000(k − 1) (v17x/stage_r1c.m:89–103).

## (c) Validation traces (hyper-parameter fixing)

- `rng(80000 + j)` traces and `rng(81000 + j)` CRN, `meta.trace_id = 70000 + j`, j = 1…n_val (v17/DeepA2C_Shared_v17.m:1116–1129).
- `n_val = 10` and `val_every = 50` in the stored NR2 environment (`env.a2c`); the default is `n_val = hpget(hp, 'n_val', 10)` (:54). These are the traces the RL trainer used for checkpoint selection.
- **As trace or CRN seeds** they are disjoint from every calibration and evaluation trace/CRN range and from the D bank (asserted in `d/d_assert_seeds.m`).
- **Exact collision (finding):** seeds **80001** and **81001** are also *decision-draw* seeds of earlier evaluations.
  - 80001 = 77000 + 100·29 + 101 and 81001 = 77000 + 100·39 + 101: offset 10·10 + 1 on evaluation traces 29 and 39 of the 77000 family (M1/G2/G3; eot/eval_set_eot.m).
  - That stream samples decisions, not channels. The draft's "disjoint from every calibration and evaluation range" holds for trace and CRN seeds only.
- **Pre-existing, unrelated to D:** G10's calibration decision draws `rng(61000 + 100*traces(j).meta.trace_id + c)` with `trace_id = 10000 + j` (v17x/stage_g10.m:53, 173) span 1,061,000–1,081,099. They overlap NR2's evaluation decision draws (1,020,000 + 100j + x, up to 1,071,091).

## (d) Seed scan

- **Method:** every `rng(...)`, `seed`, `_base =` and `RandStream` constant in 739 code files under `Optimized/` (excluding `Dataset/`, `release/` and the pinned venv), plus `paper/proposals/*.md`.
- **Result:**
  - No file mentions 8,000,000–8,300,500.
  - The highest simulator seed in use is the FT decision draws, 7,200,000 + 100j + s, up to **7,250,099** (v17x/ft/eval_ft_pass.m:177–236; v17x/ft/check_disjointness_ft.py:5–7).
  - The 20,261,104+ constants are NumPy bootstrap seeds in the statistics scripts only (v17x/eot/analysis/*.py).
- **8,000,001–8,300,500 is unused.** The asserted list (`d/d_assert_seeds.m`, printed at stage start) also covers the D bank's own ranges:

| Range | From | To | Source |
|---|---|---|---|
| G6/R1b calibration traces / CRN | 600,001 | 610,500 | stage_g6a.m:26–27 |
| R1b exploration | 3,050,001 | 3,050,500 | stage_r1b_ack.m:82 |
| R1c M1 draws 2–4 traces / CRN | 620,001 | 670,500 | stage_r1c.m:69–73 |
| R1c M1 draws 2–4 exploration | 3,060,001 | 3,080,500 | stage_r1c.m:69–73 |
| R1c G2/G3 traces, CRN, exploration | 4,100,001 | 4,603,500 | stage_r1c.m:89–103 |
| v17 calibration traces / CRN / draws | 60,001 | 62,500 | calibrateCtx_v17.m:14–18 |
| G10 calibration traces / CRN | 901,001 | 912,500 | stage_g10.m:98, 103 |
| G10 feasibility draws | 61,001 | 61,020 | stage_g10.m:145 |
| G10 calibration decision draws | 1,061,000 | 1,081,099 | stage_g10.m:173 |
| Validation traces / CRN | 80,001 | 81,010 | DeepA2C_Shared_v17.m:1122, 1126 |
| M1–M4 evaluation traces / CRN | 500,001 | 580,500 | stage_r1b_ack.m:88–90 |
| M1/G2/G3 decision draws | 77,000 | 127,099 | eot/eval_set_eot.m |
| NR2 evaluation traces / CRN | 1,000,001 | 1,010,500 | eot/eval_set_eot.m:104–105 |
| NR2 decision draws | 1,020,000 | 1,071,099 | eot/eval_set_eot.m:142 |
| R6a decision draws | 2,340,000 | 2,390,099 | eot/eval_set_eot.m:216 |
| (NR-)G10 G2/G3 evaluation traces / CRN | 720,001 | 750,500 | stage_nr_g10.m:102, 106 |
| FT traces / CRN / decision draws | 7,000,001 | 7,250,099 | ft/eval_ft_pass.m:166–236 |
| **D bank traces** | **8,000,001** | **8,000,500** | §5 |
| **D bank CRN** | **8,100,001** | **8,100,500** | §5 |
| **D bank decision draws** | **8,200,101** | **8,250,099** | §5 |
| **D2 latency stream** | **8,300,001** | **8,300,500** | §5 |

## (e) Expected run time

- **Measured per scheme-trace evaluation** (this machine, MATLAB; the trace is 200 TTIs):
  - **REPRO gate** (this prep): 1,059 s for 20 traces × 19 schemes, i.e. 10 NR2 seeds, 1 table and 8 L0 fits. That is 53 s per trace. Its first ~5 min ran beside another MATLAB worker.
  - **B3, G3 run alone** (review28): 9,055 s for 100 traces × 26 schemes, i.e. 10 RL and 16 L0 fits. That is 90.6 s per trace (`Optimized/v17x/review28/raw/b3_G3_100.log`).
  - **FT preflight:** 1.59 s per evaluation averaged over 37 schemes (`Dataset/PREFLIGHT_ft.txt`).
- **Solved per type** from the first two: about **1.3 s** per RL or table evaluation and **4.9 s** per tree-learner evaluation (L0; L1/L2 assumed equal, since the same number of tree walks per candidate).
- **One evaluation of 8 schemes on 500 traces:**
  - all RL/table: about 1.4 h;
  - 4 RL/table + 4 tree learners: about 3.4 h;
  - all tree learners: about 5.4 h.
- **Amendment 15 as drafted:**
  - **D1** = 21 RL/table + 24 tree evaluations per trace ≈ 144 s, so **about 20 h** for 500 traces.
  - **D2** = 2 budgets × (10 NR2 + 16 L0 runs) per trace ≈ 181 s, so **about 25 h**.
  - **Tuning:**
    - **Evaluation:** (L1: 4 settings + L2: 12 settings) × 2 action sets × 4 draws × 10 traces at about 4.9 s each, so about 2.6 h.
    - **Fitting:** L1 4 × 4 = 16 and L2 12 × 2 × 4 = 96 FQI runs (up to K = 20 fits each); not timed.
  - The draft's §9 estimate (10 h + 2 h) is low by about 2–3×.
  - The 1.5× rule should use these figures.

## R6b check

- The useful-bits columns are computed *after* the transmission:
  - `harqTransmit_v17(sent, SINR_true(t, :), rb, H, Q, env, t, uRow);` (v17x/evalPolicy_presub.m:630) subtracts the transmitted bits: `useful_bits = min(tbs, max(0, Q.tx_rem(i)));` and `Q.tx_rem(i) = Q.tx_rem(i) - useful_bits;` (v17/harqTransmit_v17.m:49–50).
  - The log then reads `bits_rem = max(0, Q.tx_rem(u));` (evalPolicy_presub.m:639), `ubits_taken = min(tbsFromMCSandRB_v17(tx_mcs, rb(u)), bits_rem);` (:642) and `c_ubits(ka) = min(tb_a, bits_rem);` (:652).
- R6b's labels use them: `ubits_buf(...) = single(log_data(:, 34:40)); % c_ubits` (v17x/stage_r6_fullaction.m:348) and `Y = double(ubits_buf(1:n_total, :)) .* double(psucc_buf(1:n_total, :));` (:357).
- **Zero-valued labels over the whole R1b-length log** (`Dataset/ckpt/r6b/r6b_calib_log.mat`, 56,771 rows × 7 candidates):
  - **246,452 of 397,397** label entries are zero (**62.02 %**);
  - **34,462 rows** (**60.70 %**) have all seven labels zero.
- Computed before the transmission, as the deployed learner and the D1 re-log do it, no row of the r1b re-log has zero useful bits.

## Points for the author before the freeze

1. **The L0 setting is not in the drafted grid.** L0 (R1b/R1c) was fit with `learning_rate=0.05` and `min_samples_leaf=40` (v17x/train_r1b_ack.py:50–58). The draft fixes learning rate 0.1 with other settings at their defaults (min_samples_leaf 20). The grid in `d/d_config.m` follows the draft as written.
2. **L2 target and retransmission entries.** The draft's target is `reward + disc_next · max Q(x′, a′)`. Rewards charged to retransmission entries between two decisions (`r_retx_disc`) are not in it. `train_d.py` follows the draft; the column is in the logs if the target should include it.
3. **Last decision of a trace.** The trainer bootstraps it from the post-episode state; the draft treats it as terminal (no bootstrap).
4. **Merging when offsets share an MCS.** With δ as an input, merged candidates need one δ. The code takes the smallest |δ| (ties: the lower offset), in both `train_d.py` and `evalPolicy_d.m`.
5. **Validation seeds 80001 and 81001** also serve as earlier decision draws (see (c)).
6. **D3 inputs.** N = 10 replays real scheduler states (`d/d3_dump.m`, calibration traces 60001–60020). N = 50 and 100 use the T-GBT generator with every user eligible, redrawn per TTI from a 1,000-state pool (seed 60001 + N).
7. **D2 samples.**
   - RL: the pooled pinned B2 samples of NR2 A2C.
   - L0 all-users: the pooled pinned B2 samples (static T-GBT input).
   - L0 bounded: the D3 N = 10 samples.
