#!/usr/bin/env python3
"""Tests of the fast loader in VICE with a true 1541 and our own stand-in ROM (stubrom.s).

    python3 test/drive/run.py [all | languages repeat big speed margin bus relatives damage fallback picture again]

Needs what the other tests need (VICE 3.7.1, open-roms in C64_ROMS, ca65). Work files: $WORK, default /tmp/drivetest.
"""
import random, struct, sys
from drive import *

bad_count = 0
def say(ok, text):
    global bad_count; bad_count += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)

FLAGS = ['FLAGS-' + n for n in ('N.AMERICA', 'S.AMERICA', 'EUROPE', 'AFRICA', 'ASIA', 'OCEANIA')]
SOURCES = {'ZSIRSARKANY': 'loader', 'FAST START': 'start', 'BLACK HOLE': 'hole', 'RED ZONE': 'zone', 'STAGE-5': 'vort', 'HIGH SCORES-1': 'top1', 'HIGH SCORES-2': 'top2', 'FILM LOADER': 'film', 'DISK SIDE': 'side', 'SAVED': 'mentes',
           **{'FILM-%d' % k: 'end%d' % k for k in (1, 2, 3, 4)}, **{n: 'flag-%d' % (k + 1) for k, n in enumerate(FLAGS)}}           # name on the disk -> build/NAME.prg
READY = 170                             # frames until the stand-in drive has finished its reset

def run(what, seconds=12, expect_fast=1, hook=None, want=True, **kw):
    """load, compare, one line of report; want=False: the red error border is the right end"""
    kw.setdefault('wait', READY); l = Load(**kw); v = l.v
    try:
        l.choose(); v.poke(0x7fc, bytes([0x55]) * 4)
        if hook: hook(l)
        s = l.finish(seconds); errors, fast = v.byte('errors'), v.byte('fast')
        if not want:
            border = v.byte(0xd020) & 15; say(s is None and border == 2, '%s: no hang, red border %s' % (what, border)); return None
        wrong = [x for x in l.compare() if x[1] is not None]
        rest = not fast or v.mem(0x7fc, 4) == bytes([0x55]) * 4     # (the KERNAL's way needs that place)
        ok = s is not None and not wrong and rest and fast == expect_fast and v.byte(1) == 0x37 and v.byte(0xdd00) & 3 == 0
        say(ok, '%s: %s s, %s, damaged sectors %d%s%s' % (what, '%.3f' % s if s else 'never', 'fast' if fast else 'KERNAL', errors, ', wrong: %s' % wrong if wrong else '', '' if rest else ', $0400-$07ff touched'))
        return s
    finally: l.close()

def languages():
    f = files(DISK); print('blocks:', {k: len(v[0]) for k, v in f.items()})
    for n, (chain, data) in f.items():
        src = SOURCES.get(n) or n.lower()
        want = open('%s/%s.prg' % (BUILD, src), 'rb').read()
        if n in ('BLACK HOLE', 'STAGE-5'): want = want[:2] + data[2:4] + want[4:]      # (where the next file begins: tools/zoneat.js)
        if n == 'FAST START': i = want.index(b'BLOCKS2-'); k = want.index(b'\xc9\0\xd0\3\x4c\0\2') + 1; want = want[:i] + data[i:i + 8] + want[i + 8:k] + data[k:k + 1] + want[k + 1:]
        if want != data: say(False, n + ' differs on the disk')
    for i, n in enumerate(LANGS): run('language ' + n, line=i)

def repeat(n=30):
    """the disk stands somewhere else each time, the raster too; every other run with an uneven motor"""
    random.seed(1); t = [run('start %d, disk turned by %.1f ms%s' % (k, w * 63 / CPU_HZ * 1000, ', wobble 3 rpm' if k % 2 else ''), turn=w, line=k % 6, wobble=300 if k % 2 else 0, raw=k % 4 > 1)
                         for k in range(n) for w in [random.randrange(312, 312 * 11)]]
    t = [x for x in t if x]; print('%d runs: %.2f to %.2f s, mean %.2f' % (len(t), min(t), max(t), sum(t) / len(t)))

MENU = ['-write', BUILD + '/menu.prg', 'menu,s', '-write', BUILD + '/intro.prg', 'intro,s', '-write', BUILD + '/languages.prg', 'languages,s'] + [x for k, n in enumerate(FLAGS) for x in ('-write', '%s/flag-%d.prg' % (BUILD, k + 1), n.lower() + ',s')]
def placed(blocks):
    """the same disk with other files first, so that GAME lies on other tracks, and the others too"""
    out = '%s/at%d.d64' % (WORK, blocks); fill = WORK + '/fill'; open(fill, 'wb').write(bytes([1, 8]) + bytes(254 * blocks - 100))
    lang = MENU
    subprocess.check_call(['c1541', '-format', 'test,26', 'd64', out, '-write', fill, 'fill', '-write', BUILD + '/game.prg', 'game,s'] + lang, stdout=subprocess.DEVNULL)
    t = [x[0] for x in files(out)['GAME'][0]]; return out, 'GAME on tracks %d-%d' % (min(t), max(t))

def big():
    """a game of 30 KB of random bytes"""
    random.seed(2); out = WORK + '/big.d64'; a = list(MENU)
    for n, at, size in (('game', 0x801, 30000),):
        open('%s/%s' % (WORK, n), 'wb').write(at.to_bytes(2, 'little') + bytes(random.randrange(256) for _ in range(size))); a += ['-write', '%s/%s' % (WORK, n), n + ',s']
    subprocess.check_call(['c1541', '-format', 'test,26', 'd64', out] + a, stdout=subprocess.DEVNULL)
    s = run('30 KB', disk=out); print('%.0f KB/s' % (31 / s) if s else '')

def speed():
    for blocks in (0, 1, 210, 295):
        disk, where = (DISK, 'the game disk') if not blocks else placed(blocks)
        for rpm in (29000, 29500, 30000, 30500, 31000) + ((28000, 28500, 31500) if blocks == 1 else ()):
            for wobble in (0, 300) if rpm in (29500, 30500) else (0,):
                run('%s, %.0f rpm%s' % (where, rpm / 100, ', wobble 3 rpm' if wobble else ''), rpm=rpm, wobble=wobble, disk=disk, raw=True, turn=1000 + rpm % 700, seconds=15)

def far():
    """a disk of 40 tracks: GAME on tracks 32-40"""
    out = WORK + '/far.d64'; subprocess.check_call(['c1541', '-format', 'test,26', 'd64', out] + MENU, stdout=subprocess.DEVNULL)
    subprocess.check_call(['node', 'tools/d64.js', out, 'game', BUILD + '/game.prg', '32'], cwd=ROOT, stdout=subprocess.DEVNULL)
    for rpm in (29500, 30000, 30500): run('GAME on tracks 32-40, %d rpm' % (rpm // 100), rpm=rpm, disk=out, raw=True, turn=1000 + rpm % 700, seconds=15)

def margin():
    """the C64 reads the lines some cycles earlier or later than it should: how much room is there?"""
    prg = open(BUILD + '/loader.prg', 'rb').read(); c = load_labels(BUILD + '/loader.lbl')['count']; good = []
    i = prg.index(bytes([0xea, 0xea, 0x8c, 0x00, 0xdd, 0xa9, 0x47, 0x85, c, 0xea, 0xea])); nop2 = b'\xea\xea'       # see "@byte" in fastload.s
    for k, (a, b) in {-4: (b'\xa9\0', b'\xa9\0'), -3: (b'\xa5\2', b'\xa9\0'), -2: (nop2, b'\xa9\0'), -1: (nop2, b'\xa5\2'), 0: (nop2, nop2), 1: (nop2, b'\xe6\2'), 2: (nop2, b'\xa1\2')}.items():
        q = bytearray(prg); q[i:i + 2] = a; q[i + 9:i + 11] = b; open(WORK + '/margin.prg', 'wb').write(q)
        l = Load(prg=WORK + '/margin.prg', wait=READY, raw=True, turn=1500)
        try: l.choose(); s = l.finish(7) if l.v.byte('fast') else None
        except ViceError: s = None      # (it did not even get to the menu)
        if s and not l.v.byte('errors') and all(x[1] is None for x in l.compare()): good.append(k)
        l.close()
    say({-1, 0, 1} <= set(good), 'reading shifted by these cycles still works: %s' % good)

def bus():
    run('drive 9 on the bus as well', idle9=True)
    run('started from drive 9, drive 8 on the bus', dev=9)

def relatives():
    """1540, 1541-II, 1570, 1571 with the same stand-in ROM"""
    for t, o in ((1540, '1540'), (1542, '1541II'), (1570, '1570'), (1571, '1571')):
        run('drive type %d' % t, extra=['-dos' + o, stub(t in (1570, 1571)), '-drive8type', str(t)])

def damaged(track, sector, code, name):
    """a .d64 with an error table: 5 = wrong data checksum, 2 = header missing"""
    d = open(DISK, 'rb').read()[:174848]; e = bytearray([1]) * 683; e[AT(track, sector) // 256] = code
    out = '%s/%s.d64' % (WORK, name); open(out, 'wb').write(d + e); return out

def flip(l, times, hold=lambda l: None):
    """make the C64 see a wrong checksum: the same as a sector that was read or sent badly"""
    for _ in range(times):
        l.finish(12, l.lbl['all_here']); l.v.poke('sum', l.v.byte('sum') ^ 0x10); hold(l)

def damage():
    run('3 single bad sectors', hook=lambda l: flip(l, 3), seconds=15)
    run('always bad: gives up, KERNAL LOAD', hook=lambda l: flip(l, 16), expect_fast=0, seconds=480)
    t, s = files(DISK)['GAME'][0][30]
    run('sector %d/%d damaged on the disk' % (t, s), disk=damaged(t, s, 5, 'data'), seconds=480, want=False)
    run('sector %d/%d without a header' % (t, s), disk=damaged(t, s, 2, 'header'), seconds=480, want=False)
    t, s = files(DISK)['LANGUAGES'][0][1]; run('the language\'s sector %d/%d damaged on the disk' % (t, s), disk=damaged(t, s, 5, 'data'), seconds=480, want=False)

def changed_stub(name, old, new):
    r = bytearray(open(stub(), 'rb').read()); i = r.index(old); r[i:i + len(old)] = new
    out = '%s/%s.bin' % (WORK, name); open(out, 'wb').write(r); return out

def fallback():
    import play
    fs = WORK + '/fs'; os.makedirs(fs, exist_ok=True)
    for f, n in [('game', 'game'), ('menu', 'menu'), ('intro', 'intro'), ('languages', 'languages')] + [('flag-%d' % (k + 1), n.lower()) for k, n in enumerate(FLAGS)]: open(fs + '/' + n, 'wb').write(open('%s/%s.prg' % (BUILD, f), 'rb').read())
    for rom, t in ((None, 'corrected open-roms'), (play.ROMS + '/kernal_generic.rom', 'open-roms as they are')):
        run('bus device without a drive, ' + t, true=False, expect_fast=0, seconds=480, rom=rom, extra=['-iecdevice8', '-device8', '1', '-fs8', fs])
    run('KERNAL that cannot send commands', expect_fast=0, seconds=480, rom=play.ROMS + '/kernal_generic.rom')
    run('drive with another $1802', stubrom=changed_stub('other', b'\xa9\x1a\x8d\x02\x18', b'\xa9\x3a\x8d\x02\x18'), expect_fast=0, seconds=480)
    run('drive that ignores M-E', stubrom=changed_stub('deaf', b'\x6c\x52\x00', b'\x60\xea\xea'), expect_fast=0, seconds=480)
    run('no drive at all', true=False, expect_fast=0, want=False, seconds=20, extra=['-drive8type', '0'])

def picture():
    """every frame of a load: nothing but the bar may change, never the border"""
    l = Load(wait=READY, line=2); v = l.v; l.choose(); v.run_frames(4); v.screenshot(WORK + '/start.png'); w, h, first = v.pixels(); changed = set(); n = 0
    cp = v._checkpoint(ENTRY, ENTRY)
    while v.pc != ENTRY and n < 600:
        v._advance_to(100, 200)
        if v.pc != ENTRY: v._advance_to(288, 311)
        w, h, p = v.pixels(); n += 1
        if p != first: changed |= {i // w for i, (a, b) in enumerate(zip(p, first)) if a != b}
        if n in (60, 150): v.screenshot('%s/bar%d.png' % (WORK, n))
    top = v.BORDER_Y - 1 + 22 * 8; say(n < 600 and changed and all(top <= y < top + 8 for y in changed), '%d frames: changed only picture lines %s (row 22 is %d-%d)' % (n, sorted(changed), top, top + 7)); l.close()

def again():
    """after a fast load our program waits in the drive; when it gets its DOS back: the same files once more, by KERNAL LOAD"""
    l = Load(wait=READY); v = l.v; vectors = v.mem(0x314, 32); l.choose(); a = l.finish(12)
    v.poke(ENTRY, b'\x4c\x0d\x08'); v.run_frames(150); v.poke(0x801, bytes(0x7800))
    v.poke(0x314, vectors)              # the loader has left the places of the pictures there; the game calls RESTOR, too
    regs = {n: i for i, n in v._regnames.items()}
    v._cmd(0x32, struct.pack('<BH', 0, 1) + struct.pack('<BBH', 3, regs['PC'], l.lbl['give_up'])); l.t0 = v.clock(); b = l.finish(240)
    say(b is not None and all(x[1] is None for x in l.compare()), 'second load after %.2f s: KERNAL %s s' % (a, b and round(b, 1)))
    v.run_frames(20); h = drive_mem(v, 0x1c00)[0]; say(h & 12 == 0, 'motor and LED off at the end: %02x' % h); l.close()

todo = sys.argv[1:] or ['all']; everything = [languages, repeat, big, speed, far, margin, bus, relatives, damage, fallback, picture, again]
for f in everything:
    if 'all' in todo or f.__name__ in todo: print('--', f.__name__); f()
print('%d wrong' % bad_count); sys.exit(bad_count > 0)
