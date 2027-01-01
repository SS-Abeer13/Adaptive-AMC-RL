# NS: report at Stop 2

Extra check outside the deposited plan, designed after the results of Amendment 17, RC and PS were known. It cannot confirm the main claim and cannot replace any frozen result. Main scenario, 500 traces.

## Reading of the result (section 8 of the plan, fixed before the searches)

The visible columns also give a rough idea of the amount left. A regression on the visible state columns, trained on the logs of draws 1 and 2 and scored on draws 3 and 4 (partly sent packets, open phase), had an R2 of 0.65 and a mean absolute error of about 1,200 bits, against about 2,250 bits when the median is always guessed. The implied smallest fitting MCS was right in 37 % and 38 % of the decisions, against 23 % and 24 % for the most common one. LQ-hid is therefore not told the remaining size, but it can estimate it roughly. How to read the result, fixed now: if LQ-hid stays close to LQ, this does not show that the remaining size is useless, because the learner may have estimated it. If LQ-hid falls, the loss is what the exact value adds beyond that estimate. The Nominal-table has less information than LQ-hid: it sees only the reference CQI, the packet's age and the fixed packet size. A lead of LQ-hid over it can come from the other inputs.

## Limits

- All packets have the same size. The check shows what knowing the remaining size adds, not what happens when packet sizes vary and are unknown.
- In NS-2 the rules were calibrated for the RX count and the learner was not. This favours the rules.

## Labels and sentences

- NS-1 | ACK | against LQ: behind (0 wins, 4 losses, 0 undecided). "Without the remaining packet size, the offline learner delivered fewer packets on time."
- NS-1 | ACK | against Nominal-table-ACK: behind (0 wins, 4 losses, 0 undecided). "Without the remaining packet size, the offline learner delivered fewer packets on time than the Nominal-table."
- NS-1 | ACK | against Fit-table-ACK: behind (0 wins, 4 losses, 0 undecided). "Without the remaining packet size, the offline learner delivered fewer packets on time than the Fit-table."
- NS-1 | ACK | against Time-table-ACK: ahead (4 wins, 0 losses, 0 undecided). "Without the remaining packet size, the offline learner still led over the Time-table."
- NS-1 | ACK | against Rule: ahead (4 wins, 0 losses, 0 undecided). "Without the remaining packet size, the offline learner still led over the Rule."
- NS-2 | RX | against LQ: not settled (0 wins, 3 losses, 1 undecided). "Hiding the remaining packet size had no consistent effect on the offline learner."
- NS-2 | RX | against Nominal-table-RX: behind (0 wins, 4 losses, 0 undecided). "Without the remaining packet size, the offline learner delivered fewer packets on time than the Nominal-table."
- NS-2 | RX | against Fit-table-RX: behind (0 wins, 4 losses, 0 undecided). "Without the remaining packet size, the offline learner delivered fewer packets on time than the Fit-table."
- NS-2 | RX | against Time-table-RX: ahead (4 wins, 0 losses, 0 undecided). "Without the remaining packet size, the offline learner still led over the Time-table."
- NS-2 | RX | against Table-RX: ahead (4 wins, 0 losses, 0 undecided). "Without the remaining packet size, the offline learner still led over the Table-RX."
- NS-3 | ACK | Nominal-table-ACK vs Fit-table-ACK: loss. "The rule also lost on-time packets when it knew only the full packet size."
- NS-3 | RX | Nominal-table-RX vs Fit-table-RX: loss. "The rule also lost on-time packets when it knew only the full packet size."

## The 42 tests

Margin and 95 % interval: relative difference of the first scheme against the second, in percent. p: after Holm within the family.

| Family | Comparison | Draw | Margin | 95 % interval | Holm p | Won | Lost | Verdict |
|---|---|---|---|---|---|---|---|---|
| NS-1 | LQ-hid vs LQ | 1 | -1.35 | -1.61 to -1.11 | 9.8e-22 | 159 | 319 | loss |
| NS-1 | LQ-hid vs LQ | 2 | -0.75 | -0.95 to -0.55 | 1.8e-12 | 177 | 294 | loss |
| NS-1 | LQ-hid vs LQ | 3 | -1.91 | -2.20 to -1.63 | 1.2e-31 | 124 | 354 | loss |
| NS-1 | LQ-hid vs LQ | 4 | -0.83 | -1.06 to -0.60 | 1.2e-10 | 187 | 284 | loss |
| NS-1 | LQ-hid vs Nominal-table-ACK | 1 | -2.47 | -2.84 to -2.12 | 2.3e-32 | 88 | 317 | loss |
| NS-1 | LQ-hid vs Nominal-table-ACK | 2 | -1.88 | -2.20 to -1.56 | 1.7e-23 | 104 | 306 | loss |
| NS-1 | LQ-hid vs Nominal-table-ACK | 3 | -3.03 | -3.41 to -2.66 | 2.8e-43 | 83 | 347 | loss |
| NS-1 | LQ-hid vs Nominal-table-ACK | 4 | -1.95 | -2.29 to -1.63 | 2.1e-24 | 107 | 294 | loss |
| NS-1 | LQ-hid vs Fit-table-ACK | 1 | -3.49 | -3.97 to -3.03 | 4.1e-37 | 97 | 344 | loss |
| NS-1 | LQ-hid vs Fit-table-ACK | 2 | -2.90 | -3.34 to -2.47 | 1e-30 | 108 | 320 | loss |
| NS-1 | LQ-hid vs Fit-table-ACK | 3 | -4.04 | -4.53 to -3.56 | 2e-45 | 74 | 363 | loss |
| NS-1 | LQ-hid vs Fit-table-ACK | 4 | -2.97 | -3.43 to -2.54 | 1.1e-30 | 111 | 317 | loss |
| NS-1 | LQ-hid vs Time-table-ACK | 1 | +14.84 | +13.99 to +15.68 | 1.1e-78 | 478 | 12 | win |
| NS-1 | LQ-hid vs Time-table-ACK | 2 | +15.54 | +14.67 to +16.38 | 1.1e-80 | 486 | 7 | win |
| NS-1 | LQ-hid vs Time-table-ACK | 3 | +14.19 | +13.35 to +15.03 | 5.5e-77 | 476 | 17 | win |
| NS-1 | LQ-hid vs Time-table-ACK | 4 | +15.45 | +14.58 to +16.30 | 1.1e-79 | 481 | 9 | win |
| NS-1 | LQ-hid vs Rule | 1 | +17.24 | +16.38 to +18.12 | 4e-81 | 488 | 8 | win |
| NS-1 | LQ-hid vs Rule | 2 | +17.95 | +17.07 to +18.87 | 1.1e-81 | 493 | 5 | win |
| NS-1 | LQ-hid vs Rule | 3 | +16.57 | +15.71 to +17.45 | 5.5e-80 | 486 | 9 | win |
| NS-1 | LQ-hid vs Rule | 4 | +17.86 | +16.98 to +18.76 | 2.7e-81 | 488 | 8 | win |
| NS-2 | LQ-hid vs LQ | 1 | -0.23 | -0.46 to +0.00 | 0.082 | 219 | 247 | no difference |
| NS-2 | LQ-hid vs LQ | 2 | -0.90 | -1.12 to -0.68 | 1e-12 | 163 | 299 | loss |
| NS-2 | LQ-hid vs LQ | 3 | -0.72 | -1.00 to -0.44 | 2.7e-05 | 202 | 274 | loss |
| NS-2 | LQ-hid vs LQ | 4 | -0.97 | -1.22 to -0.73 | 3.2e-12 | 177 | 295 | loss |
| NS-2 | LQ-hid vs Nominal-table-RX | 1 | -1.75 | -2.09 to -1.40 | 3.3e-20 | 113 | 284 | loss |
| NS-2 | LQ-hid vs Nominal-table-RX | 2 | -2.41 | -2.76 to -2.06 | 9.1e-32 | 89 | 310 | loss |
| NS-2 | LQ-hid vs Nominal-table-RX | 3 | -2.23 | -2.60 to -1.87 | 6.8e-27 | 104 | 300 | loss |
| NS-2 | LQ-hid vs Nominal-table-RX | 4 | -2.48 | -2.85 to -2.12 | 7.3e-31 | 86 | 331 | loss |
| NS-2 | LQ-hid vs Fit-table-RX | 1 | -3.50 | -3.89 to -3.10 | 3.6e-46 | 66 | 360 | loss |
| NS-2 | LQ-hid vs Fit-table-RX | 2 | -4.15 | -4.54 to -3.76 | 3.7e-57 | 47 | 388 | loss |
| NS-2 | LQ-hid vs Fit-table-RX | 3 | -3.97 | -4.38 to -3.58 | 1.9e-53 | 60 | 372 | loss |
| NS-2 | LQ-hid vs Fit-table-RX | 4 | -4.22 | -4.63 to -3.82 | 1.2e-55 | 52 | 383 | loss |
| NS-2 | LQ-hid vs Time-table-RX | 1 | +3.55 | +3.04 to +4.08 | 9.4e-34 | 337 | 107 | win |
| NS-2 | LQ-hid vs Time-table-RX | 2 | +2.86 | +2.34 to +3.38 | 2.1e-22 | 307 | 124 | win |
| NS-2 | LQ-hid vs Time-table-RX | 3 | +3.04 | +2.57 to +3.52 | 1.3e-28 | 316 | 112 | win |
| NS-2 | LQ-hid vs Time-table-RX | 4 | +2.78 | +2.26 to +3.32 | 6.2e-22 | 308 | 141 | win |
| NS-2 | LQ-hid vs Table-RX | 1 | +4.00 | +3.46 to +4.55 | 1.1e-37 | 337 | 102 | win |
| NS-2 | LQ-hid vs Table-RX | 2 | +3.30 | +2.77 to +3.84 | 2.9e-27 | 319 | 124 | win |
| NS-2 | LQ-hid vs Table-RX | 3 | +3.49 | +2.99 to +3.98 | 7.5e-33 | 336 | 102 | win |
| NS-2 | LQ-hid vs Table-RX | 4 | +3.22 | +2.67 to +3.78 | 1.2e-25 | 314 | 133 | win |
| NS-3 | Nominal-table-ACK vs Fit-table-ACK | - | -1.04 | -1.39 to -0.70 | 5.3e-07 | 163 | 243 | loss |
| NS-3 | Nominal-table-RX vs Fit-table-RX | - | -1.78 | -2.05 to -1.51 | 1.1e-28 | 93 | 300 | loss |

## Descriptive, no test

In the shares of the smallest fitting CQI, LQ is the rerun LQ-M1fit1 only; LQ-hid is pooled over its 4 models.

```text
Means, % (original on-time ratio | RX ratio):
LQ | 71.12 | 83.56
LQ-hid | 70.26 | 82.97
Nominal-table-ACK | 71.94 | 83.17
Nominal-table-RX | 68.78 | 84.85
Fit-table-ACK | 72.70 | 83.99
Fit-table-RX | 65.92 | 86.39
Fit-rule-ACK | 71.98 | 83.60
Fit-rule-RX | 69.78 | 85.99
Time-table-ACK | 61.10 | 76.54
Time-table-RX | 56.89 | 80.51
Rule | 59.85 | 78.28
Table-RX | - | 80.17

2 x 2, ACK count, %:
group | remaining size not used | remaining size used
Rules | Rule 59.85; Time-table 61.10; Nominal-table 71.94 | Fit-rule 71.98; Fit-table 72.70
Offline learner | LQ-hid 70.26 | LQ 71.12

2 x 2, RX count, %:
group | remaining size not used | remaining size used
Rules | Table-RX 80.17; Time-table 80.51; Nominal-table 84.85 | Fit-rule 85.99; Fit-table 86.39
Offline learner | LQ-hid 82.97 | LQ 83.56

Share of the lead that is left (R = Rule for ACK, Table-RX for RX):
ACK | learner, (LQ-hid - R) / (LQ - R): 0.92
ACK | rule, (Nominal-table - R) / (Fit-table - R): 0.94
RX | learner, (LQ-hid - R) / (LQ - R): 0.83
RX | rule, (Nominal-table - R) / (Fit-table - R): 0.75

Share sent with the smallest fitting CQI, open phase, % (untouched | partly sent) [decisions]:
LQ | 45.01 | 30.67 | [36515 | 3453]
LQ-hid | 44.99 | 10.72 | [145504 | 15368]
Nominal-table-ACK | 45.51 | 18.18 | [36776 | 5186]
Nominal-table-RX | 39.04 | 23.45 | [36477 | 4542]

Frozen Nominal-tables (8 ranges of g x 4 age ranges), calibration scores and search ends:
Nominal-table-ACK | calibration 72.653 | ended by itself | start kept 1 | cells searched 18 of 32 | table [[-4, -4, -4, -4], [-3, -3, -3, -3], [-2, -2, -2, -4], [-1, -1, -1, -4], [0, 0, 0, -4], [1, -1, 1, -4], [-4, 0, 0, -2], [1, 2, 2, -4]]
Nominal-table-RX | calibration 85.351 | ended by itself | start kept 2 | cells searched 23 of 32 | table [[-4, -2, -2, -2], [-3, -2, -2, -2], [-2, -2, -2, -2], [-1, -4, -3, -4], [0, -2, -4, -3], [-2, -3, -3, -3], [-1, -1, -2, -2], [1, 1, -3, 0]]
```

## Deviations and choices

- After Stop 1 and before any search, on the author's instruction: one paragraph added to section 8 of the plan, and the search estimates raised to 4.3 h (ACK) and 4.8 h (RX). No code, model, table grid or test changed.
- Reported at Stop 1: training used `review28/venv_pinned`; the evaluator copy has three passive counting lines beside the one new case; the exact match with stored values checks the ACK and RX ratios as well as the original one.
- The smallest-CQI shares are pooled over traces and draws.
- Not committed: `check_fit/` (refits with nothing hidden) and `bank_main/` (per-trace stores).

## Execution

- Crashes: none. No job was restarted or stopped at its time limit.
- ACK search 3.2 h, RX search 3.7 h, both ended by themselves. Pass 2.4 h (estimate 2.3 h). Repeat check: PASS, traces 50, 100, ..., 500 bit-identical.
- Stored schemes exact match on 500 traces: PASS. Invariants and okU count: PASS.

## Commits

| Commit | Content |
|---|---|
| 8441bad | plan, code, models, tests, timings |
| 1811ee3 | reading of the result and search time limits, before the searches |
| e51a047 | frozen tables (pushed before the pass) |
| 4091d0a | per-trace files and repeat check |
| 0a79df7 | statistics and cases |
