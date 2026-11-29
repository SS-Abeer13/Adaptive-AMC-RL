"""retx_shares.py -- review28 B3 aggregation. Reads raw/b3_<SET>.mat (written by run_b3.m)
and writes Dataset/review28/retx_shares.csv (per scheme family, seeds/fits pooled) and
Dataset/review28/retx_shares_by_label.csv (per stored label). Shares are over counted
packets (the same packets as the on-time metric): delivered after 0/1/2/3 retransmissions
(highest HARQ retransmission count among the packet's transport blocks) and missed."""
import os, re, sys
import numpy as np
import scipy.io as sio

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), "Dataset", "review28")
SETS = [("NR2", "main"), ("G2", "higher load"), ("G3", "longer deadline")]
FAM = [
    (r"nr2_seed_\d+", "RL (NR2 A2C; 10 seeds)"), (r"nr2_ens", "RL ensemble (NR2)"),
    (r"m1_seed_\d+", "RL (M1 A2C; 10 seeds)"), (r"r6a_seed_\d+", "RL-full (R6a; 10 seeds)"),
    (r"rl_seed_\d+", "RL (NR-G10 A2C; 10 seeds)"),
    (r"baseline", "Open-loop CQI"), (r"olla", "OLLA"), (r"olla_tuned500", "OLLA tuned"),
    (r"multi_olla", "Multi-OLLA"), (r"fixed500", "Fixed"), (r"fixedpu500", "FixedPU"),
    (r"ctx500", "Context table"), (r"ctxj500", "Context-joint table"),
    (r"gbt_res_ack_fit\d", "GBT-res-ACK (4 fits)"), (r"gbt_full_ack_fit\d", "GBT-full-ACK (4 fits)"),
    (r"cellfit_res_\d", "GBT-res-ACK cell fit (4 fits)"), (r"cellfit_full_\d", "GBT-full-ACK cell fit (4 fits)"),
    (r"transfer_res_\d", "GBT-res-ACK transfer (4 fits)"), (r"transfer_full_\d", "GBT-full-ACK transfer (4 fits)"),
    (r"r1_gbt_res", "GBT-res true-SINR (R1)"), (r"r1_gbt_full", "GBT-full true-SINR (R1)"),
    (r"r2_rule", "Rule (R2)"), (r"r2_rule_cal", "Rule calibrated (R2)"),
]

def family(label):
    for pat, name in FAM:
        if re.fullmatch(pat, label):
            return name
    raise KeyError(label)

def load(set_name, prefix):
    m = sio.loadmat(os.path.join(HERE, "raw", f"{prefix}_{set_name}.mat"), squeeze_me=True, struct_as_record=False)
    return np.atleast_1d(m["log"]), int(m["n_eval"])

def row(cnt, extra):
    d = cnt["d"]; miss = cnt["miss"]; n = d.sum() + miss
    sh = [x / n for x in d] + [miss / n]
    assert abs(sum(sh) - 1.0) < 1e-12
    return {**extra, "n_packets": int(n), "share_deliv_retx0": sh[0], "share_deliv_retx1": sh[1],
            "share_deliv_retx2": sh[2], "share_deliv_retx3": sh[3], "share_missed": sh[4],
            "share_missed_after_nack": cnt["miss_nack"] / n, "sum_of_shares": sum(sh),
            "delivered_share": d.sum() / n, "mean_trace_ontime": float(np.mean(cnt["vals"]))}

def main(prefix="b3"):
    fam_rows, lab_rows, max_diff = [], [], 0.0
    for set_name, desc in SETS:
        log, n_eval = load(set_name, prefix)
        by_lab, by_fam = {}, {}
        for r in log:
            max_diff = max(max_diff, float(r.absdiff))
            lab = str(r.scheme)
            for key, store in ((lab, by_lab), (family(lab), by_fam)):
                c = store.setdefault(key, {"d": np.zeros(4), "miss": 0.0, "miss_nack": 0.0, "vals": [], "labels": set(), "traces": set()})
                c["d"] += np.asarray(r.d, dtype=float); c["miss"] += float(r.miss); c["miss_nack"] += float(r.miss_nack)
                c["vals"].append(float(r.val)); c["labels"].add(lab); c["traces"].add(int(r.trace))
        for name, c in by_fam.items():
            fam_rows.append(row(c, {"set": set_name, "set_role": desc, "scheme": name,
                                    "n_policies": len(c["labels"]), "n_traces": len(c["traces"])}))
        for name, c in by_lab.items():
            lab_rows.append(row(c, {"set": set_name, "label": name, "n_traces": len(c["traces"])}))
    os.makedirs(OUT, exist_ok=True)
    for fn, rows in (("retx_shares.csv", fam_rows), ("retx_shares_by_label.csv", lab_rows)):
        cols = list(rows[0].keys())
        with open(os.path.join(OUT, fn), "w", encoding="utf-8", newline="") as f:
            f.write(",".join(cols) + "\n")
            for r in rows:
                f.write(",".join(str(r[c]) if isinstance(r[c], (str, int)) else f"{r[c]:.6f}" for c in cols) + "\n")
    print(f"max |computed - stored| over all evaluations = {max_diff:g}")
    print("ACCEPTANCE shares sum to 1:", "PASS" if all(abs(r["sum_of_shares"] - 1) < 1e-9 for r in fam_rows + lab_rows) else "FAIL")
    print(open(os.path.join(OUT, "retx_shares.csv")).read())

if __name__ == "__main__":
    main(*sys.argv[1:])
