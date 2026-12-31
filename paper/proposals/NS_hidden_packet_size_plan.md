# NS: the offline learner without the remaining packet size

Status: written before any model of this check was trained, before any search and before any evaluation run.
This is an **extra check outside the deposited plan** (Amendment 17). **It was designed after the results of
Amendment 17, RC and PS were known.** It cannot confirm the main claim and cannot replace any frozen result.
Main scenario only. Four models are trained and one table is calibrated. Nothing is tuned.

## 1. Why

The PS check showed that rules that know the remaining packet size match or beat the learner. The rules exist with
and without this information, but the learner exists only with it. This check fills the empty cell:

| | remaining size not used | remaining size used |
|---|---|---|
| Rules | best earlier rules, Time-table (stored); Nominal-table (new) | Fit-rule, Fit-table (stored) |
| Offline learner | LQ-hid (new) | LQ (stored) |

**One trap.** Every packet in the main scenario has 12,000 bits. A learner can therefore learn the size of a new
packet without being told: it sees the reference CQI and the MCS, and the rewards show which MCS carries a whole
packet. Hiding the inputs hides only how much is left after a part has been sent. So LQ-hid must be compared with a
rule in the same position: one that knows the fixed packet size but not the rest. That rule is the **Nominal-table**.
The older rules are weaker partners, because they do not use the packet size at all.

**Limit.** All packets have the same size. The check shows what knowing the remaining size adds. It does not show
what happens when packet sizes vary and are unknown.

## 2. The learner without the remaining size: LQ-hid

Hidden columns (1-based, of the 22 inputs: 19 features, delta, MCS, payload):

| Column | Content | Why it is hidden |
|---|---|---|
| 13 | bits left / packet size | gives the size directly |
| 14 | HARQ processes in use | zero exactly when nothing has been sent yet, so it tells a new packet from a partly sent one |
| 16 | bits waiting for feedback / packet size | in the logs, column 13 minus column 16 is the unsent rest |
| 22 | payload = min(block size, unsent rest) | gives the size for each MCS |

Everything else stays: the time left (column 11), the channel inputs, the offset and the MCS. The reward stays as
logged. It depends on what happened to the packet, as it does for every learner.

**Training.** `ns/fit_hid.py` imports `d/train_d.py` and repeats the steps of its `main()` for L2, with one more
argument `--hide`. The hidden columns are set to 0 in every matrix that reaches the model: the training inputs, and
the successor inputs in every step of the K-step target. A constant column cannot be split on, so the 22 column
numbers, the export and the evaluator stay as they are.

Settings exactly as the stored LQ: 15 leaves, 300 trees, K = 5, full action set, learning rate 0.05, at least 40
samples per leaf, random state 0, base offset -2, logs `r1b`, `m1_2`, `m1_3`, `m1_4`. Python: scikit-learn 1.7.1,
NumPy 2.3.5, the pinned environment `review28/venv_pinned` (`cfg.py_fit` of Amendment 17). No other setting is tried.

Four models, LQ-hid-M1fit1 to LQ-hid-M1fit4. Hashed and committed before any evaluation trace is run.

## 3. The rule in the same position: Nominal-table

The Fit-table of PS with one change: the fitting CQI is computed from the full packet size `env.pkt_bits` instead of
the unsent rest `Q.tx_rem(i)`. So `g = q_full - ref`, with the same 8 ranges of g, the same 4 age ranges (0; 1; 2;
3 or more) and offsets -4 to +2. It does not use the unsent rest, the bits in flight or the HARQ processes.

Calibration as for the Fit-table in `ps/ps_search.m`: the same 500 calibration traces, coordinate ascent, at most 6
sweeps, cells visited in ascending (g range, age range), cells below 200 decisions (counted with start 1) keep their
start value, an improvement must exceed 1e-6, ties keep the current value. Two versions:

- **ACK version:** objective the original on-time ratio.
- **RX version:** objective the pooled RX ratio.

Two starts for each: start 1 is the table filled by `ps_fill` from the frozen PS Fit-rule of the same version
(`ps_rules.mat`, after checking its hash); start 2 is the stored Fixed offset in every cell. The better one is kept;
on a tie, start 1. No separate rule search is needed.

Both tables are frozen in `Dataset/ns/ns_rules.mat` with a hash and committed before any evaluation trace is run.

## 4. Evaluator and tests

`ns/evalPolicy_ns.m` is made from `ps/evalPolicy_ps.m` by `ns/ns_make_copy.py`, insertions only
(`evalPolicy_ns.diff`): one new case, `nomtab` (`ns_offsets.m`), and three passive lines that count the shares of
section 5 (`ns_count.m`). The counting reads the unsent rest and the CQI sent, changes nothing and draws no random
number. The learner uses the existing case `dq_full`.

Tests before any evaluation:

1. **Same training:** `fit_hid.py` with nothing hidden reproduces the four stored LQ models: every exported tree
   array and the baseline identical. If they are not bit-identical, stop and report the size of the difference.
2. **Nothing leaks:** no split of an LQ-hid tree uses column 13, 14, 16 or 22, in the final model and in the models
   of all K steps. Replacing these columns by random numbers does not change a prediction.
3. **Export:** `d_load_model` reproduces scikit-learn's predictions (1e-9).
4. **Same evaluator:** Fixed, Context-joint-500 and the two frozen Fit-tables through `evalPolicy_ns.m` equal
   `evalPolicy_ps.m` on calibration traces 1 to 20, bit-identical.
5. **Nominal-table:** with -2 in every cell it equals Fixed (calibration traces 1 to 20, bit-identical). With the
   frozen Fit-table's cells it chooses the same offset as the Fit-table for every user whose packet is still
   untouched. Changing `Q.tx_rem` of a user does not change its offset.
6. **Exact match on evaluation traces 1 to 20** (pass or fail only): LQ-M1fit1 and Context-joint-500 in their
   original slots equal their stored values (original, ACK and RX ratios).

## 5. Evaluation

Main bank of Amendment 17, 500 traces, same channels, common random numbers and decision seeds. One pass, stored as
in PS (original ratio, ACK and RX ratios on the common set, goodput, first-transmission error, worst user, share of
retransmissions).

| Schemes | Slots |
|---|---|
| LQ-hid, 4 models | 71 to 74 |
| Nominal-table, ACK and RX version | 75, 76 |
| Stored, run again: LQ-M1fit1, Context-joint-500 | original slots |

The two stored schemes must match their stored values on all 500 traces (original, ACK and RX ratios), or stop.
Also required, pass or fail only: the invariants and the `okU` count of RC, for every scheme and trace.

For every new scheme, and for the rerun LQ-M1fit1, the pass also stores the share sent with the smallest fitting
CQI, among the scheduled new transmissions after burn-in in the open phase (age at most 2), separately for untouched
and partly sent packets. The fitting CQI is computed from the true unsent rest, for this count only. The counts are
stored per trace; a reported share is pooled over traces (and draws).

All other values come from stored files, after checking their hashes: LQ and Rule from
`Dataset/a17/pertrace_lqm.csv` (ACK) and `Dataset/rc/pertrace_rx_main.csv` (RX); Table-RX from
`Dataset/rc/pertrace_rx_rules.csv`; Fit-table and Time-table from `Dataset/ps/`.

## 6. Statistics (fixed now)

`paper/analysis/ns_stats.py` imports `a17_stats.lq_family` unchanged: Wilcoxon on paired traces, Holm within a
family, 95 % bootstrap interval of the relative margin. The learner in these tests is LQ-hid, each of its 4 draws.

| Family | LQ-hid against | Measure | Tests |
|---|---|---|---|
| NS-1 | LQ (mean of the 4 stored draws per trace); Nominal-table (ACK); Fit-table (ACK); Time-table (ACK); Rule | original on-time ratio | 20 |
| NS-2 | LQ (mean of the 4 draws); Nominal-table (RX); Fit-table (RX); Time-table (RX); Table-RX | RX ratio | 20 |
| NS-3 | no learner: Nominal-table against Fit-table of the same version, one test per count | both | 2 |

42 tests in all. NS-3 uses the same Wilcoxon test and bootstrap functions of `a17_stats`, with Holm over its two
tests. **In NS-2 the rules were calibrated for the RX count and the learner was not. This favours the rules.**

Labels for each comparison of LQ-hid: **ahead** if all 4 draws win; **behind** if all 4 lose; otherwise
**not settled**, with the numbers of wins, losses and undecided draws. NS-3 uses the verdict of the single test.

Sentences, one set for each count:

| Comparison | Label | Sentence |
|---|---|---|
| with LQ | behind | "Without the remaining packet size, the offline learner delivered fewer packets on time." |
| | not settled | "Hiding the remaining packet size had no consistent effect on the offline learner." |
| | ahead | "Without the remaining packet size, the offline learner delivered more packets on time." |
| with any rule | ahead | "Without the remaining packet size, the offline learner still led over [rule]." |
| | not settled | "Without the remaining packet size, the offline learner had no consistent lead over [rule]." |
| | behind | "Without the remaining packet size, the offline learner delivered fewer packets on time than [rule]." |
| NS-3 | loss | "The rule also lost on-time packets when it knew only the full packet size." |
| | no difference | "For the rule, knowing the rest of the packet made no measurable difference beyond its full size." |
| | win | "The rule that knew only the full packet size delivered more packets on time." |

In a sentence, [rule] is "the Nominal-table", "the Fit-table", "the Time-table", "the Rule" or "the Table-RX".

**Descriptive only, no test**, under both counts:

- Means of all new schemes next to the stored ones, and the 2 x 2 table of section 1 filled in.
- Share of the learner's lead that is left: (LQ-hid - R) / (LQ - R). Share of the rule's lead that is left:
  (Nominal-table - R) / (Fit-table - R). R is Rule for ACK and Table-RX for RX.
- The shares of smallest fitting CQI of section 5.
- The two frozen tables, their calibration scores and how each search ended.

Every result is reported, also an unfavourable one. No variant is added later. No input list, setting, grid, scheme
list or test changes after results exist.

## 7. Order and execution

1. This plan, the code, training, tests 1 to 6, timing. Commit. **Stop 1.**
2. The two searches; freeze, hash and commit the tables. The pass and the repeat check.
3. Hash and commit the per-trace files. Only then `ns_stats.py` (with a self-test that reaches every label).
4. **Stop 2.** Cases go to `Dataset/ns/ns_cases.csv`. The case registry and the manuscript are not edited.

Nothing from the evaluation traces is printed, plotted or summarised before the pass is finished and hashed.
Checks on them print pass or fail only.

**Execution** (`ns/ns_run.py`), as in PS: one MATLAB at a time, a fresh one for every search and pass, output to a
log file only, state saved under a temporary name and renamed, the start method, stall watch and restart rule of
`rc/rc_run.py`: stop if the same trace or search step crashes twice, or after fifteen crashes in one job. Every
crash is logged. A MATLAB error stops at once; a test is retried once. A search or pass that takes more than 1.5
times its estimate (`Dataset/ns/estimates.json`) is stopped and reported. After the pass, traces 50, 100, ..., 500
are computed again in a fresh MATLAB; all stored fields must be bit-identical.

## 8. What was looked at while designing this check

Only the stored training logs, no evaluation trace:

- Columns 11, 13, 14 and 16 were compared with the logged unsent bits. While an ACK can still return in time (time
  left 0.8 or more), 85 % of the logged decisions concern a packet of which nothing has been sent. In all four logs,
  column 14 is zero for exactly these decisions and for no other one in that phase.
- One tree model was fitted to log `r1b` with the four columns set to 0 and once with them removed: the predictions
  were identical, and no split used a hidden column.
- Trial models were trained on the logs of draws 1 and 2, with a different scikit-learn version, and their choices
  were compared on the logged states of draws 3 and 4. For untouched packets, the trial models without the four
  columns chose the smallest fitting MCS in 83 % and 88 % of the decisions where the action range allows it; the
  models with all inputs in 87 % and 82 %. For partly sent packets the figures were 14 % and 15 % against 39 % and
  36 %.

This is why column 14 is hidden and why the Nominal-table was added. No on-time ratio of a trial model was computed.
The trial models are not used.

Looked at while this plan was written, also on the training logs only: how well the columns that stay visible
predict whether a packet is partly sent (open phase). A classifier trained on draws 1 and 2 and scored on draws 3
and 4 had an area under the ROC curve of 0.99 with all 16 visible state columns (accuracy 95 %, against 85 % for
"always untouched") and 0.96 with the time left alone. The visible columns also give a rough idea of the amount left. A regression on the visible state columns, trained on the logs of draws 1 and 2 and scored on draws 3 and 4 (partly sent packets, open phase), had an R2 of 0.65 and a mean absolute error of about 1,200 bits, against about 2,250 bits when the median is always guessed. The implied smallest fitting MCS was right in 37 % and 38 % of the decisions, against 23 % and 24 % for the most common one. LQ-hid is therefore not told the remaining size, but it can estimate it roughly. How to read the result, fixed now: if LQ-hid stays close to LQ, this does not show that the remaining size is useless, because the learner may have estimated it. If LQ-hid falls, the loss is what the exact value adds beyond that estimate. The Nominal-table has less information than LQ-hid: it sees only the reference CQI, the packet's age and the fixed packet size. A lead of LQ-hid over it can come from the other inputs.
Nothing was changed because of this.

## 9. Hours, timed on this PC before Stop 1 (`ns_time`)

Seconds per candidate of the table search, 10 candidates each: 9.7 (ACK), 10.6 (RX). One calibration trace with all
eight schemes of the pass: 16.5 s. The candidate counts are those the PS Fit-table searches needed (1,152 ACK,
1,488 RX; they gave 3.1 and 4.4 hours); a search that runs to its limit of 6 sweeps with two starts needs up to 2,304.

| Job | Estimate (h) | Stopped at (h) | At the search's limit (h) |
|---|---|---|---|
| Nominal-table, ACK version | 4.3 | 6.45 | 6.2 |
| Nominal-table, RX version | 4.8 | 7.2 | 6.8 |
| Pass (500 traces, 8 schemes) | 2.3 | 3.45 | |
| Repeat check (10 traces) | 0.05 | | |

**Changed after Stop 1, before any search, on the author's instruction:** the estimates of the two searches were
raised from 3.1 to 4.3 hours (ACK) and from 4.4 to 4.8 hours (RX), so that a search can reach its own limit of
sweeps before it is stopped. The pass stays at 2.3 hours.

The timed figures give about 10 hours in all. Training and the refits with nothing hidden took 3 minutes.
