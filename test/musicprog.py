#!/usr/bin/env python3
"""The music program (build/zene.prg) in the browser version's emulator core: goes through all tunes by itself, the menu repeats, every tune is note for note the
one of the .sid; every sound of both pages, all weapons in both kinds; pause, silence, languages; then keys at random.
python3 test/musicprog.py [PICTURES]   (after make build/zene.prg build/zsirsarkany.sid)"""
import os, random, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); sys.path[:0] = [ROOT + '/webc64/test', ROOT + '/tools', HERE]
from native import Core
from sidrun import Sid
import music
from music import say, labels, tunes
AT = labels('zene'); OUT = sys.argv[1] if len(sys.argv) > 1 else None
MATRIX = [r.split() for r in ('del return crsr_right f7 f1 f3 f5 crsr_down', '3 w a 4 z s e lshift', '5 r d 6 c f t x', '7 y g 8 b h u v', '9 i j 0 m k o n', '+ p l - . : @ ,', 'pound * ; home rshift = up_arrow /', '1 left_arrow ctrl 2 space cbm q stop')]
where = {k: (a, b) for a, r in enumerate(MATRIX) for b, k in enumerate(r)}
class Prog(Core):
    def __init__(self):
        super().__init__(ROOT + '/build/zene.prg'); self.buf = np.zeros((4000, 2), np.uint32); self.log = []
        while self.ram[0xfffe] != AT['irq'] & 255 or self.ram[0xffff] != AT['irq'] >> 8: self.run(); assert self.frame < 500, 'it does not begin'
    def b(self, n, i=0): return int(self.ram[AT[n] + i])
    def run(self, n=1):
        for _ in range(n):
            self.L.sid_log_(self.buf.ctypes.data); self.run_frames(1); k = (self.L.sid_log_(None) - self.buf.ctypes.data) // 8; self.log += [(int(v) >> 8, int(v) & 255) for v in self.buf[:k, 1]]
    def down(self, k, on=1): self.L.set_key(*where[k], on)
    def key(self, k, n=3, after=3): self.down(k); self.run(n); self.down(k, 0); self.run(after)
    def picture(self, name):
        from PIL import Image
        P = [0x000000, 0xffffff, 0x813338, 0x75cec8, 0x8e3c97, 0x56ac4d, 0x2e2c9b, 0xedf171, 0x8e5029, 0x553800, 0xc46c71, 0x4a4a4a, 0x7b7b7b, 0xa9ff9f, 0x706deb, 0xb2b2b2]
        if OUT: os.makedirs(OUT, exist_ok=True); Image.fromarray(np.array([[c >> 16, c >> 8 & 255, c & 255] for c in P], np.uint8)[self.pix]).resize((768, 544), 0).save(f'{OUT}/{name}.png')
    def text(self): s = self.ram[0x6000:0x63e8].copy(); s[s < 17] = 0; return s
NAMES = ['stage 1', 'stage 2', 'stage 3', 'stage 4', 'stage 5', 'hole', 'sad', 'victory', 'menu', 'language']
ORDER = [9, 0, 1, 2, 3, 4, 5, 6, 7, 8, 8]
if __name__ == '__main__':
    g = Prog(); g.picture('music-hu'); was = None; seen = []; lines = []
    # --- hands off: every tune to its end
    while len(seen) < len(ORDER) + 1 and g.frame < 60000:
        now = (g.b('tune'), g.b('minutes') * 60 + g.b('tens') * 10 + g.b('seconds'))
        if was is None or now[0] != was[0] or now[1] < was[1]:
            if was is not None: lines.append((was[1], cells))
            seen.append(now[0])
        was = now; cells = g.b('cells'); g.run()
    say(seen[:11] == ORDER, f'by itself: {", ".join(NAMES[i] for i in seen)}, {g.frame / 50.12:.0f} s in all')
    X = lambda n: [g.b(n, i) for i in range(12)]; want = [60 * m + 10 * t + o for m, t, o in zip(X('time_min'), X('time_ten'), X('time_one'))]
    say(all(abs(t - want[i]) <= 1 and c >= 33 for i, (t, c) in zip(seen, lines)), 'lengths heard / shown: ' + ', '.join(f'{t}/{want[i]}' for i, (t, c) in zip(seen, lines)))
    parts = [t for t in tunes(g.log) if len(t) > 26]; k = 0
    for i in ORDER[1:10]:                                                                 # (the language menu does not begin with music_init)
        t = parts[k][:40000] if i == 8 else parts[k][:-25]                                  # (at its end the next one clears the chip)
        music.same(NAMES[i], t, music.sid(i + 1, 90, game=False), 20000); k += 1
    # --- keys of the first page
    ok = []
    for i, k in enumerate('0123456789'): g.key(k); ok.append(g.b('tune') == (i + 9) % 10 and g.b('music_bar') in (0, 40, 56, 68, 82) or g.b('tune') == 9)
    say(all(ok), 'keys 0 to 9'); g.key('+'); a = g.b('tune'); g.key('-'); g.key('-'); b = g.b('tune'); g.key('crsr_down'); g.key('crsr_down'); c = g.b('tune'); g.down('lshift'); g.key('crsr_down'); g.down('lshift', 0); g.down('rshift'); g.key('crsr_right'); g.down('rshift', 0)
    say((a, b, c, g.b('tune')) == (9, 7, 9, 7), f'+ - and the cursor keys: {a, b, c, g.b("tune")}'); g.run(100); s = g.b('seconds'); g.key('space'); say(s == 2 and g.b('seconds') == 0 and g.b('tune') == 7, 'SPACE: from the beginning')
    for k, l, scale in (('f1', 1, 20), ('f3', 2, 24), ('f5', 3, 56)): g.key(k); g.run(20); say((g.b('tune'), g.b('tune_level'), g.b('music_scale')) == (2, l, scale), f'{k}: third stage, step {l}'); g.picture('music-' + k) if k == 'f5' else 0
    g.run(200); g.key('p'); t = g.b('music_tick'), g.b('clock'); n = len(g.log); g.run(100); say((g.b('music_tick'), g.b('clock')) == t and len(g.log) == n, 'P: nothing moves'); g.picture('pause'); g.key('p'); g.run(50); say(g.b('music_tick') != t[0] or g.b('clock') != t[1], 'P: goes on')
    screen = lambda: (g.run(2), g.text())[1]; g.key('p'); a = screen(); g.key('l'); b = screen(); g.key('l'); c = screen(); g.key('f7'); g.key('f7'); d = screen(); say((a == c).all() and (a == d).all() and not (a == b).all(), 'L and F7 twice: the same picture again'); g.key('l'); g.key('p'); g.run(30); g.picture('music-en'); g.key('l')
    # --- the sounds: does the player get what the game would give it? prog = running effect + 1, fx_pos = explosions
    g.key('f7'); g.key('1'); g.run(30); INC = {l.split()[0]: int(l.split()[2]) for l in open(ROOT + '/build/musicnames.inc') if ' = ' in l}
    def heard(keys, n=6):                                                                    # presses them; what came up while they were down, for how many calls it lasted
        got = set(); n0 = 0
        for k in keys: g.down(k)
        for i in range(n):
            g.run(); got |= {('prog', g.b('prog', 1) - 1), ('small', g.b('fx_pos') and (g.b('fx_pos') >= AT['FX_MEDIUM'])), ('big', g.b('fx_pos', 1) and 1 + (g.b('fx_pos', 1) < AT['FX_BIG'])), ('mix', g.b('shot_mix') > 0)}
            if i == 2: [g.down(k, 0) for k in keys]
        g.run(170); return got
    for mix in ('premix', 'classic'):
        for off in (False, True):                                                           # over the music, and alone
            if off: g.key('m'); say(g.b('muted') == 1, 'M: the music is off')
            ok = []
            for k, n in (('h', 'HURT'), ('g', 'GREASE'), ('s', 'SHIELD'), ('k', 'THUD'), ('n', 'CLANK'), ('t', 'TICK'), ('u', 'MENU')): ok.append(('prog', INC['SFX_' + n]) in heard(k))
            ok += [('small', False) in (e := heard('q', 3)) and not any(x == ('small', True) for x in e), ('small', True) in heard('w'), ('big', 1) in heard('e'), ('big', 2) in heard('b')]
            say(all(ok), f'{mix}, {"alone" if off else "over the music"}: hurt, grease, shield, pebble, clank, tick, menu, small, medium, big, bomb {[int(x) for x in ok]}')
            ok = []
            for w in range(12):
                if not off: g.key('1')                                                      # (a new tune ends every sound: not in the middle of this)
                line = g.b('weapon'); kind = g.b('weapon_at', line); a, b, both = heard(['space']), heard(['return']), heard(['space', 'return']); lasers = [{y for x, y in e if x == 'prog' and y >= 6} for e in (a, b, both)]
                if kind == INC['W_CONE']: ok.append(('small', True) in a and ('small', True) in b)
                else: ok.append(6 in lasers[0] and 7 in lasers[1] and 8 in lasers[2] and (('mix', True) in a) == (mix == 'premix'))
                g.down('space'); n = 0; was = 0; hole = False
                for _ in range(150): g.run(); p = g.b('pause'); n += p > was; was = p; hole = hole or g.b('music_section') in (4, 5)   # (there half as fast)
                g.down('space', 0); pace = g.b('w_pause', kind); ok[-1] = ok[-1] and (hole or abs(n - 150 / pace) <= 1.1); g.run(60); g.key('crsr_down')
            say(all(ok) and g.b('weapon') == 0, f'{mix}, {"alone" if off else "over the music"}: twelve weapons, both dragons, their rhythm {[int(x) for x in ok]}')
        g.key('m'); say(g.b('muted') == 0, 'M: the music is on again'); g.key('c')
    g.down('e'); g.run(3); g.picture('sounds-hu'); g.down('e', 0); g.key('l'); g.run(20); g.picture('sounds-en')
    # --- what the hole does, and victory
    g.key('1'); g.run(100); g.key('x', 3, 0); a = g.b('music_bar'), g.b('tune'); n = 0
    while g.b('tune') == 6 and n < 4000: g.run(); n += 1
    say(a == (54, 6) and g.b('tune') == 7, f'swallowed: bar {a[0]}, sad for {n / 50.12:.0f} s, then {NAMES[g.b("tune")]}'); g.key('v'); say(g.b('tune') == 7 and g.b('music_bar') == 68, 'victory')
    g.key('0'); g.run(20); g.key('q'); say(g.b('tune') == 8, 'a sound in the language menu: the menu tune takes over'); g.key('0'); g.key('m'); g.key('e'); say(g.b('muted') == 1 and g.b('fx_pos', 1) > 0, 'without music it does not'); g.key('m'); say(g.b('tune') == 9 and not g.b('muted'), 'and the language menu comes back')
    # --- anything
    random.seed(5); keys = [k for k in where if k not in ('lshift', 'rshift')]
    for i in range(3000):
        k = random.choice(keys); g.down(k); s = random.random() < .2; g.down('lshift', s); g.run(random.randint(1, 5)); g.down(k, random.random() < .05); g.down('lshift', 0)
        if i % 40 == 0: [g.down(x, 0) for x in keys]
    [g.down(x, 0) for x in keys]; g.run(5); n = g.b('frame'); g.run(10); ran = (g.b('frame') - n) & 255; g.key('0') ; g.key('f7') if g.b('page') else 0; g.key('l') if g.b('language') else 0
    raw = open(ROOT + '/build/zene-raw.prg', 'rb').read(); same = [a for a in list(range(0x80d, AT['music_init'])) + list(range(AT['logo_map'], 0x4610)) if g.ram[a] != raw[2 + a - 0x801]]
    say(ran == 10 and g.b('tune') == 9 and len(same) < 4, f'3000 keys at random: it still runs; bytes of the program that have changed: {len(same)}')
    sys.exit(bool(music.bad))
