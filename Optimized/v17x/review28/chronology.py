"""B7: chronology of every pre-registered stage (FREEZE.sha256 / AMENDMENTS.md): freeze commits, first runner
start, first commit with evaluation outputs, gaps, and flags. Read-only on git history and the runner heartbeat."""
import os, re, subprocess, datetime as dt
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..'))
FZ = 'paper/proposals/FREEZE.sha256'
def git(*a): return subprocess.run(['git', '-C', ROOT, *a], capture_output=True, text=True, check=True).stdout
TZ6 = dt.timezone(dt.timedelta(hours=6))
def when(c):
    a, cd = git('show', '-s', '--format=%aI|%cI', c).strip().split('|')
    return dt.datetime.fromisoformat(a), dt.datetime.fromisoformat(cd)
def fmt(t): return t.astimezone(TZ6).strftime('%Y-%m-%d %H:%M')
def is_anc(a, b): return subprocess.run(['git', '-C', ROOT, 'merge-base', '--is-ancestor', a, b]).returncode == 0
# hash history of every frozen file, from the history of FREEZE.sha256
hist = {}
for c in git('log', '--reverse', '--format=%h', '--', FZ).split():
    txt = git('show', f'{c}:{FZ}')
    for l in txt.splitlines():
        m = re.match(r'^([0-9a-f]{64})\s+(\S+)', l)
        if m:
            f, h = m.group(2), m.group(1)
            if not hist.get(f) or hist[f][-1][1] != h: hist.setdefault(f, []).append((c, h))
# runner heartbeat: first start per stage tag (times are UTC+6, the run PC's local time)
starts = {}
for l in open(os.path.join(ROOT, 'Optimized', 'v17x', 'logs', 'heartbeat_v17x.txt'), encoding='utf-8', errors='ignore'):
    if '| runner' in l and 'start (stages:' in l:
        m = re.search(r'stages: ([^;]*);', l)
        for s in [x.strip() for x in (m.group(1) if m else '').split(',') if x.strip()]:
            starts.setdefault(s, dt.datetime.strptime(l[:19], '%Y-%m-%d %H:%M:%S').replace(tzinfo=TZ6))
D = 'Optimized/v17x/Dataset/'
STAGES = [  # label, pre-registration file(s), evaluation outputs, runner tags
 ('W1 warm-up', ['W1_warmup_prereg.md'], [D+'table_warmup.csv'], ['w1']),
 ('G6 calibration budget', ['G6_calibration_budget_prereg.md'], [D+'table_cal500.csv'], ['g6a', 'g6b', 'g6c']),
 ('NR1 non-oracle base', ['NR1_nonoracle_residual_prereg.md'], [D+'table_nr1.csv'], ['nr1']),
 ('A6 PF timing', ['A6_pf_timing_prereg.md'], [D+'a6_pf_timing.csv'], ['a6']),
 ('A1, A3 (Checkpoint-5 list)', ['checkpoint5_list.md'], [D+'a1_peruser.mat', D+'a3_timing.mat'], ['a1', 'a3']),
 ('G10 operating grid', ['G10_operating_grid_prereg.md'], [D+'table_cells.csv'], ['g10']),
 ('NR2 confirmatory', ['NR2_confirmatory_prereg.md', '../analysis/nr2_stats.py'], [D+'table_nr2.csv'], ['nr2']),
 ('NR-G10', ['NR_G10_operating_grid_prereg.md'], [D+'table_cells_nr.csv'], ['nr_g10']),
 ('HR1 headroom', ['HR1_headroom_prereg.md', '../analysis/hr_stats.py'], ['paper/analysis/out/hr_values.csv'], ['hr1']),
 ('R1-R5 (Amendment 8)', ['R_presub_prereg.md', '../analysis/presub_stats.py'], [D+'presub/pertrace.csv'], ['r1_gbt', 'r2_rule', 'r3_nr2diag', 'r5_seeds']),
 ('R1b (Amendment 9)', ['R1b_ack_prereg.md', '../analysis/r1b_stats.py'], [D+'presub/r1b/pertrace_r1b.csv'], ['r1b_ack']),
 ('R1c (Amendments 10/10a)', ['R1c_ack_prereg.md', '../analysis/r1c_stats.py'], [D+'presub/r1c/pertrace_r1c.csv'], ['r1c']),
 ('R6 / R6b (Amendment 11)', ['R6_fullaction_prereg.md', '../analysis/r6_stats.py'], [D+'presub/r6/pertrace_r6.csv'], ['r6_fullaction']),
 ('S-EOT, D-PF (Amendment 12)', ['S_EOT_PF_prereg.md'], [D+'eot/eot_summary.txt', D+'eot/pf_diag_M2_M4.txt'], ['eot']),
 ('FT (Amendments 13, 14)', ['FT_fresh_trace_prereg.md', 'FT_objects.sha256', '../analysis/ft_stats.py', 'FT_seed_amendment.md'], [D+'ft/ft_primary.csv'], ['ft']),
 ('S-SYM (Amendment 13)', ['FT_fresh_trace_prereg.md'], [D+'ft/ssym_summary.txt'], []),
 ('T-GBT (Amendment 13)', ['FT_fresh_trace_prereg.md'], [D+'ft/tgbt_timing.txt'], []),
 ('D1-D3 (Amendment 15)', ['D_experiments_prereg.md', 'D_objects.sha256', '../../Optimized/v17x/d/d_stats.py'], [D+'d/d3_timing.csv', D+'d/tuning.csv', D+'d/pertrace_d.csv', D+'d/d2_pertrace.csv'], []),
 ('RS (Amendment 16)', ['RS_retrain_prereg.md', '../../Optimized/v17x/rs/rs_stats.py'], [D+'rs/ckpt/RS_ckpt.sha256', D+'rs/pertrace_rs.csv'], []),
]
# stages D and RS were not run by the v17x runner; their first run is the earliest timed evidence of a run (UTC+6)
MANUAL = {'D1-D3 (Amendment 15)': (dt.datetime(2026, 11, 30, 17, 18, 50, tzinfo=TZ6), 'D3: file time of d3_raw_N10_res.npz'),
          'RS (Amendment 16)': (dt.datetime(2026, 11, 30, 17, 57, 0, tzinfo=TZ6), 'seed-1 training launch, Amendment 16 D16-4')}

covered = {f for _, fs, _, _ in STAGES for f in fs}
out = ['# Chronology of the pre-registered stages (B7)', '',
       f'Generated {dt.datetime.now(TZ6).strftime("%Y-%m-%d %H:%M")} (UTC+6) from git history (`{FZ}`, first commit adding each output file) and the runner heartbeat '
       '(`Optimized/v17x/logs/heartbeat_v17x.txt`, local time of the run PC, UTC+6). Read-only; no runs.', '',
       '**Freeze** = first commit in which the file\'s hash entered `FREEZE.sha256`. **In force** = the last hash change before the first output commit. '
       '**Gap** = first output commit date minus the in-force freeze commit date. A stage is flagged if its output commit is not a descendant of the freeze commit, '
       'if output or first runner start predates the freeze, or if a pre-registration file (not `AMENDMENTS.md`) was re-hashed after its outputs were committed.', '',
       '| Stage | Pre-registration (in force) | Freeze commit | Author date | Commit date | First runner start | First output commit | Output commit date | Gap (freeze -> output) | Flag |',
       '|---|---|---|---|---|---|---|---|---|---|']
notes, flags = [], 0
for label, files, outs, tags in STAGES:
    oc = []
    for o in outs:
        r = git('log', '--diff-filter=A', '--format=%h', '--', o).split()
        if r: oc.append(r[-1])
    ocom = min(oc, key=lambda c: when(c)[1]) if oc else None
    ot = when(ocom)[1] if ocom else None
    prim = files[0]; ch = hist.get(prim, [])
    inforce = [c for c, h in ch if ocom and is_anc(c, ocom)]
    fc = inforce[-1] if inforce else (ch[0][0] if ch else None)
    fa, fcd = when(fc) if fc else (None, None)
    st = min([starts[t] for t in tags if t in starts], default=None)
    man = MANUAL.get(label)
    if man and not st: st = man[0]
    fl = []
    for f in files:
        for c, h in hist.get(f, []):
            pass
        inf = [c for c, h in hist.get(f, []) if ocom and is_anc(c, ocom)]
        if ocom and not inf: fl.append(f'{f}: no freeze before outputs')
        later = [c for c, h in hist.get(f, []) if ocom and not is_anc(c, ocom)]
        if later and f != 'AMENDMENTS.md':
            fl.append(f'{f} re-hashed after outputs in ' + ', '.join(later))
    if ot and fcd and ot < fcd: fl.append('output commit predates freeze')
    if st and fcd and st < fcd: fl.append('runner start predates freeze')
    gap = (ot - fcd) if (ot and fcd) else None
    gs = f'{gap.days} d {gap.seconds // 3600} h {(gap.seconds % 3600) // 60} min' if gap else '-'
    flags += bool(fl)
    out.append(f'| {label} | `{prim}` | `{fc}` | {fmt(fa) if fa else "-"} | {fmt(fcd) if fcd else "-"} | {(st.strftime("%Y-%m-%d %H:%M") + (" (" + man[1] + ")" if man else "")) if st else "- (not run by the runner)"} | '
               f'`{ocom}` | {fmt(ot) if ot else "-"} | {gs} | {"**FLAG**: " + "; ".join(fl) if fl else "none"} |')
    if len(ch) > 1 or len(files) > 1:
        for f in files:
            hh = hist.get(f, [])
            notes.append(f'- {label}, `{f}`: hash history ' + ', '.join(f'`{c}` ({fmt(when(c)[1])})' for c, _ in hh))
out += ['', f'**Flagged stages: {flags}.**', '', '## Hash histories (stages with more than one frozen file or version)', ''] + notes
others = [f for f in hist if f not in covered]
out += ['', '## Frozen files without their own stage', '']
for f in others:
    out.append(f'- `{f}`: ' + ', '.join(f'`{c}` ({fmt(when(c)[1])})' for c, _ in hist[f]))
out += ['', '## Notes', '',
        '- Commit dates record when results were committed, not when they were computed. The first runner start is the earlier, stronger bound on when a stage began.',
        '- S-SYM and T-GBT were run outside the runner (analysis and timing scripts), so they have no heartbeat start; S-SYM uses only stored per-trace results.',
        '- Stages D and RS were not run by the v17x runner. Their first run is the earliest timed evidence of a run: the file time of the first D3 output and the launch time recorded in Amendment 16 (D16-4); file times come from the original run PC and survive the copy to the second machine. Both are after the public deposit (Zenodo, 30 Nov 2026 17:14:57 UTC+6). `Optimized/v17x/Dataset/rs/rs_fix_check.txt` (15:41 on 30 Nov) is the pre-freeze fix check of Amendment 16 section 3 on calibration traces 60001-60100: it contains no evaluation trace and no outcome of the stage, and is not counted as a stage output.',
        '- For D and RS the first output commit is later than the computation (D1 and RS evaluation outputs were committed on 2 Dec after the runs of 1-2 Dec); the first run time above is the stronger bound.',
        '- The main round (v9-v17) predates `FREEZE.sha256`; its pre-registrations are in the per-version READMEs and are not covered here.',
        '- `AMENDMENTS.md` is re-hashed at every amendment by design (it is the amendment log); its later changes are listed but not flagged.']
open(os.path.join(ROOT, 'Optimized', 'v17x', 'Dataset', 'review28', 'chronology.md'), 'w', encoding='utf-8', newline='\n').write('\n'.join(out) + '\n')
print('\n'.join(out))
