#!/usr/bin/env python3
"""The demo as one page for the browser: oldal.py WEBC64 OUT.html     (WEBC64: a folder webc64 with its build/, as it was at commit 8161b7c: the later build.js wants the labels of the game; the demo in $WORK, see make.py). The page is that of the game, without the buttons and lines that mean nothing here"""
import os, re, subprocess, sys
W = os.environ.get('WORK', '/tmp/kepek-demo'); web, out = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
subprocess.run(['node', web + '/build.js', W + '/kepek-demo.d64', out, '--title', 'Zsírsárkány: a rajzok élőben'], check=True); s = open(out, encoding='utf8').read()
def swap(a, b, n=1):
    global s; assert re.search(a, s, re.S), a; s = re.sub(a, lambda m: b, s, count=n, flags=re.S)
swap(r'<p id="touchhelp">.*?</p>', '<p id="touchhelp">TŰZ vagy a kar jobbra: a következő jelenet, balra: az előző. Magától is továbblép; ha te lapozol, mindegyik háromszor megy le.</p>')
swap(r'<p id="keyhelp">.*?</p>', '<p id="keyhelp">Szóköz, Enter vagy jobbra nyíl: a következő jelenet, balra nyíl: az előző. Magától is továbblép; ha te lapozol, mindegyik háromszor megy le.</p>')
swap('</head>', '<style>#turn,#bomb,#menu,#best,#mode{display:none!important}</style></head>'); open(out, 'w', encoding='utf8').write(s); print(out, len(s) >> 10, 'KB')
