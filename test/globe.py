#!/usr/bin/env python3
"""The language menu: whatever is pressed but fire, return and space, no language may be chosen; and these three choose one.
    python3 test/globe.py [core | 1541 | 1571 | kernal ...] [SECONDS [SEED]]     core: the browser version's emulator, keys and joysticks change in the middle of a picture;
                                                             1541, 1571: VICE with our stand-in ROM, the flags are being loaded meanwhile; kernal: a drive that does not run our program"""
import os, random, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); sys.path[:0] = [ROOT + '/webc64/test', HERE + '/drive', HERE]; bad = 0
def say(ok, text):
    global bad; bad += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)
M = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(ROOT + '/build/globe.lbl') if l.startswith('al ')}
CHOICE = {(0, 1), (7, 4)}                       # return, space
KEYS = [(a, b) for a in range(8) for b in range(8) if (a, b) not in CHOICE]
CURSOR = [(0, 2), (0, 7), (1, 7), (6, 4)]; LETTERS = [(1, 1), (1, 2), (1, 5), (2, 2), (1, 4), (2, 7), (6, 2), (5, 5), (6, 7)]
def saved(image, number):                       # a disk on which a language has been chosen already
    import drive; d = bytearray(open(image, 'rb').read()); t, s = drive.files(image)['SAVED'][0][0]; o = drive.AT(t, s) + 4; b = d[o:o + 65]; b[0] = number
    for n in (18, 64):
        a, c = 0xa5, 0
        for i in range(n - 1, -1, -1): a ^= b[i]; c, a = a >> 7, (a << 1 | c) & 255
        b[n] = a
    d[o:o + 65] = b; out = drive.WORK + '/saved.d64'; open(out, 'wb').write(d); return out
def pushes(n=60):                               # a short push of the joystick or of a key moves one line, whenever it comes. (Port 1 shares its wires with the
                                                # keyboard: about one of a hundred that begins while the keys are being read gets lost, and they may come close together)
    from native import Core
    g = Core(ROOT + '/build/zsirsarkany-web.d64'); ram, L = g.ram, g.L; L.joy_raw(1, 0); L.joy_raw(2, 0)
    while ram[M['frame']] < 60: g.run_frames(1)
    g.run_frames(100); wrong = []
    for k in range(n):
        for name, on in (('joystick 2', lambda d: L.joy_raw(2, 2 * d)), ('joystick 1', lambda d: L.joy_raw(1, 2 * d)), ('cursor down', lambda d: L.set_key(0, 7, d))):
            was = int(ram[M['item']])
            for _ in range(k * 83 % 5000): L.step()
            on(1); g.run_frames(3 + k % 4); on(0); g.run_frames(20)
            if (int(ram[M['item']]) - was) % int(ram[M['number']]) != 1: wrong.append(f'{name}, push {k}: {(int(ram[M["item"]]) - was) % int(ram[M["number"]])} lines')
    say(len(wrong) <= max(3, n / 60) and all('joystick 1' in w for w in wrong), f'{3 * n} short pushes: one line each; {"wrong: " + "; ".join(wrong[:5]) if wrong else "all right"}')
def core(seconds, seed):
    from native import Core
    r = random.Random(seed); g = Core(ROOT + '/build/zsirsarkany-web.d64'); ram, L = g.ram, g.L; L.joy_raw(1, 0); L.joy_raw(2, 0)
    while ram[M['frame']] < 60: g.run_frames(1)
    down, sticks, moves, items = set(), [0, 0], 0, set()
    def later():                                # to some moment of the next pictures
        for _ in range(r.randrange(0, 5000)): L.step()
    n = 0
    while n < seconds * 50:
        k = r.random()
        if k > .85:
            for key in down: L.set_key(*key, 0)
            down = set(); sticks = [0, 0]; L.joy_raw(1, 0); L.joy_raw(2, 0)
        elif k < .3: key = r.choice(r.choice((CURSOR, CURSOR, LETTERS, KEYS))); down ^= {key}; L.set_key(*key, int(key in down))
        else: p = r.randrange(2); sticks[p] = r.choice((0, 0, 1, 2, 4, 8, 5, 9, 6, 10)); L.joy_raw(p + 1, sticks[p])
        later(); w = r.choice((0, 0, 1, 1, 2, 3, 8, 30)); g.run_frames(w); n += w + 1; items.add((int(ram[M['cont']]), int(ram[M['item']])))
        if ram[M['leaving']]: say(False, f'core, seed {seed}: chosen after {n / 50:.0f} s; keys {sorted(down)}, joysticks {sticks}'); return
    say(len(items) > 20, f'core, seed {seed}: {seconds} s of anything but fire: nothing is chosen, {len(items)} languages have been there')
    for key in down: L.set_key(*key, 0)
    L.joy_raw(1, 0); L.joy_raw(2, 0); g.run_frames(80)
    way = seed % 5
    def press(on): L.set_key(*sorted(CHOICE)[way], on) if way < 2 else L.joy_raw(2, 16 * on) if way < 4 else L.joy_raw(1, 16 * on)
    press(1); g.run_frames(3); press(0); g.run_frames(8); say(ram[M['leaving']] > 0, f'      and then {("return", "space", "fire", "fire", "fire of joystick 1")[way]} for 3 pictures chooses one')
def ghosts():                                   # together these look like fire or return, each for half a second
    from native import Core
    for name, keys, port, way in (('joystick 2 down and Z', [(1, 4)], 2, 2), ('up and F1', [(0, 4)], 2, 1), ('left and C', [(2, 4)], 2, 4), ('right and B', [(3, 4)], 2, 8), ('joystick 1 down and I', [(4, 1)], 1, 2),
                                  ('shift, cursor down and W', [(1, 7), (0, 7), (1, 1)], 0, 0), ('cursor right, A and W', [(0, 2), (1, 2), (1, 1)], 0, 0)):
        g = Core(ROOT + '/build/zsirsarkany-web.d64'); ram, L = g.ram, g.L; L.joy_raw(1, 0); L.joy_raw(2, 0)
        while ram[M['frame']] < 60: g.run_frames(1)
        for times in range(3):
            for k in keys: L.set_key(*k, 1); g.run_frames(1)
            if port: L.joy_raw(port, way)
            g.run_frames(25)
            for k in keys: L.set_key(*k, 0)
            if port: g.run_frames(2); L.joy_raw(port, 0)
            g.run_frames(5)
        say(not ram[M['leaving']], f'{name}: nothing is chosen')
def machine(kind, seconds, seed):
    import drive; from drive import Load, ALL
    drive.BUILD = ROOT + '/build'; drive.DISK = drive.BUILD + '/zsirsarkany.d64'; kw = {}
    if kind == '1571': kw = dict(extra=['-dos1571', drive.stub(True), '-drive8type', '1571'])
    if kind == 'kernal': b = open(drive.stub(), 'rb').read(); deaf = drive.WORK + '/deaf.bin'; open(deaf, 'wb').write(b.replace(b'\x6c\x52\x00', b'\x60\xea\xea')); kw = dict(stubrom=deaf)
    r = random.Random(seed); PORTS = ('-controlport1device', '0', '-controlport2device', '0') if seed % 2 else ()        # (its joysticks hold down half of the keyboard)
    kw['extra'] = tuple(kw.get('extra', ())) + PORTS; l = Load(disk=saved(drive.DISK, 1), **kw); v = l.v; get = lambda n: v.byte(M[n], 'ram')
    while not (v.byte(M['frame']) and v.byte(1) == 0x35 and v.byte(0xd01a) & 1): v.run_frames(2)
    n, items, was = 0, set(), None; names = ('crsr_right', 'crsr_down', 'lshift', 'rshift', 'w', 'a', 's', 'd', 'z', 'x'); down = set()
    v.run_frames(r.randrange(20, 150))
    first = True
    while n < seconds * 50:
        if PORTS:
            for k in list(down): v.key(k, False)
            down = set() if r.random() < .5 else {r.choice(names[:2])} | ({'rshift'} if r.random() < .5 else set())
            for k in down: v.key(k, True)
        else: v.joy(r.choice((0, 0, 1, 2, 4, 8)), r.choice((1, 2)))
        w = r.choice((1, 2, 3, 5, 8, 20)) if not first else 12; first = False; v.run_frames(w); n += w; items.add((get('cont'), get('item')))
        if get('leaving'): say(False, f'{kind}, seed {seed}: chosen after {n / 50:.1f} s, {down}'); l.close(); return
        if r.random() < .04: v.run_frames(r.randrange(50, 200)); n += 150
    say(len(items) > 4, f'{kind}, {"keys" if PORTS else "joysticks"}: {seconds} s of anything but fire: nothing is chosen, {len(items)} languages have been there; program in the drive: {v.byte(l.lbl["fast"])}')
    for k in list(down): v.key(k, False)
    PORTS or (v.joy(0, 1), v.joy(0, 2)); v.run_frames(300); say(not get('leaving'), '      and six seconds of nothing choose nothing')
    PORTS or v.joy(16, 2); PORTS and v.key('return', True); v.run_frames(4); PORTS or v.joy(0, 2); PORTS and v.key('return', False); v.run_frames(6); say(get('leaving') > 0, '      then fire or return does'); l.close()
if __name__ == '__main__':
    kinds = [a for a in sys.argv[1:] if a in ('core', '1541', '1571', 'kernal')] or ['core', '1541', '1571', 'kernal']; numbers = [int(a) for a in sys.argv[1:] if a.isdigit() and a not in kinds]
    if 'core' in kinds: ghosts(); pushes()
    for k in kinds:
        for seed in ([numbers[1]] if len(numbers) > 1 else range(1, 11) if k == 'core' else (1, 2)): core(numbers[0] if numbers else 300, seed) if k == 'core' else machine(k, numbers[0] if numbers else 60, seed)
    print(bad, 'wrong'); sys.exit(bad > 0)
