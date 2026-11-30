# Amendment 16 prep facts (30 Nov 2026, unfrozen)

## (a) NR2 training time per seed (Optimized/v17x/heartbeat_v17x.txt)
| seed | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---|---|---|---|---|---|---|---|---|---|
| s | 1774.4 | 1762.6 | 1737.7 | 2007.6 | 2245.8 | 1548.6 | 1598.6 | 1668.2 | 1490.1 | 1544.4 |
| heartbeat line | 2185 | 2191 | 2197 | 2203 | 2209 | 2230 | 2236 | 2242 | 2266 | 2272 |

Total 17 378 s (4.8 h) sequential.

## (a) Determinism by design (v17/DeepA2C_Shared_v17.m)
- :14 `rng(seed,'twister')` seeds the whole run; validation saves and restores the stream (:59, :716, :794).
- :753 the only parfor, taken only when n_envs > 1; env.a2c has no n_envs, so 1 (serial).
- dlnetwork initialised after the rng call (:87-88); maxNumCompThreads = 4 on this machine.
- Check (rs_determinism_check.m): seed 25243, 20 episodes, unchanged trainer, twice ->
  `DETERMINISM 20 episodes x 2 runs (seed 25243, 4 computational threads): bit-identical = 1 | 22.3 s and 11.8 s`

## (b) Fix
rs/DeepA2C_Shared_v17_rsfix.m = frozen trainer + pre-transmit scheduled-rate block (rsfix.diff,
+18/-16). The evaluator rule it copies is evalPolicy_presub.m:601-610 (r1 cited 482-484, the genie-CQI
lines; corrected in r2). rs_trainer_patch.py check: "RS TRAINER CHECK PASS".

## (c) Fix check (rs_fix_check.m, NR2 seed 1 greedy replay, calibration traces 60001-60100)
- frozen trainer rule: 46/16119 scheduled TTIs differ from the evaluator (0.29 %, = D-RS)
- RS-fixed rule: 0/16119 -> RS FIX CHECK PASS

## (d) Recipe-assertion limitation
The NR2 checkpoints store no env and no recipe fields (out = a2c, critic, lc, ent, abest, bestEp,
valc, late_credit_frac). rs_train.m therefore asserts against the checkpoints what they hold
(output fields, network layers, parameter names and sizes, lengths of lc and valc) and builds the
env and constants exactly as stage_nr2.m (rs_env.m, rs_config.m).

## (e) Smoke: `RS smoke seed 1 (seed 25243): 2 episodes in 13.2 s; recipe check PASS`

## r2 alignment (Amendment 16 r2, sha256 25586f19...)
- Section 4 hard stop enforced in rs_train.m: mode 'fix' refuses to start unless rs_train('repro') saved a
  bit-identical reproduction of NR2 seed 1, re-checked against the stored checkpoint; mode 'repro' errors
  on a mismatch. Test (rs_smoke_r2.log, freeze guard stubbed in a scratch copy):
  `GATE4 TEST: stopped: SECTION 4 HARD STOP: run rs_train('repro') first (... missing)`
- rs_eval.m: NR2-fix only (no separate reproduced-seed scheme), through d/evalPolicy_d.m.
