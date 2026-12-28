# RC: receiver-side counting check

Status: written before any full pass. This is an **extra check outside the deposited plan** (Amendment 17). It
cannot confirm the main claim and cannot replace any frozen result. No model is trained or refitted.

## 1. Why

A packet counts as on time when its ACKs are back. An ACK takes 8 TTIs, so with a 10-TTI deadline only
transmissions 0, 1 or 2 TTIs after the arrival can count, and no retransmission can help. The check asks whether
the learner still leads when a packet counts as soon as the user has received it.

## 2. Measurement

`rc/evalPolicy_rc.m` and `rc/evalPolicy_g6rc.m` are copies of `a17/evalPolicy_a17.m` and
`g6/evalPolicy_v17_g6.m` with a passive per-packet log (`rc/rc_pktlog.m`). The copies only insert lines
(`*.diff`). The log changes no state and draws no random number.

For a packet that arrives at TTI `arr` with deadline length D (10; 18 at G3):

- `t_rx`: the first TTI in which the useful bits of the successfully decoded blocks reach `pkt_bits`. The
  outcome of a block is read when it is sent. Each block counts once. **Decoding is taken as immediate.**
- `t_ack`: the TTI in which `harqFeedback_v17` reports the packet as completed.
- **RX count:** on time if `t_rx <= arr + D - 1`.
- **ACK count:** on time if `t_ack <= arr + D`.
- **Common packet set for both:** `arr > Q.countFrom` and `arr + D <= T`.

Logged per packet: user, arr, D, t_rx, t_ack, new transmissions, retransmissions, age of the last transmission
that was needed (`t_rx - arr`), and whether a needed block came by a retransmission.

Per trace and scheme: the original on-time ratio (unchanged code path), the ACK and RX ratios (pooled over
users), goodput, first-transmission error, the worst user's RX ratio, and the share of RX-on-time packets that
needed a retransmission.

## 3. Tests

1. Exact match (hard stop): the original ratio of every scheme on traces 1-20 of main, G2 and G3 equals the
   stored Amendment 17 value exactly. Repeated on all 500 traces inside each full pass.
2. Every packet on time by the ACK count is on time by the RX count.
3. Main and G2: no ACK-on-time packet needed a retransmission or a transmission later than 2 TTIs after the
   arrival. G3: none later than 10 TTIs.
4. Hand-made cases through the real HARQ functions (`rc_tests('hand')`): sent at age 0 with ACK; at age 3; NACK
   at 0 and repaired at 8 or 9; NACK at 2; two blocks with one lost, repaired or not.

5. On the calibration-seed traces, for every scheme and trace, the number of logged packets with
   `arr > countFrom` and a finite `t_ack` equals `sum(info.okU)`, the simulator's own count.

Tests 2 and 3 run on calibration-seed traces 600001-600020 before the passes, and on every trace of the passes.
Test 5 runs on the calibration-seed traces and, pass or fail only, on every scheme and trace of the four passes.

Added after Stop 1, before any RX search (author's decision):

6. `evalPolicy_g6rc.m`, calibration traces 1-20 of the rule searches, three stored rules (Fixed, OLLA-tuned,
   Context-joint-500), search environment and random numbers: tests 2, 3 and 5 (`rc_tests('inv6')`).
7. Same traces, the three stored rules through `evalPolicy_g6rc.m` and `evalPolicy_rc.m` with the same
   environment, channel and random numbers: ACK and RX counts per user are identical, in the search
   environment and in the Amendment 17 rule environment (`rc_tests('same')`). If they differ, the work stops and
   neither evaluator is adapted.
8. Repeat check, after the four passes: traces 50, 100, ..., 500 of every bank (main, rules, G2, G3) are
   computed again in a fresh MATLAB; every stored field is bit-identical, NaN equal to NaN (`rc_repeat`).
9. Before the statistics, the hash list of every bank has exactly its four files and all hashes match.

## 4. Part A: the same controllers, scored both ways

The scheme builders, banks, common random numbers and decision-draw slots of Amendment 17, unchanged.

| Bank | Schemes |
|---|---|
| main, 500 traces | LQ draws 1-4, L1-full draws 1-4, RF seeds 1-10, EXF seeds 1-10, the 7 frozen rules (smaller-log variants left out, all other slots unchanged) |
| G2, 500 traces | all schemes of `lq_schemes('g2')` |
| G3, 500 traces | all schemes of `lq_schemes('g3')` |

## 5. Part B: rules re-searched for the RX count (main scenario)

Same 500 calibration traces (`rng(600000 + j)`), grids and procedures as `stage_g6a.m` and `stage_g6b.m`
(`rc/rc_search.m`). Only the objective changes, to the pooled RX ratio on the common set.

- Fixed offset: 9 values, -5 to +3.
- Re-tuned OLLA: 10 targets by 3 steps.
- Calibrated table (Context-joint-500): coordinate ascent over offsets -4 to +2, up to 6 sweeps, over the 21
  cells that the stored counting pass marks as searched. **Simplification:** one start, the stored table of
  `cal500_tables.txt`, instead of the original four. The counting pass does not depend on the objective, so its
  stored output (`ctxj_cells.csv`) is used.

Check first: with the original objective the copied code must return the stored Fixed offset and OLLA setting,
and one sweep from the stored table must find no improvement. The RX settings are then saved, hashed
(`rx_rules.sha256`) and evaluated on the main bank in slots 41-43. (Those slot numbers belonged to the
smaller-log variants in Amendment 17; they are free here because the variants are left out.)

**The learner and online RL are not refitted for the RX count. This favours the rules.**

The inclusion of the table search is the author's decision, taken before any run of it. If it is left out, RC-2
has 8 tests; the reason is recorded here.

Decision on the table search: **included; decided by the author before any run**.

## 6. Statistics

`paper/analysis/rc_stats.py` imports `a17_stats.lq_family`: Wilcoxon signed-rank on paired traces, Holm within
a family, 95 % bootstrap of the relative margin (hierarchical over seeds and traces for RF and EXF, 10,000
resamples). A comparison is won when the Holm p is below 0.05 and the interval lies above zero.

| Family | Comparisons on the RX ratio | Tests |
|---|---|---|
| RC-1, main | each LQ draw against OLLA-tuned, Context-joint-500, RF, EXF | 16 |
| RC-2, main | each LQ draw against the three re-searched rules | 12 (8 without the table) |
| RC-3, G2 and G3 | each LQ draw against OLLA-tuned and Combined | 16 |

Verdict per family: **holds** if all tests are won; **partly** if some are won; **does not hold** if none is won.

For "partly", a comparator is named as led against only if all four draws are won. Every other comparator is
named as not led against, with the number of draws won.

Sentences:

- holds: "The offline learner also led when a packet counted as soon as it reached the user."
- partly: "When a packet counted as soon as it reached the user, the offline learner led against [named] but not
  against [named]."
- does not hold: "The advantage of the offline learner depended on counting packets at the ACK."

## 7. Order and rules

1. Code, this plan and the tests. **Stop 1:** report, with hours. Approved, with the additions marked here.
2. The added checks (tests 6 and 7 and the repeated tests), then a commit.
3. RX searches (`fixed:rx`, `olla:rx`, `table:rx`), `rc_freeze_rules(true)`, commit of the frozen settings and
   their hash.
4. Pass rules first, with the restart drill. Then main, G2, G3, then the repeat check.
5. Hash and commit all per-trace files. Only then `rc_stats.py`.
6. **Stop 2:** the three verdict tables (every draw: margin, interval, corrected p, traces won), the descriptive
   table, every deviation, every crash with time and position, and the commits.

Nothing from the evaluation traces is printed, plotted or summarised before all passes are finished and hashed.
The exact-match, okU and repeat checks print pass or fail only. A failed check, a value that differs or a
reached limit stops the work. No definition, scheme list or test changes after results exist.

**Execution (D15-8).** One MATLAB at a time, a fresh one for every bank and every search, output to a log file
only, no standby. Process memory is logged at the start and the end. Traces and search states are saved under
a temporary name and renamed when complete. The searches run serially.

**Restart rule** (`rc/rc_run.py`). After a crash, restart in a fresh MATLAB and go on from the saved traces.
Every crash is logged with its time and trace. Stop if the same trace crashes twice, or after **fifteen**
crashes in one job (five before Stop 1; raised by the author). Finished traces are not affected by a restart,
because every trace has its own seeds. A MATLAB error (a failed test, assertion or hash) is not a crash: it
stops at once. The same rule applies to a search, with its saved state in place of the trace, and to the repeat
check. A crash while MATLAB exits, after a job has written its final file, is logged and the job counts as
done; the final file of a pass (its hash list) is written only after the pass's checks. A test is retried once.

**Start of MATLAB** (after Stop 1, author's decision): as in `Dataset/a17/logs/run_phase5.py`, without `-wait`,
with `CREATE_NEW_PROCESS_GROUP`, and with its stall watch: 20 minutes without CPU use or log output stops the
process the runner started and counts as a crash. Phase 5 ran about 23 MATLAB hours this way on this PC without
a crash, so the faults of 28 Dec are not fully explained by the earlier record.

**Hash lists** `rc_<bank>.sha256` and `rx_rules.sha256` are written to a temporary name and renamed.

**Restart drill.** In the rules pass the MATLAB process is stopped once from outside after at least 20 finished
traces (`rc/rc_drill.py`). The runner logs it as `DRILL`, restarts and goes on. It is not a crash.

## 8. Crashes before Stop 1

MATLAB crashed twice in the exact-match test on 28 Dec 2026 (07:31:55 and 07:44:36, heap fault `0xc0000374` in
`ntdll.dll`, no reboot): once during main, then on the retry during G3, after main and G2 had passed. The same
fault is recorded in `AMENDMENTS.md` (D15-7 to D15-10, D16-5). **The author approved one more G3 attempt, an
exception to the retry-once rule**, alone in a fresh MATLAB. It passed. When the tests were then repeated, the
G2 invariant run passed and MATLAB crashed while exiting (10:33:05, same fault; `AMENDMENTS.md` D15-8 records
such exit crashes). It was not run again. The remaining tests were run after it.

The rule-search check for the table crashed once (11:18:01, same fault) after row 23 of 72 of its sweep. It was
retried once from the saved state and passed. In all, four MATLAB crashes occurred before Stop 1: 07:31:55,
07:44:36, 10:33:05 (on exit) and 11:18:01.

## 9. Hours, timed on this PC before Stop 1

| Job | Hours |
|---|---|
| Search: Fixed and OLLA | 0.1 |
| Search: table, one sweep 0.45 h, at most six | 2.7 at most |
| Pass main (35 schemes) | 3.1 |
| Pass G2 and G3 (11 schemes each) | 2.1 and 2.2 |
| Pass rules (3 schemes) | under 0.2 (not timed; inferred from the Fixed check) |
| Total | about 10.5 at most |

## 10. Record of the run (written after the results)

Outcome: RC-1 holds (16 of 16), RC-2 holds (12 of 12), RC-3 holds (16 of 16). Tables in
`Dataset/rc/rc_results.csv` and `rc_summary.txt`.

**Re-searched settings.** Fixed offset (-2) and OLLA (target 0.01, step 1.0 dB) are the stored settings, so
Fixed-RX and OLLA-RX are the same controllers as Fixed and OLLA-tuned, and the four OLLA-RX tests of RC-2 repeat
the four OLLA-tuned tests of RC-1. The OLLA setting is at the edge of its grid (lowest target, largest step).
The table search changed 14 of the 36 cells (5 sweeps; the last found no improvement).

**MATLAB crashes after Stop 1**, all `0xc0000374`, times as detected by the runner:

| Time (28-29 Dec) | Job | Position | Action |
|---|---|---|---|
| 14:56:26 | table:rx search | sweep 1, row not recorded | restarted from the saved state |
| 16:56:28 | table:rx search | on exit | setting already saved |
| 20:07:12 | pass main | on exit | pass already hashed |
| 21:06:35 | pass G2 | trace 237 | restarted |
| 23:01:43 | pass G3 | trace 164 | restarted |
| 00:28:05 | pass G3 | on exit | pass already hashed |

With the four before Stop 1 (section 8), ten in all. The drill of the rules pass (16:57:49, trace 21) is not
counted. No job reached a limit.

**Deviations.**
- `rc_stats.py` got the columns `traces_won`, `traces_lost`, `traces` after the first run of the statistics
  (asked for in the Stop 2 report). All other columns are unchanged.
- The hash list of each pass was written by the pass itself, before the repeat check. The repeat check ran
  after the four passes and before any commit of them.
- The runner uses `Optimized/v17x` as MATLAB's working directory (Phase 5 used the code folder) and looks for a
  stall every 5 s.
