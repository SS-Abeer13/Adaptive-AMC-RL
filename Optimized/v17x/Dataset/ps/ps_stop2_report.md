# PS, stop 2: rules that know the packet size

Extra check outside the deposited plan. It was designed after the results of Amendment 17 and RC were known.
It cannot confirm the main claim or replace a frozen result.

## Labels and sentences

- PS-1 | ACK | main | Fit-rule-ACK: rule ahead (0 wins, 4 losses, 0 undecided). "The Fit-rule delivered more packets on time than the offline learner."
- PS-1 | ACK | main | Fit-table-ACK: rule ahead (0 wins, 4 losses, 0 undecided). "The Fit-table delivered more packets on time than the offline learner."
- PS-1 | ACK | main | Time-table-ACK: learner ahead (4 wins, 0 losses, 0 undecided). "The offline learner also led over the Time-table."
- PS-2 | RX | main | Fit-rule-RX: rule ahead (0 wins, 4 losses, 0 undecided). "The Fit-rule delivered more packets on time than the offline learner."
- PS-2 | RX | main | Fit-table-RX: rule ahead (0 wins, 4 losses, 0 undecided). "The Fit-table delivered more packets on time than the offline learner."
- PS-2 | RX | main | Time-table-RX: learner ahead (4 wins, 0 losses, 0 undecided). "The offline learner also led over the Time-table."
- PS-3 | ACK | G2 | Fit-rule-ACK: not settled (1 wins, 3 losses, 0 undecided). "The offline learner had no consistent lead over the Fit-rule."
- PS-3 | ACK | G2 | Fit-table-ACK: rule ahead (0 wins, 4 losses, 0 undecided). "The Fit-table delivered more packets on time than the offline learner."
- PS-3 | ACK | G3 | Fit-rule-ACK: rule ahead (0 wins, 4 losses, 0 undecided). "The Fit-rule delivered more packets on time than the offline learner."
- PS-3 | ACK | G3 | Fit-table-ACK: rule ahead (0 wins, 4 losses, 0 undecided). "The Fit-table delivered more packets on time than the offline learner."
- PS-4 | RX | G2 | Fit-rule-RX: rule ahead (0 wins, 4 losses, 0 undecided). "The Fit-rule delivered more packets on time than the offline learner."
- PS-4 | RX | G2 | Fit-table-RX: rule ahead (0 wins, 4 losses, 0 undecided). "The Fit-table delivered more packets on time than the offline learner."
- PS-4 | RX | G3 | Fit-rule-RX: rule ahead (0 wins, 4 losses, 0 undecided). "The Fit-rule delivered more packets on time than the offline learner."
- PS-4 | RX | G3 | Fit-table-RX: rule ahead (0 wins, 4 losses, 0 undecided). "The Fit-table delivered more packets on time than the offline learner."

## The 56 tests

Margin: learner relative to rule, %. p: Holm-corrected within its family. Won/lost: traces out of 500, from the learner's side.

| Family | Point | Rule | Draw | Learner % | Rule % | Margin % | 95 % interval | Corrected p | Won | Lost | Verdict (learner) |
|---|---|---|---|---|---|---|---|---|---|---|---|
| PS-1 | main | Fit-rule-ACK | 1 | 71.08 | 71.98 | -1.25 | [-1.50, -0.99] | 2.6e-18 | 113 | 274 | loss |
| PS-1 | main | Fit-rule-ACK | 2 | 70.99 | 71.98 | -1.37 | [-1.57, -1.16] | 3.3e-27 | 73 | 284 | loss |
| PS-1 | main | Fit-rule-ACK | 3 | 70.98 | 71.98 | -1.39 | [-1.67, -1.10] | 4.6e-18 | 109 | 279 | loss |
| PS-1 | main | Fit-rule-ACK | 4 | 71.44 | 71.98 | -0.74 | [-0.98, -0.50] | 2.6e-08 | 134 | 229 | loss |
| PS-1 | main | Fit-table-ACK | 1 | 71.08 | 72.70 | -2.22 | [-2.65, -1.82] | 5.2e-21 | 121 | 316 | loss |
| PS-1 | main | Fit-table-ACK | 2 | 70.99 | 72.70 | -2.35 | [-2.79, -1.91] | 6.5e-21 | 133 | 301 | loss |
| PS-1 | main | Fit-table-ACK | 3 | 70.98 | 72.70 | -2.36 | [-2.78, -1.95] | 6.9e-23 | 117 | 304 | loss |
| PS-1 | main | Fit-table-ACK | 4 | 71.44 | 72.70 | -1.72 | [-2.12, -1.34] | 1.2e-15 | 138 | 281 | loss |
| PS-1 | main | Time-table-ACK | 1 | 71.08 | 61.10 | 16.34 | [15.48, 17.19] | 3.3e-81 | 488 | 7 | win |
| PS-1 | main | Time-table-ACK | 2 | 70.99 | 61.10 | 16.19 | [15.31, 17.08] | 2e-80 | 483 | 10 | win |
| PS-1 | main | Time-table-ACK | 3 | 70.98 | 61.10 | 16.18 | [15.31, 17.04] | 1.7e-80 | 482 | 11 | win |
| PS-1 | main | Time-table-ACK | 4 | 71.44 | 61.10 | 16.94 | [16.06, 17.80] | 9.4e-82 | 491 | 7 | win |
| PS-2 | main | Fit-rule-RX | 1 | 83.55 | 85.99 | -2.83 | [-3.17, -2.51] | 6.2e-43 | 67 | 351 | loss |
| PS-2 | main | Fit-rule-RX | 2 | 83.03 | 85.99 | -3.44 | [-3.77, -3.11] | 6.8e-55 | 46 | 381 | loss |
| PS-2 | main | Fit-rule-RX | 3 | 83.89 | 85.99 | -2.45 | [-2.77, -2.12] | 1.9e-35 | 76 | 321 | loss |
| PS-2 | main | Fit-rule-RX | 4 | 83.79 | 85.99 | -2.56 | [-2.87, -2.26] | 5.3e-42 | 69 | 329 | loss |
| PS-2 | main | Fit-table-RX | 1 | 83.55 | 86.39 | -3.29 | [-3.66, -2.93] | 8.9e-46 | 76 | 359 | loss |
| PS-2 | main | Fit-table-RX | 2 | 83.03 | 86.39 | -3.90 | [-4.27, -3.53] | 1.4e-55 | 56 | 391 | loss |
| PS-2 | main | Fit-table-RX | 3 | 83.89 | 86.39 | -2.90 | [-3.26, -2.55] | 3.7e-40 | 79 | 327 | loss |
| PS-2 | main | Fit-table-RX | 4 | 83.79 | 86.39 | -3.02 | [-3.37, -2.68] | 7.9e-44 | 70 | 350 | loss |
| PS-2 | main | Time-table-RX | 1 | 83.55 | 80.51 | 3.78 | [3.24, 4.32] | 1.6e-35 | 333 | 105 | win |
| PS-2 | main | Time-table-RX | 2 | 83.03 | 80.51 | 3.13 | [2.58, 3.68] | 4.4e-25 | 312 | 123 | win |
| PS-2 | main | Time-table-RX | 3 | 83.89 | 80.51 | 4.19 | [3.66, 4.72] | 1.2e-42 | 347 | 92 | win |
| PS-2 | main | Time-table-RX | 4 | 83.79 | 80.51 | 4.07 | [3.53, 4.63] | 7.9e-39 | 343 | 103 | win |
| PS-3 | G2 | Fit-rule-ACK | 1 | 65.69 | 66.00 | -0.46 | [-0.84, -0.09] | 0.039 | 184 | 232 | loss |
| PS-3 | G2 | Fit-rule-ACK | 2 | 65.34 | 66.00 | -1.00 | [-1.36, -0.63] | 7.1e-06 | 171 | 256 | loss |
| PS-3 | G2 | Fit-rule-ACK | 3 | 66.29 | 66.00 | 0.45 | [0.06, 0.85] | 0.047 | 223 | 199 | win |
| PS-3 | G2 | Fit-rule-ACK | 4 | 65.42 | 66.00 | -0.87 | [-1.27, -0.46] | 0.00014 | 175 | 252 | loss |
| PS-3 | G2 | Fit-table-ACK | 1 | 65.69 | 67.09 | -2.08 | [-2.53, -1.63] | 2.1e-17 | 137 | 289 | loss |
| PS-3 | G2 | Fit-table-ACK | 2 | 65.34 | 67.09 | -2.61 | [-3.08, -2.13] | 6.7e-22 | 135 | 305 | loss |
| PS-3 | G2 | Fit-table-ACK | 3 | 66.29 | 67.09 | -1.18 | [-1.61, -0.76] | 2.9e-07 | 169 | 264 | loss |
| PS-3 | G2 | Fit-table-ACK | 4 | 65.42 | 67.09 | -2.48 | [-2.97, -1.99] | 8e-20 | 139 | 311 | loss |
| PS-3 | G3 | Fit-rule-ACK | 1 | 93.87 | 94.41 | -0.57 | [-0.75, -0.39] | 1.4e-10 | 97 | 214 | loss |
| PS-3 | G3 | Fit-rule-ACK | 2 | 94.11 | 94.41 | -0.31 | [-0.48, -0.15] | 0.00011 | 112 | 186 | loss |
| PS-3 | G3 | Fit-rule-ACK | 3 | 93.72 | 94.41 | -0.73 | [-0.92, -0.54] | 4.7e-13 | 85 | 222 | loss |
| PS-3 | G3 | Fit-rule-ACK | 4 | 93.87 | 94.41 | -0.57 | [-0.76, -0.39] | 1.4e-10 | 88 | 208 | loss |
| PS-3 | G3 | Fit-table-ACK | 1 | 93.87 | 94.39 | -0.55 | [-0.71, -0.39] | 5e-11 | 97 | 217 | loss |
| PS-3 | G3 | Fit-table-ACK | 2 | 94.11 | 94.39 | -0.29 | [-0.45, -0.14] | 0.00011 | 117 | 192 | loss |
| PS-3 | G3 | Fit-table-ACK | 3 | 93.72 | 94.39 | -0.71 | [-0.90, -0.53] | 3.9e-13 | 85 | 216 | loss |
| PS-3 | G3 | Fit-table-ACK | 4 | 93.87 | 94.39 | -0.55 | [-0.71, -0.39] | 1.4e-10 | 83 | 214 | loss |
| PS-4 | G2 | Fit-rule-RX | 1 | 80.11 | 82.60 | -3.02 | [-3.43, -2.63] | 4e-36 | 87 | 333 | loss |
| PS-4 | G2 | Fit-rule-RX | 2 | 80.21 | 82.60 | -2.90 | [-3.27, -2.52] | 2.5e-36 | 94 | 341 | loss |
| PS-4 | G2 | Fit-rule-RX | 3 | 80.49 | 82.60 | -2.56 | [-2.94, -2.18] | 1.2e-29 | 103 | 318 | loss |
| PS-4 | G2 | Fit-rule-RX | 4 | 80.66 | 82.60 | -2.35 | [-2.72, -1.99] | 1.4e-28 | 104 | 317 | loss |
| PS-4 | G2 | Fit-table-RX | 1 | 80.11 | 83.52 | -4.09 | [-4.51, -3.67] | 5.1e-52 | 58 | 377 | loss |
| PS-4 | G2 | Fit-table-RX | 2 | 80.21 | 83.52 | -3.96 | [-4.36, -3.57] | 6.3e-54 | 54 | 386 | loss |
| PS-4 | G2 | Fit-table-RX | 3 | 80.49 | 83.52 | -3.63 | [-4.02, -3.23] | 1.6e-49 | 68 | 351 | loss |
| PS-4 | G2 | Fit-table-RX | 4 | 80.66 | 83.52 | -3.42 | [-3.81, -3.04] | 1.5e-47 | 72 | 360 | loss |
| PS-4 | G3 | Fit-rule-RX | 1 | 96.27 | 96.79 | -0.53 | [-0.69, -0.39] | 5.6e-11 | 52 | 150 | loss |
| PS-4 | G3 | Fit-rule-RX | 2 | 96.56 | 96.79 | -0.24 | [-0.38, -0.10] | 0.0002 | 68 | 121 | loss |
| PS-4 | G3 | Fit-rule-RX | 3 | 96.29 | 96.79 | -0.51 | [-0.67, -0.36] | 8.4e-09 | 63 | 153 | loss |
| PS-4 | G3 | Fit-rule-RX | 4 | 96.33 | 96.79 | -0.48 | [-0.63, -0.33] | 2.6e-08 | 63 | 146 | loss |
| PS-4 | G3 | Fit-table-RX | 1 | 96.27 | 96.89 | -0.64 | [-0.79, -0.49] | 1.2e-14 | 44 | 152 | loss |
| PS-4 | G3 | Fit-table-RX | 2 | 96.56 | 96.89 | -0.35 | [-0.47, -0.22] | 8.8e-08 | 61 | 134 | loss |
| PS-4 | G3 | Fit-table-RX | 3 | 96.29 | 96.89 | -0.62 | [-0.77, -0.48] | 3.7e-13 | 53 | 164 | loss |
| PS-4 | G3 | Fit-table-RX | 4 | 96.33 | 96.89 | -0.58 | [-0.74, -0.43] | 1.2e-11 | 53 | 152 | loss |

## Descriptive tables and frozen settings

Fit-rule settings are [a, b, o] for the open phase, then the late phase (see the plan).

```
Means, % (original on-time ratio | RX ratio):
main | Fit-table-ACK | 72.70 | 83.99
main | Fit-rule-ACK | 71.98 | 83.60
main | LQ | 71.12 | 83.56
main | L1-full | 70.39 | 84.03
main | LQ-n250 | 70.33 | -
main | Fit-rule-RX | 69.78 | 85.99
main | LQ-n125 | 69.54 | -
main | LQ-n50 | 69.19 | -
main | Fit-table-RX | 65.92 | 86.39
main | EXF | 62.55 | 76.67
main | Time-table-ACK | 61.10 | 76.54
main | RF | 60.84 | 75.77
main | Rule | 59.85 | 78.28
main | Context-joint-500 | 59.76 | 77.83
main | Context | 59.18 | 78.87
main | Fixed-RX | 58.95 | 79.90
main | Fixed | 58.95 | 79.90
main | Table-RX | 57.41 | 80.17
main | Time-table-RX | 56.89 | 80.51
main | OLLA-RX | 55.71 | 75.14
main | OLLA-tuned | 55.71 | 75.14
main | OLLA | 53.78 | 72.60
main | Multi-OLLA | 53.78 | 72.65
G2 | Fit-table-ACK | 67.09 | 80.19
G2 | Fit-rule-ACK | 66.00 | 79.78
G2 | LQ | 65.69 | 80.37
G2 | Fit-rule-RX | 61.14 | 82.60
G2 | Fit-table-RX | 60.44 | 83.52
G2 | NR-G10 | 54.86 | 74.89
G2 | Combined | 54.11 | 73.37
G2 | OLLA-tuned | 51.05 | 71.17
G3 | Fit-rule-ACK | 94.41 | 96.86
G3 | Fit-table-ACK | 94.39 | 96.91
G3 | Fit-table-RX | 94.38 | 96.89
G3 | Fit-rule-RX | 94.37 | 96.79
G3 | LQ | 93.89 | 96.36
G3 | NR-G10 | 90.89 | 94.69
G3 | Combined | 89.96 | 93.99
G3 | OLLA-tuned | 85.44 | 91.41

Share of the old lead closed, (new - best old rule) / (LQ - best old rule):
main | ACK | Fit-rule-ACK against Rule: 1.08
main | ACK | Fit-table-ACK against Rule: 1.14
main | ACK | Time-table-ACK against Rule: 0.11
main | RX | Fit-rule-RX against Table-RX: 1.71
main | RX | Fit-table-RX against Table-RX: 1.83
main | RX | Time-table-RX against Table-RX: 0.10
G2 | ACK | Fit-rule-ACK against Combined: 1.03
G2 | ACK | Fit-table-ACK against Combined: 1.12
G2 | RX | Fit-rule-RX against Combined: 1.32
G2 | RX | Fit-table-RX against Combined: 1.45
G3 | ACK | Fit-rule-ACK against Combined: 1.13
G3 | ACK | Fit-table-ACK against Combined: 1.13
G3 | RX | Fit-rule-RX against Combined: 1.18
G3 | RX | Fit-table-RX against Combined: 1.22

Best new rule (highest calibration score) against RF, EXF and L1-full, main: margin % [95 %]:
ACK | Fit-table-ACK against RF: 19.50 [17.21, 21.66]
ACK | Fit-table-ACK against EXF: 16.22 [14.70, 17.89]
ACK | Fit-table-ACK against L1-full: 3.28 [2.89, 3.69]
RX | Fit-table-RX against RF: 14.02 [12.32, 15.79]
RX | Fit-table-RX against EXF: 12.69 [11.11, 14.48]
RX | Fit-table-RX against L1-full: 2.81 [2.44, 3.18]

Frozen settings, calibration scores and share of q_fit in the open phase (evaluation):
main | Fit-rule-ACK | calibration 72.843 | ended by itself | q_fit share 52.94 | setting [[-4, 2, 0], [-4, -3, -4]]
main | Fit-rule-RX | calibration 86.200 | ended by itself | q_fit share 40.48 | setting [[-4, 0, -1], [-4, 1, -1]]
main | Fit-table-ACK | calibration 73.502 | ended by itself | q_fit share 46.47 | setting [[-4, -4, -4, -4], [-3, -3, -3, -4], [-2, -2, -2, -4], [-1, -1, -1, -4], [0, 0, 0, -3], [-4, 1, 1, -3], [-4, -4, 2, 0], [-1, 0, -1, -4]]
main | Fit-table-RX | calibration 86.937 | ended by itself | q_fit share 33.51 | setting [[-4, -4, -4, -4], [-3, -3, -3, -3], [-2, -2, -4, -2], [-1, -1, -4, -1], [-4, -4, -4, 0], [-2, -2, -3, 1], [-1, -1, -2, -2], [1, 1, -3, -2]]
main | Time-table-ACK | calibration 62.609 | ended at the limit | q_fit share 8.28 | setting [[[[-1, -1], [-2, -1], [-3, -1]], [[-2, -1], [-3, -1], [-3, -2]]], [[[-1, -1], [-1, -2], [-2, -2]], [[-2, -1], [-3, -2], [-4, -3]]], [[[-1, 0], [1, -1], [2, -1]], [[-2, -1], [2, -1], [1, -1]]], [[[-1, -4], [-4, -4], [-2, -4]], [[-2, -4], [0, -4], [-1, -4]]], [[[-3, -4], [-4, -4], [-4, -4]], [[-3, -4], [-4, -4], [-4, -4]]], [[[-3, -3], [-4, -4], [-4, -4]], [[-3, -3], [-4, -4], [-4, -4]]]]
main | Time-table-RX | calibration 81.377 | ended by itself | q_fit share 9.19 | setting [[[[-2, -2], [-2, -3], [-2, -4]], [[-2, -2], [-2, -3], [-3, -4]]], [[[-1, -2], [0, -4], [-1, -2]], [[-2, -3], [0, -3], [0, -3]]], [[[-1, -4], [-2, -3], [-2, -4]], [[-2, -4], [-3, -4], [-2, -4]]], [[[-1, -2], [-2, -3], [-2, -4]], [[-2, -2], [0, -3], [-3, -4]]], [[[-3, -1], [-4, -2], [-4, -2]], [[-3, -1], [-4, -2], [-4, -3]]], [[[-3, -3], [-4, -2], [-4, -4]], [[-3, -3], [-4, -1], [-4, -2]]]]
g2 | Fit-rule-ACK | calibration 65.316 | ended by itself | q_fit share 52.95 | setting [[-4, 2, -1], [-2, 1, -4]]
g2 | Fit-rule-RX | calibration 81.421 | ended by itself | q_fit share 31.16 | setting [[-4, -1, -2], [-4, 1, -2]]
g2 | Fit-table-ACK | calibration 66.971 | ended by itself | q_fit share 44.77 | setting [[-4, -4, -4, -4], [-3, -3, -3, -3], [-2, -2, -2, -3], [-1, -1, -1, -4], [0, 0, 0, 0], [-4, 1, 1, -3], [-3, -4, 2, -4], [-2, -1, 1, 0]]
g2 | Fit-table-RX | calibration 82.764 | ended by itself | q_fit share 30.10 | setting [[-4, -4, -4, -4], [-3, -3, -3, -3], [-2, -2, -4, -2], [-1, -4, -1, -1], [-3, 0, -4, 0], [-2, -2, -2, 1], [-1, -1, -2, -2], [0, -4, 0, 0]]
g3 | Fit-rule-ACK | calibration 94.544 | ended by itself | q_fit share 42.40 | setting [[-4, 1, -1], [-3, 2, -4]]
g3 | Fit-rule-RX | calibration 96.531 | ended by itself | q_fit share 41.55 | setting [[-4, 1, 0], [-3, -2, 0]]
g3 | Fit-table-ACK | calibration 94.720 | ended by itself | q_fit share 42.30 | setting [[-4, -4, -4, -3], [-3, -2, -3, -3], [-2, -2, -2, -2], [-1, -1, -1, -1], [0, 0, 0, 0], [1, 1, 1, 1], [-1, 2, -1, 2], [0, 0, -1, -4]]
g3 | Fit-table-RX | calibration 96.638 | ended by itself | q_fit share 42.08 | setting [[-4, -4, -4, -3], [-3, -3, -3, -3], [-2, -2, -2, -2], [-1, -4, -1, 0], [0, 0, 0, 0], [1, 1, 1, 0], [-1, 0, 0, 0], [0, 0, 0, 0]]
```

## Deviations and additions

- Addition 1 (author's instruction, PS_addition_1.md, b907455): each frozen rule was scored once more on its calibration traces. 14 of 14 identical.
- No rule, grid, scheme list or test was changed after STOP 1.
- Choices the task text did not fix were reported at STOP 1 (age formula, cell visit order, environments, time limit over restarts, q_fit share for new rules only).
- Time-table ACK search ended at its 6-sweep limit; the other 13 searches ended by themselves.

## Job times

| Job | Hours | Estimate |
|---|---|---|
| fitrule:main:ack | 2.57 | 3.9 |
| fitrule:main:rx | 2.58 | 3.9 |
| fittab:main:ack | 3.54 | 7.3 |
| fittab:main:rx | 4.75 | 7.3 |
| timetab:main:ack | 6.73 | 5.9 |
| timetab:main:rx | 4.20 | 5.6 |
| fitrule:g2:ack | 1.16 | 1.6 |
| fitrule:g2:rx | 1.72 | 1.6 |
| fittab:g2:ack | 1.30 | 1.5 |
| fittab:g2:rx | 1.34 | 1.5 |
| fitrule:g3:ack | 1.09 | 1.6 |
| fitrule:g3:rx | 1.09 | 1.6 |
| fittab:g3:ack | 0.63 | 1.5 |
| fittab:g3:rx | 0.28 | 1.5 |
| pass:main | 0.05 | 0.2 |
| pass:g2 | 0.03 | 0.2 |
| pass:g3 | 0.03 | 0.2 |

## Crashes and interruptions

- Before STOP 1: three MATLAB crashes (29 Dec 08:54, 09:24, 09:36), each passed on one retry; one unclean PC restart (29 Dec, between 08:55 and 09:18).
- After STOP 1, from the runner log (all 0xc0000374):

  - 2026-12-29 14:49:41 search fitrule:main:ack (on exit, result already saved)
  - 2026-12-29 14:55:47 search fitrule:main:rx (restarted)
  - 2026-12-29 17:30:21 search fittab:main:ack (restarted)
  - 2026-12-30 01:50:32 search timetab:main:ack (restarted)

- No halt, stall or time-limit stop.

## Commits

| Commit | Content |
|---|---|
| f77ae53 | plan, code, tests, timings (STOP 1; pushed) |
| b907455 | addition 1 |
| 798daee | frozen settings and search records |
| ce0c2b8 | added check record |
| 6b9e10f | per-trace files |
| 0417016 | statistics and ps_cases.csv |
