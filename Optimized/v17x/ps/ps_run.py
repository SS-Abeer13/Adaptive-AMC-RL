"""ps_run.py -- runs the searches, passes and checks of the PS check, one fresh MATLAB at a time, with the
start method, stall watch and restart rule of rc/rc_run.py (whose functions it calls). Added here: a search
or pass that takes more than 1.5 times its estimate (Dataset/ps/estimates.json) is stopped.

usage: python ps_run.py test "ps_tests('qfit')"
       python ps_run.py search                      (all searches of ps_jobs.m, in order)
       python ps_run.py search fitrule:main:ack ...
       python ps_run.py freeze rules
       python ps_run.py pass main g2 g3
       python ps_run.py repeat main g2 g3
"""
import glob, json, os, re, subprocess, sys, time
import psutil

HERE = os.path.dirname(os.path.abspath(__file__))
V17X = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(V17X, 'rc'))
import rc_run as R                                                  # noqa: E402

OUT = os.path.join(V17X, 'Dataset', 'ps')
LOGS = os.path.join(OUT, 'logs')
R.STATUS = os.path.join(LOGS, 'status_ps.jsonl')                    # R.note writes here
ESTIMATES = os.path.join(OUT, 'estimates.json')                     # job -> hours
OVER = 1.5


def matlab(cmd, log, limit_s, **start):
    """rc_run.matlab with a time limit; returns (result, exit code, seconds)."""
    batch = f"addpath(fullfile('{V17X}','ps')); {cmd}"
    t0 = time.time()
    p = subprocess.Popen([R.MATLAB, '-batch', batch, '-logfile', log], cwd=V17X,
                         stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                         creationflags=subprocess.CREATE_NO_WINDOW | subprocess.CREATE_NEW_PROCESS_GROUP)
    R.note(event='start', pid=p.pid, log=os.path.basename(log), **start)
    cpu_ref, size_ref, t_ref, stopped = 0.0, -1, time.time(), None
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
        elif time.time() - t_ref > R.STALL_S:
            stopped = 'stall'
        if time.time() - t0 > limit_s:
            stopped = 'over'
        if stopped:
            R.note(event='STALL' if stopped == 'stall' else 'OVER_TIME', pid=p.pid, job=start.get('job'))
            R.kill(p); p.wait()
            break
    secs = time.time() - t0
    text = open(log, encoding='utf-8', errors='replace').read() if os.path.exists(log) else ''
    if stopped == 'over':
        return 'over', p.returncode, secs
    if R.ERR.search(text):
        return 'error', p.returncode, secs
    return ('ok' if p.returncode == 0 and not stopped else 'crash'), p.returncode, secs


def final_file(kind, job):
    name = {'search': f"search_{job.replace(':', '_')}.mat", 'freeze': 'ps_rules.sha256',
            'pass': f'ps_{job}.sha256', 'repeat': f'repeat_{job}.txt'}[kind]
    return os.path.join(OUT, name)


def position(kind, job):
    """pass: the next trace to compute; search: the time stamp of the saved state"""
    if kind == 'pass':
        return len(glob.glob(os.path.join(OUT, 'bank_' + job, 'trace_*.mat'))) + 1
    if kind == 'search':
        f = os.path.join(OUT, f"state_{job.replace(':', '_')}.mat")
        return os.path.getmtime(f) if os.path.exists(f) else 0
    return 0


def spent(kind, job):
    """seconds already used by earlier starts of the job"""
    if not os.path.exists(R.STATUS):
        return 0.0
    ev = [json.loads(l) for l in open(R.STATUS, encoding='utf-8')]
    return sum(e.get('seconds', 0) for e in ev if e.get('kind') == kind and e.get('job') == job)


def jobs_of_matlab():
    text = open(os.path.join(HERE, 'ps_jobs.m'), encoding='utf-8').read()
    body = text[text.index('J = {'):]
    return [':'.join(m) for m in re.findall(r"'(fitrule|fittab|timetab)', '(main|g2|g3)', '(ack|rx)'", body)]


def run(kind, job):
    if kind == 'search':
        cmd = "ps_search('{}','{}','{}')".format(*job.split(':'))
    else:
        cmd = {'pass': f"ps_pass('{job}')", 'repeat': f"ps_repeat('{job}')", 'freeze': 'ps_freeze()'}[kind]
    limit = float('inf')
    if kind in ('search', 'pass'):
        hours = json.load(open(ESTIMATES, encoding='utf-8'))[job if kind == 'search' else 'pass:' + job]
        limit = OVER * 3600 * hours
    crashes = []
    while not os.path.exists(final_file(kind, job)):
        log = os.path.join(LOGS, f"p_{kind}_{job.replace(':', '_')}_{R.datetime.datetime.now():%m%d%H%M%S}.log")
        res, rc, secs = matlab(cmd, log, limit - spent(kind, job), kind=kind, job=job, position=position(kind, job))
        done = os.path.exists(final_file(kind, job))
        base = dict(kind=kind, job=job, exit=rc, seconds=round(secs))
        if res == 'over':
            R.note(event='HALT', reason='more than 1.5 times the estimate', **base); raise SystemExit(1)
        if res == 'error':
            R.note(event='HALT', reason='MATLAB error', **base); raise SystemExit(1)
        if done:
            R.note(event='end' if res == 'ok' else 'CRASH_ON_EXIT', **base)
            return
        at = position(kind, job)
        crashes.append(at)
        R.note(event='CRASH', position=at, number=len(crashes), **base)
        if crashes.count(at) >= 2 or len(crashes) >= R.MAX_CRASHES:
            R.note(event='HALT', kind=kind, job=job, reason='same position twice or fifteen crashes')
            raise SystemExit(1)


def test(cmd):
    name = re.sub(r'[^A-Za-z0-9]+', '_', cmd).strip('_')
    for attempt in (1, 2):
        log = os.path.join(LOGS, f'p_test_{name}_{R.datetime.datetime.now():%m%d%H%M%S}.log')
        res, rc, secs = matlab(cmd, log, float('inf'), kind='test', job=cmd)
        R.note(event='end' if res == 'ok' else res.upper(), kind='test', job=cmd, attempt=attempt, exit=rc,
               seconds=round(secs))
        if res == 'ok':
            return
        if res == 'error':
            break
    R.note(event='HALT', kind='test', job=cmd)
    raise SystemExit(1)


if __name__ == '__main__':
    kind, jobs = sys.argv[1], sys.argv[2:]
    assert kind in ('test', 'search', 'freeze', 'pass', 'repeat')
    if kind == 'search' and not jobs:
        jobs = jobs_of_matlab()
    assert jobs
    os.makedirs(LOGS, exist_ok=True)
    for j in jobs:
        test(j) if kind == 'test' else run(kind, j)
    R.note(event='finished', kind=kind, job=' '.join(jobs))
