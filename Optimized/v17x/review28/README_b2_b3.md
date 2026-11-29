# review28 B2 and B3: method notes

Read-only analyses on stored models and traces. No training, no new verdicts.

## B2: timing percentiles (`timing_pct.py`)

- Copy of `ft/tgbt_b_timing.py`, with these changes:
  - It runs in four modes (export / worker / drive / aggregate).
  - It times only N = 10.
  - It adds the NR2 A2C full policy step, with the A3c NumPy harness copied verbatim from `run_a3c.py`.
  - It saves raw samples and leaves `tgbt_timing.txt` untouched.
- **Host:** the A3c timing PC (Intel64 Family 6 Model 142 Stepping 10, High performance power plan).
- **Protocol:** HIGH_PRIORITY_CLASS, single-threaded (OMP / MKL / OpenBLAS = 1, ORT intra = inter = 1, sequential). The median of the empty-loop timer floor is subtracted per round. Warm-up is 1,000 decisions (A2C) and 500 (GBT).
- **Two environments:**
  - **pinned** (`review28/venv_pinned`, not committed): NumPy 2.3.5, scikit-learn 1.7.1, onnxruntime 1.27.0, onnx 1.23.2.
  - **current** (system Python): NumPy 2.3.1, scikit-learn 1.9.0, onnxruntime 1.32.0, onnx 1.23.2.
  - Python is 3.13.5 in both; the stored A3c report lists 3.13.11.
  - The stored T-GBT-b run recorded no library versions. The NumPy and ORT pins come from `REPORT_a3c.txt`, the scikit-learn pin from the version stored in `r1b_model.joblib`. The onnx version was not recorded.
- **One shared model:** the pinned environment builds the ONNX model by the original route (`r1b_model.joblib` → `build_onnx_from_hgbt`). The equivalence check against scikit-learn reproduces the stored max |dp| (4.311e-07 for res, 6.251e-07 for full). Both environments then time the identical bytes (`raw/gbt_fit1_original_route.onnx`). A worker asserts |dp| ≤ 1e-6 and full MCS agreement against the exported trees before timing.
- **Design:** one sitting, six rounds alternating pinned / current, 30,000 decisions per scheme per round. The CSV pools the three rounds.
- **Run 0** (earlier the same evening, current environment, 100,000 decisions, ONNX model built from `r1b_trees.mat`) is kept in `raw/run0_*`. That model gives identical probabilities to the original route (max |dp| = 0).

## B3: retransmission shares (`run_b3.m`, `eot_instr/`, `retx_shares.py`)

- The stored per-trace values of NR2, G2 and G3 come from two harnesses (`evalPolicy_g6_eot`, `evalPolicy_presub_eot`). `eot/eval_set_eot.m` re-evaluates all stored schemes with both in `asrun` mode and asserts each value against the stored one (|diff| ≤ 1e-9).
- `eot_instr/` is a copy of `eot/`. The two evaluators are byte-identical to the originals.
- **Counters only:** global variables in `trafficPre_eot`, `trafficExpire_eot`, `trafficPost_eot` and `harqFeedback_eot`. They change no result and draw no random numbers.
- `eval_set_eot.m` changes only its path to `v17x/`. Its `check_repro` takes the oldest evaluation record (first in, first out) and logs it with the label.
- **Packet definition:** counted packets are those the on-time metric counts (`arr > countFrom`, `dl <= countTo`).
  - A delivered packet is classed by the highest HARQ retransmission count among the transport blocks credited to it (0–3).
  - A missed packet expired at its deadline. "Missed after NACK" means at least one of its transport blocks was NACKed.
  - Packets still pending at the end of the trace are not counted, as in the metric.
- **Sanity check** (`sanity_b3.m`, NR2 trace 1): delivered and missed counts equal `sum(okU)` and `sum(resU) - sum(okU)` for baseline and OLLA.
- **Order:** REPRO on traces 1–20 of each set (`raw/repro_<SET>.mat`), then traces 1–100 (`raw/b3_<SET>.mat`). Both passes assert every value.
