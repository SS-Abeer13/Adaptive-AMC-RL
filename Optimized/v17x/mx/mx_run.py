"""mx_run.py -- runs the MX jobs, one fresh MATLAB at a time, with the start method, stall watch and restart
rule of rc/rc_run.py and a time limit of 1.5 times the estimate (Dataset/mx/estimates.json, hours).

usage: python mx_run.py test "mx_tests('same')"
       python mx_run.py log                     the four MX logs
       python mx_run.py fit                     the twelve learners of part A
       python mx_run.py search [JOB ...]        default: all jobs of mx_jobs.m, in order
       python mx_run.py refit [RUN ...]         default: runs 1 to 4, 30 rounds each, then the curve
       python mx_run.py freeze
       python mx_run.py pass MX MXU B
       python mx_run.py repeat MX MXU B
"""
import json, os, re, subprocess, sys, time
import psutil

HERE = os.path.dirname(os.path.abspath(__file__))
V17X = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(V17X, 'rc'))
import rc_run as R                                                  # noqa: E402

OUT = os.path.join(V17X, 'Dataset', 'mx')
LOGS = os.path.join(OUT, 'runlogs')
PYFIT = os.path.join(V17X, 'review28', 'venv_pinned', 'Scripts', 'python.exe')
R.STATUS = os.path.join(LOGS, 'status_mx.jsonl')                    # R.note writes here
ESTIMATES = os.path.join(OUT, 'estimates.json')
OVER = 1.5
JOBS = ['fixed_1', 'olla_main', 'fitrule_1', 'fittab_1', 'fittab_2', 'fittab_3', 'fittab_4', 'sizetab_1', 'sizetab_2', 'sizetab_3', 'sizetab_4',
        'calib36_1', 'cqitab_1', 'cqitab_2', 'cqitab_3', 'cqitab_4', 'cqitab_main']


def matlab(cmd, log, limit_s, **start):
    """rc_run.matlab with a time limit; returns (result, exit code, seconds)."""
    batch = f"addpath(fullfile('{V17X}','mx')); {cmd}"
    t0 = time.time()
    p = subprocess.Popen([R.MATLAB, '-batch', batch, '-logfile', log], cwd=V17X,
                         stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                         creationflags=subprocess.CREATE_NO_WINDOW | subprocess.CREATE_NEW_PROCESS_GROUP)
    R.note(event='start', pid=p.pid, log=os.path.basename(log), **start)
    cpu_ref, size_ref, t_ref, stopped = 0.0, -1, time.time(), None
    while p.poll() is None:
        time.sleep(3)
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


def spent(kind, job):
    """seconds already used by earlier starts of the job"""
    if not os.path.exists(R.STATUS):
        return 0.0
    ev = [json.loads(l) for l in open(R.STATUS, encoding='utf-8')]
    return sum(e.get('seconds', 0) for e in ev if e.get('kind') == kind and e.get('job') == job)


def position(kind, job):
    """where a job stands: the same value after two crashes stops it"""
    if kind == 'pass':
        d = os.path.join(OUT, f'bank_{job}')
        return len([f for f in os.listdir(d) if f.endswith('.mat')]) + 1 if os.path.isdir(d) else 1
    if kind == 'search':
        f = os.path.join(OUT, f'state_{job}.mat')
        return os.path.getmtime(f) if os.path.exists(f) else 0
    return 0


def run(kind, job, cmd, final, estimate=None):
    """start MATLAB until the final file of the job exists"""
    limit = float('inf')
    if estimate:
        limit = OVER * 3600 * json.load(open(ESTIMATES, encoding='utf-8'))[estimate]
    crashes = []
    os.makedirs(LOGS, exist_ok=True)
    while not os.path.exists(final):
        log = os.path.join(LOGS, f'p_{kind}_{job}_{R.datetime.datetime.now():%m%d%H%M%S}.log')
        res, rc, secs = matlab(cmd, log, limit - spent(kind, job), kind=kind, job=job, position=position(kind, job))
        done = os.path.exists(final)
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


def python(kind, job, args, final):
    """a fit in the pinned Python; retried once"""
    if os.path.exists(final):
        return
    for attempt in (1, 2):
        os.makedirs(LOGS, exist_ok=True)
        log = os.path.join(LOGS, f'p_{kind}_{job}_{R.datetime.datetime.now():%m%d%H%M%S}.log')
        t0 = time.time()
        with open(log, 'w') as f:
            rc = subprocess.run([PYFIT, os.path.join(HERE, 'mx_fit.py')] + args, stdout=f, stderr=subprocess.STDOUT,
                                creationflags=subprocess.CREATE_NO_WINDOW).returncode
        R.note(event='end' if rc == 0 else 'ERROR', kind=kind, job=job, exit=rc, seconds=round(time.time() - t0),
               attempt=attempt)
        if rc == 0:
            return
    R.note(event='HALT', kind=kind, job=job, reason='fit failed twice')
    raise SystemExit(1)


def do_log():
    for k in (1, 2, 3, 4):
        run('log', f'mx_{k}', f"mx_log('mx', {k})", os.path.join(OUT, 'logs', f'd1_log_mx_{k}.mat'), 'log')


def do_fit():
    python('fit', 'mx', ['mx'], os.path.join(OUT, 'models', 'LQfullsize_draw4_meta.json'))


def do_refit(k):
    folder = os.path.join(OUT, 'refit', f'run{k}')
    for m in range(1, 31):
        log = os.path.join(OUT, 'logs', f'd1_log_rf{k}_{m:02d}.mat')
        if not os.path.exists(os.path.join(folder, f'round{m:02d}_meta.json')):
            run('refitlog', f'rf{k}_{m:02d}', f"mx_log('refit', {k}, {m})", log)
            python('refitfit', f'rf{k}_{m:02d}', ['refit', str(k), str(m)],
                   os.path.join(folder, f'round{m:02d}_meta.json'))
        limit = OVER * 3600 * json.load(open(ESTIMATES, encoding='utf-8'))['refit_run']
        used = spent_run(k)
        if used > limit:
            R.note(event='HALT', kind='refit', job=f'run{k}', reason='more than 1.5 times the estimate')
            raise SystemExit(1)
    run('curve', f'run{k}', f'mx_curve({k})', os.path.join(OUT, 'refit', f'curve_run{k}.csv'))


def spent_run(k):
    ev = [json.loads(l) for l in open(R.STATUS, encoding='utf-8')]
    return sum(e.get('seconds', 0) for e in ev if str(e.get('job', '')).startswith(f'rf{k}_'))


def test(cmd):
    name = re.sub(r'[^A-Za-z0-9]+', '_', cmd).strip('_')
    os.makedirs(LOGS, exist_ok=True)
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
    if kind == 'test':
        for j in jobs:
            test(j)
    elif kind == 'log':
        do_log()
    elif kind == 'fit':
        do_fit()
    elif kind == 'search':
        for j in jobs or JOBS:
            run('search', j, f"mx_search('{j}')", os.path.join(OUT, f'search_{j}.mat'), j.split('_')[0])
    elif kind == 'refit':
        for k in jobs or ['1', '2', '3', '4']:
            do_refit(int(k))
    elif kind == 'freeze':
        # test 4 on the four real LQ-nosize and LQ-fullsize models; a failure stops here, before anything is frozen
        test("mx_tests('blind')")
        for mode in ('nosize', 'fullsize'):
            if subprocess.run([PYFIT, os.path.join(HERE, 'mx_tests_py.py'), mode, os.path.join(OUT, 'models')],
                              creationflags=subprocess.CREATE_NO_WINDOW).returncode:
                R.note(event='HALT', kind='freeze', job='test4', reason=f'a {mode} model splits on a hidden column')
                raise SystemExit(1)
        run('freeze', 'all', 'mx_freeze()', os.path.join(OUT, 'mx_frozen.sha256'))
    elif kind in ('pass', 'repeat'):
        for j in jobs:
            assert j in ('MX', 'MXU', 'B')
            if kind == 'pass':
                run('pass', j, f"mx_pass('{j}')", os.path.join(OUT, f'mx_{j}.sha256'), f'pass_{j}')
            else:
                run('repeat', j, f"mx_repeat('{j}')", os.path.join(OUT, f'repeat_{j}.txt'))
    else:
        raise SystemExit('unknown kind')
    R.note(event='finished', kind=kind, job=' '.join(jobs))
