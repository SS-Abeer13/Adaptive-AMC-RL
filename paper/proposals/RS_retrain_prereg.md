# Amendment 16: residual A2C retrained with the corrected scheduled rate (RS)

Status: DRAFT r2 (prep points of 30 Nov settled), to be frozen (hashed in `FREEZE.sha256` with the code it names) and deposited publicly **together with Amendment 15**, before any training or evaluation of this stage. Amendment 15's frozen files are not changed.
Author: SS-Abeer13. Date: 30 Nov 2026.

## 1. Purpose

At RTT 8, the RL trainer computed the scheduled rate of a retransmission after the transmission, so it could read another HARQ process; the evaluator computes it before, from the retransmitted process (D-RS: trainer `DeepA2C_Shared_v17.m:429–435`; evaluator `evalPolicy_presub.m:601–610`). This touched the training of all 120 RTT 8 RL policies, including the headline residual A2C (NR2). The 0.29 % of affected TTIs measures how often it fired, not how much the trained policies changed. RS retrains the ten NR2 seeds with only that line corrected and tests whether the supervised learner's advantage survives (external review, 30 Nov, point 1).

## 2. Objects

| Object | Role |
|---|---|
| NR2 residual A2C, seeds 1–10 (frozen) | original RL |
| **NR2-fix, seeds 1–10 (new)** | corrected RL |
| GBT-res-ACK fits 1–4 (frozen, L0 restricted) | supervised comparator |
| Context-joint-500 (frozen) | rule reference |
| L2 restricted, four draws (Amendment 15, once tuned) | secondary comparator |

## 3. The corrected trainer

- `Optimized/v17x/rs/DeepA2C_Shared_v17_rsfix.m` is a copy of the frozen trainer in which the retransmission's scheduled rate is computed **before** `harqTransmit_v17`, from the retransmitted process, exactly as the evaluator does (`evalPolicy_presub.m:601–610`). No other line differs; the diff (`rs/rsfix.diff`, +18/−16) is committed with the freeze and asserted at stage start.
- **Recipe:** NR2's, unchanged: the environment and constants rebuilt exactly as `stage_nr2.m` builds them, seeds 1–10, the same training-trace and episode seeds (3,000 episodes), and the same checkpoint selection on validation traces 80001–80010. The NR2 checkpoints store no settings, so `rs_train.m` checks what they hold (output fields, layers, parameter sizes, learning-curve lengths); the gate of §4 proves the rest.
- **Fix check:** a replay of the corrected training environment on calibration traces 60001–60100 (the D-RS diagnostic) must find **0** affected TTIs.

## 4. Reproducibility gate (run first; hard stop)

Seed 1 is trained once more, through `rs_train.m`, with the **unchanged** frozen trainer. Training is deterministic by design (one `rng(seed, 'twister')`, serial training, validation that saves and restores the stream), and a 20-episode check gave bit-identical weights. The gate therefore requires the final weights to equal the stored NR2 seed 1 **bit for bit**. This proves that the rebuilt recipe is NR2's, and that any difference between NR2-fix and NR2 comes from the fix alone. If the gate fails, the stage **stops before NR2-fix is trained**, and the mismatch is reported.

## 5. Evaluation

- **Bank:** Amendment 15's evaluation bank (traces `rng(8000000 + j)`, CRN `rng(8100000 + j)`, decision draws `rng(8200000 + 100 j + s)`, j = 1…500), main scenario, frozen evaluator, RL acting greedily.
- NR2-fix is evaluated in the same stage as Amendment 15's schemes, by a separate driver (`rs/rs_eval.m`) that calls Amendment 15's frozen evaluator `d/evalPolicy_d.m`, the same path NR2 takes on the bank. No Amendment 15 file is edited.
- **REPRO gate:** as in Amendment 15 §9. In addition, NR2-fix seed 1 evaluated on traces 1–20 of the NR2 set must give identical results through `rs_eval.m` (`evalPolicy_d.m`) and through the frozen `evalPolicy_presub.m`.
- **No peeking:** as in Amendment 15.

## 6. Comparisons and decision rules

The **symmetric rule of Amendment 13 §4** applies (Holm-adjusted Wilcoxon, the 90 % trace-level interval and the 95 % hierarchical interval over seeds and traces, with each supervised fit held fixed).

| ID | Comparison | Family (Holm) | Status |
|---|---|---|---|
| RS-H | NR2-fix vs GBT-res-ACK fits 1–4 | 4 | **primary** |
| RS-S1 | NR2-fix vs NR2, paired by seed and trace | 1 | secondary |
| RS-S2 | NR2-fix vs Context-joint-500 (NR2's frozen verdict rule) | 1 | secondary |
| RS-S3 | L2 restricted vs NR2-fix, draws 1–4 | 4 | secondary |

**Reported beside RS-H, without a test:** the gap in percentage points, mean of the four fits, for NR2-fix and for the original NR2 on this bank, next to the fresh-trace bank's 2.46 points.

**Verdict on RS-H:** **holds** (all four fits SUP-BEATS), **fit-dependent** (1–3 SUP-BEATS, none RL-BEATS), **does not replicate** (0 SUP-BEATS, none RL-BEATS), **reverses** (any RL-BEATS).

## 7. Wording rows

| Verdict | Wording |
|---|---|
| holds | "Retrained with the scheduled rate computed as in evaluation, residual A2C still lost to every training draw of the supervised learner; the gap was x percentage points, against y for the original policies on the same traces." |
| fit-dependent | "Retrained with the corrected scheduled rate, residual A2C lost to some training draws of the supervised learner but not all; the original ranking depends partly on the training mismatch." |
| does not replicate | "Retrained with the corrected scheduled rate, residual A2C no longer differed significantly from the supervised learner; the headline ranking does not survive the correction." |
| reverses | "Retrained with the corrected scheduled rate, residual A2C beat the supervised learner for at least one training draw; the headline ranking reverses." |

If the verdict is not **holds**, the abstract and the conclusion must say so, and the headline is restated around the corrected policies.

## 8. Scope and disclosures

- Only the ten restricted NR2 seeds are retrained, as the reviewer proposed. RL-full and the other 100 affected policies are not; the limitation in Section VII-C stays, with the RS result added.
- RS adds no change to any frozen verdict. Its result is reported next to them.

## 9. Order, compute and stop rules

- **Order:** freeze 15 and 16 → one public deposit of both → D3 (alone) → tuning (Amendment 15) and the RS reproducibility gate and training (§3–§4), in parallel workers → commit `tuning.csv` and the NR2-fix checkpoints with their hashes → generate the bank → D1, D2 and RS evaluations.
- **Compute:** NR2 training took 1,490–2,246 s per seed (about 4.8 h for ten, serial); the gate adds one seed (about 0.5 h); evaluation adds 10 RL schemes × 500 traces ≈ 2 h. The 1.5× rule applies.
- **Rule R6:** one retry, then halt.

## 10. Multiplicity

+1 case (`RS`). RS-H adds 4 tests to the project-wide Bonferroni pool; RS-S1 to S3 add 6.
