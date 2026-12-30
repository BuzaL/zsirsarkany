#!/usr/bin/env python3
"""The language menu: every line of the list (gfx/languages.txt) shows its own flag: what hangs from the dragon is compared with tools/flags.js.
    python3 test/flags.py [web] [cart] [disk]        web: the browser version's emulator; cart, disk: VICE (the disk with our stand-in ROM, the flags come through the fast loader)"""
import json, os, re, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); B = ROOT + '/build/'; sys.path[:0] = [ROOT + '/webc64/test', HERE + '/vicetools', HERE + '/drive', HERE]; bad = 0
def say(ok, text):
    global bad; bad += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)
ROWS = []; first = (0, 0)                       # (continent, line, language, flag)
for l in open(ROOT + '/gfx/languages.txt', encoding='utf8'):
    if not l.strip() or l[0] == '#': continue
    if l[0] == '@': ROWS.append([]); continue
    ROWS[-1].append([x.strip() for x in l.lstrip('> ').split('|')][:3])
FLAGS = json.loads(subprocess.run(['node', '-e', "const f = require('./tools/flags.js'); console.log(JSON.stringify(Object.fromEntries(process.argv[1].split(',').map((n) => [n, f.encode(n).bytes]))))", ','.join({r[2] for c in ROWS for r in c})],
                                  cwd=ROOT, capture_output=True, text=True, check=True).stdout)
def labels(name): return {l.split()[2][1:]: int(l.split()[1], 16) for l in open(B + name) if l.startswith('al ')}
def check(kind, M, mem, run, stick):
    byte = lambda n: mem(M[n], 1)[0]
    while byte('frame') < 60: run(1)
    seen, wrong = set(), []
    def push(way, i):                           # until it has been taken: while a flag is unpacked nobody looks at the joystick
        c = byte('cont'); k = 0; stick(way)
        while (byte('item') == i and len(ROWS[c]) > 1 if way == 2 else byte('cont') == c) and k < 60: run(1); k += 1
        stick(0); run(8)
    for _ in range(len(ROWS)):
        for _ in ROWS[byte('cont')]:
            k = 0
            while (byte('cloth') or byte('roll') or byte('way') or byte('flag_is') != byte('flag_want')) and k < 1500: run(5); k += 5
            c, i = byte('cont'), byte('item'); name, lang, flag = ROWS[c][i]; want = bytes(FLAGS[flag]); seen.add((c, i)); is_ = mem(0x9b00, len(want))
            if byte('cloth') or is_ != want: wrong.append(f'{lang} ({"grey cloth" if byte("cloth") else next((n for n, b in FLAGS.items() if bytes(b) == mem(0x9b00, len(b))), "?")} instead of {flag})')
            push(2, i)
        push(8, None)
    n = sum(map(len, ROWS)); say(not wrong and len(seen) == n, f'{kind}: {len(seen)} of {n} lines, {len(wrong)} with another flag {" ".join(wrong)}')
if __name__ == '__main__':
    for kind in sys.argv[1:] or ('web', 'cart', 'disk'):
        if kind == 'web':
            from native import Core
            g = Core(B + 'zsirsarkany-web.d64'); check(kind, labels('globe.lbl'), lambda a, n: bytes(g.ram[a:a + n]), g.run_frames, lambda s: g.L.joy_raw(2, s))
        if kind == 'cart':
            import shutil; from play import Vice
            crt = os.environ.get('WORK', '/tmp') + '/flags.crt'; shutil.copy(B + 'zsirsarkany.crt', crt)
            v = Vice(crt, labels=B + 'globe-cart.lbl', entry=labels('globe-cart.lbl')['begin_picture'], sound=False, extra=('-controlport1device', '0', '+easyflashcrtwrite')); v.run_frames(70)
            check(kind, labels('globe-cart.lbl'), lambda a, n: bytes(v.mem(a, n, 'ram')), v.run_frames, lambda s: v.joy(s, 2)); v.close()
        if kind == 'disk':
            import drive; drive.BUILD = ROOT + '/build'; drive.DISK = B + 'zsirsarkany.d64'; l = drive.Load(); v = l.v
            M = labels('globe.lbl')
            while not (v.byte(M['frame']) and v.byte(1) == 0x35 and v.byte(0xd01a) & 1): v.run_frames(2)
            check(kind, M, lambda a, n: bytes(v.mem(a, n, 'ram')), v.run_frames, lambda s: v.joy(s, 2)); l.close()
    print(bad, 'wrong'); sys.exit(bad > 0)
