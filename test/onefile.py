#!/usr/bin/env python3
"""Every language out of the one file on the disk, in the browser version's emulator core (there the KERNAL loads the whole file):
does the game have exactly the texts and letters of build/lang-xx.prg?   python3 test/onefile.py [hu ja ...]"""
import os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); B = ROOT + '/build/'
sys.path[:0] = [ROOT + '/webc64/test', HERE + '/drive', HERE]
from native import Core
import drive
lab = lambda n: {l.split()[2][1:]: int(l.split()[1], 16) for l in open(B + n) if l.startswith('al ')}
MENU, GAME = lab('globe.lbl'), lab('game.lbl'); LANGS = re.search(r'^LANGS = (.*)', open(ROOT + '/Makefile').read(), re.M)[1].split(); SLOT = int(re.search(r'^CH_SLOT = (\d+)', open(B + 'gfx.inc').read(), re.M)[1])
bad = 0
for l in sys.argv[1:] or LANGS:
    g = Core(B + 'zsirsarkany-web.d64'); ram = g.ram; n = 0
    while not (ram[MENU['frame']] > 60 and ram[MENU['shown_view']] == ram[MENU['goal_view']]) and n < 2000: g.run_frames(5); n += 5
    ram[MENU['item']] = (list(ram[MENU['item_language']:MENU['item_language'] + 83]).index(LANGS.index(l)) - int(ram[MENU['first']])) & 255
    g.L.joy_raw(2, 16); g.run_frames(10); g.L.joy_raw(2, 0); n = 0
    while (ram[GAME['state']] != 4 or int(ram[0xfffe]) + 256 * int(ram[0xffff]) != GAME['irq']) and n < 3000: g.run_frames(5); n += 5
    front, texts, title = (b''.join(d for a, d in drive.language(l) if a in w) for w in ((0x375,), (0x400,), (0x1b0,))); rest = drive.language(l)[0][1][4:]; g.run_frames(60)
    got = lambda a, k: bytes(ram[a:a + k]); at = 0x7a00 + SLOT * 8         # (over the picture the characters wait at $7a00)
    d = [w for w, a, b in (('letters', at, front + rest), ('texts', GAME['texts'], texts), ('titles', GAME['name_text'], title)) if got(a, len(b)) != b]
    if d or n >= 3000: bad += 1; print('WRONG', l, d, n, flush=True)
print('one file:', len(sys.argv[1:] or LANGS), 'languages,', bad, 'wrong'); sys.exit(bad > 0)
