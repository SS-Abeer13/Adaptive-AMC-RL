# PS, addition 1: the frozen rules are scored again before the passes

Added 29 December 2026 on the author's instruction, with the approval of STOP 1 (commit f77ae53, pushed).
The searches had started; none had finished, and no calibration score of a new rule had been looked at.
`PS_packet_size_rule_plan.md` is unchanged, and no rule, grid, scheme list or test changes.

**Check.** After the freeze and before the passes, each of the frozen rules is scored once on its
calibration traces, one rule per fresh MATLAB (`Optimized/v17x/ps/ps_check_freeze.m`). The score is the one
of its version (ACK or RX) and must be identical to the score its search stored. No tolerance.

**If any rule differs,** the work stops and is reported; no pass runs.

A crash is handled as for the tests in `ps_run.py`: one retry, then stop.
