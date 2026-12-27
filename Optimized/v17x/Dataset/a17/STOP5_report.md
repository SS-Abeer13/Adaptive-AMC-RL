# STOP 5: Amendment 17 results (not committed)

## Verdicts and wording (a17_summary.txt)

```
LQ-H1: confirmed
LQ-H2: confirmed
LQ-S1: confirmed
LQ-S2: confirmed
LQ-W: confirmed
RF-H: holds
RF-S1: INCONCLUSIVE
PA-H: draw-dependent
PA-S1: learner wins
PA-S2: draw-dependent
NQ-H: learner wins
NQ-S1: draw-dependent
NQ-S2: learner wins
RX-H: holds
EX-H: holds
EX-S1: no difference
AL-H: RL wins
AL-S1: HURTS
RX-S1: no difference / no difference

Wording (section 9):
  LQ-H1: On fresh traces, fitted-Q trained on logged feedback beat re-tuned OLLA, the best calibrated rule and online RL with the same actions, for every training draw.
  LQ-H2: Fitted per operating point, it also beat re-tuned OLLA and the combined table at a higher load and at a longer deadline.
  RF-H: Retrained with the corrected trainer, RL-full still lost to every training draw of the full supervised learner.
  PA-H: Whether the payload input helped depended on the training draw; these data do not settle it.
  NQ-H: Neural networks trained on the same logs also beat RL; the advantage is not specific to gradient-boosted trees.
  RX-H: Without its prior towards the base rule, and with twice the training, residual A2C still lost to every training draw of the supervised learner.
  EX-H: Trained online with the logs' exploration rate, residual A2C still lost to every training draw of the supervised learner.
  AL-H: RL's own actor did worse when trained offline on the learners' logs than when trained online.

Headline rule:
  Title and abstract may present the log-trained learner as the winning method.
  "Best" means best among the tested schemes (DELUXE, SALAD and most published OLLA variants are not run).
  The cause of the gap stays open.
```

## All 116 rows (from a17_results.csv)

| Family | Comparison | Point | Draw/fit | Margin | Interval(s) | Holm p | Seeds ahead | Verdict |
|---|---|---|---|---|---|---|---|---|
| LQ-H1 | LQ vs OLLA-tuned | LQM | 1 | +27.60 % | 95%: +26.56 to +28.69 % | 2.0e-82 |  | win |
| LQ-H1 | LQ vs OLLA-tuned | LQM | 2 | +27.43 % | 95%: +26.40 to +28.53 % | 2.0e-82 |  | win |
| LQ-H1 | LQ vs OLLA-tuned | LQM | 3 | +27.42 % | 95%: +26.35 to +28.53 % | 2.0e-82 |  | win |
| LQ-H1 | LQ vs OLLA-tuned | LQM | 4 | +28.25 % | 95%: +27.19 to +29.35 % | 2.0e-82 |  | win |
| LQ-H1 | LQ vs Context-joint-500 | LQM | 1 | +18.93 % | 95%: +17.99 to +19.91 % | 2.0e-82 |  | win |
| LQ-H1 | LQ vs Context-joint-500 | LQM | 2 | +18.79 % | 95%: +17.83 to +19.77 % | 2.0e-82 |  | win |
| LQ-H1 | LQ vs Context-joint-500 | LQM | 3 | +18.77 % | 95%: +17.80 to +19.76 % | 2.0e-82 |  | win |
| LQ-H1 | LQ vs Context-joint-500 | LQM | 4 | +19.54 % | 95%: +18.56 to +20.56 % | 2.0e-82 |  | win |
| LQ-H1 | LQ vs RF | LQM | 1 | +16.84 % | 95%: +14.67 to +18.91 % | 2.0e-82 | 0/10 | win |
| LQ-H1 | LQ vs RF | LQM | 2 | +16.69 % | 95%: +14.48 to +18.77 % | 2.0e-82 | 0/10 | win |
| LQ-H1 | LQ vs RF | LQM | 3 | +16.67 % | 95%: +14.47 to +18.73 % | 2.0e-82 | 0/10 | win |
| LQ-H1 | LQ vs RF | LQM | 4 | +17.44 % | 95%: +15.22 to +19.51 % | 2.0e-82 | 0/10 | win |
| LQ-H1 | LQ vs EXF | LQM | 1 | +13.64 % | 95%: +12.22 to +15.20 % | 2.0e-82 | 0/10 | win |
| LQ-H1 | LQ vs EXF | LQM | 2 | +13.50 % | 95%: +12.06 to +15.07 % | 2.0e-82 | 0/10 | win |
| LQ-H1 | LQ vs EXF | LQM | 3 | +13.48 % | 95%: +12.04 to +15.05 % | 2.0e-82 | 0/10 | win |
| LQ-H1 | LQ vs EXF | LQM | 4 | +14.22 % | 95%: +12.77 to +15.80 % | 2.0e-82 | 0/10 | win |
| LQ-H2 | LQ vs OLLA-tuned | G2 | 1 | +28.69 % | 95%: +27.44 to +29.96 % | 3.8e-82 |  | win |
| LQ-H2 | LQ vs OLLA-tuned | G2 | 2 | +28.00 % | 95%: +26.78 to +29.26 % | 2.1e-82 |  | win |
| LQ-H2 | LQ vs OLLA-tuned | G2 | 3 | +29.87 % | 95%: +28.62 to +31.15 % | 2.8e-82 |  | win |
| LQ-H2 | LQ vs OLLA-tuned | G2 | 4 | +28.17 % | 95%: +26.92 to +29.46 % | 3.8e-82 |  | win |
| LQ-H2 | LQ vs Combined | G2 | 1 | +21.41 % | 95%: +20.30 to +22.57 % | 1.7e-81 |  | win |
| LQ-H2 | LQ vs Combined | G2 | 2 | +20.76 % | 95%: +19.68 to +21.91 % | 3.8e-81 |  | win |
| LQ-H2 | LQ vs Combined | G2 | 3 | +22.52 % | 95%: +21.41 to +23.69 % | 5.9e-82 |  | win |
| LQ-H2 | LQ vs Combined | G2 | 4 | +20.92 % | 95%: +19.79 to +22.09 % | 6.0e-81 |  | win |
| LQ-H2 | LQ vs OLLA-tuned | G3 | 1 | +9.86 % | 95%: +9.32 to +10.42 % | 4.2e-81 |  | win |
| LQ-H2 | LQ vs OLLA-tuned | G3 | 2 | +10.15 % | 95%: +9.61 to +10.68 % | 1.7e-81 |  | win |
| LQ-H2 | LQ vs OLLA-tuned | G3 | 3 | +9.68 % | 95%: +9.15 to +10.23 % | 1.7e-81 |  | win |
| LQ-H2 | LQ vs OLLA-tuned | G3 | 4 | +9.86 % | 95%: +9.32 to +10.39 % | 5.1e-81 |  | win |
| LQ-H2 | LQ vs Combined | G3 | 1 | +4.35 % | 95%: +3.85 to +4.86 % | 3.5e-59 |  | win |
| LQ-H2 | LQ vs Combined | G3 | 2 | +4.61 % | 95%: +4.10 to +5.14 % | 7.2e-60 |  | win |
| LQ-H2 | LQ vs Combined | G3 | 3 | +4.17 % | 95%: +3.68 to +4.69 % | 1.8e-54 |  | win |
| LQ-H2 | LQ vs Combined | G3 | 4 | +4.34 % | 95%: +3.84 to +4.86 % | 5.2e-58 |  | win |
| LQ-S1 | L1-full vs OLLA-tuned | LQM | 1 | +25.69 % | 95%: +24.74 to +26.70 % | 2.1e-82 |  | win |
| LQ-S1 | L1-full vs OLLA-tuned | LQM | 2 | +27.07 % | 95%: +26.08 to +28.12 % | 2.1e-82 |  | win |
| LQ-S1 | L1-full vs OLLA-tuned | LQM | 3 | +26.54 % | 95%: +25.55 to +27.55 % | 2.1e-82 |  | win |
| LQ-S1 | L1-full vs OLLA-tuned | LQM | 4 | +26.13 % | 95%: +25.16 to +27.14 % | 2.1e-82 |  | win |
| LQ-S1 | L1-full vs Context-joint-500 | LQM | 1 | +17.16 % | 95%: +16.28 to +18.05 % | 2.8e-82 |  | win |
| LQ-S1 | L1-full vs Context-joint-500 | LQM | 2 | +18.44 % | 95%: +17.53 to +19.40 % | 2.8e-82 |  | win |
| LQ-S1 | L1-full vs Context-joint-500 | LQM | 3 | +17.95 % | 95%: +17.07 to +18.87 % | 2.7e-82 |  | win |
| LQ-S1 | L1-full vs Context-joint-500 | LQM | 4 | +17.57 % | 95%: +16.68 to +18.48 % | 2.8e-82 |  | win |
| LQ-S1 | L1-full vs RF | LQM | 1 | +15.09 % | 95%: +12.96 to +17.09 % | 2.1e-82 | 0/10 | win |
| LQ-S1 | L1-full vs RF | LQM | 2 | +16.36 % | 95%: +14.20 to +18.40 % | 2.1e-82 | 0/10 | win |
| LQ-S1 | L1-full vs RF | LQM | 3 | +15.87 % | 95%: +13.72 to +17.89 % | 2.1e-82 | 0/10 | win |
| LQ-S1 | L1-full vs RF | LQM | 4 | +15.50 % | 95%: +13.35 to +17.52 % | 2.1e-82 | 0/10 | win |
| LQ-S1 | L1-full vs EXF | LQM | 1 | +11.94 % | 95%: +10.57 to +13.45 % | 2.1e-82 | 0/10 | win |
| LQ-S1 | L1-full vs EXF | LQM | 2 | +13.17 % | 95%: +11.75 to +14.71 % | 2.1e-82 | 0/10 | win |
| LQ-S1 | L1-full vs EXF | LQM | 3 | +12.69 % | 95%: +11.31 to +14.24 % | 2.1e-82 | 0/10 | win |
| LQ-S1 | L1-full vs EXF | LQM | 4 | +12.33 % | 95%: +10.95 to +13.86 % | 2.1e-82 | 0/10 | win |
| LQ-S2 | LQ vs NR-G10 | G2 | 1 | +19.74 % | 95%: +18.40 to +21.03 % | 1.3e-82 | 0/5 | win |
| LQ-S2 | LQ vs NR-G10 | G2 | 2 | +19.10 % | 95%: +17.79 to +20.37 % | 1.5e-82 | 0/5 | win |
| LQ-S2 | LQ vs NR-G10 | G2 | 3 | +20.84 % | 95%: +19.51 to +22.12 % | 1.3e-82 | 0/5 | win |
| LQ-S2 | LQ vs NR-G10 | G2 | 4 | +19.26 % | 95%: +17.93 to +20.55 % | 2.4e-82 | 0/5 | win |
| LQ-S2 | LQ vs NR-G10 | G3 | 1 | +3.28 % | 95%: +2.80 to +3.77 % | 2.4e-56 | 0/5 | win |
| LQ-S2 | LQ vs NR-G10 | G3 | 2 | +3.54 % | 95%: +3.06 to +4.05 % | 9.0e-58 | 0/5 | win |
| LQ-S2 | LQ vs NR-G10 | G3 | 3 | +3.10 % | 95%: +2.64 to +3.60 % | 2.1e-50 | 0/5 | win |
| LQ-S2 | LQ vs NR-G10 | G3 | 4 | +3.27 % | 95%: +2.80 to +3.76 % | 6.7e-57 | 0/5 | win |
| LQ-W | LQ vs OLLA | LQW | 1 | +26.63 % | 95%: +25.66 to +27.64 % | 1.0e-82 |  | win |
| LQ-W | LQ vs OLLA | LQW | 2 | +27.17 % | 95%: +26.17 to +28.23 % | 1.0e-82 |  | win |
| LQ-W | LQ vs OLLA | LQW | 3 | +26.03 % | 95%: +25.07 to +27.04 % | 1.0e-82 |  | win |
| LQ-W | LQ vs OLLA | LQW | 4 | +27.38 % | 95%: +26.37 to +28.43 % | 1.0e-82 |  | win |
| LQ-W | LQ vs OLLA-tuned | LQW | 1 | +22.91 % | 95%: +21.88 to +23.98 % | 1.0e-82 |  | win |
| LQ-W | LQ vs OLLA-tuned | LQW | 2 | +23.43 % | 95%: +22.35 to +24.55 % | 1.0e-82 |  | win |
| LQ-W | LQ vs OLLA-tuned | LQW | 3 | +22.33 % | 95%: +21.29 to +23.40 % | 1.0e-82 |  | win |
| LQ-W | LQ vs OLLA-tuned | LQW | 4 | +23.64 % | 95%: +22.56 to +24.75 % | 1.0e-82 |  | win |
| RF-H | RF vs L0-full |  | 1 | -8.55 % | 90%: -9.02 to -8.08 %; hier. 95%: -10.16 to -6.78 % | 1.6e-73 | 0/10 | SUP-BEATS |
| RF-H | RF vs L0-full |  | 2 | -10.76 % | 90%: -11.22 to -10.31 %; hier. 95%: -12.35 to -9.02 % | 5.4e-81 | 0/10 | SUP-BEATS |
| RF-H | RF vs L0-full |  | 3 | -9.23 % | 90%: -9.69 to -8.76 %; hier. 95%: -10.84 to -7.46 % | 2.2e-76 | 0/10 | SUP-BEATS |
| RF-H | RF vs L0-full |  | 4 | -9.75 % | 90%: -10.23 to -9.28 %; hier. 95%: -11.37 to -7.98 % | 6.2e-78 | 0/10 | SUP-BEATS |
| RF-S1 | RF vs RL-full (paired by seed and trace) |  |  | -1.58 % | 90%: -1.75 to -1.41 %; hier. 95%: -3.54 to +0.59 % | 8.1e-40 | 3/10 | INCONCLUSIVE |
| PA-H | L1np-res vs L1-res |  | 1 | -0.19 pp | 90%: -0.32 to -0.06 pp; boot 95%: -0.35 to -0.04 pp | 5.0e-02 |  | EQUIVALENT |
| PA-H | L1np-res vs L1-res |  | 2 | +0.22 pp | 90%: +0.08 to +0.35 pp; boot 95%: +0.06 to +0.38 pp | 5.0e-02 |  | EQUIVALENT |
| PA-H | L1np-res vs L1-res |  | 3 | -0.34 pp | 90%: -0.48 to -0.20 pp; boot 95%: -0.51 to -0.17 pp | 9.2e-04 |  | EQUIVALENT |
| PA-H | L1np-res vs L1-res |  | 4 | -0.40 pp | 90%: -0.53 to -0.26 pp; boot 95%: -0.55 to -0.24 pp | 7.3e-06 |  | HURTS |
| PA-S1 | NR2-fix vs L1np-res |  | 1 | -6.85 % | 90%: -7.16 to -6.55 %; hier. 95%: -7.94 to -5.80 % | 3.6e-80 | 0/10 | SUP-BEATS |
| PA-S1 | NR2-fix vs L1np-res |  | 2 | -7.26 % | 90%: -7.55 to -6.96 %; hier. 95%: -8.34 to -6.20 % | 2.6e-81 | 0/10 | SUP-BEATS |
| PA-S1 | NR2-fix vs L1np-res |  | 3 | -6.14 % | 90%: -6.46 to -5.82 %; hier. 95%: -7.24 to -5.07 % | 1.0e-74 | 0/10 | SUP-BEATS |
| PA-S1 | NR2-fix vs L1np-res |  | 4 | -6.08 % | 90%: -6.40 to -5.77 %; hier. 95%: -7.18 to -5.03 % | 7.3e-75 | 0/10 | SUP-BEATS |
| PA-S2 | L1np-full vs L1-full |  | 1 | -0.36 pp | 90%: -0.52 to -0.21 pp; boot 95%: -0.55 to -0.18 pp | 2.3e-04 |  | HURTS |
| PA-S2 | L1np-full vs L1-full |  | 2 | -0.52 pp | 90%: -0.66 to -0.38 pp; boot 95%: -0.69 to -0.36 pp | 5.0e-08 |  | HURTS |
| PA-S2 | L1np-full vs L1-full |  | 3 | -0.11 pp | 90%: -0.26 to +0.04 pp; boot 95%: -0.28 to +0.07 pp | 3.8e-01 |  | EQUIVALENT |
| PA-S2 | L1np-full vs L1-full |  | 4 | -0.08 pp | 90%: -0.21 to +0.05 pp; boot 95%: -0.24 to +0.07 pp | 3.8e-01 |  | EQUIVALENT |
| NQ-H | NR2-fix vs N1-res |  | 1 | -5.99 % | 90%: -6.31 to -5.67 %; hier. 95%: -7.09 to -4.93 % | 2.5e-74 | 0/10 | SUP-BEATS |
| NQ-H | NR2-fix vs N1-res |  | 2 | -6.13 % | 90%: -6.46 to -5.81 %; hier. 95%: -7.23 to -5.06 % | 2.5e-74 | 0/10 | SUP-BEATS |
| NQ-H | NR2-fix vs N1-res |  | 3 | -5.96 % | 90%: -6.27 to -5.64 %; hier. 95%: -7.06 to -4.90 % | 7.4e-75 | 0/10 | SUP-BEATS |
| NQ-H | NR2-fix vs N1-res |  | 4 | -6.42 % | 90%: -6.73 to -6.11 %; hier. 95%: -7.52 to -5.37 % | 3.9e-78 | 0/10 | SUP-BEATS |
| NQ-S1 | N1-res vs L1-res |  | 1 | -0.80 pp | 90%: -0.95 to -0.65 pp; boot 95%: -0.98 to -0.62 pp | 5.9e-16 |  | HURTS |
| NQ-S1 | N1-res vs L1-res |  | 2 | -0.57 pp | 90%: -0.73 to -0.42 pp; boot 95%: -0.76 to -0.40 pp | 4.5e-09 |  | HURTS |
| NQ-S1 | N1-res vs L1-res |  | 3 | -0.46 pp | 90%: -0.58 to -0.34 pp; boot 95%: -0.61 to -0.31 pp | 1.9e-09 |  | HURTS |
| NQ-S1 | N1-res vs L1-res |  | 4 | -0.16 pp | 90%: -0.30 to -0.02 pp; boot 95%: -0.33 to +0.01 pp | 8.9e-02 |  | EQUIVALENT |
| NQ-S2 | NR2-fix vs N2-res |  | 1 | -7.82 % | 90%: -8.13 to -7.50 %; hier. 95%: -8.93 to -6.78 % | 6.3e-82 | 0/10 | SUP-BEATS |
| NQ-S2 | NR2-fix vs N2-res |  | 2 | -6.27 % | 90%: -6.60 to -5.95 %; hier. 95%: -7.40 to -5.22 % | 3.6e-78 | 0/10 | SUP-BEATS |
| NQ-S2 | NR2-fix vs N2-res |  | 3 | -6.86 % | 90%: -7.17 to -6.54 %; hier. 95%: -7.96 to -5.81 % | 2.9e-80 | 0/10 | SUP-BEATS |
| NQ-S2 | NR2-fix vs N2-res |  | 4 | -5.31 % | 90%: -5.65 to -4.98 %; hier. 95%: -6.44 to -4.24 % | 2.8e-68 | 0/10 | SUP-BEATS |
| RX-H | RX1 vs L0-res |  | 1 | -4.06 % | 90%: -4.41 to -3.71 %; hier. 95%: -5.28 to -2.95 % | 3.5e-50 | 0/10 | SUP-BEATS |
| RX-H | RX1 vs L0-res |  | 2 | -5.21 % | 90%: -5.57 to -4.85 %; hier. 95%: -6.41 to -4.10 % | 9.6e-63 | 0/10 | SUP-BEATS |
| RX-H | RX1 vs L0-res |  | 3 | -3.59 % | 90%: -3.94 to -3.23 %; hier. 95%: -4.82 to -2.47 % | 3.0e-43 | 0/10 | SUP-BEATS |
| RX-H | RX1 vs L0-res |  | 4 | -4.75 % | 90%: -5.10 to -4.40 %; hier. 95%: -5.96 to -3.65 % | 1.6e-59 | 0/10 | SUP-BEATS |
| RX-H | RX2 vs L0-res |  | 1 | -2.42 % | 90%: -2.73 to -2.11 %; hier. 95%: -4.21 to -0.96 % | 3.7e-31 | 0/10 | SUP-BEATS |
| RX-H | RX2 vs L0-res |  | 2 | -3.59 % | 90%: -3.89 to -3.29 %; hier. 95%: -5.36 to -2.15 % | 5.3e-52 | 0/10 | SUP-BEATS |
| RX-H | RX2 vs L0-res |  | 3 | -1.94 % | 90%: -2.26 to -1.62 %; hier. 95%: -3.73 to -0.46 % | 2.9e-22 | 2/10 | SUP-BEATS |
| RX-H | RX2 vs L0-res |  | 4 | -3.13 % | 90%: -3.42 to -2.83 %; hier. 95%: -4.91 to -1.68 % | 5.0e-47 | 0/10 | SUP-BEATS |
| EX-H | EX vs L0-res |  | 1 | -3.72 % | 90%: -4.06 to -3.39 %; hier. 95%: -4.89 to -2.63 % | 2.2e-48 | 0/10 | SUP-BEATS |
| EX-H | EX vs L0-res |  | 2 | -4.88 % | 90%: -5.21 to -4.55 %; hier. 95%: -6.02 to -3.80 % | 6.7e-63 | 0/10 | SUP-BEATS |
| EX-H | EX vs L0-res |  | 3 | -3.25 % | 90%: -3.58 to -2.92 %; hier. 95%: -4.42 to -2.15 % | 8.7e-41 | 0/10 | SUP-BEATS |
| EX-H | EX vs L0-res |  | 4 | -4.42 % | 90%: -4.75 to -4.10 %; hier. 95%: -5.57 to -3.34 % | 3.5e-59 | 0/10 | SUP-BEATS |
| EX-S1 | EX vs NR2-fix |  |  | +0.19 pp | 95%: -0.80 to +1.14 pp | 5.7e-04 |  | no difference |
| AL-H | NR2-fix vs AL-res |  | 1 | +3.30 % | 90%: +2.90 to +3.70 %; hier. 95%: +2.05 to +4.56 % | 3.9e-33 | 10/10 | RL-BEATS |
| AL-H | NR2-fix vs AL-res |  | 2 | -3.02 % | 90%: -3.33 to -2.72 %; hier. 95%: -4.16 to -1.92 % | 9.4e-43 | 0/10 | SUP-BEATS |
| AL-H | NR2-fix vs AL-res |  | 3 | -0.25 % | 90%: -0.59 to +0.09 %; hier. 95%: -1.43 to +0.89 % | 1.9e-01 | 5/10 | INCONCLUSIVE |
| AL-H | NR2-fix vs AL-res |  | 4 | -3.48 % | 90%: -3.80 to -3.16 %; hier. 95%: -4.63 to -2.41 % | 1.0e-47 | 0/10 | SUP-BEATS |
| AL-S1 | AL-res vs L0-res |  | 1 | -4.53 pp | 90%: -4.81 to -4.26 pp; boot 95%: -4.86 to -4.21 pp | 5.8e-69 |  | HURTS |
| AL-S1 | AL-res vs L0-res |  | 2 | -1.43 pp | 90%: -1.65 to -1.22 pp; boot 95%: -1.70 to -1.17 pp | 3.3e-22 |  | HURTS |
| AL-S1 | AL-res vs L0-res |  | 3 | -2.10 pp | 90%: -2.38 to -1.83 pp; boot 95%: -2.42 to -1.78 pp | 2.4e-29 |  | HURTS |
| AL-S1 | AL-res vs L0-res |  | 4 | -0.82 pp | 90%: -1.03 to -0.62 pp; boot 95%: -1.07 to -0.59 pp | 7.5e-10 |  | HURTS |
| RX-S1 | RX1 vs NR2-fix |  |  | -0.03 pp | 95%: -1.00 to +0.96 pp | 9.5e-01 |  | no difference |
| RX-S1 | RX2 vs NR2-fix |  |  | +1.02 pp | 95%: -0.30 to +2.16 pp | 5.1e-38 |  | no difference |

## Section 7a (a17_best_table.txt)

```
LQM  RF       last  60.84  val-best  61.63  LQ         71.08  70.99  70.98  71.44  [LQ-H1] beat: 1 2 3 4; reached: -; not reached
LQM  RF       last  60.84  val-best  61.63  L1-full    70.02  70.79  70.49  70.26  [LQ-S1] beat: 1 2 3 4; reached: -; not reached
LQM  EXF      last  62.55  val-best  63.51  LQ         71.08  70.99  70.98  71.44  [LQ-H1] beat: 1 2 3 4; reached: -; not reached
LQM  EXF      last  62.55  val-best  63.51  L1-full    70.02  70.79  70.49  70.26  [LQ-S1] beat: 1 2 3 4; reached: -; not reached
D    NR2-fix  last  61.43  val-best  62.39  L1np-res   65.95  66.23  65.44  65.41  [PA-S1] beat: 1 2 3 4; reached: -; not reached
D    NR2-fix  last  61.43  val-best  62.39  N1-res     65.34  65.44  65.32  65.64  [NQ-H] beat: 1 2 3 4; reached: -; not reached
D    NR2-fix  last  61.43  val-best  62.39  N2-res     66.64  65.54  65.95  64.87  [NQ-S2] beat: 1 2 3 4; reached: -; not reached
D    NR2-fix  last  61.43  val-best  62.39  AL-res     59.46  63.34  61.58  63.64  [AL-H] beat: 2 4; reached: -; not reached
D    RF       last  61.11  val-best  61.89  L0-full    66.83  68.49  67.33  67.72  [RF-H] beat: 1 2 3 4; reached: -; not reached
D    EX       last  61.61  val-best  62.24  L0-res     64.00  64.78  63.68  64.47  [EX-H] beat: 1 2 3 4; reached: -; not reached
D    RX1      last  61.40  val-best  62.59  L0-res     64.00  64.78  63.68  64.47  [RX-H] beat: 1 2 3 4; reached: -; not reached
D    RX2      last  62.45  val-best  63.32  L0-res     64.00  64.78  63.68  64.47  [RX-H] beat: 1 2 3 4; reached: -; not reached

Binding on the text (section 7a):
  Nothing binds.
```
