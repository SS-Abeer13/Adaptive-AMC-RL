"""rc_run.py -- runs the RC passes, searches and checks, one fresh MATLAB at a time (plan section 7).

MATLAB is started as in Dataset/a17/logs/run_phase5.py (no -wait, CREATE_NEW_PROCESS_GROUP), with its
stall watch: 20 minutes without CPU use or log output stops the process started here and counts as a
crash. After a crash the job is started again and goes on from what it saved. Every crash is logged with
the time and the position. Stop if the same position crashes twice, or after fifteen crashes in one job.
A MATLAB error in the log (test, assertion, hash) is not a crash and stops at once. A test (kind 'test')
is retried once.

usage: python rc_run.py test "rc_tests('hand')"
       python rc_run.py search fixed:rx olla:rx table:rx
       python rc_run.py freeze rules
       python rc_run.py pass rules main g2 g3
       python rc_run.py repeat main rules g2 g3
"""
import datetime, glob, json, os, re, subprocess, sys, time
import psutil

V17X = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(V17X, 'Dataset', 'rc')
LOGS = os.path.join(OUT, 'logs')
MATLAB = r'C:\Program Files\MATLAB\R2023a\bin\matlab.exe'
STATUS = os.path.join(LOGS, 'status_rc.jsonl')
DRILL = os.path.join(LOGS, 'drill.json')       # written by rc_drill.py when it stops a process
ERR = re.compile(r'Error (using|in) |\{Error|^\s*Error[ :]|Undefined (function|variable)|Unrecognized ', re.M)
STALL_S = 20 * 60
MAX_CRASHES = 15


def note(**kw):
    kw = dict(time=datetime.datetime.now().strftime('%Y-%m-%d %H:%M:%S'), **kw)
    with open(STATUS, 'a', encoding='utf-8') as f:
        f.write(json.dumps(kw) + '\n')
    print(kw, flush=True)


def kill(p):
    """Kill a process this runner started, with its children."""
    try:
        r = psutil.Process(p.pid)
        for q in r.children(recursive=True) + [r]:
            try:
                q.kill()
            except psutil.Error:
                pass
    except psutil.Error:
        pass


def matlab(cmd, log, **start):
    """Returns (result, pid, exit code); result is 'ok', 'error' (MATLAB message) or 'crash'."""
    batch = f"addpath(fullfile('{V17X}','rc')); {cmd}"
    p = subprocess.Popen([MATLAB, '-batch', batch, '-logfile', log], cwd=V17X,
                         stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                         creationflags=subprocess.CREATE_NO_WINDOW | subprocess.CREATE_NEW_PROCESS_GROUP)
    note(event='start', pid=p.pid, log=os.path.basename(log), **start)
    cpu_ref, size_ref, t_ref, stalled = 0.0, -1, time.time(), False
    while p.poll() is None:
        time.sleep(5)
        cpu = 0.0
        try:
            root = psutil.Process(p.pid)
            for q in [root] + root.children(recursive=True):
                try:
                    t = q.cpu_times(); cpu += t.user + t.system
                except psutil.Error:
                    pass
        except psutil.Error:
            pass
        size = os.path.getsize(log) if os.path.exists(log) else -1
        if cpu - cpu_ref > 5 or size != size_ref:
            cpu_ref, size_ref, t_ref = cpu, size, time.time()
        elif time.time() - t_ref > STALL_S:
            note(event='STALL', pid=p.pid, job=start.get('job'))
            kill(p); p.wait(); stalled = True
            break
    text = open(log, encoding='utf-8', errors='replace').read() if os.path.exists(log) else ''
    if ERR.search(text):
        return 'error', p.pid, p.returncode
    return ('ok' if p.returncode == 0 and not stalled else 'crash'), p.pid, p.returncode


def drilled(pid):
    if not os.path.exists(DRILL):
        return False
    d = json.load(open(DRILL, encoding='utf-8'))
    return d.get('pid') == pid


def position(kind, job):
    """pass: the next trace to compute; search: the saved (sweep, row) state, as a file stamp"""
    if kind in ('repeat', 'freeze'):
        return 0
    if kind == 'pass':
        return len(glob.glob(os.path.join(OUT, 'bank_' + job, 'trace_*.mat'))) + 1
    what, obj = job.split(':')
    f = os.path.join(OUT, f'search_{what}_{obj}_state.mat')
    return os.path.getmtime(f) if os.path.exists(f) else 0


def done(kind, job):
    if kind == 'pass':
        return os.path.exists(os.path.join(OUT, f'rc_{job}.sha256'))
    if kind == 'repeat':
        return os.path.exists(os.path.join(OUT, f'repeat_{job}.txt'))
    if kind == 'freeze':
        return os.path.exists(os.path.join(OUT, 'rx_rules.sha256'))
    return os.path.exists(os.path.join(OUT, f"search_{job.split(':')[0]}.mat"))


def stamp():
    return datetime.datetime.now().strftime('%m%d%H%M%S')


def run(kind, job):
    if kind == 'pass':
        cmd = f"rc_pass('{job}')"
    elif kind == 'repeat':
        cmd = f"rc_repeat('{job}')"
    elif kind == 'freeze':
        cmd = 'rc_freeze_rules(true)'
    else:
        what, obj = job.split(':')
        cmd = f"rc_search('{what}','{obj}')"
    crashes = []
    while not done(kind, job):
        log = os.path.join(LOGS, f"p2_{kind}_{job.replace(':', '_')}_{stamp()}.log")
        res, pid, rc = matlab(cmd, log, kind=kind, job=job, position=position(kind, job))
        if res == 'error':
            note(event='HALT', kind=kind, job=job, reason='MATLAB error', exit=rc)
            raise SystemExit(1)
        if res == 'ok' and done(kind, job):
            note(event='end', kind=kind, job=job)
            return
        if done(kind, job):
            note(event='CRASH_ON_EXIT', kind=kind, job=job, exit=rc)    # results complete and checked
            return
        at = position(kind, job)
        if drilled(pid):
            note(event='DRILL', kind=kind, job=job, position=at, exit=rc, text='stopped from outside; not a crash')
            continue
        crashes.append(at)
        note(event='CRASH', kind=kind, job=job, position=at, exit=rc, number=len(crashes))
        if crashes.count(at) >= 2 or len(crashes) >= MAX_CRASHES:
            note(event='HALT', kind=kind, job=job, reason='same position twice or fifteen crashes')
            raise SystemExit(1)


def test(cmd):
    name = re.sub(r'[^A-Za-z0-9]+', '_', cmd).strip('_')
    for attempt in (1, 2):
        log = os.path.join(LOGS, f'p2_test_{name}_{stamp()}.log')
        res, pid, rc = matlab(cmd, log, kind='test', job=cmd)
        note(event='end' if res == 'ok' else res.upper(), kind='test', job=cmd, attempt=attempt, exit=rc)
        if res == 'ok':
            return
        if res == 'error':
            break
    note(event='HALT', kind='test', job=cmd)
    raise SystemExit(1)


if __name__ == '__main__':
    kind, jobs = sys.argv[1], sys.argv[2:]
    assert kind in ('test', 'pass', 'search', 'repeat', 'freeze') and jobs
    os.makedirs(LOGS, exist_ok=True)
    for j in jobs:
        test(j) if kind == 'test' else run(kind, j)
    note(event='finished', kind=kind, job=' '.join(jobs))
