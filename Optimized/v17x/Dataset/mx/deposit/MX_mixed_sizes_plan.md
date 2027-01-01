# MX: mixed packet sizes, new traces, scheduler checks, and a learner that collects its own data

Status: written before any MX log was collected, any MX model was trained for use, any search was run to its end and
any evaluation trace was generated. To time the searches, ten candidates of each were computed on real calibration
traces; no score was printed or saved (the temporary state file of a timing run is deleted when the run ends). The
models used in tests are trial models, fitted to 20 trial traces. The plan is deposited publicly before any
evaluation trace is run.

**All four parts were designed after the results of Amendment 17, RC, PS and NS were known, and after two rounds of
review.** Parts A and B use new traces and this plan is public before they are run, so they can confirm something.
Parts C and D are checks of what was found before.

**Changed after Stop 1 and before the deposit: comparisons (a) and (b).** In the first version they were the Fit-table
against the CQI-table and a learner with all inputs against LQ-nosize. The first side of each knows two things more
than the second: the full size of the packet and how much of it is still unsent. NS had shown that the second helps
even when all packets have the same size (Fit-table 72.70 % against Nominal-table 71.94 %; LQ 71.12 % against LQ-hid
70.26 %, with all four models), so (a) and (b) could both have been ahead although the size itself is worth nothing.
The two kinds of knowledge are now separated, for rules and learners alike. When this was changed, no MX log, MX model
for use, search result or evaluation trace existed.

Code: `Optimized/v17x/mx/`. Data: `Optimized/v17x/Dataset/mx/`. Statistics: `paper/analysis/mx_stats.py`.
No existing file is changed.

## 1. Why

In every scenario so far all packets have the same size. The smallest CQI that carries a whole packet is then a
constant (8 in the main scenario), and the Nominal-table of NS is only a table by reference CQI and packet age. It
uses no information about the packet size. The earlier rules could not let their offset depend on the CQI. So it is
open whether the gain came from knowing the packet size or from a rule of a better form.

| Part | Question |
|---|---|
| A | Is the packet size worth anything as an input, for rules and for learners, when it varies? |
| B | Do simple rules also match the learner on traces nobody has used? |
| C | Do the gains survive when the offset cannot change who is served, or when lost packets are not served? |
| D | Is online RL behind because it learns online, or because of the kind of model? |

## 2. Part A: packets of mixed sizes

**Scenario MX.** The main scenario with one change: the size of every packet is drawn independently and with equal
probability from 4, 8, 12, 16 and 20 kbit (mean 12 kbit). The smallest CQIs that carry these packets on the 100
resource blocks are 3, 6, 8, 11 and 13 (asserted). Users, period 20, deadline 10, HARQ delay 8, PF scheduler and one
user per TTI are unchanged.

**Scenario MX-U.** Sizes no controller has seen: 6, 10, 14 and 18 kbit, equal probability, mean 12 kbit. Nothing is
calibrated or trained on it.

**Construction.** The sizes of a trace are drawn beforehand as a table (user x packet number) from a stream of their
own (`mx_sizes.m`). All controllers meet the same sizes. Channels and common random numbers do not depend on them.
`mx_trafficPre.m` (copy of `trafficPre_v17.m`) gives the k-th packet of a user the k-th size. `mx_pktlog.m` (copy of
`rc/rc_pktlog.m`) completes a packet at its own size, and the shaping term of the reward uses the size of that
packet. `env.pkt_bits` stays 12,000 as the fixed scale of features 13 and 16, which can now exceed 1. The on-time
ratio counts packets, as before.

**Logs.** Four logs of 500 traces, collected as the stored ones (`mx_log.m`: the Fixed rule with offset -2, half of
the new transmissions with a random offset from -4 to +2, all quantities of `d1/run_d1_relog.m`).

The MX logs hold two fields more than the stored ones: the size of the packet of every decision (`size_pre`), and, on a
user's last decision, the size of the packet held at the end of the trace, 0 if none (`size_end`). All old fields are
as before.

**What a controller knows** about the packet, in three steps:

| Knows | Rule | Learner |
|---|---|---|
| no size | CQI-table | LQ-nosize |
| + full size of the packet | Size-table | LQ-fullsize |
| + what is still unsent | Fit-table | LQ-all |

**Learners**, four of each, one per MX log (settings of the stored LQ: 15 leaves, 300 trees, K = 5, learning rate
0.05, at least 40 samples per leaf, random state 0, base offset -2, same reward, scikit-learn 1.7.1 and NumPy 2.3.5;
nothing tuned):

- **LQ-all:** all inputs, as LQ.
- **LQ-fullsize:** column 13 holds the full size of the current packet / 12,000, and not its unsent rest (0 if the user
  has no packet). Columns 14, 16 and 22 are 0, as in LQ-nosize. The same column 13 is used in the training inputs, the
  successor inputs, the end states and the evaluator (`mx_obsfull.m`).
- **LQ-nosize:** columns 13, 14, 16 and 22 set to 0, as in NS. It is not told the size or the rest of a packet.

**Rules.** Offsets -4 to +2.

| Rule | Knows | Cells | Starts |
|---|---|---|---|
| CQI-table | reference CQI, age of the packet; no size | CQI 1 to 15 x ages 0, 1, 2, 3+ = 60 | (1) -2 everywhere; (2) the frozen NS Nominal-table (ACK), rewritten by CQI |
| Fit-table | as in PS: distance g from the remaining bits, age | 32 | (1) -2 everywhere; (2) `ps_fill` of the frozen PS Fit-rule (main, ACK) |
| Fit-rule | as in PS | 6 integers | as in PS, from -2 |
| Size-table | as the Nominal-table, with g from the full size of this packet | 32 | as the Fit-table |
| Calibrated table | the 36 classes of Context-joint-500; no size | 36 | (1) the stored table; (2) -2 everywhere |
| Fixed | nothing | 1 | the nine offsets -6 to +2 |

Table searches (`mx_search.m`), as in PS and NS: coordinate ascent, at most 6 sweeps, cells in ascending order,
cells with fewer than 200 decisions (scheduled new transmissions after burn-in, counted with start 1) keep their
start value, an improvement must exceed 1e-6, ties keep the current value; of two starts the better is kept, on a
tie start 1. The objective is the original on-time ratio (count at the ACK).

Each search uses 500 calibration traces of MX. The CQI-table, the Size-table and the Fit-table decide main tests, so
each is calibrated four times, on four separate sets. Set k has the channels, common random numbers and sizes of log
k, without its random offsets, so rule k and learner k rest on the same traffic. The other rules are calibrated once,
on set 1.

**Evaluation.** 500 new traces of MX and 500 new traces of MX-U. Controllers: LQ-all (4), LQ-fullsize (4), LQ-nosize
(4), CQI-table (4), Size-table (4), Fit-table (4), Fit-rule, Calibrated table, Fixed (27).

## 3. Part B: the original scenario on new traces

One new controller: the **CQI-table** for the original main scenario, searched on the original 500 calibration
traces with the same starts. The search of re-tuned OLLA, whose best setting lay at the edge of its grid, is
extended (**OLLA-wide**): the best of the stored grid (10 targets x 3 down-steps) and of targets 0.001, 0.002,
0.005, 0.01 with down-steps 1, 1.5, 2, 3 dB, on the same traces. The stored grid must give the stored setting again.
If the best setting lies at an edge of the extended grid, this is reported and the grid is not extended further.

Evaluated on 500 new traces with packets of 12 kbit: LQ (4), LQ-hid (4), L1-full (4), Fit-rule, Fit-table,
Nominal-table, Time-table (ACK versions), Context-joint-500, Rule, Fixed, OLLA-tuned, EXF (10 seeds), CQI-table,
OLLA-wide, and the eight models of part D.

## 4. Part C: two scheduler checks

On the new traces of part B, with the controllers unchanged: LQ (4), Fit-rule, Fit-table, CQI-table,
Context-joint-500, Fixed. **Nothing was trained or calibrated for these schedulers.**

- **C1** (`env.sched_on_ref`): the scheduler ranks users by the rate at the reference CQI and not at the chosen MCS.
  The offset no longer changes the priority of a new transmission. The average rate is still updated with what was
  really sent.
- **C2** (`env.mx_c2`): a user is not eligible for a transmission whose ACK could no longer return before the
  deadline (age > D - R = 2, the late phase of PS). **With a HARQ delay of 8 and a deadline of 10, C2 removes all
  retransmissions as well as late new transmissions.** This cannot directly reduce the ACK count of a packet,
  because none of the removed transmissions could have been acknowledged in time. It can lower the count on arrival
  (descriptive), because some of them would have delivered their packet before the deadline.

## 5. Part D: the same kind of learner, collecting its own data

Original main scenario. Model and settings of LQ, data from its own control of the link:

- Round 1: 100 traces with the logging rule (Fixed -2, half random offsets).
- After each round, LQ (K = 5) is fitted to all data collected so far; successor states stay within their trace.
- In the next round this model controls the link for 100 new traces, with half of its offsets replaced by random
  ones from -4 to +2, as EXF does. The logged state is that of the running controller, in the format of the stored
  logs. An offset that is not replaced is logged as the representative of the chosen MCS (the one nearest -2), as
  in training.
- After 30 rounds (3,000 traces, the operation online RL had) the run stops.

Four independent runs. Two models of each run are kept: after 5 rounds (**Refit-500**, as much data as LQ) and
after 30 rounds (**Refit-3000**, as much as online RL). No choice by validation score. All eight are evaluated
without exploration on the new traces of part B.

## 6. Statistics (fixed now)

Measure: the original on-time ratio (count at the ACK). One paired Wilcoxon test on the 500 traces per comparison
and draw, Holm within a family, 95 % bootstrap interval of the relative margin, as in `a17_stats`, whose functions
are imported unchanged. Where both sides have four versions, version k is compared with version k. Every difference
is also reported in percentage points. A test wins if the corrected p is below 0.05 and the interval is above 0,
loses if p is below 0.05 and the interval is below 0.

Labels: **ahead** if all four draws win, **behind** if all four lose, otherwise **not settled**. Single tests use
their verdict. For comparisons marked (E) the existing equivalence rule is reported as well: the 90 % interval of
the difference within +-0.5 percentage points.

| Family | Bank | Comparisons | Tests |
|---|---|---|---|
| MX-1, primary | MX | (a) Size-table against CQI-table; (b) LQ-fullsize against LQ-nosize; (c) LQ-all against Fit-table (E); (d) LQ-nosize against CQI-table (E) | 16 |
| MX-2 | MX | (e) Fit-table against Size-table; (f) LQ-all against LQ-fullsize; (g) Fit-table against CQI-table; (h) LQ-all against LQ-nosize; LQ-all against Fit-rule, Size-table, Calibrated table and Fixed | 32 |
| MX-U | MX-U | the four comparisons of MX-1 | 16 |
| FR-1, primary | new, original | LQ against Fit-rule (E), Fit-table (E), CQI-table (E), Nominal-table (E), Context-joint-500, OLLA-wide | 24 |
| FR-2 | same | CQI-table against Context-joint-500; Fit-table against CQI-table | 2 |
| SC | same, C1 and C2 | LQ against Fit-rule, CQI-table, Context-joint-500, for each scheduler | 24 |
| OL | same | Refit-500 and Refit-3000, each against LQ and against EXF (mean of ten seeds; hierarchical interval) | 16 |

130 tests in all. Version k is compared with version k wherever both sides have four versions.

**What the results will mean.** For (a) and (b):

| (a) rules | (b) learners | Sentence |
|---|---|---|
| ahead | ahead | "With packets of mixed sizes, knowing the packet size helped both the rules and the learners." |
| ahead | otherwise | "With packets of mixed sizes, knowing the packet size helped the rules; for the learners, the effect was [label]." |
| otherwise | ahead | "With packets of mixed sizes, knowing the packet size helped the learners; for the rules, the effect was [label]." |
| otherwise | otherwise | "With packets of mixed sizes, knowing the packet size had no consistent advantage." |

For (e), on the rules, and (f), on the learners:

| Label | Sentence |
|---|---|
| ahead | "Knowing how much of the packet was still unsent helped [the rules / the learners] further." |
| behind | "Knowing how much of the packet was still unsent did not help [the rules / the learners]; it cost on-time packets." |
| not settled | "Knowing how much of the packet was still unsent had no consistent effect on [the rules / the learners]." |

(g) and (h) get their label only. They measure both kinds of knowledge together, the full size and the unsent rest.

For (c), (d) and each comparison of FR-1: ahead "The learner delivered more packets on time than [rule]."; behind
"[Rule] delivered more packets on time than the learner."; not settled "The learner had no consistent lead over
[rule]."; and, if the equivalence rule holds for all four draws, "The two were equivalent within half a percentage
point." In a sentence [rule] is "the Fit-table", "the CQI-table", "the Fit-rule", "the Nominal-table", "the combined
table" (Context-joint-500) or "re-tuned OLLA with the wider grid".

For Refit-3000 against EXF: ahead "A learner of the same kind as the offline learner, trained on its own operation,
beat the actor-critic; the gap is not a matter of learning from logs."; otherwise "The refit learner had no
consistent lead over the actor-critic."

**Title.** The words "the role of the packet size" stay in the title of the paper only if both (a) and (b) are ahead.

**Descriptive only:** means of all controllers under both counts (the count on arrival without any new search or
training); on-time ratio by packet size for every controller of part A, on the common packet set; goodput,
first-transmission error and weakest user (count on arrival); an interval that resamples traces and the four versions
together for (a) to (h); the learning curve of the refit learner on the ten validation traces; all frozen settings
with calibration scores and how each search ended.

## 7. Seeds

Set or run k adds 10,000 (k - 1), trace j adds j. Logs and calibration sets from 20,000,000; refit rounds from
21,000,000; bank MX from 22,000,000; bank MX-U from 23,000,000; new original bank from 24,000,000; tests and timing
from 25,000,000. All ranges are asserted disjoint from every earlier one and from each other (`mx_assert_seeds.m`).
Calibration of parts B uses the original calibration traces (600,000 and 610,000).

## 8. Order and execution

1. Plan, code, statistics, tests, timing; commit. **Stop 1.** The plan, the code and the statistics script are
   deposited publicly. No evaluation trace before the deposit.
2. Logs, models, searches, refit runs; freeze, hash and commit. **Stop 2**, without any score.
3. Passes and repeat checks; hash and commit the per-trace files; only then `mx_stats.py`.
4. **Stop 3.** Cases go to `Dataset/mx/mx_cases.csv`. The case registry and the manuscript are not edited.

No calibration score is printed before the tables are frozen. Nothing from evaluation traces is printed, plotted or
summarised before all passes are finished and hashed; checks on them print pass or fail only. No input list,
setting, grid, scheme list or test changes after results exist. No variant is added later.

**Execution** (`mx/mx_run.py`), as in NS: one MATLAB at a time, a fresh one for every search, log and pass, state
saved under a temporary name and renamed, the start method, stall watch and restart rule of `rc/rc_run.py`, and a
time limit of 1.5 times the estimate, set so that a search can reach its own limit of sweeps. After each pass,
traces 50, 100, ..., 500 are computed again in a fresh MATLAB; stored fields must be bit-identical. A test or a fit
that fails is retried once. Checks in every pass, pass or fail only: the invariants and the count of on-time packets
as in RC, and conservation (no packet receives more bits than its size, and it is complete exactly when its bits are
acknowledged).

## 9. Tests before the deposit (`mx_tests.m`, `mx_tests_py.py`)

1. Same simulator: with all sizes 12,000 the new evaluator and logger equal the old ones bit by bit (the logger in
   every old field; `size_pre` and `size_end` are the only extra ones) on calibration traces 1 to 20 (Fixed, Context-joint-500, Fit-rule, Fit-table, Nominal-table, LQ-M1fit1; log: traces 1 to 20 of
   `d1_log_r1b`).
2. Conservation with mixed sizes; the packet log agrees with `Q.okU`.
3. Sizes, channels and random numbers of a trace are the same for all controllers; sizes have the right shares,
   independent of user and time.
4. No LQ-nosize tree splits on columns 13, 14, 16 or 22; size and rest of a packet do not change the choice of the
   CQI-table, the Calibrated table or LQ-nosize; the rest does not change the choice of the Size-table. Before the
   deposit the parts on the learners were run on trial models (fitted to 20 trial traces), because the logs did not
   exist. No LQ-fullsize tree splits on columns 14, 16 or 22; the unsent rest does not change its choice, the full
   size can. Both are repeated on the four real LQ-nosize and the four real LQ-fullsize models before the freeze
   (`mx_run.py freeze` does so first). **If it fails there, the work stops and this is reported.**
5. CQI-table filled from the Nominal-table, and the Size-table with the same cells, equal the Nominal-table in the
   original scenario; a table with -2 everywhere equals Fixed.
6. With C1 and C2 off the evaluator is unchanged; with C1 on, another offset never changes who is served in that
   TTI; with C2 on, no transmission starts whose ACK would be late.
7. Refit round 1 with the seeds of log 1 reproduces the first 100 traces of `d1_log_r1b`; the fit on that whole log
   reproduces LQ-M1fit1 bit by bit; logs joined as rounds are keep their successor states.
8. Seed ranges disjoint.
9. A smoke run of every pass on calibration traces; self-test of the statistics reaching every label and every
   sentence.
10. Column 13 of LQ-fullsize: in every row of the trial log, and in every successor state, of the training inputs it is
    the size in the size table for that user and packet; so it is in the evaluator; with 12,000-bit packets it is 1 at
    every decision.
11. The freeze, run once on made-up search results in a temporary folder.

## 10. Not part of this check

No new tuning of the actor-critic, no published competitor such as SALAD, no other block sizes, no longer traces and
no training for the count on arrival. The paper states these as limits.

## 11. Hours, timed on the desktop before the deposit

Timed: ten candidates of every search (8.9 to 14.9 s a candidate), one log trace (0.12 s with the logging rule, 3.5 s
under model control), one trace of every pass and the largest fit (340,626 rows, 108 s). The passes were timed again
with the controllers of section 2 (58.9 s MX with 27 controllers, 61.1 s MX-U, 116.4 s new original bank) while another
program was using the processor: the new original bank, whose controllers had not changed, had taken 85 s on the idle
machine. The expected hours of the passes are the new times divided by 116.4 / 85; their time limits are set from the
uncorrected times.

| Jobs | Expected hours | Worst case |
|---|---|---|
| 4 logs and 12 models | 0.2 | 0.2 |
| CQI-table, 4 sets and the original one | 30 | 71 |
| Fit-table, 4 sets | 16 | 32 |
| Size-table, 4 sets | 16 | 32 |
| Calibrated table, Fit-rule, Fixed, OLLA-wide | 8 | 15 |
| Refit, 4 runs and their curves | 16 | 16 |
| 3 passes and repeat checks | 24 | 24 |
| Total | about 110 | about 190 |

The expected hours of the searches assume about 3 sweeps a start. The worst case is every cell searched, 6 sweeps
and 2 starts. The time limit of a search is 1.5 times its worst case, so that it can reach its own limit of sweeps.
