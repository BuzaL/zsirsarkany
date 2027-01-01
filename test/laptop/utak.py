"""Where everything is. Set by the environment, nothing is written outside ZS_WORK:
ZS_VICE     the folder with x64sc.exe and c1541.exe (VICE 3.10 for Windows)
ZS_PACK     the version under test: 1-oldal.d64, 2-oldal.d64, jatek.crt, jatek.tap and build/ (pack.py makes it from this repository)
ZS_WORK     copies of disks, snapshots, pictures, logs"""
import os, shutil
ITT = os.path.dirname(os.path.abspath(__file__)); REPO = os.path.dirname(os.path.dirname(ITT))
WORK = os.path.abspath(os.environ.get('ZS_WORK', REPO + '/build/laptop')).replace('\\', '/'); PACK = os.path.abspath(os.environ.get('ZS_PACK', WORK + '/pack')).replace('\\', '/')
VICE = os.environ.get('ZS_VICE') or os.path.dirname(shutil.which('x64sc') or '')
for _d in ('run', 'lemez', 'kepek', 'ki', 'log'): os.makedirs(WORK + '/' + _d, exist_ok=True)
def exe(n):
    p = os.path.join(VICE, n + '.exe')
    if not os.path.exists(p): raise SystemExit('no %s: set ZS_VICE to the folder of VICE' % n)
    return p
