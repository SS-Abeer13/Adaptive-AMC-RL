# MX: plan and code of the last experiments, deposited before they are evaluated

## The project

**How Much Does Reinforcement Learning Add to Link Adaptation? A Pre-Registered Comparison with Calibrated Rules and
Supervised Learning**

A simulation study of adaptive modulation and coding for packets with deadlines on a shared downlink. At every new
transmission a controller chooses an offset on the reported channel quality, and so the modulation and coding
scheme. The measure is the share of packets delivered before their deadline (the on-time ratio). Learned
controllers (offline reinforcement learning on logs, and online actor-critics) are compared with link-adaptation
rules and with small tables and rules searched on calibration traffic.

- Last public release of the project: [10.5281/zenodo.25392002](https://doi.org/10.5281/zenodo.25392002)
  (version v5, 18 December 2026).
- Commit of the code in this folder: `e034dce`.

## The check

Until now every scenario had packets of one size, so it is open whether knowing the packet size is worth anything,
or whether earlier gains came from a better form of rule. The check has four parts: packets of mixed sizes (A),
simple rules against the learner on new traces (B), two other schedulers (C), and a refit learner that collects its
own data (D). The full text, with the controllers, the seed ranges, the **130 tests** and the wording of every
conclusion, is `MX_mixed_sizes_plan.md`.

All four parts were designed after earlier results of the project were known. No evaluation trace of this check had
been generated when this folder was deposited.

## Files

| File | Content |
|---|---|
| `MX_mixed_sizes_plan.md` | the plan |
| `mx/` | simulator, logger, searches, training, refit learner, passes and tests |
| `mx_stats.py` | every test and label of the plan |
| `SHA256SUMS.txt` | hash of every file above and of this README |

The code calls functions of the project that are not repeated here (the evaluator, the calibration and statistics
functions of earlier steps). It is deposited to fix what will be run, not to run by itself.
