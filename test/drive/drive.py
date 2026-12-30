"""VICE with a true 1541 (our stand-in ROM), the language menu and the loading: helpers for run.py."""
import math, os, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, 'test', 'vicetools'))
from play import Vice, ViceError, CPU_HZ, load_labels
BUILD = os.path.join(ROOT, 'build'); WORK = os.environ.get('WORK', '/tmp/drivetest'); os.makedirs(WORK, exist_ok=True)
DISK = os.path.join(BUILD, 'zsirsarkany.d64'); SIDES = [os.path.join(BUILD, 'zsirsarkany%s.d64' % x) for x in ('', '-2')]
ALL, QUICK = (__import__('re').search(r'^%s = (.*)' % n, open(ROOT + '/Makefile').read(), 8)[1].split() for n in ('LANGS', 'ON_SIDE_1'))
LANGS = QUICK; ENTRY = 0x80d; INTRO = 3              # the languages of side 1
PER = lambda t: 21 if t < 18 else 19 if t < 25 else 18 if t < 31 else 17
AT = lambda t, s: (sum(PER(k) for k in range(1, t)) + s) * 256


def stub(d1571=False):
    out = os.path.join(WORK, 'stub.bin')
    subprocess.check_call(['ca65'] + ['-DD1571'] * d1571 + ['-o', WORK + '/stub.o', HERE + '/stubrom.s'])
    subprocess.check_call(['ld65', '-C', HERE + '/stubrom.cfg', '-o', out, WORK + '/stub.o'])
    if d1571: b = open(out, 'rb').read(); out = WORK + '/stub1571.bin'; open(out, 'wb').write(b'\xea' * 16384 + b)
    return out


def kernal():
    """open-roms with two of its serial calls corrected in a copy: CIOUT sent the wrong byte ($A4 instead of the
    buffer $95), TKSA mangled the channel (ORA #$90). Real KERNALs have neither fault; without this no program
    can talk to a drive's command channel here. Unpatched open-roms: the loader must fall back (see run.py)."""
    import play
    r = bytearray(open(play.ROMS + '/kernal_generic.rom', 'rb').read()); at = lambda a: a - 0xe000
    ciout, tksa = r[at(0xffa9)] | r[at(0xffaa)] << 8, r[at(0xff97)] | r[at(0xff98)] << 8
    assert r[at(tksa):at(tksa) + 2] == b'\x09\x90'; r[at(tksa) + 1] = 0x60
    j = r.index(b'\x48\xa5\x94\xf0')                    # the same for the last byte, sent before UNLISTEN
    free = r.index(bytes(32)) + 8
    for call in (r.index(b'\x18\x20', at(ciout)) + 1, r.index(b'\x38\x20', j) + 1):
        r[free:free + 7] = b'\xa5\x95\x85\xa4\x4c' + r[call + 1:call + 3]
        r[call + 1:call + 3] = (free + 0xe000).to_bytes(2, 'little'); free += 7
    out = WORK + '/kernal.rom'; open(out, 'wb').write(r); return out


def files(disk):
    """name -> (list of (track, sector), contents) from a .d64"""
    d, out, t, s = open(disk, 'rb').read(), {}, 18, 1
    while t:
        o = AT(t, s)
        for e in range(o, o + 256, 32):
            if d[e + 2] & 7 in (1, 2):
                a, b, chain, data = d[e + 3], d[e + 4], [], b''
                while a:
                    q = AT(a, b); chain.append((a, b)); a, b = d[q], d[q + 1]
                    data += d[q + 2:q + 256] if a else d[q + 2:q + b + 1]
                out[d[e + 5:e + 21].split(b'\xa0')[0].decode()] = chain, data
        t, s = d[o], d[o + 1]
    return out


GCR = (10, 11, 18, 19, 14, 15, 22, 23, 9, 25, 26, 27, 13, 29, 30, 21)
def gcr(data):
    n = 0
    for b in data: n = n << 10 | GCR[b >> 4] << 5 | GCR[b & 15]
    return n.to_bytes(len(data) * 10 // 8, 'big')

def g64(disk, out):
    """The same disk as raw track data. Only for these does VICE imitate the read electronics and the uneven motor.
    Each track begins at another angle, as on a disk formatted by a real drive."""
    d = open(disk, 'rb').read(); ids = d[AT(18, 0) + 162:AT(18, 0) + 164]; offsets, speeds, body, at = [], [], b'', 12 + 84 * 8
    for t in range(1, 43):
        zone = 3 if t < 18 else 2 if t < 25 else 1 if t < 31 else 0; size = (6250, 6666, 7142, 7692)[zone]; track = b''
        for s in range(PER(t) if AT(t + 1, 0) <= len(d) else 0):
            head = bytes([s, t, ids[1], ids[0]]); data = d[AT(t, s):AT(t, s) + 256]; x = lambda b: __import__('functools').reduce(lambda p, q: p ^ q, b)
            track += b'\xff' * 5 + gcr(bytes([8, x(head)]) + head + b'\x0f\x0f') + b'\x55' * 9 + b'\xff' * 5 + gcr(b'\x07' + data + bytes([x(data), 0, 0]))
            track += b'\x55' * ((size - PER(t) * 354) // PER(t) - 5)
        track = track.ljust(size, b'\x55'); k = t * 1237 % size; track = track[k:] + track[:k]
        offsets += [at, 0]; speeds += [zone, 0]; body += len(track).to_bytes(2, 'little') + track.ljust(7928, b'\xff'); at += 7930
    word = lambda v: b''.join(x.to_bytes(4, 'little') for x in v)
    open(out, 'wb').write(b'GCR-1541\0' + bytes([84]) + (7928).to_bytes(2, 'little') + word(offsets) + word(speeds) + body); return out


def language(l):
    """[(address, bytes)]: what the loader leaves for the game of language l (src/langload.s), from the single file that the packer began with"""
    d = open('%s/lang-%s.prg' % (BUILD, l), 'rb').read()[2:]; mark, d, p, parts = d[:4], d[4:], 0, []
    for _ in range(3):                                  # tools/lz.js
        o = bytearray()
        while d[p]:
            t = d[p]; p += 1
            if t < 64: o += d[p:p + t]; p += t
            else:
                back = d[p]; p += 1
                for _ in range(t - 0x7d): o.append(o[-back])
        p += 1; parts.append(bytes(o))
    front, texts, title = parts; return [(0x300, mark + front[136:]), (0x375, front[:136]), (0x400, texts), (0x1b0, title)]


class Load:
    """One start of the loader. wait: frames in the menu before the choice; line: a language of side 1"""

    def __init__(self, disk=DISK, line=0, wait=30, dev=8, extra=(), rpm=30000, wobble=0, idle9=False, true=True, stubrom=None, prg=None, rom=None, turn=0, raw=False, rw=False):
        u = str(dev); image = raw if isinstance(raw, str) else g64(disk, WORK + '/raw.g64') if raw else disk
        o = ['-attach%s%s' % (u, 'rw' if rw else 'ro'), '-' + u, image, '-drive%stype' % u, '1541', '-drive%sidle' % u, '0', '-drive%srpm' % u, str(rpm)]
        o += ['-drive%struedrive' % u, '-dos1541', stubrom or stub()] if true else []
        if idle9: o += ['-drive9type', '1541', '-drive9idle', '0', '-drive9truedrive']
        if dev == 9: o += ['-drive8type', '1541', '-drive8idle', '0', '-drive8truedrive']
        self.v = Vice(prg or BUILD + '/loader.prg', extra=o + ['-kernal', rom or kernal()] + list(extra), labels=BUILD + '/loader.lbl')
        self.v.poke(0xba, dev); self.disk, self.line, self.wait, self.turn = disk, line, wait, turn; self.rpm, self.wobble, self.unit = rpm, wobble, dev
        self.lbl = load_labels(BUILD + '/loader.lbl'); self.menu = load_labels(BUILD + '/globe.lbl')

    def choose(self):
        """fire is seen at once: the clock runs from here"""
        v = self.v; v.joy(0, 1); v.joy(0, 2); n = 0
        while not (v.byte(self.menu['frame']) and v.byte(1) == 0x35 and v.byte(0xd01a) & 1):    # the menu has to be loaded first
            v.run_frames(5); n += 5
            if v.byte(0xd020) & 15 == 2: self.t0 = v.clock(); return            # not even the menu could be loaded: red border
            if n > 9000: raise ViceError('the menu does not appear')
        v.run_frames(self.wait + 20)
        if self.turn:                   # another moment for the choice: the disk turns on meanwhile (the motor stays on in the menu)
            v.run_frames(self.turn // 312 + 1); v._run_to('RL == $%x' % (self.turn % 312), 0, 0xffff)
        v.poke(self.menu['item_language'], bytes([ALL.index(LANGS[self.line])] * 83))
        first = True; v.joy('fire', 2); at = self.lbl['stage2']; cp = v._checkpoint(at, at)
        try:
            for k in range(9000):       # (or the red border: the language could not be loaded)
                for lo, hi in ((100, 200), (288, 311)):
                    v._advance_to(lo, hi)
                    if v.pc == at:
                        self.t0 = v.clock(); v.joy(0, 2)
                        if first and v.byte(self.lbl['load_from'], 'ram') == INTRO: first = False; self.introduction(); continue   # its job; the game's is the next one
                        if not first: v.poke(self.intro['through'], b'\1')       # nobody reads it
                        return
                if k > 200 and v.byte(0xd020) & 15 == 2: break
                if k == 60: v.joy(0, 2)
            self.t0 = v.clock()
        finally: v._cmd(0x13, cp.to_bytes(4, 'little'))

    def introduction(self): self.intro = load_labels(BUILD + '/intro.lbl'); self.v.joy(0, 1)       # src/intro.s: loaded and shown before the game

    def finish(self, seconds=30, addr=ENTRY):
        """seconds from the choice to the start of the game, None if it is not reached in time"""
        v = self.v; cp = v._checkpoint(addr, addr)
        try:
            for k in range(int(seconds * 50.12) + 1):
                if self.wobble: set_rpm(v, self.unit, self.rpm + round(self.wobble * math.sin(k * .9)))   # 7 Hz
                for lo, hi in ((100, 200), (288, 311)):
                    v._advance_to(lo, hi)
                    if v.pc == addr: return (v.clock() - self.t0) / CPU_HZ
        finally: v._cmd(0x13, cp.to_bytes(4, 'little'))

    def compare(self):
        """[(file, first wrong address or None)]"""
        out = []
        f = files(self.disk)
        for n, a, data in [('GAME', 0x801, f['GAME'][1][2:])] + [(LANGS[self.line], a, d) for a, d in language(LANGS[self.line])]:
            got = self.v.mem(a, len(data), 'ram'); bad = next((hex(a + i) for i, (x, y) in enumerate(zip(got, data)) if x != y), None); out.append((n, bad))
        return out

    def close(self): self.v.close()


def set_rpm(v, unit, rpm):
    """in 1/100 rpm. (VICE's own wobble settings turned out to have next to no effect.)"""
    n = b'Drive%dRPM' % unit; v._cmd(0x52, bytes([1, len(n)]) + n + b'\4' + rpm.to_bytes(4, 'little'))


def drive_poke(v, a, x, unit=8):
    import struct
    v._cmd(2, struct.pack('<BHHBH', 1, a, a, unit - 7, 0) + bytes([x]))


def drive_mem(v, a, n=1, unit=8):
    """memory as the drive's CPU sees it"""
    import struct
    d = v._cmd(1, struct.pack('<BHHBH', 0, a, a + n - 1, unit - 7, 0)); return d[2:2 + n]
