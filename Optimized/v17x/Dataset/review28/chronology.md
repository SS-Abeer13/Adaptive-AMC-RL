# Chronology of the pre-registered stages (B7)

Generated 2026-12-03 11:27 (UTC+6) from git history (`paper/proposals/FREEZE.sha256`, first commit adding each output file) and the runner heartbeat (`Optimized/v17x/logs/heartbeat_v17x.txt`, local time of the run PC, UTC+6). Read-only; no runs.

**Freeze** = first commit in which the file's hash entered `FREEZE.sha256`. **In force** = the last hash change before the first output commit. **Gap** = first output commit date minus the in-force freeze commit date. A stage is flagged if its output commit is not a descendant of the freeze commit, if output or first runner start predates the freeze, or if a pre-registration file (not `AMENDMENTS.md`) was re-hashed after its outputs were committed.

| Stage | Pre-registration (in force) | Freeze commit | Author date | Commit date | First runner start | First output commit | Output commit date | Gap (freeze -> output) | Flag |
|---|---|---|---|---|---|---|---|---|---|
| W1 warm-up | `W1_warmup_prereg.md` | `ebce975` | 2026-11-04 21:44 | 2026-11-04 21:44 | 2026-11-05 16:48 | `0386055` | 2026-11-08 05:39 | 3 d 7 h 55 min | none |
| G6 calibration budget | `G6_calibration_budget_prereg.md` | `8ab7be1` | 2026-11-04 22:42 | 2026-11-04 22:42 | 2026-11-05 16:48 | `0386055` | 2026-11-08 05:39 | 3 d 6 h 57 min | none |
| NR1 non-oracle base | `NR1_nonoracle_residual_prereg.md` | `ebce975` | 2026-11-04 21:44 | 2026-11-04 21:44 | 2026-11-05 16:48 | `0386055` | 2026-11-08 05:39 | 3 d 7 h 55 min | none |
| A6 PF timing | `A6_pf_timing_prereg.md` | `8ab7be1` | 2026-11-04 22:42 | 2026-11-04 22:42 | 2026-11-05 16:48 | `0386055` | 2026-11-08 05:39 | 3 d 6 h 57 min | none |
| A1, A3 (Checkpoint-5 list) | `checkpoint5_list.md` | `d08807f` | 2026-11-05 16:45 | 2026-11-05 16:45 | 2026-11-05 16:48 | `0386055` | 2026-11-08 05:39 | 2 d 12 h 54 min | none |
| G10 operating grid | `G10_operating_grid_prereg.md` | `d08807f` | 2026-11-05 16:45 | 2026-11-05 16:45 | 2026-11-08 09:44 | `fd6d7fb` | 2026-11-10 15:35 | 4 d 22 h 50 min | none |
| NR2 confirmatory | `NR2_confirmatory_prereg.md` | `a12d322` | 2026-11-08 09:09 | 2026-11-08 09:09 | 2026-11-10 03:52 | `fd6d7fb` | 2026-11-10 15:35 | 2 d 6 h 26 min | none |
| NR-G10 | `NR_G10_operating_grid_prereg.md` | `d7fd804` | 2026-11-10 15:37 | 2026-11-10 15:37 | 2026-11-10 15:53 | `97fc571` | 2026-11-11 06:18 | 0 d 14 h 41 min | none |
| HR1 headroom | `HR1_headroom_prereg.md` | `25b7279` | 2026-11-11 11:44 | 2026-11-11 11:44 | - (not run by the runner) | `de040ec` | 2026-11-11 15:23 | 0 d 3 h 38 min | none |
| R1-R5 (Amendment 8) | `R_presub_prereg.md` | `f631efe` | 2026-11-13 15:39 | 2026-11-13 15:39 | 2026-11-13 16:57 | `618eb47` | 2026-11-14 10:57 | 0 d 19 h 17 min | none |
| R1b (Amendment 9) | `R1b_ack_prereg.md` | `172f69c` | 2026-11-15 00:20 | 2026-11-15 00:20 | 2026-11-15 10:18 | `5183a89` | 2026-11-15 13:44 | 0 d 13 h 23 min | none |
| R1c (Amendments 10/10a) | `R1c_ack_prereg.md` | `27b6c37` | 2026-11-15 16:14 | 2026-11-15 16:14 | 2026-11-15 21:46 | `e59b477` | 2026-11-17 00:12 | 1 d 7 h 58 min | none |
| R6 / R6b (Amendment 11) | `R6_fullaction_prereg.md` | `8a3f5b0` | 2026-11-17 17:31 | 2026-11-17 17:31 | 2026-11-18 09:24 | `5fc0f11` | 2026-11-18 15:39 | 0 d 22 h 8 min | none |
| S-EOT, D-PF (Amendment 12) | `S_EOT_PF_prereg.md` | `12a672c` | 2026-11-19 13:04 | 2026-11-19 13:04 | 2026-11-19 15:26 | `097b6a4` | 2026-11-25 09:40 | 5 d 20 h 36 min | none |
| FT (Amendments 13, 14) | `FT_fresh_trace_prereg.md` | `4ec1d23` | 2026-11-25 01:19 | 2026-11-25 01:19 | 2026-11-25 11:58 | `355f92b` | 2026-11-26 03:36 | 1 d 2 h 17 min | none |
| S-SYM (Amendment 13) | `FT_fresh_trace_prereg.md` | `4ec1d23` | 2026-11-25 01:19 | 2026-11-25 01:19 | - (not run by the runner) | `bd06ce1` | 2026-11-25 01:23 | 0 d 0 h 4 min | none |
| T-GBT (Amendment 13) | `FT_fresh_trace_prereg.md` | `4ec1d23` | 2026-11-25 01:19 | 2026-11-25 01:19 | - (not run by the runner) | `f246c8e` | 2026-11-25 11:30 | 0 d 10 h 11 min | none |
| D1-D3 (Amendment 15) | `D_experiments_prereg.md` | `6b7e06f` | 2026-11-30 11:16 | 2026-11-30 11:16 | 2026-11-30 17:18 (D3: file time of d3_raw_N10_res.npz) | `db60f6d` | 2026-12-01 04:51 | 0 d 17 h 34 min | none |
| RS (Amendment 16) | `RS_retrain_prereg.md` | `42df383` | 2026-11-30 16:03 | 2026-11-30 16:03 | 2026-11-30 17:57 (seed-1 training launch, Amendment 16 D16-4) | `0ea627b` | 2026-12-01 10:33 | 0 d 18 h 30 min | none |

**Flagged stages: 0.**

## Hash histories (stages with more than one frozen file or version)

- G6 calibration budget, `G6_calibration_budget_prereg.md`: hash history `ebce975` (2026-11-04 21:44), `8ab7be1` (2026-11-04 22:42)
- A1, A3 (Checkpoint-5 list), `checkpoint5_list.md`: hash history `ebce975` (2026-11-04 21:44), `8ab7be1` (2026-11-04 22:42), `d08807f` (2026-11-05 16:45)
- G10 operating grid, `G10_operating_grid_prereg.md`: hash history `ebce975` (2026-11-04 21:44), `8ab7be1` (2026-11-04 22:42), `d08807f` (2026-11-05 16:45)
- NR2 confirmatory, `NR2_confirmatory_prereg.md`: hash history `a12d322` (2026-11-08 09:09)
- NR2 confirmatory, `../analysis/nr2_stats.py`: hash history `a12d322` (2026-11-08 09:09)
- HR1 headroom, `HR1_headroom_prereg.md`: hash history `25b7279` (2026-11-11 11:44)
- HR1 headroom, `../analysis/hr_stats.py`: hash history `25b7279` (2026-11-11 11:44)
- R1-R5 (Amendment 8), `R_presub_prereg.md`: hash history `f631efe` (2026-11-13 15:39)
- R1-R5 (Amendment 8), `../analysis/presub_stats.py`: hash history `f631efe` (2026-11-13 15:39)
- R1b (Amendment 9), `R1b_ack_prereg.md`: hash history `172f69c` (2026-11-15 00:20)
- R1b (Amendment 9), `../analysis/r1b_stats.py`: hash history `172f69c` (2026-11-15 00:20)
- R1c (Amendments 10/10a), `R1c_ack_prereg.md`: hash history `85b0518` (2026-11-15 15:40), `27b6c37` (2026-11-15 16:14)
- R1c (Amendments 10/10a), `../analysis/r1c_stats.py`: hash history `85b0518` (2026-11-15 15:40), `27b6c37` (2026-11-15 16:14)
- R6 / R6b (Amendment 11), `R6_fullaction_prereg.md`: hash history `8a3f5b0` (2026-11-17 17:31)
- R6 / R6b (Amendment 11), `../analysis/r6_stats.py`: hash history `8a3f5b0` (2026-11-17 17:31)
- FT (Amendments 13, 14), `FT_fresh_trace_prereg.md`: hash history `4ec1d23` (2026-11-25 01:19)
- FT (Amendments 13, 14), `FT_objects.sha256`: hash history `4ec1d23` (2026-11-25 01:19)
- FT (Amendments 13, 14), `../analysis/ft_stats.py`: hash history `4ec1d23` (2026-11-25 01:19)
- FT (Amendments 13, 14), `FT_seed_amendment.md`: hash history `effea24` (2026-11-25 11:52)
- D1-D3 (Amendment 15), `D_experiments_prereg.md`: hash history `6b7e06f` (2026-11-30 11:16)
- D1-D3 (Amendment 15), `D_objects.sha256`: hash history `6b7e06f` (2026-11-30 11:16)
- D1-D3 (Amendment 15), `../../Optimized/v17x/d/d_stats.py`: hash history `6b7e06f` (2026-11-30 11:16)
- RS (Amendment 16), `RS_retrain_prereg.md`: hash history `42df383` (2026-11-30 16:03)
- RS (Amendment 16), `../../Optimized/v17x/rs/rs_stats.py`: hash history `42df383` (2026-11-30 16:03)

## Frozen files without their own stage

- `common_rules.md`: `ebce975` (2026-11-04 21:44), `8ab7be1` (2026-11-04 22:42)
- `compute_basis.md`: `ebce975` (2026-11-04 21:44)
- `AMENDMENTS.md`: `8ab7be1` (2026-11-04 22:42), `d08807f` (2026-11-05 16:45), `a12d322` (2026-11-08 09:09), `2c9ff38` (2026-11-09 00:53), `d7fd804` (2026-11-10 15:37), `25b7279` (2026-11-11 11:44), `f631efe` (2026-11-13 15:39), `172f69c` (2026-11-15 00:20), `85b0518` (2026-11-15 15:40), `27b6c37` (2026-11-15 16:14), `8a3f5b0` (2026-11-17 17:31), `12a672c` (2026-11-19 13:04), `4ec1d23` (2026-11-25 01:19), `effea24` (2026-11-25 11:52), `6b7e06f` (2026-11-30 11:16), `42df383` (2026-11-30 16:03)
- `../../Optimized/v17x/d/d2_eval.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d3_dump.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d3_states_N10.mat`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d3_timing.py`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d_assert_seeds.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d_bank_trace.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d_check_objects.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d_code_files.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d_config.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d_env.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d_eval.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d_freeze_candidate.py`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d_gates.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d_load_model.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d_make_lut.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d_models_selected.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d_objects.py`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d_policies.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d_require_freeze.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d_sha256.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/d_tune.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/evalPolicy_d.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/evalPolicy_d3dump.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/tbs_lut.csv`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d/train_d.py`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d1/evalPolicy_d1log.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/d1/run_d1_relog.m`: `6b7e06f` (2026-11-30 11:16)
- `../../Optimized/v17x/rs/DeepA2C_Shared_v17_rsfix.m`: `42df383` (2026-11-30 16:03)
- `../../Optimized/v17x/rs/rs_check_trainer.m`: `42df383` (2026-11-30 16:03)
- `../../Optimized/v17x/rs/rs_code_files.m`: `42df383` (2026-11-30 16:03)
- `../../Optimized/v17x/rs/rs_config.m`: `42df383` (2026-11-30 16:03)
- `../../Optimized/v17x/rs/rs_determinism_check.m`: `42df383` (2026-11-30 16:03)
- `../../Optimized/v17x/rs/rs_env.m`: `42df383` (2026-11-30 16:03)
- `../../Optimized/v17x/rs/rs_eval.m`: `42df383` (2026-11-30 16:03)
- `../../Optimized/v17x/rs/rs_fix_check.m`: `42df383` (2026-11-30 16:03)
- `../../Optimized/v17x/rs/rs_freeze_candidate.py`: `42df383` (2026-11-30 16:03)
- `../../Optimized/v17x/rs/rs_gates.m`: `42df383` (2026-11-30 16:03)
- `../../Optimized/v17x/rs/rs_policies.m`: `42df383` (2026-11-30 16:03)
- `../../Optimized/v17x/rs/rs_require_freeze.m`: `42df383` (2026-11-30 16:03)
- `../../Optimized/v17x/rs/rs_run1.m`: `42df383` (2026-11-30 16:03)
- `../../Optimized/v17x/rs/rs_train.m`: `42df383` (2026-11-30 16:03)
- `../../Optimized/v17x/rs/rs_trainer_patch.py`: `42df383` (2026-11-30 16:03)
- `../../Optimized/v17x/rs/rsfix.diff`: `42df383` (2026-11-30 16:03)

## Notes

- Commit dates record when results were committed, not when they were computed. The first runner start is the earlier, stronger bound on when a stage began.
- S-SYM and T-GBT were run outside the runner (analysis and timing scripts), so they have no heartbeat start; S-SYM uses only stored per-trace results.
- Stages D and RS were not run by the v17x runner. Their first run is the earliest timed evidence of a run: the file time of the first D3 output and the launch time recorded in Amendment 16 (D16-4); file times come from the original run PC and survive the copy to the second machine. Both are after the public deposit (Zenodo, 30 Nov 2026 17:14:57 UTC+6). `Optimized/v17x/Dataset/rs/rs_fix_check.txt` (15:41 on 30 Nov) is the pre-freeze fix check of Amendment 16 section 3 on calibration traces 60001-60100: it contains no evaluation trace and no outcome of the stage, and is not counted as a stage output.
- For D and RS the first output commit is later than the computation (D1 and RS evaluation outputs were committed on 2 Dec after the runs of 1-2 Dec); the first run time above is the stronger bound.
- The main round (v9-v17) predates `FREEZE.sha256`; its pre-registrations are in the per-version READMEs and are not covered here.
- `AMENDMENTS.md` is re-hashed at every amendment by design (it is the amendment log); its later changes are listed but not flagged.
