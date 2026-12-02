# d2_table.py  D2 table (Amendment 15, section 8): on-time ratio without and with the latency model,
# and fallback share, traces 1-200. Descriptive, no tests. Reads Dataset/d/pertrace_d.csv and d2_pertrace.csv.
import csv, os, collections
HERE = os.path.dirname(os.path.abspath(__file__)); DS = os.path.join(os.path.dirname(HERE), 'Dataset', 'd')
def mean(v): return sum(v) / len(v)
base = collections.defaultdict(list)
for r in csv.DictReader(open(os.path.join(DS, 'pertrace_d.csv'))):
    if int(r['trace']) <= 200: base[r['scheme']].append(float(r['value']))
lat = collections.defaultdict(list)
for r in csv.DictReader(open(os.path.join(DS, 'd2_pertrace.csv'))):
    lat[(r['scheme'], r['budget_us'])].append((float(r['ontime']), float(r['fallback_share'])))
rows = []
groups = [('NR2 (10 seeds)', ['NR2'], ['NR2'])]
for act in ('res', 'full'):
    for ver in ('all', 'bnd'):
        fits = ['M1fit%d' % k for k in range(1, 5)]
        groups.append(('L0 %s, %s (4 draws)' % (act, 'all-users' if ver == 'all' else 'bounded'),
                       ['L0-%s-%s' % (act, f) for f in fits], ['L0-%s-%s-%s' % (act, ver, f) for f in fits]))
for name, bs, ls in groups:
    b = mean([mean(base[s]) for s in bs])
    row = {'scheme': name, 'ontime_no_latency': b}
    for bud in ('1000', '500'):
        row['ontime_%sus' % bud] = mean([mean([a for a, _ in lat[(s, bud)]]) for s in ls])
        row['fallback_%sus' % bud] = mean([mean([f for _, f in lat[(s, bud)]]) for s in ls])
    rows.append(row)
with open(os.path.join(DS, 'd2_table.csv'), 'w', newline='') as fh:
    w = csv.DictWriter(fh, fieldnames=list(rows[0])); w.writeheader(); w.writerows(rows)
for r in rows: print('%-34s none %.4f | 1000us %.4f fb %.4f | 500us %.4f fb %.4f' % (r['scheme'], r['ontime_no_latency'], r['ontime_1000us'], r['fallback_1000us'], r['ontime_500us'], r['fallback_500us']))
