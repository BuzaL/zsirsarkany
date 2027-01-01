"""The version under test from this repository: release/ and build/ (after "make") -> ZS_PACK. pack.py [BUILD folder]"""
import os, shutil, sys
from utak import REPO, PACK
b = sys.argv[1] if len(sys.argv) > 1 else REPO + '/build'; os.makedirs(PACK, exist_ok=True)
if not os.path.exists(b + '/game-cart.lbl'): raise SystemExit('no %s/game-cart.lbl: run "make" first, the tests need its labels' % b)
for a, n in (('zsirsarkany.d64', '1-oldal.d64'), ('zsirsarkany-2.d64', '2-oldal.d64'), ('zsirsarkany.crt', 'jatek.crt'), ('zsirsarkany.tap', 'jatek.tap')): shutil.copyfile(REPO + '/release/' + a, PACK + '/' + n)
shutil.copytree(b, PACK + '/build', dirs_exist_ok=True, ignore=shutil.ignore_patterns('laptop'))
if os.path.exists(b + '/zsirsarkany-films.crt'): shutil.copyfile(b + '/zsirsarkany-films.crt', PACK + '/filmek.crt')
print(PACK)
