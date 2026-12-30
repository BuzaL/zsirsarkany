#!/usr/bin/env python3
"""Are the pictures in memory those of the drawings? The three dragons (gfx/, gfx/medium, gfx/hard) in every mode and in the player's own one, the falling one, the planet.
    python3 test/shapes.py [disk | tape | cart]        without a word: disk and tape in the browser version's core; cart: in VICE"""
import math, os, re, sys; import numpy as np; from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); sys.path[:0] = [HERE, HERE + '/vicetools', ROOT + '/webc64/test']; bad = 0
C = {k: int(v) for k, v in re.findall(r'^(\w+) = (\d+)', open(ROOT + '/build/gfx.inc').read(), re.M)}
def say(ok, text): global bad; bad += not ok; print('ok   ' if ok else 'WRONG', text)
def blocks(f):
    o = {}; cur = None
    for l in open(f):
        l = l.strip()
        if l[:1] == '@': cur = o[l[1:]] = []
        elif l and l[0] != '#': cur.append(['.kgw'.index(c) for c in l])
    return {k: np.array(v) for k, v in o.items()}
def turning(f):
    a = np.asarray(Image.open(f).convert('RGB')).astype(int); kind = lambda p: 0 if p.sum() < 60 else 3 if p.min() > 200 else 1 if p.max() - p.min() < 12 else 2
    return [np.array([[kind(a[1 + y, 1 + i * 49 + x * 2]) for x in range(24)] for y in range(21)]) for i in (1, 2)]
def pack(a): return bytes((a.reshape(21, 3, 4) * [64, 16, 4, 1]).sum(2).astype(np.uint8).reshape(-1))
def dragon(d, turn):
    s, sad = blocks(d + '/ship.txt'), blocks(d + '/sad.txt'); h, f = turning(turn)
    return {**{f'DR_TAIL{i}': s[f'TAIL{i}'] for i in range(3)}, 'DR_HEAD': s['HEAD0'], 'DR_HEAD+1': s['HEAD1'], 'DR_HALF_L': h[:, :12], 'DR_HALF_R': h[:, 12:], 'DR_FRONT': f[:, :12], **{f'DR_SAD+{i}': sad[f'SAD{i}'][:, :12] for i in range(3)}}
def end_of_shapes():                             # the disk version: what is loaded to $E000 in play leaves the first two bytes of its file, 00 e0, at $DFFE
    raw = open(ROOT + '/build/game-raw.prg', 'rb').read(); L = {l.split()[2]: int(l.split()[1], 16) for l in open(ROOT + '/build/game.lbl') if '__SHAPE_' in l}
    for n in ('A', 'B1', 'B2', 'C1'):
        load, run, size = (L[f'.__SHAPE_{n}_{x}__'] for x in ('LOAD', 'RUN', 'SIZE')); at = 0xdffe - run
        say(run + size <= 0xdfff and (at >= size or raw[load - 0x801 + 2 + at] == 0), f'shape {n}: ${run:x} to ${run + size - 1:x}, not touched by a file loaded to $E000')
end_of_shapes()
G = ROOT + '/gfx'; SHAPES = [dragon(G, G + '/sheets/dragon-turn.png'), dragon(G + '/medium', G + '/medium/dragon-turn.png'), dragon(G + '/hard', G + '/hard/dragon-turn.png')]
number = lambda n: C[n.split('+')[0]] + int((n.split('+') + ['0'])[1])
def there(mem, k): return [n for n, a in SHAPES[k].items() if mem(0xd100 + number(n) * 64, 63) != pack(a)]
def falling():
    s = SHAPES[0]; whole = np.hstack([s['DR_TAIL1'], s['DR_HEAD+1']]); N = C['SWALLOW_FRAMES']; o = []
    for f in range(N):                                             # as in tools/gfx.js
        a, k = f * .7, 1 / (.62 * (1 - f / (N + 1))); px = np.zeros((21, 12), int)
        for y in range(21):
            for i in range(12):
                x, yy = (i * 2 + 1 - 12) * k, (y - 10) * k; c, r = math.floor((x * math.cos(a) + yy * math.sin(a)) / 2 + 12), math.floor(-x * math.sin(a) + yy * math.cos(a) + 11)
                if 0 <= c < 24 and 0 <= r < 21: px[y, i] = whole[r, c]
        o.append(pack(px))
    return o
MODES = [([2] * 12, 0, 0), ([2] * 12, 1, 1), ([2] * 12, 2, 2), ([1] * 8 + [4] * 4, 3, 0), ([3] * 7 + [0] * 5, 3, 2), ([2] * 7 + [4] * 5, 3, 1), ([0, 4] * 6, 3, 1)]     # own settings, mode, which dragon
def core(kind):
    from native import Core; import native
    lbl = 'game' if kind == 'disk' else 'game-tape'; AT = {}
    for l in open(f'{ROOT}/build/{lbl}.lbl'): p = l.split(); AT.setdefault(p[2][1:], int(p[1], 16))
    g = Core(ROOT + ('/build/zsirsarkany-web.d64' if kind == 'disk' else '/build/game-tape.prg')); mem = lambda a, n: bytes(g.ram[a:a + n]); b = lambda n: int(g.ram[AT[n]])
    def poke(n, *v): g.ram[AT[n]:AT[n] + len(v)] = v
    def until(f, n=4000):
        while not f() and n: g.run_frames(1); n -= 1
        return n
    def tap(j): g.L.joy_raw(2, j); g.run_frames(6); g.L.joy_raw(2, 0); g.run_frames(8)
    def menu():
        for _ in range(60):
            if b('state') == 0 and b('idle') and not b('fade') and g.ram[AT['irq'] & 0xffff] : return
            tap(16) if b('state') != 0 else None; g.run_frames(30)
    g.run_frames(400); menu()
    for own, mode, want in MODES: poke('custom', *own); poke('set_level', mode); g.run_frames(12); d = there(mem, want); say(b('shape_here') == want and not d, f'{kind}: mode {mode}, own settings {own}: dragon {want} {d}')
    poke('set_level', 0); poke('set_stage', 0); g.run_frames(12); tap(16); until(lambda: b('state') == 1)
    P = (np.asarray(Image.open(ROOT + '/gfx/sheets/planet.png').convert('RGB')).astype(int)[1:41, 1:73].sum(2) > 0).astype(int); want = bytes(int(''.join(map(str, P[y, c * 8:c * 8 + 8])), 2) for c in range(9) for y in range(40)) + bytes(40)
    say(mem(0x4000 + C['DYN'] * 8, 400) == want, f'{kind}: the planet')
    until(lambda: b('flying') and b('music_bar') < 9); g.run_frames(60); F = falling(); seen = []; poke('ship_mode', 1); poke('ship_time', 0)
    for _ in range(64):
        g.run_frames(1); live = [mem(0x4000 + (C['SPR_LIVE'] + i) * 64, 63) for i in range(8)]; seen += [k for k in range(len(F)) if F[k] in live and k not in seen]
    say(sorted(seen) == list(range(len(F))), f'{kind}: the falling dragon, pictures {seen}')
def cart():
    from play import Vice; sys.argv = ['cart.py', 'none']; e = {'__name__': 'cart', '__file__': HERE + '/cart.py'}; src = open(HERE + '/cart.py').read(); exec(compile(src[:src.index('\ndef play():')], 'cart.py', 'exec'), e); v = e['start'](); e['choose'](v); e['to_menu'](v)
    for own, mode, want in MODES: v.poke('custom', bytes(own)); v.poke('set_level', bytes([mode])); v.run_frames(30); d = there(lambda a, n: v.mem(a, n, 'ram'), want); say(v.byte('shape_here') == want and not d, f'cart: mode {mode}, own settings {own}: dragon {want} {d}')
    v.close()
for k in sys.argv[1:] or ['disk', 'tape']: cart() if k == 'cart' else core(k)
print(bad, 'wrong'); sys.exit(bad > 0)
