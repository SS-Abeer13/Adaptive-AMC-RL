"""rs_freeze_candidate.py -- prepares (does NOT install) the Freeze v18 entries for Amendment 16:
writes paper/proposals/FREEZE_v18_candidate.sha256 = the current FREEZE.sha256 (v17) entries under a
v18 header, plus RS_retrain_prereg.md and every RS-stage code file (rs/*.m, rs/*.py, rs/rsfix.diff;
the same list as rs_code_files.m). No Amendment 15 entry changes: the script asserts that every
existing entry still verifies. Installing the candidate as FREEZE.sha256 is the freeze step, after
the author approves Amendment 16."""
import glob, hashlib, os
HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
PROP = os.path.join(REPO, 'paper', 'proposals')


def sha(p):
    return hashlib.sha256(open(p, 'rb').read()).hexdigest()


def main():
    cur = open(os.path.join(PROP, 'FREEZE.sha256'), encoding='utf-8').read().splitlines()
    assert cur[0].startswith('# FREEZE v17'), cur[0]
    body = [l for l in cur if l and not l.startswith('#')]
    for l in body:                                   # every v17 entry (incl. Amendment 15) unchanged
        h, rel = l.split(None, 1)
        assert sha(os.path.join(PROP, rel.lstrip('*'))) == h, f'frozen file changed: {rel}'
    files = [os.path.join(PROP, 'RS_retrain_prereg.md')]
    files += sorted(glob.glob(os.path.join(HERE, '*.m')) + glob.glob(os.path.join(HERE, '*.py')) + [os.path.join(HERE, 'rsfix.diff')])
    have = {l.split(None, 1)[1] for l in body}
    new = []
    for f in files:
        rel = os.path.relpath(f, PROP).replace(os.sep, '/')
        if rel in have:
            raise SystemExit(f'{rel} already frozen')
        new.append(f'{sha(f)}  {rel}')
    head = ('# FREEZE v18 (amendment 16, CANDIDATE -- not installed until the author approves '
            'RS_retrain_prereg.md: corrected-trainer retrain of NR2). Verify: cd paper/proposals && sha256sum -c FREEZE.sha256')
    out = os.path.join(PROP, 'FREEZE_v18_candidate.sha256')
    open(out, 'w', newline='\n').write('\n'.join([head] + body + new) + '\n')
    print(f'{out}: {len(body)} existing (all verify) + {len(new)} new entries')


if __name__ == '__main__':
    main()
