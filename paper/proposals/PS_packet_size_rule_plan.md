# PS: rules that know the packet size

Status: written before any search and before any evaluation run of these rules. This is an **extra check outside
the deposited plan** (Amendment 17). **It was designed after the results of Amendment 17 and RC were known, and
the idea comes from what the learner does in its logged states.** It cannot confirm the main claim and cannot
replace any frozen result. No model is trained or refitted, and the learner is not run again: its stored
per-trace results are used.

## 1. Why

No rule in the paper uses the number of bits still to be sent, although the learner does. The tables also put all
useful TTIs of the window into one time range. This check tests whether a slightly smarter rule closes the gap.
The rules are meant to be strong. If one matches or beats the learner, it is reported.

## 2. What the rules may see

Only what the base station knows at TTI t: the reference CQI `ref`, the bits not yet sent `Q.tx_rem(i)`, the age
of the packet, its deadline, and for the Time-table the delay class, speed class and busy flag of `ctxj`. Never
`SINR_true`.

- **Fitting offset.** `q_fit` is the smallest CQI 1..15 with `tbsFromMCSandRB_v17(q_fit - 1, env.total_RB) >=
  Q.tx_rem(i)`; `g = q_fit - ref`; if no CQI carries the rest in one block, `g = Inf`.
- **Age.** `age = D - (Q.dl(i) - t + 1)`. This equals `t - Q.arr(i)` while the user holds a packet. The form with
  `Q.dl` is used so that the stored table stays an exact special case for users without a packet too.
- All rules choose an offset from -4 to +2; the CQI is then limited to 1..15. Retransmissions are not affected.
- **Phases.** D = deadline length, R = `env.harq_rtt` = 8. *Open:* `age <= D - R` (an ACK can still return in
  time). *Late:* `age > D - R`.

## 3. The rules

- **Fit-rule** (`[a b o]` per phase, six integers, `a <= b`): if `g <= b`, offset `max(a, g)`; else offset `o`.
  196 settings per phase. `a = b = o` in both phases is the Fixed rule.
- **Fit-table:** one offset per cell, 8 ranges of g (<= -4; -3; -2; -1; 0; +1; +2; >= +3, Inf included) by 4 age
  ranges. D = 10: age 0; 1; 2; 3+. D = 18: 0-2; 3-6; 7-10; 11+. Every Fit-rule is a special case.
- **Time-table** (main only): `ctxj` with age ranges 0; 1; 2; 3-4; 5-7; 8-9, by 2 delay classes, 3 speed
  classes and busy or not: 72 cells. No packet size. The stored table is a special case (slack `D - age`).

## 4. Calibration

| Point | Calibration traces | Rules | Environment |
|---|---|---|---|
| main | 500: `rng(600000 + j)`, common random numbers 610000 + j | all three | that of the stored searches |
| G2 | 200: 901000 + j, 911000 + j | Fit-rule, Fit-table | `a17_point('g2')` (14,000 bits) |
| G3 | 200: 902000 + j, 912000 + j | Fit-rule, Fit-table | `a17_point('g3')` (8,000 bits) |

Every rule is calibrated twice, as separate rules: **ACK version**, objective the original on-time ratio; **RX
version**, objective the pooled RX ratio on the common packet set. An improvement must exceed 1e-6, ties keep the
current value, candidates run in ascending order. A candidate equal to the current setting is not run again.

- **Fit-rule:** start `a = b = o` = stored Fixed offset of the point. All 196 settings of the open phase, then all
  196 of the late phase. Rounds until one changes nothing, at most 3.
- **Fit-table:** coordinate ascent as in `stage_g6b.m`, offsets -4..2, at most 6 sweeps, cells visited in
  ascending (g range, age range). Start 1: the best Fit-rule of the same version. Main also start 2: the Fixed
  offset in every cell; the better is kept, on a tie start 1.
- **Time-table:** the same ascent, cells visited in ascending (age range, delay, speed, busy), one start: the
  stored table (ACK) or the table re-searched in RC, `rx_rules.mat` after checking its hash (RX).
- **Sparse cells:** before a table search the scheduled new transmissions per cell are counted with the start
  table, after burn-in, as `stage_g6b.m` does. Cells below 200 decisions (500 traces) or 80 (200 traces) keep
  their start value. With two starts the counts of start 1 are used for both.

Each search records whether it ended by itself or at its limit. The settings are then frozen in
`Dataset/ps/ps_rules.mat` with a hash and committed **before any evaluation trace is run**.

## 5. Code

`ps/evalPolicy_ps.m` is `rc/evalPolicy_rc.m` with three new cases, `fitrule`, `fittab`, `timetab`
(`ps_make_copy.py`, insertions only, `evalPolicy_ps.diff`). Each case calls `ps_offsets` and writes into the
existing output `act` a code (cell, q_fit used or not, offset), which the decision log `sch_log` already stores.
This gives the decision counts and the q_fit share without any change outside the three cases.

## 6. Tests before any search (`ps/ps_tests.m`)

1. Fixed and Context-joint-500 through the new evaluator give their calibration scores (0.59530 and 0.60879),
   and the same ACK and RX counts per user as `evalPolicy_rc.m` on traces 1-20. Added: at G2 and G3 the stored
   Fixed and Combined rules give their stored calibration scores on the 200 traces.
2. Bit-identical on traces 1-20: Fit-rule with `a = b = o = -2` equals Fixed; a Fit-table filled from a Fit-rule
   equals that rule (three random settings, main and G3); the Time-table filled from the stored table equals
   the stored table. In the comparisons with a stored rule the `act` code is left out: a stored rule has none.
3. Hand-made cases for `q_fit`: a rest equal to a block size; one bit more; a rest above the largest block; a
   second block after a partial one; `Q.tx_rem` restored after a block that was given up.
4. Changing `SINR_true` at TTI t and later (the reported CQI unchanged) does not change any offset up to t.
5. Exact match on evaluation traces 1-20, pass or fail only: Fixed and Context-joint-500 (main), Combined
   (G2, G3) equal their stored Amendment 17 values.
6. Added: the scheme list of each pass, built with made-up settings, runs on one calibration trace with the
   planned slots (`ps_tests('smoke')`).

## 7. Evaluation

Banks, channels and common random numbers of Amendment 17: main, G2, G3, 500 traces each.

| Bank | New schemes | Slots | Stored rule run beside them |
|---|---|---|---|
| main | Fit-rule, Fit-table, Time-table, ACK and RX | 61 to 66 | Context-joint-500, its own slot |
| G2, G3 | Fit-rule, Fit-table, ACK and RX | 61 to 64 | Combined, its own slot |

The stored rule must equal its stored values on all 500 traces (hard stop). This shows that the pairing with the
learner's stored results is intact. Also required, pass or fail only: the invariants and the `okU` count of RC,
for every scheme and trace. Stored per trace: original, ACK and RX ratios, goodput, first-transmission error,
worst user, share of retransmissions, and the share of new transmissions of the open phase (after burn-in) that
use exactly `q_fit` (new rules only). Learner and RL values come from the stored files after checking their
hashes (`Dataset/a17/pertrace_{lqm,g2,g3}.csv`, `Dataset/rc/pertrace_rx_{main,g2,g3}.csv`).

## 8. Statistics (fixed now)

`paper/analysis/ps_stats.py` imports `a17_stats.lq_family`: Wilcoxon on paired traces, Holm within a family,
95 % bootstrap interval of the relative margin.

| Family | LQ (each of 4 draws) against | Measure | Tests |
|---|---|---|---|
| PS-1, main | the three rules, ACK version | original on-time ratio | 12 |
| PS-2, main | the three rules, RX version | RX ratio | 12 |
| PS-3, G2 and G3 | Fit-rule and Fit-table, ACK version | original on-time ratio | 16 |
| PS-4, G2 and G3 | Fit-rule and Fit-table, RX version | RX ratio | 16 |

56 tests. **In PS-2 and PS-4 the rules were calibrated for the RX count and the learner was not. This favours the
rules.**

Label per rule and point: **learner ahead** if all 4 draws win; **rule ahead** if all 4 lose; otherwise **not
settled**, with the number of wins, losses and undecided draws. Sentences, one per count, rule and point:

- learner ahead: "The offline learner also led over [rule]."
- not settled: "The offline learner had no consistent lead over [rule]."
- rule ahead: "[Rule] delivered more packets on time than the offline learner."

Descriptive, no test: the mean of every new rule beside all stored schemes under both counts; the share of the old
lead a new rule closes, `(new - best old rule) / (LQ - best old rule)` (best old rule in main: Rule for the
original ratio, Table-RX for the RX ratio; G2 and G3: Combined); margin and interval of the best new rule over
RF, EXF and L1-full (main only), under both counts; the frozen settings, their calibration scores and the q_fit
share. "Best" new rule means best on the calibration traces, never on the evaluation traces.

Report every result. No rule is weakened and none is added later. No rule, grid, scheme list or test changes
after results exist.

## 9. Order and execution

1. Code, this plan, tests, timing. **Stop 1.** The author may shorten the list of searches (`ps/ps_jobs.m`),
   only before any has run.
2. Searches; freeze and hash; commit. Then passes main, G2, G3, then the repeat check (traces 50, 100, ..., 500
   of every bank in a fresh MATLAB, all stored fields bit-identical).
3. Hash and commit the per-trace files. Only then `ps_stats.py`. **Stop 2.**

Nothing from the evaluation traces is printed, plotted or summarised before all passes are finished and hashed.

**Execution** (`ps/ps_run.py`), as in RC: one MATLAB at a time, a fresh one for every search and pass, output to a
log file only, state saved under a temporary name and renamed after every candidate block and every trace; the
start method, stall watch and restart rule of `rc/rc_run.py`: stop if the same trace or search step crashes twice,
or after fifteen crashes in one job. A crash is logged; a MATLAB error stops at once; a test is retried once. A
search or pass that takes more than 1.5 times its estimate is stopped and reported.

## 10. Hours, timed on this PC before Stop 1 (`ps_time`, 10 candidates per rule and point)

Seconds per candidate: main 11.7 (Fit-rule), 11.3 (Fit-table), 13.5 (Time-table); G2 4.7 and 4.4; G3 4.5 and 4.4.
The figures below assume that every search reaches its limit. Per job they are in `Dataset/ps/estimates.json`; a
job is stopped at 1.5 times its figure, all starts of the job counted together.

| Searches | Hours, at most |
|---|---|
| main, Fit-rule, two versions | 7.8 |
| main, Fit-table, two versions, two starts | 14.6 |
| main, Time-table, two versions (43 and 41 of 72 cells searched) | 11.5 |
| G2 and G3, both rules, two versions | 12.4 |
| Total | 46.3 |

The evaluation passes and the repeat check need well under 1 hour (7 and 5 schemes per bank).
Cells with enough decisions, counted with the Fixed offset everywhere: main 32 of 32, G2 32 of 32, G3 22 of 32
(the count with a search's own start table can differ; the G3 figure above assumes 32).

## 11. Before Stop 1: failures

- The first test run stopped on a path error in the new code (a RC function called before its folder was added).
  The call order was corrected in five files and all tests were run again.
- MATLAB heap crashes `0xc0000374` on 29 Dec: 08:54:24 (exact-match test), 09:24:06 (timing, main), 09:36:32
  (timing, G3). Each job passed on its one retry.
- The PC restarted without a clean shutdown between 08:55 and 09:18 (Windows event 41, no bug check). It cut the
  first timing run, which was started again from the beginning.
