"""rs_trainer_patch.py -- Amendment 16 section 3: builds rs/DeepA2C_Shared_v17_rsfix.m from the frozen
trainer Optimized/v17/DeepA2C_Shared_v17.m, and checks that the committed copy differs from the frozen
trainer by exactly this change and nothing else.

The change: at RTT > 0 with scheduling-time PF averaging, the scheduled rate of the served user is
computed BEFORE harqTransmit_v17, from the process that is retransmitted (first proc_isRetx), exactly
as the evaluator does (Optimized/v17x/evalPolicy_presub.m:601-610). The frozen trainer computed it
after the transmission (DeepA2C_Shared_v17.m:425-440), when proc_isRetx of the retransmitted process
is already cleared, so it could read another HARQ process (D-RS).

usage: python rs_trainer_patch.py build | check
"""
import hashlib, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
FROZEN = os.path.join(os.path.dirname(os.path.dirname(HERE)), 'v17', 'DeepA2C_Shared_v17.m')
FIXED = os.path.join(HERE, 'DeepA2C_Shared_v17_rsfix.m')
FROZEN_SHA = 'f37993bba378e799623e3aacbce92dcc79f3b00859ed6d5e00290aac115785ca'

EDITS = [
    # 1. function name = file name
    ("function [actorNet, criticNet, learning_curve, entropy_curve, bestActorNet, bestCriticNet, bestEp, valCurve, trainInfo] = ...\n",
     "function [actorNet, criticNet, learning_curve, entropy_curve, bestActorNet, bestCriticNet, bestEp, valCurve, trainInfo] = ...\n"),
    # 2. scheduled rate before the transmission
    ("                [H, Q, bl1, isRetxTx] = harqTransmit_v17(sent, Strue(t,:), rb, H, Q, env, t, [], cur_dec_ids);\n",
     "                % RS fix (Amendment 16, RS_retrain_prereg.md section 3): scheduled rate of the served user\n"
     "                % computed BEFORE the transmission, from the retransmitted process, as the evaluator does\n"
     "                % (evalPolicy_presub.m:601-610). This is the only functional change to the frozen trainer.\n"
     "                if useScheduledPF\n"
     "                    sch_u_rs = find(schedM);\n"
     "                    r_sched_rs = zeros(1, N);\n"
     "                    if ~isempty(sch_u_rs)\n"
     "                        if retxReady(sch_u_rs)\n"
     "                            p_retx_rs = find(H.proc_isRetx(sch_u_rs, :), 1);\n"
     "                            r_sched_rs(sch_u_rs) = H.proc_tbs(sch_u_rs, p_retx_rs) * 1e-3;\n"
     "                        else\n"
     "                            tx_mcs_rs = max(0, min(14, sent(sch_u_rs) - 1));\n"
     "                            r_sched_rs(sch_u_rs) = tbsFromMCSandRB_v17(tx_mcs_rs, rb(sch_u_rs)) * 1e-3;\n"
     "                        end\n"
     "                    end\n"
     "                end\n"
     "                [H, Q, bl1, isRetxTx] = harqTransmit_v17(sent, Strue(t,:), rb, H, Q, env, t, [], cur_dec_ids);\n"),
    # 3. the post-transmission computation is replaced by the value computed before
    ("                if useScheduledPF\n"
     "                    sch_u = find(schedM);\n"
     "                    r_sched = zeros(1, N);\n"
     "                    if ~isempty(sch_u)\n"
     "                        if isRetxTx(sch_u)\n"
     "                            retx_p = find(H.proc_isRetx(sch_u, :));\n"
     "                            if ~isempty(retx_p)\n"
     "                                r_sched(sch_u) = H.proc_tbs(sch_u, retx_p(1)) * 1e-3;\n"
     "                            else\n"
     "                                r_sched(sch_u) = tbsFromMCSandRB_v17(H.proc_mcs(sch_u, 1), rb(sch_u)) * 1e-3;\n"
     "                            end\n"
     "                        else\n"
     "                            tx_mcs = max(0, min(14, sent(sch_u) - 1));\n"
     "                            r_sched(sch_u) = tbsFromMCSandRB_v17(tx_mcs, rb(sch_u)) * 1e-3;\n"
     "                        end\n"
     "                    end\n"
     "                    R_emas = (1 - ema) * R_emas + ema * r_sched;\n",
     "                if useScheduledPF\n"
     "                    r_sched = r_sched_rs;   % RS fix: computed before harqTransmit_v17 (see above)\n"
     "                    R_emas = (1 - ema) * R_emas + ema * r_sched;\n"),
]


def build(src):
    s = src
    head_old = 'function [actorNet, criticNet, learning_curve, entropy_curve, bestActorNet, bestCriticNet, bestEp, valCurve, trainInfo] = ...\n'
    assert s.count(head_old) == 1
    nxt = s.index(head_old) + len(head_old)
    line2 = s[nxt:s.index('\n', nxt) + 1]
    assert 'DeepA2C_Shared_v17(' in line2, line2
    s = s.replace(line2, line2.replace('DeepA2C_Shared_v17(', 'DeepA2C_Shared_v17_rsfix('), 1)
    for old, new in EDITS[1:]:
        assert s.count(old) == 1, old[:80]
        s = s.replace(old, new)
    return s


def main(mode):
    raw = open(FROZEN, 'rb').read()
    assert hashlib.sha256(raw).hexdigest() == FROZEN_SHA, 'frozen trainer changed'
    want = build(raw.decode('utf-8'))
    if mode == 'build':
        open(FIXED, 'w', newline='', encoding='utf-8').write(want)
        print('built', FIXED)
    have = open(FIXED, 'rb').read().decode('utf-8')
    assert have == want, 'rs trainer differs from frozen trainer + the RS fix'
    print('RS TRAINER CHECK PASS: DeepA2C_Shared_v17_rsfix.m = frozen trainer + the scheduled-rate fix, nothing else')


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else 'check')
