"""a17_check_eps.py -- Amendment 17 sections 6a and 6c: a17/eps.diff still describes the difference
between the Amendment 16 trainer (rs/DeepA2C_Shared_v17_rsfix.m) and the exploring copy
(a17/DeepA2C_Shared_v17_rsfix_eps.m). Line endings are ignored.

usage: python a17_check_eps.py
"""
import difflib, os

HERE = os.path.dirname(os.path.abspath(__file__))


def read(*p):
    return open(os.path.join(*p), 'rb').read().decode('utf-8').replace('\r\n', '\n')


def main():
    a = read(os.path.dirname(HERE), 'rs', 'DeepA2C_Shared_v17_rsfix.m')
    b = read(HERE, 'DeepA2C_Shared_v17_rsfix_eps.m')
    want = ''.join(difflib.unified_diff(a.splitlines(True), b.splitlines(True),
                                        'rs/DeepA2C_Shared_v17_rsfix.m', 'a17/DeepA2C_Shared_v17_rsfix_eps.m'))
    assert want, 'the two trainers do not differ'
    assert read(HERE, 'eps.diff') == want, 'eps.diff no longer describes the difference between the two trainers'
    print('A17 EPS DIFF CHECK PASS: eps.diff = Amendment 16 trainer -> exploring copy')


if __name__ == '__main__':
    main()
