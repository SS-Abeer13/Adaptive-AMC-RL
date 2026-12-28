"""rc_run.py -- runs the RC passes and searches, one fresh MATLAB at a time (plan section 7).

After a crash the job is started again and goes on from what it saved. Every crash is logged with the
time and the position. Stop if the same position crashes twice, or after five crashes in one job.
A MATLAB error in the log (test, assertion, hash) is not a crash and stops at once.

usage: python rc_run.py pass main rules g2 g3
       python rc_run.py search fixed:rx olla:rx table:rx
"""
import datetime, glob, json, os, re, subprocess, sys

V17X = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(V17X, 'Dataset', 'rc')
LOGS = os.path.join(OUT, 'logs')
MATLAB = r'C:\Program Files\MATLAB\R2023a\bin\matlab.exe'
STATUS = os.path.join(LOGS, 'status_rc.jsonl')
ERR = re.compile(r'^\{?\s*Error[ :]|Error using|Error in ', re.M)


def note(**kw):
    kw = dict(time=datetime.datetime.now().strftime('%Y-%m-%d %H:%M:%S'), **kw)
    with open(STATUS, 'a', encoding='utf-8') as f:
        f.write(json.dumps(kw) + '\n')
    print(kw, flush=True)


def position(kind, job):
    """pass: the next trace to compute; search: the saved (sweep, row) state, as a file stamp"""
    if kind == 'pass':
        return len(glob.glob(os.path.join(OUT, 'bank_' + job, 'trace_*.mat'))) + 1
    what, obj = job.split(':')
    f = os.path.join(OUT, f'search_{what}_{obj}_state.mat')
    return os.path.getmtime(f) if os.path.exists(f) else 0


def done(kind, job):
    if kind == 'pass':
        return os.path.exists(os.path.join(OUT, f'rc_{job}.sha256'))
    return os.path.exists(os.path.join(OUT, f"search_{job.split(':')[0]}.mat"))


def run(kind, job):
    if kind == 'pass':
        cmd = f"rc_pass('{job}')"
    else:
        what, obj = job.split(':')
        cmd = f"rc_search('{what}','{obj}')"
    crashes = []
    while not done(kind, job):
        stamp = datetime.datetime.now().strftime('%m%d%H%M%S')
        log = os.path.join(LOGS, f"p2_{kind}_{job.replace(':', '_')}_{stamp}.log")
        note(event='start', job=job, position=position(kind, job), log=os.path.basename(log))
        batch = f"addpath(fullfile('{V17X}','rc')); {cmd}"
        rc = subprocess.run([MATLAB, '-batch', batch, '-logfile', log, '-wait'], cwd=V17X,
                            stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                            creationflags=getattr(subprocess, 'CREATE_NO_WINDOW', 0)).returncode
        text = open(log, encoding='utf-8', errors='replace').read() if os.path.exists(log) else ''
        if ERR.search(text):
            note(event='HALT', job=job, reason='MATLAB error', exit=rc)
            raise SystemExit(1)
        if rc == 0 and done(kind, job):
            note(event='end', job=job)
            return
        if done(kind, job):
            note(event='CRASH_ON_EXIT', job=job, exit=rc)        # results complete and checked
            return
        at = position(kind, job)
        crashes.append(at)
        note(event='CRASH', job=job, position=at, exit=rc, number=len(crashes))
        if crashes.count(at) >= 2 or len(crashes) >= 5:
            note(event='HALT', job=job, reason='same position twice or five crashes')
            raise SystemExit(1)


if __name__ == '__main__':
    kind, jobs = sys.argv[1], sys.argv[2:]
    assert kind in ('pass', 'search') and jobs
    os.makedirs(LOGS, exist_ok=True)
    for j in jobs:
        run(kind, j)
    note(event='finished', job=' '.join(jobs))
