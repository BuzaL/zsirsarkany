#!/usr/bin/env python3
"""The demo as one page for the browser: oldal.py WEBC64 OUT.html     (WEBC64: a folder webc64 with its build/; the demo in $WORK, see make.py). The page is that of the game, without the buttons and lines that mean nothing here"""
import os, re, shutil, subprocess, sys
W = os.environ.get('WORK', '/tmp/kepek-demo'); web, out = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
P = W + '/page'; os.makedirs(P, exist_ok=True); shutil.copy(W + '/kepek-demo-2.d64', P); have = open(W + '/game.lbl').read()
names = re.findall(r"\['(\w+)', \[([^\]]*)\]\]", open(web + '/build.js').read()); assert names      # the page asks the programs of the game where they are: here there is only one, and what it does not know is 0
for f, l in names: open(f'{P}/{f}.lbl', 'w').write((have if f == 'game' else '') + ''.join(f'al 000000 .{n}\n' for n in re.findall(r"'(\w+)'", l) if f != 'game' or not re.search(rf' \.{n}$', have, re.M)))
subprocess.run(['node', web + '/build.js', P + '/kepek-demo-2.d64', out, '--title', 'Zsírsárkány: a rajzok élőben'], check=True); s = open(out, encoding='utf8').read()
def swap(a, b, n=1):
    global s; assert re.search(a, s, re.S), a; s = re.sub(a, lambda m: b, s, count=n, flags=re.S)
swap(r'<p id="touchhelp">.*?</p>', '<p id="touchhelp">TŰZ vagy a kar jobbra: a következő jelenet, balra: az előző. Magától is továbblép; ha te lapozol, mindegyik háromszor megy le.</p>')
swap(r'<p id="keyhelp">.*?</p>', '<p id="keyhelp">Szóköz, Enter vagy jobbra nyíl: a következő jelenet, balra nyíl: az előző. Magától is továbblép; ha te lapozol, mindegyik háromszor megy le.</p>')
swap('</head>', '<style>#turn,#bomb,#menu,#best,#mode{display:none!important}</style></head>'); open(out, 'w', encoding='utf8').write(s); print(out, len(s) >> 10, 'KB')
