"""rc_drill.py -- the restart drill: once, stops from outside the MATLAB process that rc_run.py started for
the rules pass, after at least 20 finished traces. The marker it writes lets the runner log a drill, not a crash."""
import glob, json, os, sys, time
import psutil
import rc_run as R

assert not os.path.exists(R.DRILL), 'the drill has been run'
while True:
    n = len(glob.glob(os.path.join(R.OUT, 'bank_rules', 'trace_*.mat')))
    if os.path.exists(os.path.join(R.OUT, 'rc_rules.sha256')):
        sys.exit('the pass finished before the drill')
    if n >= 20:
        break
    time.sleep(1)
ev = [json.loads(l) for l in open(R.STATUS, encoding='utf-8')]
pid = [e['pid'] for e in ev if e['event'] == 'start' and e.get('job') == 'rules' and e.get('kind') == 'pass'][-1]
root = psutil.Process(pid)
assert 'matlab' in root.name().lower(), 'the process is not MATLAB'
json.dump({'pid': pid, 'traces': n}, open(R.DRILL, 'w', encoding='utf-8'))
for q in root.children(recursive=True) + [root]:
    try:
        q.kill()
    except psutil.Error:
        pass
print(f'drill: stopped pid {pid} after {n} finished traces')
