# Amendment 17: confirmation of the log-trained learner (LQ), and controls (RF, PA, NQ, RX, EX, EXF, AL)

Status: **FROZEN r5** (26 Dec 2026, Freeze v19), approved by the author. r5 corrects the description of the RL network that is evaluated (§2a) and adds a descriptive check with the validation-best network (§7a), before any training, tuning or evaluation. r4 recorded what the prep phase found, before any training, tuning or evaluation: the warm-up trace numbers (§6d), the rule for EX-S1 and RX-S1 (§8), the finished combined tables (§6d) and three disclosures (§12). No comparison, test count or wording row changed. r3 added LQ (§6d) and EXF (§6c), and moved later log entries to `A17_DEVIATIONS.md`. r2 added EX and AL, moved the neural learners to PyTorch, named the evaluator copy they need, and gave the new schemes their own decision-draw range.

Before any training, tuning or evaluation of this stage, this amendment is to be:
1. frozen, by hashing it in `FREEZE.sha256` together with the code it names;
2. deposited publicly as a **new, separate Zenodo upload**, not as a new version of record 25392002.

Amendments 13–16 and their frozen files are not changed.

Author: SS-Abeer13. Date: 25 Dec 2026 (r1: 18 Dec 2026).

## 1. Purpose

This amendment has two parts.

**Part A, confirmation (LQ).** Fitted-Q, trained on logs with the full action set, was built in Amendment 15 as a control for planning. On that bank it scored highest of all schemes (0.7127 on time, against 0.5997 for the combined table and 0.6210 for RL-full). It has never been the subject of a pre-registered test against the rules or OLLA. LQ is that test, on new traces and at two other operating points.

**Part B, controls.** These ask why learners trained on logs beat online RL.

### Part B: the gaps

A five-reviewer panel (meta-review, 18 Dec 2026) found the paper's comparisons careful. It found gaps between the claims and the controls. EX and AL were added after a second review (25 Dec 2026), because r1 did not test the paper's main explanation directly:

| ID | Gap | Control |
|---|---|---|
| **RF** | The trainer fault was corrected only for the restricted residual A2C. RL-full, which carries "Is it the action set? No", was not retrained. | Retrain RL-full with the corrected trainer. |
| **PA** | "The payload product is not needed" is unsupported: the one-step value learner still receives the payload as an input. | The one-step value learner without the payload input. |
| **NQ** | RL (a neural network trained online) and the learners (trees trained on logs) differ in model class as well as in data. | Neural-network learners trained on the same logs. |
| **RX** | RL kept one hyper-parameter set and a prior toward δ = 0. Its loss may reflect the prior or too little training. | Residual A2C without the prior, at two training lengths. |
| **EX** | RL never explored as widely as the logs did. | Residual A2C trained online with the logs' exploration rate. |
| **EXF** | RL-full, the rival with the same actions as the winner, never explored as widely as the logs did. | RL-full trained online with the logs' exploration rate over all seven offsets. |
| **AL** | No actor-critic was trained on the logs. | RL's actor, trained offline on the learners' logs. |

EX and AL carry the explanation. The paper reports that learners trained on logs beat online RL by a wide margin. The two arms ask why:

| AL vs corrected RL | EX vs supervised learner | Reading |
|---|---|---|
| AL wins | EX still loses | The logged, offline training is what helps. A higher exploration rate alone does not. |
| AL wins | EX no longer loses | Exploration explains the gap. |
| AL does not win | EX still loses | The actor-critic is the weak part, not the data. Read with NQ. |
| AL does not win | EX no longer loses | Exploration helps online RL; offline actor-critic training does not. Read with NQ. |

NQ (model class), RX (prior, training length) and PA (payload input) rule out three further explanations.

Nothing frozen is retrained, refitted, re-tuned or reinterpreted.

## 2. Objects

| Object | Status | Role |
|---|---|---|
| NR2 residual A2C, seeds 1–10 | frozen | original RL, restricted |
| NR2-fix, seeds 1–10 (Amendment 16) | frozen | corrected RL, restricted (reference for NQ, RX) |
| R6a RL-full, seeds 1–10 | frozen | original RL, full actions |
| **RF: R6a-fix, seeds 1–10** | **new** | corrected RL-full |
| L0 (GBT-res-ACK / GBT-full-ACK fits 1–4) | frozen | supervised learner |
| L1, L2, restricted and full, draws 1–4 (Amendment 15, as tuned) | frozen | tree learners on the logs |
| **PA: L1-np, restricted and full, draws 1–4** | **new** | L1 without the payload input |
| **NQ: N1 (one-step) and N2 (fitted-Q), restricted, draws 1–4** | **new** | neural learners on the logs |
| **RX1: NR2-fix recipe, no prior, 3,000 episodes, seeds 1–10** | **new** | RL sensitivity |
| **RX2: NR2-fix recipe, no prior, 6,000 episodes, seeds 1–10** | **new** | RL sensitivity |
| **EX: NR2-fix recipe, 50 % uniform exploration, seeds 1–10** | **new** | online RL with the logs' exploration rate |
| **AL: offline actor-critic, restricted, draws 1–4** | **new** | RL's actor trained on the logs |
| **EXF: R6a-fix recipe, 50 % uniform exploration, seeds 1–10** | **new** | online RL, full actions, with the logs' exploration |
| **LQ: L2-full, draws 1–4** (Amendment 15: 15 leaves, 300 trees, K = 5) | frozen | **the method under test** |
| L1-full, draws 1–4 (Amendment 15: 31 leaves, 100 trees) | frozen | one-step twin |
| **LQ-G2, LQ-G3: L2-full fitted per operating point, draws 1–4** | **new** | the method at two other points |
| NR-G10 policies, five seeds per point; the per-point rules | frozen | comparators at G2 and G3 |
| OLLA, re-tuned OLLA, Multi-OLLA, Fixed, Context, designed rule | frozen | comparators |
| Context-joint-500 | frozen | rule reference |

Every new object's SHA-256 is written to `A17_objects.sha256` when it is created and committed **before** the evaluation runs.

## 2a. Which RL network is evaluated

The trainers return two networks: the **last** one, after the final episode, and the **validation-best** one, with the best on-time ratio on validation traces 80001–80010 (tested every 50 episodes). Every stored RL result (NR2, NR2-fix, R6a, NR-G10) evaluates the last network. All RL arms of this amendment do the same, so all verdicts use the last network.

**Correction.** Earlier amendments, including Amendment 15 §4 and Amendment 16 §3, name validation traces 80001–80010 as the traces of the RL trainer's "checkpoint selection". The selection was computed and stored, but it was not used for the evaluated network. No stored result changes. §7a tests whether it matters.

## 3. RF: RL-full retrained with the corrected trainer

- **Trainer:** `rs/DeepA2C_Shared_v17_rsfix.m` (Amendment 16), unchanged; its diff is asserted at stage start.
- **Recipe:** R6a's, rebuilt exactly as `stage_r6_fullaction.m` builds it: full actions −4…+2, seeds 1–10, the same training-trace and episode seeds, 3,000 episodes, and the same validation runs on traces 80001–80010. The last network is evaluated (§2a).
- **Reproducibility gate (run first; hard stop):** R6a seed 1 is trained once more with the **unchanged** frozen trainer through `a17/rf_train.m`. Its final weights must equal the stored R6a seed 1 **bit for bit**. If the gate fails, RF stops before R6a-fix is trained.
- **Fix check:** the check of Amendment 16 §3, repeated with the stored R6a seed 1 and its seven actions: 0 affected TTIs on calibration traces 60001–60100. It runs in the prep phase.

## 4. PA: the one-step value learner without the payload input

- **L1-np** equals L1 (Amendment 15 §4), with one difference: the payload column min{TBS(MCS, N_RB), B} is removed from its inputs.
  - It keeps the 19 features, the candidate δ and its MCS. Feature 13 (remaining bits) stays, so the payload can still be learned from data, as RL must learn it.
- **Logs, draws, target R, action sets, candidate merging and tie rules:** as L1.
- **Evaluator:** the payload is the last input column, so trees fitted on the first 21 columns run through `d/evalPolicy_d.m` unchanged and never read column 22. The export asserts this.
- **Tuning:** L1's grid and selection rule (Amendment 15 §4), on validation traces 80001–80010 only. The selected settings are committed to `a17/tuning_a17.csv` before the evaluation bank is used.

## 5. NQ: neural learners on the same logs

- **Model:** a PyTorch network (CPU, float32, deterministic algorithms, one thread), hidden layers (128, 96), ReLU, Adam, batch size 256, squared error. These are the actor's hidden sizes (Table IX).
  - Inputs are L1's (19 features, δ, MCS, payload), standardised on the training log.
  - Early stopping: 10 % of the **traces** are held out, at most 200 epochs, patience 10. The seed is the draw number.
- **Evaluator:** `d/evalPolicy_d.m` reads trees only. `a17/evalPolicy_a17.m` is a copy that adds one case, `mlpq_res`, which scores the same merged candidates with the network and the same tie rule. The diff is committed. For every existing scheme type, the copy must equal the original exactly on calibration traces 60001–60002.
- **N1 (one-step):** target R, as L1.
- **N2 (fitted-Q):** L2's target and bootstrapping (Amendment 15 §4), with the network as the regressor. Each iteration warm-starts from the previous one.
- **Grid:**
  - learning rate ∈ {1e-3, 3e-4};
  - weight decay ∈ {1e-4, 1e-3};
  - for N2 only, K ∈ {5, 10, 20}.
- **Selection:** L1's rule, on validation traces 80001–80010 only. A setting within 0.1 pp of the best is preferred if it is simpler, in this order: smaller K, then larger weight decay, then larger learning rate.
- **Action set:** restricted only (primary), for cost.

## 6. RX: residual A2C without its prior

- **Recipe:** NR2-fix's (Amendment 16 §3, corrected trainer), with two environment fields changed (`resid_init_bias`, `resid_pen`); no trainer line changes:
  - the initial logit bias on δ = 0, from 3 to 0;
  - the deviation penalty, from 0.02 to 0.
- **RX1:** 3,000 episodes, as NR2-fix.
- **RX2:** 6,000 episodes. The same training-trace seeds are extended by the trainer's own rule, and the last network is evaluated (§2a). The trainer anneals the entropy weight over the whole run, so in RX2 it falls half as fast. RX2 therefore tests a longer schedule, not only more episodes.
- **Seeds:** 1–10 for each.
- **Learning curves:** the trainer already stores the validation curve (`valc`, every 50 episodes). The curves of NR2, NR2-fix, RF, RX1, RX2 and EX go into the supplement.

## 6a. EX: online RL with the logs' exploration rate

- **Recipe:** NR2-fix's, unchanged (prior, penalty, 3,000 episodes, seeds 1–10, last network evaluated), except for how actions are drawn in training.
- **Behaviour policy:** μ = (1 − ε) π + ε / 3 over δ ∈ {−1, 0, +1}, with ε = 0.5 throughout. The logs also explore in half of their decisions.
- **Update:** training stays on-policy. The policy-gradient term uses log μ(a), differentiated through π; the critic learns the value of μ. The entropy term stays on π. Validation and evaluation use argmax π.
- **Trainer:** `a17/DeepA2C_Shared_v17_rsfix_eps.m`, a copy of the Amendment 16 trainer. It changes only the action draw, in both the serial and the parallel path, and the log-probability in `a2c_grads_v17`. With ε = 0 it must take the original code path and give bit-identical weights to the Amendment 16 trainer over 20 episodes.
- **What stays different from the logs (disclosed):** the logs explore over seven offsets around the Fixed rule, EX over RL's three actions around its own policy.

## 6b. AL: an actor-critic trained on the logs

- **Data:** the logs, reward R, discounts and successor states of L2 (Amendment 15 §3), draws 1–4. No new log is made.
- **Actor:** RL's network (128, 96, 3 logits) with RL's initial bias of 3 on δ = 0. It sees the 19 current-frame features, like the learners; the logs do not hold RL's two older frames.
- **Critic:** a (128, 96) network with one output per logged offset (7). It is fitted on the logged action with target y = R + disc · Σ_a π(a | x′) Q̄(x′, a), summed over the three allowed actions. Q̄ is a target copy (update rate 0.005).
- **Actor loss:** −Σ_a π(a | x) Q(x, a) − 0.001 · H(π), over the three allowed actions. All three occur in the logs, so no conservatism penalty is used.
- **Settings (fixed, not tuned, taken from RL):** learning rates 3e-4 (actor) and 1e-3 (critic), gradient clip 5, batch size 256, 100,000 updates. The checkpoint with the best on-time ratio on validation traces 80001–80010 is kept, tested every 2,000 updates.
- **Evaluator:** the actor is exported as RL's 57-input network with zero weights on the two older frames. It runs through `d/evalPolicy_d.m` unchanged, as an RL policy. The export asserts equal logits on 1,000 logged rows (tolerance 1e-5).

## 6c. EXF: RL-full with the logs' exploration

RF's recipe (§3) with the trainer and the ε = 0.5 rule of §6a, over RL-full's seven actions. Its exploration then covers the same seven offsets as the logs. Seeds 1–10.

## 6d. LQ: confirmation of the log-trained learner

**The method is fixed now.** It is fitted-Q with the full action set, as tuned and stored in Amendment 15. Nothing is re-tuned, and the method is not exchanged for another one if it fails.

**New banks (500 traces each):**

| Bank | Traces | CRN | Decision draws |
|---|---|---|---|
| Main scenario (third fresh bank) | `rng(9000000 + j)` | `rng(9100000 + j)` | `rng(9200000 + 100 j + s)` |
| G2 (higher load) | `rng(9300000 + j)` | `rng(9310000 + j)` | `rng(9320000 + 100 j + s)` |
| G3 (longer deadline) | `rng(9400000 + j)` | `rng(9410000 + j)` | `rng(9420000 + 100 j + s)` |

All are asserted disjoint from every earlier range before any trace is made.

**Operating points.** LQ-G2 and LQ-G3 are fitted on the stored exploration logs `d1_log_g2_k` and `d1_log_g3_k` (k = 1…4), with the main scenario's settings and each point's own base offset. The combined table of each point is the frozen one of stage G10. The prep phase found finished combined tables for both points (all four search starts), so these are used.

**Warm-up check (LQ-W).** The main bank is evaluated again with `olla_warm_ttis = 200`, the protocol of stage W1, for LQ, OLLA and re-tuned OLLA. The evaluator seeds its warm-up segment with `rng(100000 + 7·200 + 1000·id)`, where `id` is the trace number. The bank's own numbers would exceed the 2³² seed limit, so this pass uses `id = 9600 + j` (seeds 9,702,400 to 10,201,400, asserted disjoint from every other range). Traces, CRN and decision draws are those of the main bank.

**Descriptive results (no test, no verdict):**
- **Side effects:** goodput, first-transmission block-error rate, Jain index and the on-time ratio of the worst user, for every scheme on the main bank.
- **Decision time:** the D3 protocol for LQ with bounded scoring, at 10, 50 and 100 users, and the late-decision replay of D2 at 1 ms and 500 µs. The latency stream is `rng(9500000 + j)`.
- **Cost of logging:** on-time ratio and goodput of the exploring log policy against the Fixed rule, on the first 100 calibration traces of each draw.
- **How much data is needed:** LQ refitted on the first 50, 125 and 250 traces of each draw, same settings, evaluated on the main bank.

## 7. Evaluation of the controls

- **Bank:** Amendment 15's second fresh bank (traces `rng(8000000 + j)`, CRN `rng(8100000 + j)`, j = 1…500), main scenario, RL acting greedily. Evaluator: `d/evalPolicy_d.m` unchanged, except for NQ (§5).
  - **Decision draws of the new schemes:** `rng(8400000 + 100 j + s)`, s = 1…99. Amendments 15 and 16 use slots of the 8200000 range that are too few for 40 new RL seeds. The new range is asserted disjoint from every earlier one.
  - **Disclosure:** this bank already carries the D and RS verdicts. No choice of this amendment uses it: tuning and selection use validation traces 80001–80010 only. The stored per-trace results of the frozen schemes on this bank are reused for pairing and are checked by hash.
- **REPRO gate:** RF, RX1, RX2 and EX seed 1 on traces 1–20 of the NR2 set must give identical results through `evalPolicy_d.m` and the frozen `evalPolicy_presub.m`. The new learners must reproduce their own validation scores when evaluated through the evaluator that §4–§6b assign to them.
- **No peeking:** no per-trace result of a new scheme is opened before all new schemes are evaluated and their result files hashed.

## 7a. Validation-best RL networks (descriptive, no test, no verdict)

The learners are tuned on validation traces, and AL keeps its validation-best checkpoint. RL's last network has no such selection. This check gives RL the same help.

- **Main bank:** the validation-best networks of RF and EXF, seeds 1–10.
- **Second fresh bank:** the validation-best networks of NR2-fix (stored), RF, EX, RX1 and RX2, seeds 1–10.
- **Draws:** the slot of the matching last network; for NR2-fix, slots 71–80 of the new range. Results go to separate files, which `a17_stats.py` does not read.
- **Reported:** for each arm, the mean on-time ratio of the last and of the validation-best networks, beside the four learner draws it is compared with in §8.
- **Binding on the text:** if the validation-best mean of an arm reaches or passes the mean of any learner draw that beat its last network, the abstract and the conclusion say so. If this happens for RF or EXF against LQ, the learner is not called the winner over online RL. If it happens for NR2-fix against AL, or for EX, RX1 or RX2 against L0, the cause of the gap stays open.

## 8. Comparisons and decision rules

The **symmetric rule of Amendment 13 §4** applies to RL-vs-learner comparisons: Holm-adjusted Wilcoxon, the 90 % trace-level interval and the 95 % hierarchical interval over seeds and traces, with each learner fit held fixed.

The **equivalence rule of Amendment 15 §6** applies to learner-vs-learner comparisons. The margin is ±0.5 pp. The verdicts are EQUIVALENT, HELPS, HURTS and INCONCLUSIVE, per draw, with the family verdict as defined there.

**LQ rule.** LQ beats a comparator for one draw if the Holm-adjusted Wilcoxon p is below 0.05 and the 95 % interval of the relative margin lies above zero. For RL comparators the interval is the hierarchical one over seeds and traces. For rules and OLLA it is a trace bootstrap with 10,000 replicates. The mirror image is a loss.

| ID | Comparison | Rule | Family (Holm) | Status |
|---|---|---|---|---|
| **LQ-H1** | LQ draws 1–4 vs re-tuned OLLA, combined table, R6a-fix, EXF; main bank | LQ rule | 16 | **primary** |
| **LQ-H2** | LQ-G2 and LQ-G3 draws 1–4 vs that point's re-tuned OLLA and combined table | LQ rule | 16 | **primary** |
| LQ-S1 | L1-full draws 1–4 vs the four comparators of LQ-H1 | LQ rule | 16 | secondary |
| LQ-S2 | LQ-G2 and LQ-G3 draws 1–4 vs that point's NR-G10 policy | LQ rule | 8 | secondary |
| LQ-W | LQ draws 1–4 vs OLLA and re-tuned OLLA, after warm-up | LQ rule | 8 | secondary |
| **RF-H** | R6a-fix vs L0-full fits 1–4 | symmetric | 4 | **primary** |
| RF-S1 | R6a-fix vs R6a, paired by seed and trace | symmetric | 1 | secondary |
| **PA-H** | L1-np vs L1, restricted, draws 1–4 | equivalence | 4 | **primary** |
| PA-S1 | L1-np vs NR2-fix, restricted | symmetric | 4 | secondary |
| PA-S2 | L1-np vs L1, full actions | equivalence | 4 | secondary |
| **NQ-H** | N1 vs NR2-fix, restricted | symmetric | 4 | **primary** |
| NQ-S1 | N1 vs L1, restricted | equivalence | 4 | secondary |
| NQ-S2 | N2 vs NR2-fix, restricted | symmetric | 4 | secondary |
| **RX-H** | RX1 and RX2 vs L0 fits 1–4, restricted | symmetric | 8 | **primary** |
| **EX-H** | EX vs L0 fits 1–4, restricted | symmetric | 4 | **primary** |
| EX-S1 | EX vs NR2-fix (difference of seed means, as RX-S1) | as stated | 1 | secondary |
| **AL-H** | AL draws 1–4 vs NR2-fix, restricted | symmetric | 4 | **primary** |
| AL-S1 | AL vs L0, draw by draw, restricted | equivalence | 4 | secondary |
| RX-S1 | RX1 vs NR2-fix; RX2 vs NR2-fix (difference of seed means, hierarchical bootstrap over seeds and traces in both arms) | as stated | 2 | secondary |

**Rule for EX-S1 and RX-S1.** The statistic is the difference of the two seed means, in pp of on-time ratio. The p-value is a two-sided Wilcoxon test on the per-trace seed means, Holm-adjusted within the family. The interval is a 95 % bootstrap with 10,000 replicates: seeds are drawn independently in the two arms, traces are shared. **higher** if p < 0.05 and the interval lies above zero, **lower** if p < 0.05 and it lies below zero, otherwise **no difference**.

**Verdict labels:**
- **LQ-H1, LQ-H2:** **confirmed** if every draw beats every comparator. **partly confirmed** if no comparison is a loss and, for at least one comparator, every draw wins. **not confirmed** otherwise. The comparators that failed are always named.
- **RF-H:** as RS-H in Amendment 16 §6. **holds** / **fit-dependent** / **does not replicate** / **reverses**.
- **RX-H:** **holds** if both RX1 and RX2 lose to all four fits. **closes** if either has no SUP-BEATS against any fit. **reverses** if either has any RL-BEATS. Otherwise **partial**.
- **NQ-H:** **learner wins** (all four draws SUP-BEATS), **draw-dependent**, **no difference**, or **RL wins** (any RL-BEATS).

- **EX-H:** labels as RF-H.
- **AL-H:** labels as NQ-H, with AL as the learner.

## 9. Wording rows (selected by the verdicts; the text may not go beyond them)

| Verdict | Wording |
|---|---|
| LQ-H1 confirmed | "On fresh traces, fitted-Q trained on logged feedback beat re-tuned OLLA, the best calibrated rule and online RL with the same actions, for every training draw." |
| LQ-H1 partly confirmed | "On fresh traces, fitted-Q trained on logged feedback beat [named comparators] for every training draw, but not [named comparators]." |
| LQ-H1 not confirmed | "On fresh traces, the advantage of fitted-Q over the comparators was not confirmed." |
| LQ-H2 confirmed | "Fitted per operating point, it also beat re-tuned OLLA and the combined table at a higher load and at a longer deadline." |
| LQ-H2 partly confirmed | "At the other operating points it beat [named comparators and points] for every training draw, but not [the rest]." |
| LQ-H2 not confirmed | "The advantage was not confirmed at the other operating points." |
| RF-H holds | "Retrained with the corrected trainer, RL-full still lost to every training draw of the full supervised learner." |
| RF-H fit-dependent | "Retrained with the corrected trainer, RL-full lost to some training draws of the full supervised learner but not all." |
| RF-H does not replicate / reverses | "Retrained with the corrected trainer, RL-full no longer lost to the full supervised learner; the action-set result rests on the training fault." |
| PA-H EQUIVALENT | "Without the payload input, the one-step value learner was equivalent to its twin within ±0.5 points for every training draw; the learner does not need the hand-built payload term." |
| PA-H HURTS | "Without the payload input, the one-step value learner lost to its twin for every training draw; part of the learners' advantage comes from the hand-built payload term." |
| PA-H HELPS | "Without the payload input, the one-step value learner beat its twin for every training draw." |
| PA-H draw-dependent / INCONCLUSIVE | "Whether the payload input helped depended on the training draw; these data do not settle it." |
| NQ-H learner wins | "Neural networks trained on the same logs also beat RL; the advantage is not specific to gradient-boosted trees." |
| NQ-H draw-dependent / no difference | "Neural networks trained on the same logs did not consistently beat RL; part of the advantage may come from the tree models." |
| NQ-H RL wins | "RL beat neural networks trained on the same logs; the learners' advantage depends on the tree models." |
| RX-H holds | "Without its prior towards the base rule, and with twice the training, residual A2C still lost to every training draw of the supervised learner." |
| RX-H partial | "Without its prior, residual A2C lost to some training draws of the supervised learner but not all." |
| RX-H closes / reverses | "Without its prior towards the base rule, residual A2C no longer lost to the supervised learner; the headline ranking depends on the RL prior." |
| EX-H holds | "Trained online with the logs' exploration rate, residual A2C still lost to every training draw of the supervised learner." |
| EX-H fit-dependent | "Trained online with the logs' exploration rate, residual A2C lost to some training draws of the supervised learner but not all." |
| EX-H does not replicate / reverses | "Trained online with the logs' exploration rate, residual A2C no longer lost to the supervised learner; the gap depends on exploration." |
| AL-H learner wins | "RL's own actor, trained offline on the learners' logs, beat the same actor trained online." |
| AL-H draw-dependent / no difference | "RL's own actor, trained offline on the learners' logs, did not consistently beat the same actor trained online." |
| AL-H RL wins | "RL's own actor did worse when trained offline on the learners' logs than when trained online." |

**Headline rule.**
- The title and abstract may present the log-trained learner as the winning method **only** if LQ-H1 is **confirmed**.
- If it is **partly confirmed**, the abstract names the comparators it did not beat.
- If it is **not confirmed**, the paper keeps the comparator-ladder framing of revision 2.
- "Best" always means best among the tested schemes. DELUXE, SALAD and most published OLLA variants are not run.

The paper may name logged, offline training as the cause of the gap **only** if AL-H is **learner wins** and both EX-H and RX-H are **holds**. Otherwise it reports the rows above and leaves the cause open.

If RF-H, EX-H or RX-H is not **holds**, or NQ-H is not **learner wins**:
- the abstract and the conclusion must say so;
- no sentence may claim more than the matching row.

## 10. Order, compute and stop rules

**Order:**
1. Implement the code of §3–§8. Run unit checks on calibration traces only.
2. The author reviews and approves.
3. Freeze this amendment and its code (`FREEZE.sha256`), and build `A17_freeze_deposit.zip`.
4. Make a public Zenodo deposit (new record) and record its DOI in `A17_DEVIATIONS.md`, which is not in the freeze list. All deviations of this amendment go there too.
5. Run the RF reproducibility gate.
6. Train RF, EXF, RX1, RX2 and EX; fit LQ-G2, LQ-G3 and the data-size refits; tune and fit PA and NQ; train AL. Run these in parallel workers.
7. Commit the checkpoints, `tuning_a17.csv` and `A17_objects.sha256`.
8. Run the REPRO gates, then all evaluations, then the statistics. For LQ, the new code path must first reproduce the stored L2-full, L1-full and combined-table values on traces 1–20 of the second fresh bank exactly.

**Compute estimate** (measured in the prep phase, hours one after another):
- RF, RX1, EX and EXF: about 1.7 h each.
- RX2: about 3.4 h.
- Neural learners: at most 6 h.
- Other fits, AL and the RF gate: about 1 h.
- Evaluation of the controls: about 2 h.
- Validation-best check (§7a): about 1 h.
- LQ evaluation: three banks, the warm-up pass, the late-decision replay and timing, about 21 h.
- Repeated 20-trace gate of `lq_eval`: about 0.5 h.
- Total: about 42 machine-hours. The 1.5× rule applies: stop and ask above 63 h.

**Rule R6:** one retry, then halt.

## 11. Multiplicity

+8 cases (`LQ`, `RF`, `PA`, `NQ`, `RX`, `EX`, `EXF`, `AL`), adding 116 tests (primary 60, secondary 56) to the project-wide Bonferroni pool. `NProjTests` is rebuilt from the registry.

## 12. Disclosures

- LQ was chosen **because** it scored highest on the second fresh bank. That bank therefore cannot confirm it, and LQ uses new traces throughout.
- LQ sees the exploration logs; the rules and OLLA do not. The cost of logging is reported.
- The controls answer a review of the manuscript, after the D and RS results were known.
- For the controls, the evaluation bank is reused (§7). This is so that the frozen schemes need not be re-run.
- AL sees one frame of features and online RL sees three. This handicaps AL, so an AL win is conservative on this point. AL also keeps its validation-best checkpoint, and online RL does not. This favours AL; §7a reports the size of the effect for RL.
- AL and the learners share logs from one behaviour policy (the Fixed rule with 50 % exploration). Logs from another policy could give another answer.
- EX matches the logs' exploration rate, not their state distribution.
- **Exploration on transmitted decisions (EX, EXF).** Actions are drawn from μ for every user, and the draws match μ. The proportional-fair scheduler ranks users by the rate of the drawn action, so it serves users with higher drawn offsets more often. Among transmitted decisions, higher offsets are therefore over-represented relative to μ. The logs do not have this tilt: their scheduler ranks users by the Fixed −2 rule, before the exploring draw. The exploration rate matches the logs per draw, not per transmitted decision.
- **Behaviour policy at G3.** The stored G3 logs were scheduled, and their non-exploring half was sent, with offset −2. The Fixed rule of that point is −3. The logs hold the offsets that were sent, so the fitted model reads them correctly. LQ-G3 is trained on logs of a rule that is not that point's calibrated one.
- **Data of the comparators.** At each point LQ is fitted on that point's logs, and the rules are calibrated on that point's calibration traces. No scheme is transferred between points.
