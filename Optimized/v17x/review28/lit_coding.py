"""B8: literature coding sheet from the supplement S4 source (paper/lit/lit_matrix.csv).
Reason = the coded fields behind the decision (baselines used, tuning, read depth); no free text is added."""
import csv, os, collections
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..'))
R = list(csv.DictReader(open(os.path.join(ROOT, 'paper', 'lit', 'lit_matrix.csv'), newline='', encoding='utf-8')))
S = [r for r in R if r['calibrated_rule_baseline'] != 'n/a']   # same filter as paper/supplement/build_supplement.py (S4)
cnt = collections.Counter(r['calibrated_rule_baseline'] for r in S)
assert len(S) == 24 and (cnt['yes'], cnt['partial'], cnt['no'], cnt['unclear']) == (0, 3, 13, 8), (len(S), cnt)
out = os.path.join(ROOT, 'Optimized', 'v17x', 'Dataset', 'review28', 'lit_coding.csv')
with open(out, 'w', newline='', encoding='utf-8') as fh:
    w = csv.writer(fh, lineterminator='\n')
    w.writerow(['citation_key', 'year', 'venue', 'decision', 'reason', 'information_parity', 'read_depth', 'verification'])
    for r in S:
        reason = f"baselines: {r['baselines_used']}; tuned: {r['baselines_tuned']}"
        w.writerow([r['citation_key'], r['year'], r['venue'], r['calibrated_rule_baseline'], reason, r['information_parity'], r['read_depth'], r['verification']])
print(f"lit_coding.csv: {len(S)} papers; yes {cnt['yes']} / partial {cnt['partial']} / no {cnt['no']} / unclear {cnt['unclear']}")
