"""Assemble the supplementary material: case registry, comparator tables, pre-registrations
with hashes and freeze timeline. Run from the repository root or anywhere:
    python3 paper/supplement/build_supplement.py
Writes paper/supplement/files/ (S1-S3 + MANIFEST.sha256 + README.md) and
paper/supplement/supplement.tex. Compile with paper/supplement/make_pdf.sh (needs pandoc + LaTeX).
Nothing outside paper/supplement/ is modified.
"""
import csv, hashlib, os, re, shutil, subprocess
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
P = lambda *a: os.path.join(ROOT, *a)
OUT = os.path.join(HERE, 'files')
if os.path.isdir(OUT): shutil.rmtree(OUT)
for d in ['S1_registry', 'S2_comparator_tables', 'S3_preregistration', 'S4_literature', 'S5_audit', 'S6_reports']: os.makedirs(os.path.join(OUT, d))
GIT_ENV = dict(os.environ, TZ='Asia/Dhaka')   # the run PC's time zone (UTC+6); the runner heartbeat is written in local time
git = lambda *a: subprocess.run(['git', '-C', ROOT, *a], capture_output=True, text=True, env=GIT_ENV).stdout.strip()
sha = lambda f: hashlib.sha256(open(f, 'rb').read()).hexdigest()
def cp(src, sub, name=None):
    dst = os.path.join(OUT, sub, name or os.path.basename(src)); shutil.copyfile(src, dst); return dst

# ---------------- S1 registry
reg = cp(P('Optimized', 'case_registry.csv'), 'S1_registry')
rob = cp(P('paper', 'ledger', 'robustness_cases.csv'), 'S1_registry')
R = list(csv.DictReader(open(reg, newline=''))); RB = list(csv.DictReader(open(rob, newline='')))
n_cases = len({r['case_id'] for r in R}); n_rows = len(R)
rt = sum(int(x.get('tests') or 0) for x in RB)
EL = {x['case_id']: x for x in csv.DictReader(open(P('paper', 'ledger', 'registry_eligibility.csv'), newline='', encoding='utf-8'))}
cp(P('paper', 'ledger', 'registry_eligibility.csv'), 'S1_registry')
elig_rows, seen = [], set()
for r in R:
    if r['case_id'] in seen: continue
    seen.add(r['case_id'])
    crs = [x for x in R if x['case_id'] == r['case_id']]
    won = any(x['win'] == '1' for x in crs)
    if r['case_id'] in EL: e, note = EL[r['case_id']]['evidence_eligible'], EL[r['case_id']]['eligibility_note']
    elif not r['status'].startswith('valid'): e, note = 'no', r['status']
    else: e, note = 'yes', ''
    elig_rows.append(dict(case_id=r['case_id'], version=r['version'], tag=r['tag'], role=r['role'], status=r['status'], any_win=('yes' if won else 'no'), evidence_eligible=e, eligibility_note=note))
elig = os.path.join(OUT, 'S1_registry', 'case_eligibility.csv')
with open(elig, 'w', newline='', encoding='utf-8') as fh:
    w = csv.DictWriter(fh, fieldnames=list(elig_rows[0]), lineterminator='\n'); w.writeheader(); w.writerows(elig_rows)
n_elig = sum(1 for x in elig_rows if x['evidence_eligible'] == 'yes')
n_win_valid = sum(1 for x in elig_rows if x['any_win'] == 'yes' and x['status'].startswith('valid') and x['case_id'] != '46')
n_win_elig = sum(1 for x in elig_rows if x['any_win'] == 'yes' and x['evidence_eligible'] == 'yes')
rc, rr = sum(int(x['cases']) for x in RB), sum(int(x['rows']) for x in RB)

v11 = os.path.join(OUT, 'S1_registry', 'v11_cases.csv')
V11 = [x for x in R if x['version'] == 'v11']
with open(v11, 'w', newline='', encoding='utf-8') as fh:
    w = csv.DictWriter(fh, fieldnames=['case_id', 'version', 'tag', 'role', 'rl_scheme', 'primary_metric', 'rl_value', 'best_rule', 'margin_vs_best_rule_pct', 'win', 'status'], extrasaction='ignore', lineterminator='\n'); w.writeheader(); w.writerows(V11)
n_v11 = len({x['case_id'] for x in V11}); n_v11win = sum(1 for x in V11 if x['win'] == '1')

# ---------------- S2 comparator tables (stage, file, title)
T2 = [('v16', P('Optimized', 'v16', 'paper', 'table_core.csv'), 'v16 cases: residual A2C vs each comparator (trace level)'),
      ('v17', P('Optimized', 'v17', 'paper', 'table_core.csv'), 'v17 main round (M1--M4): every scheme vs each comparator (trace level)'),
      ('W1', P('Optimized', 'v17x', 'Dataset', 'table_warmup.csv'), 'W1: M1 against comparators with cold and warmed-up OLLA'),
      ('G6', P('Optimized', 'v17x', 'Dataset', 'table_cal500.csv'), 'G6: M1 against comparators re-calibrated on 500 traces'),
      ('NR1', P('Optimized', 'v17x', 'Dataset', 'table_nr1.csv'), 'NR1: residual on the non-oracle base, M1 traces'),
      ('NR2', P('Optimized', 'v17x', 'Dataset', 'table_nr2.csv'), 'NR2: confirmatory replication on fresh traces and seeds'),
      ('G10', P('Optimized', 'v17x', 'Dataset', 'table_cells.csv'), 'G10: M1 recipe at two neighbouring operating points'),
      ('NR-G10', P('Optimized', 'v17x', 'Dataset', 'table_cells_nr.csv'), 'NR-G10: non-oracle recipe at the two neighbouring operating points'),
      ('NR-G10 (descriptive)', P('paper', 'analysis', 'out', 'nr_g10_ctxj_descriptive.csv'), 'NR-G10 vs the G10 per-cell combined table (descriptive, not pre-registered)'),
      ('A6', P('Optimized', 'v17x', 'Dataset', 'a6_pf_timing.csv'), 'A6: PF-averaging definition and multi-process HARQ (rules only)'),
      ('A3c', P('Optimized', 'v17x', 'Dataset', 'table_a3c.csv'), 'A3c: per-TTI decision time (one laptop core; descriptive)'),
      ('R1', P('paper', 'analysis', 'out', 'presub_R1R2.csv'), 'R1/R2: NR2 relative to the true-SINR one-step learners and the designed rules, NR2 and M1 traces (margin: NR2 relative to the control; negative: the control is better)'),
      ('R1 secondary', P('paper', 'analysis', 'out', 'presub_R1R2_secondary.csv'), 'R1/R2 secondary comparisons (controls against the combined table and against each other)'),
      ('R4', P('paper', 'analysis', 'out', 'presub_R4.csv'), 'R4: other seed-level intervals (t, BCa, exact sign-flip) and power; sensitivity only'),
      ('R5 frozen', P('paper', 'analysis', 'out', 'presub_R5.csv'), 'R5: more seeds, frozen analysis (G2 affected by Deviation D1)'),
      ('R5 G2 corrected', P('paper', 'analysis', 'out', 'presub_G2corrected', 'presub_R5.csv'), 'R5: more seeds, G2 seeds 6-10 re-evaluated at the cell packet size (Deviation D1); reported next to the frozen record'),
      ('R1b', P('paper', 'analysis', 'out', 'r1b_R1.csv'), 'R1b: NR2 relative to the ACK-trained one-step learners (exploration logging), NR2 traces'),
      ('R1c summary', P('paper', 'analysis', 'out', 'r1c_summary.csv'), 'R1c: replication of the ACK-trained learners, state per trace set over four calibration draws'),
      ('R1c fits', P('paper', 'analysis', 'out', 'r1c_fits.csv'), 'R1c: each fit against the ten-seed RL policy of its trace set (margin: RL relative to the learner)'),
      ('R1c rules', P('paper', 'analysis', 'out', 'r1c_rules.csv'), 'R1c: each cell fit against the nine calibrated comparators of its cell (margin: learner relative to the comparator; Holm over nine)'),
      ('R6 fits', P('paper', 'analysis', 'out', 'r6_fits.csv'), 'R6: RL with the full action set (-4..+2) against each GBT-full-ACK draw on the NR2 traces (margin: RL-full relative to the draw; Holm over four)'),
      ('R6 secondary', P('paper', 'analysis', 'out', 'r6_secondary.csv'), 'R6 secondary, descriptive: RL-full against NR2, the combined table and the GBT-res-ACK draws; gap closure'),
      ('Side metrics', P('paper', 'analysis', 'out', 'presub_side_metrics.csv'), 'Learners and rules on the NR2 traces: on-time ratio, goodput, first-transmission BLER and fairness indices (Jain, edge5, edge10, bottom decile), from the exact evaluation path; includes the learners trained on simulator labels (GBT-res, GBT-full)'),
      ('HR1', P('paper', 'analysis', 'out', 'hr_values.csv'), 'HR1: one-step headroom over each calibrated table, by estimator (descriptive)'),
      ('FT primary', P('Optimized', 'v17x', 'Dataset', 'ft', 'ft_primary.csv'), 'FT: fresh-trace confirmation, primary families FT-H1 to H3 (as-run accounting), per draw; evaluated once on 500 fresh traces after all policies were frozen'),
      ('FT primary resolved', P('Optimized', 'v17x', 'Dataset', 'ft', 'out_resolved', 'ft_primary.csv'), 'FT primary families under the resolved end-of-trace accounting (secondary)'),
      ('FT secondary', P('Optimized', 'v17x', 'Dataset', 'ft', 'ft_secondary.csv'), 'FT secondary families, per draw'),
      ('FT schemes', P('Optimized', 'v17x', 'Dataset', 'ft', 'ft_schemes.csv'), 'FT: on-time ratio of every frozen scheme on the fresh traces, next to its value on the NR2 traces'),
      ('D1', P('Optimized', 'v17x', 'Dataset', 'd', 'd1_results.csv'), 'D1 (Amendment 15): same-data planning test, every family (D1-P, D1-S1 to S4) per training draw, with intervals; differences in percentage points (D1-P, S2, S3) or relative margins in percent (D1-S1, S4); numbers rounded to four significant digits (the CSV has full precision)'),
      ('RS', P('Optimized', 'v17x', 'Dataset', 'rs', 'rs_results.csv'), 'RS (Amendment 16): residual A2C retrained with the corrected scheduled rate, families RS-H and RS-S1 to S3, relative margins in percent, with intervals; rounded to four significant digits'),
      ('D2', P('Optimized', 'v17x', 'Dataset', 'd', 'd2_table.csv'), 'D2 (Amendment 15, descriptive): on-time ratio without and with the latency model at 1000 and 500 microseconds, and fallback share, traces 1-200; rounded to four significant digits; made by Optimized/v17x/d/d2_table.py from d2_pertrace.csv'),
      ('D3', P('Optimized', 'v17x', 'Dataset', 'd', 'd3_timing.csv'), 'D3 (Amendment 15, descriptive): decision time of the restricted and full supervised learner, all-users scoring and the exact bounded variant, at N = 10, 50 and 100; rounded to four significant digits'),
      ('Timing percentiles', P('Optimized', 'v17x', 'Dataset', 'review28', 'timing_pct.csv'), 'Decision time with the pinned and the current library versions: percentiles and deviation of the median from the original timing (review round 28)'),
      ('Timing rounds', P('Optimized', 'v17x', 'Dataset', 'review28', 'timing_rounds.csv'), 'Decision time per timing round (pinned and current libraries) against the reference median (review round 28)'),
      ('Retransmission shares', P('Optimized', 'v17x', 'Dataset', 'review28', 'retx_shares.csv'), 'Share of packets delivered at each transmission attempt and missed, per scheme and trace set (review round 28)')]
ROUND_TAGS = {'D1', 'RS', 'D2', 'D3', 'Timing percentiles', 'Timing rounds', 'Retransmission shares'}
s2 = []
for tag, src, title in T2:
    name = re.sub(r'[^A-Za-z0-9]+', '_', tag).strip('_') + '__' + os.path.basename(src)
    s2.append((tag, cp(src, 'S2_comparator_tables', name), title, os.path.relpath(src, ROOT)))

# ---------------- S3 pre-registrations, hashes, freeze timeline
FZ = P('paper', 'proposals', 'FREEZE.sha256')
fz = [l.split() for l in open(FZ) if re.match(r'^[0-9a-f]{64}\s', l)]
for f in ['FREEZE.sha256', 'FREEZE_v1.sha256', 'FREEZE_v2.sha256', 'FREEZE_v3.sha256', 'FREEZE_v5.sha256', 'NR2_reframing_proposal.md']:
    if os.path.exists(P('paper', 'proposals', f)): cp(P('paper', 'proposals', f), 'S3_preregistration')
stage_of = {'D_experiments_prereg.md': ('D1-D3', 'd', 'Optimized/v17x/Dataset/d/d3_timing.csv'),
            'RS_retrain_prereg.md': ('RS', 'rs', 'Optimized/v17x/Dataset/rs/ckpt/RS_ckpt.sha256'),
            'W1_warmup_prereg.md': ('W1', 'w1', 'Optimized/v17x/Dataset/table_warmup.csv'),
            'NR1_nonoracle_residual_prereg.md': ('NR1', 'nr1', 'Optimized/v17x/Dataset/table_nr1.csv'),
            'G6_calibration_budget_prereg.md': ('G6', 'g6a', 'Optimized/v17x/Dataset/table_cal500.csv'),
            'A6_pf_timing_prereg.md': ('A6', 'a6', 'Optimized/v17x/Dataset/a6_pf_timing.csv'),
            'G10_operating_grid_prereg.md': ('G10', 'g10', 'Optimized/v17x/Dataset/table_cells.csv'),
            'NR2_confirmatory_prereg.md': ('NR2', 'nr2', 'Optimized/v17x/Dataset/table_nr2.csv'),
            'NR_G10_operating_grid_prereg.md': ('NR-G10', 'nr_g10', 'Optimized/v17x/Dataset/table_cells_nr.csv'),
            'R_presub_prereg.md': ('R1-R5', 'r1_gbt', 'Optimized/v17x/Dataset/presub/pertrace.csv'),
            'R1b_ack_prereg.md': ('R1b', 'r1b_ack', 'Optimized/v17x/Dataset/presub/r1b/pertrace_r1b.csv'),
            'R1c_ack_prereg.md': ('R1c', 'r1c', 'Optimized/v17x/Dataset/presub/r1c/pertrace_r1c.csv'),
            'R6_fullaction_prereg.md': ('R6', 'r6_fullaction', 'Optimized/v17x/Dataset/presub/r6/pertrace_r6.csv'),
            'S_EOT_PF_prereg.md': ('S-EOT, D-PF', 'eot', 'Optimized/v17x/Dataset/eot/eot_summary.txt'),
            'FT_fresh_trace_prereg.md': ('FT, S-SYM, T-GBT', 'ft', 'Optimized/v17x/Dataset/ft/ft_primary.csv'),
            'FT_seed_amendment.md': ('FT seeds', 'ft', 'Optimized/v17x/Dataset/ft/ft_primary.csv')}
hb = open(P('Optimized', 'v17x', 'logs', 'heartbeat_v17x.txt'), encoding='utf-8', errors='ignore').read().splitlines()
starts = [(l[:19], [x for x in re.search(r'stages: ([^;]*);', l).group(1).split(',') if x.strip()]) for l in hb if '| runner' in l and 'start (stages:' in l]
rows3 = []
for h, f in fz:
    src = os.path.normpath(os.path.join(P('paper', 'proposals'), f))
    ok = sha(src) == h or os.path.basename(f) == 'AMENDMENTS.md'   # the amendment log is extended after every freeze (deposit and deviation entries); FREEZE.sha256 keeps its freeze-time hash
    cp(src, 'S3_preregistration')
    c = git('log', '--reverse', '--format=%h|%cd', '--date=format-local:%Y-%m-%d %H:%M', '-S', h, '--', 'paper/proposals/FREEZE.sha256').splitlines()
    fc, fd = c[0].split('|') if c else ('', '')
    st = stage_of.get(os.path.basename(f))
    first = rescommit = resdate = ''
    if st:
        s = [t for t, stg in starts if st[1] in [x.strip() for x in stg]]
        first = s[0] if s else ''
        r = git('log', '--reverse', '--format=%h|%cd', '--date=format-local:%Y-%m-%d %H:%M', '--diff-filter=A', '--', st[2]).splitlines()
        if r: rescommit, resdate = r[0].split('|')
    rows3.append(dict(file=os.path.basename(f), stage=st[0] if st else '', sha256=h, verifies=('yes' if sha(src) == h else 'amendment log (extended after the freeze)') if ok else 'NO',
                      freeze_commit=fc, freeze_time_utc6=fd, first_runner_start_utc6=first, results_commit=rescommit, results_time_utc6=resdate))
with open(os.path.join(OUT, 'S3_preregistration', 'freeze_timeline.csv'), 'w', newline='') as fh:
    w = csv.DictWriter(fh, fieldnames=list(rows3[0])); w.writeheader(); w.writerows(rows3)
bad = [r['file'] for r in rows3 if r['verifies'] == 'NO']
late = [r['file'] for r in rows3 if r['first_runner_start_utc6'] and r['freeze_time_utc6'] and r['first_runner_start_utc6'][:16] < r['freeze_time_utc6']]
if bad or late: raise SystemExit(f'freeze check failed: hash mismatch {bad}, run before freeze {late}')

# ---------------- S5 configuration audit and Deviation D1 verification
for src in [P('Optimized', 'v17x', 'AUDIT_config_all_stages.md'), P('Optimized', 'v17x', 'Dataset', 'presub', 'G2_D1_verification_note.md'),
            P('Optimized', 'v17x', 'Dataset', 'review28', 'repro_facts.md'), P('Optimized', 'v17x', 'Dataset', 'review28', 'drs_affected_runs.txt'), P('Optimized', 'v17x', 'Dataset', 'review28', 'lit_coding.csv')]:
    cp(src, 'S5_audit')
cp(P('Optimized', 'v17x', 'Dataset', 'review28', 'chronology.md'), 'S3_preregistration')

# ---------------- S6 diagnostic and sensitivity reports (verbatim, UTF-8)
REP = [('S-EOT: end-of-trace accounting sensitivity', P('Optimized', 'v17x', 'Dataset', 'eot', 'eot_summary.txt')),
       ('S-EOT: share of packets affected', P('Optimized', 'v17x', 'Dataset', 'eot', 'exposure_table.txt')),
       ('D-PF: PF-averaging definition, M2 and M4', P('Optimized', 'v17x', 'Dataset', 'eot', 'pf_diag_M2_M4.txt'), 'Note: the suggested paper wording at the end of this report (``their verdicts are unchanged\'\') is superseded. Under ACK-time PF averaging the RTT-0 goodput policy (M4) beats Fixed but loses to OLLA (per-comparator detail below), so the paper uses pre-registered row (b) and restricts the full-buffer claim to RTT 8.'),
       ('D-PF: per-comparator detail', P('Optimized', 'v17x', 'Dataset', 'eot', 'pf_diag_M4_detail.txt')),
       ('D-RS: retransmission scheduled-rate diagnostic', P('Optimized', 'v17x', 'Dataset', 'eot', 'diag_rsched_retx.txt')),
       ('FT: summary', P('Optimized', 'v17x', 'Dataset', 'ft', 'ft_summary.txt')),
       ('FT: end-of-trace exposure', P('Optimized', 'v17x', 'Dataset', 'ft', 'ft_exposure.txt')),
       ('S-SYM: symmetric seed-level check of frozen verdicts', P('Optimized', 'v17x', 'Dataset', 'ft', 'ssym_summary.txt')),
       ('T-GBT: decision time of the supervised learner', P('Optimized', 'v17x', 'Dataset', 'ft', 'tgbt_timing.txt')),
       ('HR1: headroom report', P('paper', 'analysis', 'out', 'hr_report.txt')),
       ('D1: verdicts and wording row (Amendment 15)', P('Optimized', 'v17x', 'Dataset', 'd', 'd1_summary.txt')),
       ('RS: verdicts, gap line and wording row (Amendment 16)', P('Optimized', 'v17x', 'Dataset', 'rs', 'rs_summary.txt')),
       ('RS section 4 reproducibility gate (frozen trainer, seed 1; log of the completed run)', P('Optimized', 'v17x', 'Dataset', 'rs', 'rs_gate4_run4.log')),
       ('RS fix check (Amendment 16 section 3, calibration traces 60001-60100)', P('Optimized', 'v17x', 'Dataset', 'rs', 'rs_fix_check.txt')),
       ('Evaluation determinism check, D1 and RS (one trace recomputed, outputs byte-identical)', P('Optimized', 'v17x', 'Dataset', 'eval_determinism_check.txt')),
       ('Evaluation determinism check: log', P('Optimized', 'v17x', 'Dataset', 'eval_determinism_check.log')),
       ('Tuning determinism check (one fit re-fitted to a scratch folder)', P('Optimized', 'v17x', 'Dataset', 'd', 'determinism_check', 'refit.log'))]
s6 = []
for item in REP:
    title, src = item[0], item[1]
    raw = open(src, 'rb').read()
    txt = raw.decode('utf-16') if raw[:2] in (b'\xff\xfe', b'\xfe\xff') else raw.decode('utf-8')
    dst = os.path.join(OUT, 'S6_reports', os.path.basename(src))
    open(dst, 'w', encoding='utf-8', newline='\n').write(txt.replace('\r\n', '\n'))
    s6.append((title, dst, os.path.relpath(src, ROOT), item[2] if len(item) > 2 else ''))

am = open(P('paper', 'proposals', 'AMENDMENTS.md'), encoding='utf-8').read().split('\n')
blocks, cur = [], None
for ln in am:
    if re.match(r'^- \*\*D1[56]-\d+', ln): cur = [ln]; blocks.append(cur)
    elif cur is not None and ln.startswith('  '): cur.append(ln)
    else: cur = None
exc = os.path.join(OUT, 'S6_reports', 'AMENDMENTS_D15_D16_entries.md')
open(exc, 'w', encoding='utf-8', newline='\n').write('\n'.join('\n'.join(b) for b in blocks) + '\n')
n15 = sum(1 for b in blocks if b[0].startswith('- **D15-')); n16 = sum(1 for b in blocks if b[0].startswith('- **D16-'))
assert (n15, n16) == (12, 7), (n15, n16)
s6.append(('Amendments 15 and 16: every deviation entry, verbatim (D15-1 to D15-12, D16-1 to D16-7; D15-2 is the withdrawal of R6b)', exc, 'paper/proposals/AMENDMENTS.md', ''))

# ---------------- S4 literature screening list (the learning-based LA papers counted in Sec. I)
LM = list(csv.DictReader(open(P('paper', 'lit', 'lit_matrix.csv'), newline='', encoding='utf-8')))
S4C = ['citation_key', 'year', 'venue', 'rl_method', 'baselines_used', 'baselines_tuned', 'calibrated_rule_baseline', 'information_parity', 'read_depth']
scr = [r for r in LM if r['calibrated_rule_baseline'] != 'n/a']
s4 = os.path.join(OUT, 'S4_literature', 'screened_learning_LA_papers.csv')
with open(s4, 'w', newline='', encoding='utf-8') as fh:
    w = csv.DictWriter(fh, fieldnames=S4C, extrasaction='ignore'); w.writeheader(); w.writerows(scr)
cnt = {v: sum(1 for r in scr if r['calibrated_rule_baseline'] == v) for v in ['yes', 'partial', 'no', 'unclear']}

# ---------------- LaTeX
def esc(s):
    s = str(s)
    for a, b in [('\\', r'\textbackslash{}'), ('&', r'\&'), ('%', r'\%'), ('_', r'\_'), ('#', r'\#'), ('$', r'\$'), ('{', r'\{'), ('}', r'\}'), ('~', r'\textasciitilde{}'), ('^', r'\textasciicircum{}')]:
        s = s.replace(a, b)
    return s
def fmtnum(v):
    try:
        f = float(v)
    except ValueError:
        return v
    return v if re.fullmatch(r'-?\d+', v.strip()) else ('%.4g' % f)
def longtable(path, cols=None, caption='', size=r'\scriptsize', sep='3pt', rnd=False):
    rows = list(csv.DictReader(open(path, newline='', encoding='utf-8')))
    cols = cols or list(rows[0])
    spec = '@{}' + 'l' * len(cols) + '@{}'
    head = ' & '.join(r'\textbf{' + esc(c) + '}' for c in cols) + r' \\'
    out = [size, r'\setlength{\tabcolsep}{' + sep + '}', r'\begin{longtable}{' + spec + '}', r'\caption{' + caption + r'}\\', r'\toprule', head, r'\midrule', r'\endfirsthead', r'\toprule', head, r'\midrule', r'\endhead']
    out += [' & '.join(esc(fmtnum(r[c]) if rnd else r[c]) for c in cols) + r' \\' for r in rows]
    out += [r'\bottomrule', r'\end{longtable}', r'\normalsize']
    return '\n'.join(out)
tex = [r'\documentclass[10pt]{article}', r'\usepackage[a4paper,margin=14mm]{geometry}', r'\usepackage{longtable,booktabs,pdflscape,array,calc,fvextra}', r'\usepackage[hidelinks]{hyperref}', r'\newcounter{none}', r'\setcounter{secnumdepth}{0}', r'\setcounter{tocdepth}{2}',
       r'\usepackage{fontspec}', r'\setmainfont{DejaVu Serif}', r'\setmonofont{DejaVu Sans Mono}[Scale=0.85]', r'\providecommand{\tightlist}{\setlength{\itemsep}{0pt}\setlength{\parskip}{0pt}}',
       r'\title{Supplementary material for ``How Much Does Reinforcement Learning Add to Link Adaptation? A Pre-Registered Comparison with Calibrated Rules and Supervised Learning''}',
       r'\date{Generated from repository commit ' + esc(git('rev-parse', '--short', 'HEAD')) + '}', r'\sloppy', r'\setlength{\emergencystretch}{3em}', r'\begin{document}', r'\maketitle', r'\tableofcontents', r'\clearpage',
       r'\section*{How to read this supplement}\addcontentsline{toc}{section}{How to read this supplement}',
       'All files are also provided as CSV or Markdown in the accompanying archive, with SHA-256 hashes in \\texttt{MANIFEST.sha256}. '
       f'S1 is the case registry: {n_cases} cases and {n_rows} scheme evaluations of the main round (v9--v17), plus the ledger of the {rc} cases and {rr} scheme evaluations of the pre-registered robustness checks ({n_cases + rc} cases, {n_rows + rr} scheme evaluations in total). '
       'S2 gives the per-case comparator tables that exist as result tables (v16, v17 and every robustness stage, including the one-step learner controls R1, R1b, their replication R1c, the full-action RL run R6, and the stages D and RS of Amendments 15 and 16 with the D2 and D3 tables, the decision-time percentiles and the retransmission shares); for v9--v15 the registry row carries the margin over the best rule, and the per-trace results are in the code and data release. '
       'S4 lists the screened learning-based link-adaptation papers with the codes behind the counts of Sections I and II. '
       'S3 lists every frozen pre-registration with its SHA-256 hash, the commit in which that hash entered \\texttt{FREEZE.sha256}, the first runner start of the stage (runner heartbeat); all times are UTC+6, the time zone of the run PC and the commit that added its results; the full texts follow. '
       'S5 holds the configuration audit, the Deviation~D1 verification note, the reproducibility facts, the list of training runs affected by the retransmission scheduled-rate fault, and the literature coding sheet. Deviation~D1: a symmetric configuration audit of all 13 stages (\\texttt{Optimized/v17x/AUDIT\\_config\\_all\\_stages.md}) found no other mismatch; a diagnostic cross-check that used 500 instead of 300 G2 traces explains an apparent discrepancy (\\texttt{G2\\_D1\\_verification\\_note.md}). '
       'S6 reproduces the diagnostic and sensitivity reports (end-of-trace accounting, PF-averaging definition, fresh-trace summary, symmetric seed check, decision time, headroom) verbatim, with the D1 and RS summaries, the RS reproducibility gate, both determinism checks, and every deviation entry of Amendments 15 and 16. '
       f'Evidence eligibility: a valid status alone does not make a case evidence. Of the {n_cases} main-round cases, {n_elig} are eligible as evidence; cases with a win: {n_win_valid} with a valid status and corrected verdict, {n_win_elig} eligible (S1, \\texttt{{case\\_eligibility.csv}}). '
       'Margins are relative differences in percent, paired per trace; ``beats\'\' follows the definition in Section V of the paper (Holm-adjusted Wilcoxon $p<0.05$ and 90\\,\\% CI lower bound above zero).',
       r'\clearpage', r'\begin{landscape}', r'\section{S1. Case registry}',
       longtable(reg, ['case_id', 'version', 'tag', 'role', 'rl_scheme', 'primary_metric', 'rl_value', 'best_rule', 'margin_vs_best_rule_pct', 'claimA', 'claimB', 'win', 'holm_vs_best', 'n_seeds', 'n_traces', 'status'],
                 f'Registry of the main round: {n_cases} cases, {n_rows} scheme evaluations (\\texttt{{case\\_registry.csv}}; the \\texttt{{correction}} column is in the CSV).', r'\tiny', '1.6pt'),
       longtable(elig, ['case_id', 'version', 'tag', 'role', 'status', 'any_win', 'evidence_eligible', 'eligibility_note'],
                 f'Evidence eligibility of the {n_cases} main-round cases ({n_elig} eligible). A valid status is not enough: exceptions are listed in \\texttt{{registry\\_eligibility.csv}}. Cases with a win: {n_win_valid} valid with corrected verdict, {n_win_elig} eligible as evidence.', r'\tiny', '1.6pt'),
       longtable(rob, ['stage', 'description', 'cases', 'rows', 'tests', 'prereg'], f'Ledger of the pre-registered robustness checks: {rc} cases, {rr} scheme evaluations, {rt} tests registered directly.', r'\scriptsize'),
       longtable(v11, ['case_id', 'tag', 'role', 'rl_scheme', 'primary_metric', 'rl_value', 'best_rule', 'margin_vs_best_rule_pct', 'win', 'status'],
                 f'The v11 cases: the other RL designs tried in an earlier round (PPO, a recurrent policy, a target-BLER action and variants), {n_v11} cases, {n_v11win} wins (rows of the registry above).', r'\scriptsize'),
       r'\section{S2. Comparator tables}']
SEL = {'D1': ['family', 'comparison', 'draw', 'fit', 'n_traces', 'n_seeds', 'mean_diff_pp', 'ci90_lo_pp', 'ci90_hi_pp', 'boot95_lo_pp', 'boot95_hi_pp', 'margin_pct', 'ci90_lo', 'ci90_hi', 'hier95_lo', 'hier95_hi', 'p', 'holm_p', 'seeds_ahead', 'rl_ontime', 'cmp_ontime', 'verdict'],
       'RS': ['family', 'comparison', 'fit', 'n_seeds', 'margin_pct', 'ci90_lo', 'ci90_hi', 'hier95_lo', 'hier95_hi', 'p', 'holm_p', 'seeds_ahead', 'rl_ontime', 'cmp_ontime', 'verdict'],
       'A6': ['cell', 'pf_mode', 'rtt', 'nproc', 'scheme', 'goodput_mean', 'goodput_ci_lo', 'goodput_ci_hi', 'jain_mean', 'edge5_mean'],
       'NR-G10 (descriptive)': ['cell', 'n_traces', 'n_seeds', 'ctxj_mean', 'primary_mean', 'margin_pct', 'ci90_lo', 'ci90_hi', 'wilcoxon_p', 'hier_ci95_lo', 'hier_ci95_hi', 'seeds_above']}
for tag, path, title, src in s2:
    extra = ' Columns omitted here are in the CSV.' if tag in SEL else ''
    tex.append(longtable(path, SEL.get(tag), esc(title) + r' Source: \texttt{' + esc(src) + '}.' + extra, r'\tiny', '2pt', rnd=tag in ROUND_TAGS))
tex += [r'\section{S3. Pre-registrations, hashes and freeze timeline}',
        longtable(os.path.join(OUT, 'S3_preregistration', 'freeze_timeline.csv'), ['file', 'stage', 'verifies', 'freeze_commit', 'freeze_time_utc6', 'first_runner_start_utc6', 'results_commit', 'results_time_utc6'],
                  'Every frozen file verifies against \\texttt{FREEZE.sha256}, except the amendment log \\texttt{AMENDMENTS.md}, which gains the deposit and deviation entries after each freeze. For each stage the hash entered the freeze file before the first runner start (stages D and RS: before the first run) and before the results commit. Full hashes are in \\texttt{freeze\\_timeline.csv}. The chronology below (generated by \\texttt{Optimized/v17x/review28/chronology.py}) lists the freeze commit, the first run, the first output commit and the gap of every stage, stages D and RS included; it flags no stage.', r'\scriptsize'),
        r'\subsection*{Chronology of the pre-registered stages}\addcontentsline{toc}{subsection}{Chronology of the pre-registered stages}',
        r'\VerbatimInput[fontsize=\tiny,breaklines=true,breakanywhere=true]{files/S3_preregistration/chronology.md}',
        r'\section{S4. Literature screening list}',
        longtable(s4, ['citation_key', 'year', 'venue', 'rl_method', 'baselines_tuned', 'calibrated_rule_baseline', 'information_parity', 'read_depth'],
                  f'The {len(scr)} learning-based link-adaptation papers screened for Section I, with the codes used there (calibrated-rule baseline: yes {cnt["yes"]}, partial {cnt["partial"]}, no {cnt["no"]}, unclear {cnt["unclear"]}). Codes were assigned by one coder from the abstract and the accessible text (column read\\_depth); a second coding was not done. Source: \\texttt{{paper/lit/lit\\_matrix.csv}}, which also gives baselines, setting and relevance.', r'\tiny', '2pt'),
        r'\section{S5. Audit, reproducibility facts and literature coding}',
        r'\subsection*{Reproducibility facts (review round 28)}\addcontentsline{toc}{subsection}{Reproducibility facts (review round 28)}',
        r'\VerbatimInput[fontsize=\tiny,breaklines=true,breakanywhere=true]{files/S5_audit/repro_facts.md}',
        r'\subsection*{Training runs affected by the retransmission scheduled-rate fault (D-RS)}\addcontentsline{toc}{subsection}{Training runs affected by the retransmission scheduled-rate fault (D-RS)}',
        r'\VerbatimInput[fontsize=\tiny,breaklines=true,breakanywhere=true]{files/S5_audit/drs_affected_runs.txt}',
        longtable(os.path.join(OUT, 'S5_audit', 'lit_coding.csv'), ['citation_key', 'year', 'venue', 'decision', 'reason', 'information_parity', 'read_depth', 'verification'],
                  'Literature coding sheet: the code assigned to each screened paper, the reason, and its verification status (\\texttt{lit\\_coding.csv}). The configuration audit and the Deviation~D1 note are in the archive (S5).', r'\scriptsize'),
        r'\section{S6. Diagnostic and sensitivity reports}']
for title, dst, src, note in s6:
    tex += [r'\subsection*{' + esc(title) + r'}\addcontentsline{toc}{subsection}{' + esc(title) + '}', r'\noindent Source: \texttt{' + esc(src) + r'}\par'] + ([r'\noindent\textbf{' + esc(note) + r'}\par\smallskip'] if note else []) + [
            r'\VerbatimInput[fontsize=\tiny,breaklines=true,breakanywhere=true]{' + os.path.relpath(dst, HERE).replace(os.sep, '/') + '}']
tex += [r'\end{landscape}']
for h, f in fz:
    b = os.path.basename(f)
    if b.endswith('.md'):
        tex += [r'\clearpage', r'\subsection*{' + esc(b) + r'}\addcontentsline{toc}{subsection}{' + esc(b) + '}', r'\noindent SHA-256: \texttt{\footnotesize ' + h + r'}\par\medskip', r'\input{md_' + re.sub(r'[^A-Za-z0-9]', '_', b) + '.tex}']
tex.append(r'\end{document}')
open(os.path.join(HERE, 'supplement.tex'), 'w', encoding='utf-8', newline='\n').write('\n'.join(tex) + '\n')

# ---------------- README + manifest
open(os.path.join(OUT, 'README.md'), 'w', encoding='utf-8', newline='\n').write(f"""# Supplementary material

- `S1_registry/case_registry.csv`: main round, {n_cases} cases, {n_rows} scheme evaluations (v9--v17), with the `correction` column.
- `S1_registry/robustness_cases.csv`: pre-registered robustness checks, {rc} cases, {rr} scheme evaluations. Project total: {n_cases + rc} cases, {n_rows + rr} scheme evaluations; Bonferroni pool at most {(n_rows + rr) * 10 + rt} tests.
- `S2_comparator_tables/`: per-case comparator tables (D1, RS, D2, D3, decision-time percentiles and rounds, retransmission shares, v16, v17, W1, G6, NR1, NR2, G10, NR-G10, NR-G10 descriptive, A6, A3c, R1/R2, R4, R5 frozen and G2-corrected, R1b, R1c, R6, side metrics, HR1, FT). For v9--v15 the registry row gives the margin over the best rule.
- `S3_preregistration/`: every frozen pre-registration and analysis script listed in `FREEZE.sha256` (stages D and RS included), the earlier freeze files, `freeze_timeline.csv` (hash, freeze commit, first runner start, results commit) and `chronology.md` (every stage, 0 flagged).
- `S4_literature/screened_learning_LA_papers.csv`: the {len(scr)} learning-based LA papers screened for the introduction, with their codes (calibrated-rule baseline yes {cnt['yes']} / partial {cnt['partial']} / no {cnt['no']} / unclear {cnt['unclear']}).
- `S6_reports/`: diagnostic and sensitivity reports (S-EOT, D-PF, D-RS, FT, S-SYM, T-GBT, HR1), the D1 and RS summaries, the RS section 4 gate, the evaluation and tuning determinism checks, and `AMENDMENTS_D15_D16_entries.md` (every deviation entry D15-1 to D15-12 and D16-1 to D16-7, verbatim), UTF-8 copies.
- `S1_registry/case_eligibility.csv` and `registry_eligibility.csv`: evidence eligibility of every main-round case; {n_win_elig} of {n_win_valid} valid winning cases are eligible (E4c is not: overlapping traces).
- `S5_audit/`: `AUDIT_config_all_stages.md`, `G2_D1_verification_note.md`, `repro_facts.md`, `drs_affected_runs.txt` and the literature coding sheet `lit_coding.csv`. Deviation D1: a symmetric configuration audit of all 13 stages found no other mismatch; a diagnostic cross-check that used 500 instead of 300 G2 traces explains an apparent discrepancy.
- `MANIFEST.sha256`: SHA-256 of every file in this archive. Verify with `sha256sum -c MANIFEST.sha256` from this folder.

Generated by `paper/supplement/build_supplement.py` at repository commit {git('rev-parse', '--short', 'HEAD')}.
""")
man = []
for d, _, fs in os.walk(OUT):
    for x in sorted(fs):
        fp = os.path.join(d, x); rel = os.path.relpath(fp, OUT).replace(os.sep, '/')
        if rel != 'MANIFEST.sha256': man.append(f'{sha(fp)}  {rel}')
open(os.path.join(OUT, 'MANIFEST.sha256'), 'w', newline='\n').write('\n'.join(sorted(man, key=lambda l: l.split('  ')[1])) + '\n')
print(f'S1: {n_cases} cases / {n_rows} rows + {rc} / {rr}; S2: {len(s2)} tables; S3: {len(rows3)} frozen files, all verify, none run before freeze')
for r in rows3: print(f"  {r['file']:36s} {r['stage']:7s} freeze {r['freeze_commit']} {r['freeze_time_utc6']}  start {r['first_runner_start_utc6'] or '-':19s}  results {r['results_commit']} {r['results_time_utc6']}")
