"""d_freeze_candidate.py -- prepares (does NOT install) the Freeze v17 entries for Amendment 15:
writes paper/proposals/FREEZE_v17_candidate.sha256 = the current FREEZE.sha256 entries under a v17
header, plus D_experiments_prereg.md, D_objects.sha256 and every D-stage code file (paths relative
to paper/proposals, as in FREEZE.sha256). The author approves the draft first; installing the
candidate as FREEZE.sha256 and committing it is the freeze step."""
import glob, hashlib, os
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
PROP = os.path.join(REPO, 'paper', 'proposals')


def sha(p):
    return hashlib.sha256(open(p, 'rb').read()).hexdigest()


def main():
    cur = open(os.path.join(PROP, 'FREEZE.sha256'), encoding='utf-8').read().splitlines()
    body = [l for l in cur if l and not l.startswith('#')]
    files = [os.path.join(PROP, 'D_experiments_prereg.md'), os.path.join(PROP, 'D_objects.sha256')]
    files += sorted(glob.glob(os.path.join(HERE, '*.m')) + glob.glob(os.path.join(HERE, '*.py')) + [os.path.join(HERE, 'tbs_lut.csv'), os.path.join(HERE, 'd3_states_N10.mat')])
    files += [os.path.join(os.path.dirname(HERE), 'd1', f) for f in ('evalPolicy_d1log.m', 'run_d1_relog.m')]
    have = {l.split()[1] for l in body}
    new = []
    for f in files:
        rel = os.path.relpath(f, PROP).replace(os.sep, '/')
        if rel in have:
            raise SystemExit(f'{rel} already frozen')
        new.append(f'{sha(f)}  {rel}')
    head = ('# FREEZE v17 (amendment 15, CANDIDATE -- not installed until the author approves '
            'D_experiments_prereg.md: same-data planning test D1, D2, D3). Verify: cd paper/proposals && sha256sum -c FREEZE.sha256')
    out = os.path.join(PROP, 'FREEZE_v17_candidate.sha256')
    open(out, 'w', newline='\n').write('\n'.join([head] + body + new) + '\n')
    print(f'{out}: {len(body)} existing + {len(new)} new entries')


if __name__ == '__main__':
    main()
