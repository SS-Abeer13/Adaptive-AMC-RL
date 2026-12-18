# Release: How Much Does Reinforcement Learning Add to Link Adaptation?

This archive is the complete code and data release for the paper

> **How Much Does Reinforcement Learning Add to Link Adaptation? A Pre-Registered Comparison with Calibrated Rules and Supervised Learning**

It contains everything needed to check the paper's numbers, re-run its statistics, re-evaluate its stored policies and, given the compute, re-train them: the simulator, the trace and CRN generators with all seeds, the trained policies and calibrated tables, the per-seed and per-trace results of every scheme, the analysis scripts, the case registry, the supplement files, and every pre-registration with its freeze hashes and chronology.

**Files in this record**

| File | What it is |
|---|---|
| `release.zip` | The archive (2,344 files, 166 MB unpacked) |
| `README_release.md` | This guide |
| `RELEASE_MANIFEST.csv` | Every file in `release.zip` with its path, category, size and SHA-256 |
| `supplement.pdf` | The supplementary material (S1–S6), also included as source files in `paper/supplement/files/` |

The pre-registration of the last two tests (Amendments 15–16) was deposited before any of their runs as **version 1 of this record**, DOI [10.5281/zenodo.24681577](https://doi.org/10.5281/zenodo.24681577), 30 Nov 2026.

---

## 1. Verify the archive

Every file can be checked against the manifest:

```python
import csv, hashlib
bad = [r['path'] for r in csv.DictReader(open('RELEASE_MANIFEST.csv'))
       if hashlib.sha256(open(r['path'], 'rb').read()).hexdigest() != r['sha256']]
print('all files verify' if not bad else bad)
```

Run it from the folder where `release.zip` was unpacked. Every pre-registered text, frozen script and frozen object is also listed in the freeze file:

```
cd paper/proposals
sha256sum -c FREEZE.sha256 --ignore-missing
```

`FREEZE.sha256` is the final freeze (v18). The earlier versions are kept as `FREEZE_v1.sha256` … `FREEZE_v17.sha256`.

**Line endings.** The files are the Windows working-tree bytes (CRLF). Git stores some of them with LF, so a few git blob hashes differ from the manifest. `FREEZE.sha256` and the manifest verify against the bytes in this archive.

---

## 2. Where to find what

### Top level

| Folder | Contents |
|---|---|
| `Optimized/v17/` | The simulator (`*_v17.m`), the main-round campaign M1–M4 (`v17_setup.m`, `runComparison_v17.m`), unit tests (`test_*_v17.m`), the RL trainers (`DeepA2C_Shared_v17.m`; also `DeepPPO_Shared_v17.m`, `DeepGRU_Shared_v17.m`), and the v17 results (`Dataset/`, `paper/`) |
| `Optimized/v17x/` | Every later stage: one MATLAB script per stage (`stage_<name>.m`), the stage runner (`run_v17x_all.m`, see `README_v17x_runner.md`), the evaluator used from the presubmission stages on (`evalPolicy_presub.m`), the supervised learners (`train_*.py`), and all results in `Dataset/` |
| `Optimized/v9` … `Optimized/v16/` | The per-version records (README and PLAN) of the earlier rounds |
| `Optimized/case_registry.csv` | The registry of the main-round cases (v9–v17) |
| `paper/proposals/` | Every pre-registration (`*_prereg.md`), the amendment log with all deviations (`AMENDMENTS.md`), the common rules (`common_rules.md`), and the freeze files |
| `paper/ledger/` | The claims ledger, the multiplicity accounting (`multiplicity.md`; 109 cases, 1,875 tests) and the robustness cases |
| `paper/analysis/` | The statistics scripts (`*_stats.py`) and their outputs (`out/`, `out_corrected/`) |
| `paper/supplement/files/` | The supplement's source files: S1 registry, S2 result tables, S3 pre-registrations and chronology, S4 literature screen, S5 reproducibility notes, S6 verbatim reports |
| `paper/release/git_log.txt` | Every commit of the repository with full hash, author date, commit date, subject and changed files |

### From the paper to the code, results and pre-registration

Stage names follow the paper's appendix "Map of the pre-registered checks". Results are under `Optimized/v17x/Dataset/` unless stated otherwise.

| Paper | Stage | Code | Results | Pre-registration |
|---|---|---|---|---|
| Appendix B, M1–M4 (original policy) | v17 | `Optimized/v17/` | `Optimized/v17/Dataset/`, `Optimized/v17/paper/` | `Optimized/v17/README_v17.md`, `PLAN_v17.md` |
| Rung 1, OLLA warm-up | W1 | `stage_w1.m` | `table_warmup.csv` | `W1_warmup_prereg.md` |
| Rung 2, calibrated rules and the combined table | G6 | `stage_g6a.m`, `stage_g6b.m`, `stage_g6c.m` | `table_cal500.csv`, `cal500_tables.txt` | `G6_calibration_budget_prereg.md` |
| Residual RL with a non-oracle base | NR1 | `stage_nr1.m` | `table_nr1.csv` | `NR1_nonoracle_residual_prereg.md` |
| Confirmation of the RL policy | NR2 | `stage_nr2.m` | `table_nr2.csv`, `REPORT_nr2.txt` | `NR2_confirmatory_prereg.md` |
| Other operating points | G10, NR-G10 | `stage_g10.m`, `stage_nr_g10.m` | `table_cells.csv`, `table_cells_nr.csv` | `G10_…`, `NR_G10_operating_grid_prereg.md` |
| Rung 3 controls, true-SINR learners, designed rule, more seeds | R1–R5 | `stage_r1_gbt.m`, `stage_r2_rule.m`, `stage_r3_nr2diag.m`, `stage_r5_seeds.m` | `presub/`, `paper/analysis/out/presub_*.csv` | `R_presub_prereg.md` |
| Rung 3, supervised learner on ACK/NACK | R1b, R1c | `stage_r1b_ack.m`, `stage_r1c.m`, `train_r1b_ack.py`, `train_r1c_ack.py` | `paper/analysis/out/r1b_*.csv`, `r1c_*.csv`; models `r1b_model.joblib`, `r1c_model_*.joblib` | `R1b_ack_prereg.md`, `R1c_ack_prereg.md` |
| Full action set | R6 | `stage_r6_fullaction.m` | `paper/analysis/out/r6_*.csv` | `R6_fullaction_prereg.md` |
| Headroom | HR1 | `stage_hr1.m` | `hr/` | `HR1_headroom_prereg.md` |
| End-of-trace accounting, PF definition, scheduler-rate diagnostic | S-EOT, D-PF, D-RS | `Optimized/v17x/eot/` | `eot/` | `S_EOT_PF_prereg.md` |
| Fresh-trace bank, symmetric rule, learner timing | FT, S-SYM, T-GBT | `stage_ft.m`, `Optimized/v17x/ft/` | `ft/` | `FT_fresh_trace_prereg.md`, `FT_seed_amendment.md` |
| Timing percentiles, retransmission shares, reproducibility facts, chronology, literature coding | review analyses | `Optimized/v17x/review28/` | `review28/` | none (descriptive) |
| Same-data planning test, late decisions, scoring only users who can win | D1, D2, D3 | `Optimized/v17x/d/`, `Optimized/v17x/d1/` | `d/` | `D_experiments_prereg.md` (Amendment 15) |
| RL retrained with the corrected scheduled rate | RS | `Optimized/v17x/rs/` | `rs/` | `RS_retrain_prereg.md` (Amendment 16) |

The chronology of every pre-registered stage (freeze commit, first run, first result, gap) is in `Optimized/v17x/Dataset/review28/chronology.md`. No result predates its freeze.

---

## 3. Reproduce

**Software.** MATLAB R2023a for the simulator, training and evaluation. Python 3.13 with NumPy 2.3.5 and SciPy for the statistics; scikit-learn 1.7.1 to load the stored tree models (`*.joblib`); ONNX Runtime 1.27.0 for the timing scripts.

**Three levels, from minutes to days:**

1. **Statistics from the stored results (minutes).** Each pre-registered stage has its frozen statistics script. Run it on the stored per-trace results to reproduce the verdicts and intervals: `paper/analysis/*_stats.py` for the stages up to R6, `paper/analysis/ft_stats.py` and `Optimized/v17x/ft/ssym.py` for FT and S-SYM, `Optimized/v17x/d/d_stats.py` and `Optimized/v17x/rs/rs_stats.py` for D and RS. Each script names the result files it reads.
2. **Re-evaluation of the stored policies (hours).** `Optimized/v17x/repro_check_20.m` re-evaluates the stored policies and comparators on the first 20 traces of a set; the results must equal the stored per-trace values exactly. Every stage ran this check before its own evaluation.
3. **Re-training (days).** Each stage is run by `Optimized/v17x/run_v17x_all.m` from its `stage_<name>.m`, with checkpoints and preflight time estimates; `README_v17x_runner.md` explains the runner. Training is deterministic: one seeded random stream per run, serial episodes. Re-training NR2 seed 1 with the frozen trainer reproduced the stored policy bit for bit (Amendment 16, §4). Compute per stage is listed in `paper/proposals/compute_basis.md` and in each stage's `PREFLIGHT_*.txt`.

**Seeds.** Every trace, CRN and decision-draw seed range is listed, with its source line, in `Optimized/v17x/Dataset/d1_prep/prep_facts.md` and asserted in `Optimized/v17x/d/d_assert_seeds.m`.

---

## 4. Deviations and known issues

All deviations from the pre-registrations are recorded in `paper/proposals/AMENDMENTS.md`, for example:

- **R6b withdrawn** (D15-2): its labels used useful-bit columns computed after the transmission.
- **Training-side scheduled-rate fault** at RTT 8 (D-RS): all 120 RTT 8 RL policies were trained with it; the headline policy was retrained without it (Amendment 16) and its ranking held.
- **Execution crashes** of MATLAB worker processes (D15-8 to D15-10, D16-4 to D16-6): units were re-run unchanged; determinism checks confirmed identical results.
- **Title wording** (D15-12).

A full `git bundle` of the repository (about 600 MB) is too large for this archive and is available from the authors.

---

## 5. Licence

Creative Commons Attribution 4.0 International (CC BY 4.0). Please cite the paper and this record.
