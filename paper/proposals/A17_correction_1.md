# Amendment 17, correction 1: tolerance of the AL export check

Status: **FROZEN** (27 Dec 2026, Freeze v20), approved by the author. It is frozen as Freeze v20 and deposited publicly before any AL checkpoint is selected and before any evaluation of Amendment 17. The amendment text (`A17_review_controls_prereg.md`, r5) stays as frozen. This file replaces one sentence of its §6b.

## 1. What failed

`al_export.m` checks that AL's actor gives the same logits in MATLAB as in PyTorch, on 1,000 logged rows, for each of the 50 stored checkpoints. §6b fixed an absolute tolerance of 1e-5. For draw 1 the check stopped at checkpoint 4 with a difference of 1.14e-05, twice (`A17_DEVIATIONS.md`, A17-D2).

## 2. Why the tolerance was wrong

The networks use single precision, whose rounding error grows with the size of the numbers. The largest logits of the draw 1 checkpoints lie between 21 and 71. An independent recomputation in NumPy from the stored weights gave:

| Quantity, draw 1, all 50 checkpoints | Value |
|---|---|
| Largest difference between two single-precision evaluations | 1.91e-05 |
| The same, relative to the checkpoint's largest logit | 3.3e-07 |
| Checkpoints above the absolute tolerance | 32 of 50 |
| Rows where the highest-logit action differs | 0 of 50,000 |

The relative difference is about three single-precision spacings. An absolute limit of 1e-5 rejects correct exports once logits are large.

## 3. The new rule

For each checkpoint, the largest absolute logit difference must be at most

> 1e-6 × max(1, largest absolute PyTorch logit of that checkpoint on the 1,000 rows).

This applies to all four draws. With this rule, the highest-logit action can differ only on rows whose two highest logits are closer than twice the limit. The number of such differing rows is printed for each draw. The rule is not changed again. If a draw fails it, AL stops for that draw and the case comes back to the author.

Only the check in `al_export.m` changes. Training, checkpoints, selection on validation traces 80001–80010, evaluator, comparisons and wording do not change. Unit check 8 passed under the stricter old rule; its printed text still names 1e-5.

## 4. What was known when this was written

- The rule was chosen after the logits of draw 1 were seen. It concerns numerical agreement only.
- No AL checkpoint had been scored on a validation trace, and no draw 2–4 had been trained.
- No bank of Amendment 17 had been generated, and no scheme of it had been evaluated on an evaluation trace.

## 5. Disclosure: two machines

- The §3 gate failed on the second PC (AMD Ryzen 7 7700, 8 threads; A17-D1). The same gate, unchanged, passed bit for bit on the original PC (Intel Core i5-8350U, 4 threads; same MATLAB build, 9.14.0.2206163). The stored R6a seed 1 is the same file on both (SHA-256 `0248e66981175671af02fd90c1750dc8709ccfb9ca47818f6a289cb73798089f`).
- The failure is therefore attributed to the machine and not to the recipe.
- RF, seeds 1–10, is trained on the original PC. EX, EXF, RX1, RX2, the tuning, AL and the LQ fits run on the second PC. The stored RL networks (NR2, NR2-fix, R6a) come from the original PC.
- Comparisons between RL arms may therefore cross machines. The same seed on the two machines gives different networks, so seed pairing does not remove training noise there. Every arm has ten seeds, and the seed bootstrap covers this variation.
- All schemes are evaluated on the second PC, where the REPRO gate reproduced 380 stored values exactly (D15-10).

This file is frozen only after the ten RF checkpoints have been copied to the second PC and their hashes verified.
