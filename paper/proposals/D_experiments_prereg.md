# Amendment 15: same-data planning test (D1), cost of late decisions (D2), scheduled-user scoring (D3)

Status: DRAFT r2 (author points of 29 Nov settled), to be frozen (hashed in `FREEZE.sha256`, together with the code it names) **before any validation or evaluation trace of this stage is run**, and deposited with a public timestamp (Zenodo, OSF or a public GitHub release) before the first run.
Author: SS-Abeer13. Date: 29 Nov 2026.

## 1. Purpose

The supervised one-step learner (L0) beat residual A2C. That result alone cannot say whether the gain came from the **learning target** (one-step outcome vs long-term return), from **planning**, or from the **training procedure** (offline fit on logs vs online actor-critic). D1 isolates planning: two learners are trained on **the same logs, with the same inputs, the same action set and the same model class**. Only the target differs.

D2 turns the measured decision times into an on-time cost. D3 times an exact way of scoring only the users who can win the scheduler.

Nothing frozen is retrained, refitted, re-tuned or reinterpreted.

## 2. Frozen objects (loaded by hash; any mismatch stops the stage)

| Object | Role |
|---|---|
| GBT-res-ACK fits 1–4, GBT-full-ACK fits 1–4 (R1b/R1c) | L0, restricted and full |
| NR2 residual A2C, seeds 1–10 | RL, restricted |
| R6a RL-full, seeds 1–10 | RL, full |
| Context-joint-500 (combined table, G6) | rule reference |
| Fixed offset (−2) | D2 fallback |

The SHA-256 of every object is listed in `D_objects.sha256`, committed with this amendment.

## 3. Training data (D1)

- **Logs:** the exploration re-logs `d1/logs/d1_log_<name>.mat` of the main scenario: draw 1 = `r1b`, draws 2–4 = `m1_2`, `m1_3`, `m1_4`. They reproduce the stored R1b/R1c logs exactly in `X_feat`, `mcs_taken`, `ack1` and `trace_id` (prep P1). Draw *k* is exactly the data on which L0 fit *k* was trained.
- **Reward per decision:** R = `reward` + `r_retx_disc`. This is everything the RL trainer credits between this decision and the same user's next decision, discounted as in its return chain: γ = 0.95, on-time bonus 1, miss penalty 1, shaping 0.5, deviation penalty 0.02. Credits that arrive after the trace ends are excluded, as in the trainer's truncated episodes (`r_fb_after_end` is kept for reporting only). The trainer never defers a credit inside an episode (`late_credit_frac` = 0 for all NR2 seeds).
- **Next state:** `X_next` with its discount `disc_next` (γ to the power of the TTIs to the same user's next decision). The user's last decision in a trace is bootstrapped, as in the trainer, from that user's features at the end of the trace (`X_end`, with discount γ to the power of the TTIs to the end). The re-log adds `X_end`; the log gate still requires exact reproduction of the stored columns.

## 4. Learners (D1)

All three use gradient-boosted trees (scikit-learn `HistGradientBoosting*`, fixed `random_state`). Their inputs are the 19 features, the candidate offset δ, its MCS, and its payload min{TBS(MCS, N_RB), B}. The payload is computed by the same function as L0's.

| Learner | Target | Isolates |
|---|---|---|
| **L0** (frozen) | p̂(ACK) × useful bits | reference |
| **L1** one-step value | R (discount 0) | the target, against L0 |
| **L2** fitted-Q iteration | y = R + disc_next · max over a′ of Q(x′, a′), with x′ = `X_next`, or `X_end` for the last decision; starting from Q = 0, for K iterations | planning, against L1 |

- **Actions at decision time:** argmax over the action set, restricted (base ± 1) as primary and full (−4…+2) as secondary. Candidates that map to the same MCS are merged and represented by the smallest |δ| (ties: the lower offset); ties in value go to the lower MCS (as for L0). The max over a′ in L2 uses the same action set and the same merging.
- **Tuning (after the freeze, by this rule, on validation traces only):**
  - **Grid:** `max_leaf_nodes` ∈ {15, 31}; `max_iter` ∈ {100, 300}; learning rate 0.05 and `min_samples_leaf` 40 fixed, as in L0; other settings default. For L2, also K ∈ {5, 10, 20}. L0's own setting (300 trees, 31 leaves) is therefore in the grid.
  - **Validation traces:** 80001–80010 with CRN 81001–81010, the traces the RL trainer used for checkpoint selection. As trace and CRN seeds they are disjoint from every calibration and evaluation trace and CRN range. Seeds 80001 and 81001 also served as decision-draw seeds in earlier evaluations (77000 family); that stream samples decisions, not channels, and is not used here.
  - **Selection:** the highest mean on-time ratio over the four draws, separately for L1 and L2 and for each action set. A setting within 0.1 pp of the best is preferred if it is simpler, in this order: fewer trees, fewer leaves, smaller K.
  - The selected settings are written to `Dataset/d/tuning.csv` and committed **before** the evaluation bank is generated.

## 5. Evaluation bank

- **Scenario:** the main scenario only, with NR2's environment checked field by field.
- **Traces:** 500, `rng(8000000 + j)`, j = 1…500. **CRN:** `rng(8100000 + j)`. **Decision draws:** `rng(8200000 + 100 j + s)`. **D2 latency stream:** `rng(8300000 + j)`.
- **Disjointness:** asserted in code (`d/d_assert_seeds.m`) against every range used so far, including the FT bank (up to 7,250,099), all calibration, validation and evaluation ranges, and the R1c and FT decision-draw ranges. The asserted list is printed in the report.
- **Evaluator:** frozen `evalPolicy_presub.m`, unchanged, with an added learner interface for L1/L2 that is checked by the REPRO gate (§9).
- **Schemes:** L0, L1, L2 (four draws each) for both action sets; NR2 and RL-full (10 seeds each); the combined table.

## 6. D1 comparisons and decision rules

**Difference:** d_j = on-time(L2) − on-time(L1) on trace j, in percentage points (pp), paired per trace, per draw. **Equivalence margin:** ±0.5 pp, fixed here.

**Verdict per draw (in this order):**
1. **EQUIVALENT:** the 90 % trace-level t-interval of the mean difference lies inside [−0.5, +0.5] pp (two one-sided tests at 5 %). The sign is reported.
2. **HELPS:** Holm-adjusted two-sided Wilcoxon p < 0.05 (family of 4), **and** the 95 % trace bootstrap interval (10,000 replicates) above 0.
3. **HURTS:** the same, with the interval below 0.
4. **INCONCLUSIVE:** otherwise.

**Family verdict (primary, D1-P):** all four draws give the same verdict → that verdict; otherwise **draw-dependent**.

| ID | Comparison | Family (Holm) | Status |
|---|---|---|---|
| D1-P | L2 vs L1, restricted, draws 1–4 | 4 | **primary** |
| D1-S1 | L2 vs NR2, restricted (FT symmetric rule, hierarchical bootstrap over seeds and traces) | 4 | secondary |
| D1-S2 | L1 vs L0, restricted (rule of §6) | 4 | secondary |
| D1-S3 | L2 vs L1, full actions (rule of §6) | 4 | secondary |
| D1-S4 | L2 vs RL-full, full actions (FT symmetric rule) | 4 | secondary |

## 7. Wording rows (selected by the D1-P verdict; the text may not go beyond them)

| Verdict | Wording |
|---|---|
| EQUIVALENT | "Trained on the same logs with the same inputs, a learner that plans with RL's discount was equivalent to its one-step twin within ±0.5 percentage points for every training draw. On these data, planning added nothing measurable." |
| HELPS | "Trained on the same logs with the same inputs, a learner that plans with RL's discount beat its one-step twin for every training draw. On these data, planning adds value, so RL's deficit lies in how it learns, not in planning itself." |
| HURTS | "Trained on the same logs with the same inputs, a learner that plans with RL's discount lost to its one-step twin for every training draw." |
| INCONCLUSIVE (all four) | "The planning learner and its one-step twin did not differ significantly, and their difference could not be bounded within ±0.5 percentage points." |
| draw-dependent | "Whether planning helped depended on the training draw; these data do not settle it." |

**Title rule:** the title "Is Reinforcement Learning Necessary for Link Adaptation?" may be used only under EQUIVALENT or HURTS. Otherwise the paper keeps "How Much Does Deep RL Add to Deadline-Aware Link Adaptation? A Comparator-Ladder Study".

## 8. D2 and D3 (descriptive, no tests)

**D3, run first.**
- **Controller:** the exact bounded variant. Users are scored in decreasing order of an upper bound on their PF metric, and scoring stops once no unscored user can win. It must give the same user and MCS as scoring every user in 100 % of timed TTIs (asserted; any mismatch stops D3).
- **Timing:** L0 restricted and full (ONNX Runtime), at N = 10, 50 and 100. N = 10 replays real scheduler states from calibration traces 60001–60020; N = 50 and 100 use the T-GBT generator with every user eligible, redrawn per TTI from a pool of 1,000 states (seed 60001 + N). Pinned libraries (NumPy 2.3.5, ONNX Runtime 1.27.0, scikit-learn 1.7.1), the A3c protocol, and three rounds of 30,000 TTIs, alternated with the all-users version. N = 50 and 100 use the T-GBT generator on calibration seeds.
- **Report:** median, p99, the shares within 1,000 µs and 500 µs, and the mean number of users scored.
- The simple variant (rank users by the base-rule MCS, then score the winner) matched the all-users choice in 95.0 % (restricted) and 91.2 % (full) of TTIs (prep P2). It is reported as a fact, not run.

**D2.**
- **Traces:** 1–200 of the evaluation bank.
- **Latency model:** in each TTI, one decision time is drawn from the scheme's pooled pinned samples at N = 10 (RL: B2 samples of NR2 A2C; L0 all-users: B2 samples; L0 bounded: D3 N = 10 samples), using the D2 latency stream. If the time exceeds the budget, every new transmission in that TTI uses the Fixed offset; retransmissions are unaffected.
- **Budgets:** 1,000 µs and 500 µs.
- **Schemes:** NR2 (10 seeds); L0 restricted and full (four draws each), with all-users scoring and with the bounded variant.
- **Report:** the on-time ratio with and without the latency model, and the fallback share.

## 9. Gates, compute and stop rules

- **REPRO gate (hard stop):** before any trace of this stage, traces 1–20 of the NR2 set reproduce the stored per-trace values exactly for L0 (eight fits), NR2 (10 seeds) and the combined table, through the evaluator with the L1/L2 interface.
- **Log gate:** the four main-scenario re-logs still reproduce the stored logs exactly (re-check at stage start).
- **Order:** freeze and public deposit → D3, alone on an idle machine → tuning on validation traces → commit `tuning.csv` → generate the evaluation bank → D1 and D2 evaluations, which may run in parallel workers.
- **No peeking:** no per-trace output of the evaluation bank is summarised, plotted or printed before all schemes have finished on all 500 traces.
- **Compute estimate (prep (e)):** about 1.3 s per RL or table evaluation and 4.9 s per tree-learner evaluation. D1 ≈ 20 h (500 traces); D2 ≈ 10 h (200 traces); tuning ≈ 3 h of evaluation plus the fits. With D1 and D2 in parallel, about 1 day of wall time. The 1.5× rule applies to these figures.
- **Rule R6:** one retry, then halt.

## 10. Disclosures and deviations recorded with this amendment

1. **Reward attribution:** the re-log reproduces the trainer's attribution (prep (a)). Rewards on retransmission entries are included through `r_retx_disc`; the trainer's deviation penalty on retransmission entries has no counterpart under the logging policy and is 0. L1 and L2 share the same R, so D1-P compares targets on identical rewards.
2. **R6b withdrawn:** the stored logs' useful-bits columns (`ubits_taken`, `c_ubits`) were computed after the transmission had consumed the bits, and R6b's labels used them (`stage_r6_fullaction.m:357`). R6b's inconclusive verdict is withdrawn from interpretation and stays on the record. R1b/R1c (ACK-only labels) and the deployed learners are not affected.
3. **G3 logging default:** the exploration logs use base CQI − 2 as the default action in every cell, including G3, whose base offset is −3 (`pol.base_offset` is not read by the logger). D1 uses the main scenario, where the base is −2, and is not affected. The G3 fits are disclosed in the supplement.
4. **Decision-draw seed overlap (pre-existing, not used by D):** G10's calibration decision draws (1,061,000–1,081,099) overlap NR2's evaluation decision draws (1,020,000–1,071,099). Both streams sample decisions, on different traces. Disclosed in the supplement.
5. **Timing machine state:** B2 showed round-to-round median variation of up to 28 % on the same machine. D2's costs hold for the measured distribution only.

## 11. Multiplicity

- D adds one case (`D`) to the ledger.
- D1-P adds 4 tests to the project-wide Bonferroni pool; D1-S1 to S4 add 16. D2 and D3 add none.
- The ledger and `multiplicity.md` are updated in the same commit as the results.
