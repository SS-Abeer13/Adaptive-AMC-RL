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
Test 5 runs on the calibration-seed traces only.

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

1. Code, this plan and the tests. **Stop 1:** report, with hours; the author decides about the table search.
2. Rule searches (check, then RX), freeze the settings.
3. Passes main, rules, G2, G3. Nothing from the evaluation traces is printed, plotted or summarised before all
   passes are finished and hashed. The exact-match check prints pass or fail only.
4. `rc_stats.py`; report every result.

A failure is retried once, then the work stops. No definition, scheme list or test changes after results exist.

**Execution (D15-8).** One MATLAB at a time, a fresh one for every bank and every search, output to a log file
only, no standby. Process memory is logged at the start and the end. Traces and search states are saved under
a temporary name and renamed when complete. The searches run serially.

**Restart rule for the full passes** (`rc/rc_run.py`). After a crash, restart in a fresh MATLAB and go on from
the saved traces. Every crash is logged with its time and trace. Stop if the same trace crashes twice, or
after five crashes in one bank. A MATLAB error (a failed test, assertion or hash) is not a crash: it stops
at once. The same rule applies to a search, with its saved state in place of the trace. A crash while MATLAB
exits, after a job has written its final file, is logged and the job counts as done; the final file of a pass
(its hash list) is written only after the pass's checks.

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
