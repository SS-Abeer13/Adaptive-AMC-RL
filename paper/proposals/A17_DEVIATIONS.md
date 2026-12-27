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

### A17-D4, RF trained on the original PC and handed over (27 Dec 2026, 06:36 Asia/Dhaka)

- **Replaces the consequence noted in A17-D1.** The §3 gate, unchanged, passed bit for bit on the original PC
  (MATLAB 9.14.0.2206163, R2023a, 4 computation threads): 1158.0 s, ended 26 Dec 2026 22:58:01. R6a-fix seeds
  1-10 were then trained there: 0 restarts (each seed has one log, attempt 1), seed 10 finished 27 Dec 2026
  about 02:25. The failed gate on the second PC stands as recorded.
- **Check** (second PC). The 13 SHA-256 values the author supplied (`rf/ckpt.sha256`, ten checkpoints,
  `rf_repro/train_1.mat`, `logs_pc1/gate.log`) all match, and the ten checkpoints match `rf/ckpt.sha256`.
  The ten files and `ckpt.sha256` were copied to `Dataset/a17/ckpt/rf/`. SHA-256 of that `ckpt.sha256`:
  `bc90ebc3f26c7cc1571a603330e837f12513c6926c8a3299a2b5dd1deb0dc739`.
- This PC's failed `ckpt/rf_repro/` is kept. The passed gate checkpoint stays in `from_pc1/rf_repro/`
  (SHA-256 `f6660437961998ab4dc76e6669bd80970db6c2731bb5840717a5c61190f22eb5`).
- **Logs** in `Dataset/a17/from_pc1/logs_pc1/` (not committed). `fix_driver.log` stops after seed 1; the seed
  logs are the record. SHA-256:

```
2f91e30568eec5d10eb631005b80506ef14402fce63d501307eba246f9739d6b *fix_driver.log
4530f24da2b35d02840de1f287cbde7279a5ad780e83b68cdf2683448167ca3b *fix_seed10_try1.log
c5cc983c27822ba1c4556a4cb37b4832596da82b5896209592b308ea3ca1c861 *fix_seed1_try1.log
0e57cd1418ad98f2495bf1973ebc46df9abc7334508848e55c30ad4c745abe50 *fix_seed2_try1.log
a0f79637775c351a52fc559cd62b321b99f08008bf99c608da8a5520435937cb *fix_seed3_try1.log
7becbb7d579f59a9e49ed5695b33319efcc5aeab75429673e2dc54866881fc8d *fix_seed4_try1.log
bbfa4399d172a2d19e7e1b4077bda9c97423b5fa7f4825fdbfac99d69601d3cc *fix_seed5_try1.log
cfd7fae29279797b1b488cdb2257bac7238a135e2a11d1b70cc342527d49bc80 *fix_seed6_try1.log
7f8640ebbd52e424f5e62d2d405803adf4f018015bccc2f4535328922b7cb5a9 *fix_seed7_try1.log
65194195396fe57970316279180bdcab2ed7bd6859010caed244c8a82dc17e9f *fix_seed8_try1.log
7ee7fdd6f88aeabae6a90602ef3a93b547007f5222a814ac4b592af521bad770 *fix_seed9_try1.log
81e5f9624d4b0d6c4b89cbf22115ea286296a35a2d7321a9d921fce219b57480 *gate.log
```

### A17-D5, correction 1 to the AL export check (27 Dec 2026, 06:36 Asia/Dhaka)

- `A17_correction_1.md` approved by the author. Only the check in `a17/al_export.m` changes. Frozen as
  Freeze v20; the v19 list is kept as `FREEZE_v19.sha256`.
- **Tests** (stored logits and logged rows only, no validation or evaluation trace). `al_export(1, [], false)`
  passed: 50 checkpoints, largest difference 1.91e-05, 0 rows with another highest-logit action. Negative test
  (1e-3 added to `w3(1,1)` of checkpoint 4 in a temporary copy, then deleted): failed as required, 0.00391
  against a limit of 4.97e-05. The stored draw 1 file is unchanged.
- AL has not been run further. It waits for the public deposit of Freeze v20.

## Deposit of correction 1 (Freeze v20)
- **Public deposit:** Zenodo, DOI [10.5281/zenodo.25672059](https://doi.org/10.5281/zenodo.25672059), record
  created 27 Dec 2026 06:41:05 Asia/Dhaka (00:41:05 UTC). Commit `d1c122e`, pushed by the author.
- **File check** (27 Dec 2026, 06:41 Asia/Dhaka): `A17_freeze_deposit_v20.zip` downloaded from the record,
  147,158 bytes, SHA-256
  `e501cac51c95be92916272e0061983fc901732fda322b135d22be50f2d7e9279`, identical to the file built at
  Freeze v20.
- No AL checkpoint had been selected and no draw 2-4 had been trained at that time.
- **AL, draws 1-4** (27 Dec 2026, 06:41-06:57, `Dataset/a17/logs/run_phase4_al.py`, one draw at a time, logs
  `al_<k>_v20_try1.log`). Draw 1 was not trained again. 0 restarts. All four passed the relative limit, with no
  row changing its highest-logit action. Selected on validation traces 80001-80010 (checkpoint update,
  largest logit difference): draw 1: 40000, 1.91e-05; draw 2: 16000, 3.05e-05; draw 3: 34000, 2.29e-05;
  draw 4: 6000, 3.05e-05.

## Phase 5

### A17-D6, LQ decision times are measured on the original PC (27 Dec 2026, 07:56 Asia/Dhaka)

- **What changes.** `lq_timing.py` is not run on the second PC. The author runs it on the original PC and
  copies `lq_timing.csv` and `d2_lq_samples.mat` into `Dataset/a17/`; their SHA-256 are logged here when
  they arrive. `lq_side_effects` runs after that.
- **Reason.** All decision times in the paper come from the original PC, so LQ is timed there.
- **Model check.** SHA-256 on the second PC of the timed model,
  `L2_full_draw1_leaf15_iter300_K5.joblib`:
  `77bc52dd82a91be14d3caa1c5be5380f57945270594f5b49af3cf8f7230b26a7`.
  The original PC's value is to be compared with it.
- **Files received** (27 Dec 2026, 08:26 Asia/Dhaka), from the original PC, all matching the author's
  values: `lq_timing.csv`
  `61e9f7b5d63137642d4317d3fdb8f2f64b78dacd899215e3438781f5de7b2f14`; `d2_lq_samples.mat`
  `03235c941e84729dda271425adf3acb2fb3891787cd697c2224c5da0f64ccbad`. The timed model is the same file on both
  PCs (`77bc52dd82a91be14d3caa1c5be5380f57945270594f5b49af3cf8f7230b26a7`, checked by the author and here).
  The two files arrived in `Dataset/a17/from_pc1/a17/` and were copied to `Dataset/a17/`. `lq_side_effects`
  runs after the evaluation lanes, not beside them.

### A17-D7, unexpected restart of the second PC during Phase 5 (27 Dec 2026, 09:44 Asia/Dhaka)

- **What happened.** The four evaluation lanes started 27 Dec 07:56. The last trace files were written at about
  08:35. Windows booted again at 09:29:51 and records the previous shutdown as unexpected (Kernel-Power 41,
  bugcheck code 0, no sleep, no power-button press). A power cut or a hard freeze; the logs do not say which.
- **State.** Traces saved: lqm 19, ctrl 135, lqw 43, g2 81 of 500. No pass had finished and no result was
  opened. No gate or assertion had failed.
- **Restart.** The one retry of rule R6 for `lqm`, `ctrl`, `lqw` and `g2`. Finished trace files are kept;
  the runner first checks that each loads and moves any that does not to `bank_<tag>/damaged/`.

### A17-D8, second unexpected restart; Phase 5 halted (27 Dec 2026, 11:56 Asia/Dhaka)

- **What happened.** The lanes of A17-D7 resumed at 09:44:38. The last trace file was written at 09:51:13
  (`ctrl`). Windows booted again at 11:53:29 and records the previous shutdown as unexpected (Kernel-Power
  41). No WHEA hardware event, minidump, or display or disk error was found. Cause not known.
- **Halt.** `lqm`, `ctrl`, `lqw` and `g2` had used their one retry (rule R6), so nothing was restarted.
- **State.** Traces saved: lqm 19, ctrl 150, lqw 43, g2 81 of 500; g3 and the validation-best passes not
  started. All 293 trace files load. None was moved or deleted. No pass had finished, no result was opened,
  and no gate or assertion had failed.

### A17-D9, second restart approved by the author (27 Dec 2026, 11:59 Asia/Dhaka)

- **Cause, as reported by the author:** power cuts (A17-D7 and A17-D8).
- **Approval.** The author approved resuming the four lanes, one restart beyond the single retry of rule R6 for
  `lqm`, `ctrl`, `lqw` and `g2`. Finished trace files are kept. Each trace is seeded on its own, so an
  interrupted pass gives the same values as an uninterrupted one. `g3` and the validation-best passes have not
  started and keep their one retry.

### A17-D10, the AL-H wording row misdescribes the data (28 Dec 2026)

- **Verdict.** The frozen verdict of AL-H stays "RL wins", because one draw loses.
- **Problem.** Its wording row misdescribes the data. AL against NR2-fix is -3.2, +3.1, +0.2 and +3.6 % for
  draws 1-4 (mean 62.0 against 61.4 % on time).
- **In the paper.** The paper will give the verdict and all four draws, and will not use the wording row alone.
  The cause of the gap stays open, as section 9 requires.
- **When decided.** After the results were seen. No verdict changes.

### A17-D11, "best calibrated rule" in the LQ-H1 wording row (28 Dec 2026)

- **Verdict.** LQ-H1 stays "confirmed". Its four comparators were fixed in section 8 and all were beaten.
- **Problem.** The wording row says LQ beat "the best calibrated rule". The rule comparator of LQ-H1 is the
  combined table (Context-joint-500). On the main bank the calibrated designed rule (`Rule`) scored higher:
  59.85 against 59.76 % on time. LQ scored 71.12 % (mean of four draws).
- **What was not tested.** LQ against `Rule` is not one of the pre-registered comparisons. No test was run.
- **In the paper.** The paper will name the combined table as the comparator, will report the value of `Rule`,
  and will not claim a confirmed win over the best calibrated rule.
- **When decided.** After the results were seen. No verdict changes.
