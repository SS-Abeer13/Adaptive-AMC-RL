# Amendment 17: deposit, deviations and restarts

This file is outside the freeze list. It takes the deposit DOI and every later deviation and restart of
Amendment 17. `AMENDMENTS.md` is not edited again for this amendment.

## Deposit
- **Public deposit:** Zenodo, DOI [10.5281/zenodo.25651415](https://doi.org/10.5281/zenodo.25651415), a new
  record, registered 26 Dec 2026 14:28:34 Asia/Dhaka (08:28:34 UTC).
- **File check** (26 Dec 2026, 14:30 Asia/Dhaka, before any run): `A17_freeze_deposit.zip` downloaded from
  the record, 138,508 bytes, SHA-256
  `8310760be524023c385749062a50607d3c606dd65449dd3fddae6562edf35a5a`, identical to the file built at
  Freeze v19 (commit `ff3a3cb`, pushed).
- No training, tuning or evaluation of this stage had run at that time.

## Deviations and restarts

### A17-D1, RF reproducibility gate failed; RF is not trained (26 Dec 2026, 14:43 Asia/Dhaka)
- **What happened.** The §3 gate (`rf_train('repro')`, unchanged frozen trainer, R6a seed 1, seed 27243, 3,000
  episodes, run alone) finished but did not reproduce the stored R6a seed 1 bit for bit. Log:
  `Optimized/v17x/Dataset/a17/logs/rf_gate_try1.log`. It is a gate result, not a crash: not retried, and the
  check is not changed. As §3 says, RF stops: `rf_train('fix')` was not run. The other arms continue.
- **Read-only comparison with the stored checkpoint** (training curves and weights, no evaluation): same seed;
  policy entropy already differs in episode 1 (by 5e-10); the learning curve is identical for episodes 1–141
  and differs from episode 142; final actor weights differ by up to 0.59.
- **Likely cause, not proven.** The stored run (18 Nov 2026) predates the move to the second machine recorded
  in D15-10; this stage runs on that second machine (AMD Ryzen 7 7700, MATLAB R2023a, 8 computation
  threads). A difference of this size in episode 1 is what different floating-point arithmetic gives.
- **Consequence to decide before Phase 5.** The frozen evaluation code needs the ten RF checkpoints:
  `a17_ctrl_schemes.m`, `lq_schemes.m` ('main') and `a17_eval_best.m` stop without them, and `a17_stats.py`
  needs RF for LQ-H1, LQ-S1, RF-H and RF-S1. Phase 5 cannot run for the main bank and the controls with the
  code unchanged.
- **Also open.** The other RL arms are trained on this machine and compared with stored RL runs made on the
  first one. Their recipes are the frozen ones, but bit-level reproduction of a stored run is not available here.
- The gate run's checkpoint (`ckpt/rf_repro/train_1.mat`) is kept.

### A17-D2, AL export assertion failed for draw 1; runner halted (26 Dec 2026, 15:52 Asia/Dhaka)

- **What happened.** `al_export(1)` (frozen) stopped at checkpoint 4: logits differ by 1.14e-05, tolerance 1e-5
  (section 6b). AL draw 1 had finished training (`Dataset/a17/al/AL_draw1_ckpts.mat`, 50 checkpoints).
- **Restart.** One retry at 15:52:33 (export only), same error. HALT under rule R6 at 15:52:48. No unit was
  started after the halt; units already running were left to finish. Logs: `al_1_try1.log`, `al_1_try2.log`.
- **Read-only diagnosis** (1,000 logged rows, all 50 checkpoints). The largest difference per checkpoint is
  2.9e-06 to 1.9e-05 and at most 3.3e-07 of the checkpoint's largest logit (1 to 5 single-precision spacings).
  Checkpoints with logits above about 45 have entries over 1e-5. The highest-logit action is the same on every
  row of every checkpoint. MATLAB and torch each differ from a double-precision evaluation by a similar amount.
  This points to single-precision rounding against an absolute tolerance, not to a wrong export.
- **Not changed.** No frozen file and no tolerance. AL draw 1 has no selected checkpoint.

### A17-D3, Phase 4 resumed without RF and AL (26 Dec 2026, 22:41 Asia/Dhaka)

- **Approved by the author** after the A17-D2 halt.
- **What runs.** EXF 9-10, EX 9-10, RX1 1-10, RX2 5-10 and `lq_fit_all`, through
  `Dataset/a17/logs/run_phase4_resume.py` (execution only). The RF gate is not run again; its failed result
  stands. RF and AL are skipped. One retry per unit; a halt stops its own arm only.
- **AL.** `al_export.m` and its tolerance are unchanged. The draw 1 checkpoint file is kept. AL waits for a
  public correction.
- **Not done.** `A17_objects.sha256` is not written and Phase 5 is not started.
- **Disk.** 227 MB free on Q: at the resume.
- **Outcome (27 Dec 2026, 00:40).** All lanes finished with no restart and no halt. EXF, EX, RX1 and RX2 each
  have 10 checkpoints and every hash matches its `ckpt.sha256`; `lq_fit_all` wrote 20 models. No AL draw has a
  selected checkpoint. `FREEZE.sha256` checks (127 entries). The tracked `v17/logs/heartbeat_v17.txt`, which the
  trainers overwrite, was restored to its pre-run content.
