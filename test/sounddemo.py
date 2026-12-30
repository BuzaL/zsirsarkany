#!/usr/bin/env python3
"""The demo of the weapons' sounds (build/sounds.prg) in the emulator core: every weapon, version, dragon and both kinds, rhythm and heat, marks and their page, keys at random.
python3 test/sounddemo.py [PICTURES]"""
import os, random, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); sys.path[:0] = [ROOT + '/webc64/test', HERE]
from native import Core
AT = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(ROOT + '/build/sounds.lbl') if l.startswith('al ')}; OUT = sys.argv[1] if len(sys.argv) > 1 else None; bad = 0
def say(ok, t): global bad; bad += not ok; print('ok   ' if ok else 'WRONG', t, flush=True)
MATRIX = [r.split() for r in ('del return crsr_right f7 f1 f3 f5 crsr_down', '3 w a 4 z s e lshift', '5 r d 6 c f t x', '7 y g 8 b h u v', '9 i j 0 m k o n', '+ p l - . : @ ,', 'pound * ; home rshift = up_arrow /', '1 left_arrow ctrl 2 space cbm q stop')]
where = {k: (a, b) for a, r in enumerate(MATRIX) for b, k in enumerate(r)}
class Demo(Core):
    def b(self, n, i=0): return int(self.ram[AT[n] + i])
    def down(self, k, on=1): self.L.set_key(*where[k], on)
    def key(self, k, n=3): self.down(k); self.run_frames(n); self.down(k, 0); self.run_frames(3)
    def picture(self, name):
        from PIL import Image
        P = [0x000000, 0xffffff, 0x813338, 0x75cec8, 0x8e3c97, 0x56ac4d, 0x2e2c9b, 0xedf171, 0x8e5029, 0x553800, 0xc46c71, 0x4a4a4a, 0x7b7b7b, 0xa9ff9f, 0x706deb, 0xb2b2b2]
        if OUT: os.makedirs(OUT, exist_ok=True); Image.fromarray(np.array([[c >> 16, c >> 8 & 255, c & 255] for c in P], np.uint8)[self.pix]).resize((768, 544), 0).save(f'{OUT}/{name}.png')
g = Demo(ROOT + '/build/sounds.prg')
while g.ram[0xffff] != AT['irq'] >> 8 or g.ram[0xfffe] != AT['irq'] & 255: g.run_frames(1); assert g.frame < 600
g.run_frames(60)
for mix in ('PREMIX', 'CLASSIC'):
    ok = []; g.key('t') if mix == 'CLASSIC' else 0
    for line in range(12):
        kind = g.b('weapon_at', line); assert g.b('line') == line; pace = g.b('w_pause', kind)
        for v in range(4):
            g.key(str(v)); good = g.b('version', line) == v
            for d, k in enumerate(('space', 'return')):
                g.ram[AT['heat']:AT['heat'] + 2] = 0; g.ram[AT['hot']:AT['hot'] + 2] = 0; g.down(k); n = 0; was = 0; hole = seen = False; drawn = False
                for f in range(100):
                    if kind == 10 and f == 60: g.down(k, 0)
                    g.run_frames(1); hole = hole or g.b('music_section') in (4, 5); p = g.b('pause', d); n += p > was; was = p; seen = seen or g.b('ws_left') > 0 and g.b('ws_low') == d; drawn = drawn or (g.ram[0x6000 + 17 * 40 + 7:0x6000 + 22 * 40] >= 17).any()
                    if g.b('heat', d) > 30: g.ram[AT['heat'] + d] = 0; g.ram[AT['hot'] + d] = 0
                g.down(k, 0); g.run_frames(50)
                good = good and drawn and (seen == (v > 0)) and (kind == 10 and g.b('charge', d) == 0 or hole or abs(n - 100 / pace) <= 1.3)
                if not good: print('     ', mix, line, kind, v, d, n, 100 / pace, seen, drawn)
            ok.append(good)
        if mix == 'PREMIX': g.key(str(line % 4)); g.key('f'); ok.append(g.b('favourite', line) == line % 4)
        g.key('crsr_down')
    say(all(ok), f'{mix}: twelve weapons, four versions, two dragons: sound, picture, rhythm'); g.key('c')
for _ in range(3): g.key('crsr_down')
say(g.b('line') == 3, 'cursor'); g.key('1'); g.down('space'); hot = 0
for _ in range(200): g.run_frames(1); hot = hot or g.b('hot')
g.picture('demo-gun'); g.down('space', 0); g.run_frames(200); say(hot == 1 and g.b('heat') == 0, 'held for long: too hot, and cool again'); g.key('a'); seen = set()
for _ in range(560): g.run_frames(1); seen.add((g.b('version', 3), g.b('all_on') > 0))
say({v for v, on in seen if on} == {0, 1, 2, 3} and not g.b('all_on'), 'A: all versions one after the other'); g.key('crsr_down'); g.key('crsr_down'); g.key('1'); g.down('space'); g.run_frames(12); g.picture('demo-plasma'); g.down('space', 0); g.run_frames(80)
# --- the mixer: what stands in the tables afterwards
sys.path.insert(0, ROOT + '/tools/sounds'); import levels
many = lambda n, k: [int(x) for x in g.ram[AT[n]:AT[n] + k]]; TABLES = ['inst_wave', 'inst_ad', 'inst_sr', 'inst_pwspeed', 'inst_pwbase']; kept = [many(n, 33) for n in ('wave_kept', 'ad_kept', 'sr_kept', 'speed_kept', 'base_kept')]
def right():
    now = g.b('compare'); m = [15, 10, 9, 2, 0, 0, 0] if now else many('mixer', 7); shot = max(1, min(15, m[2] + (0 if now else g.b('own_level', g.b('line')) - 8))); both = -(-m[0] * m[1] // 15); on = lambda x: 255 * (x > 0)
    return [many(n, 33) for n in TABLES] == levels.instruments(*kept, *m[:2]) and many('ws_on', 3) == [on(m[0]), on(both), on(m[0])] and g.b('ws_drum') == levels.drum(m[0]) and (not m[2] or many('ws_map', 16) == levels.shot(shot) and g.b('ws_old') == shot << 4 and g.b('ws_ad') == 17 * (shot >= 8)) \
      and many('premix_mask', 4) == [[1, 0, 0, 0], [1, 0, 1, 0], [1, 1, 1, 0], [1, 1, 1, 0], [1, 1, 1, 0]][m[3]] and (g.b('ws_first'), g.b('shot_mode'), g.b('ws_duck'), g.b('ws_tuned'), g.b('ws_grid')) == (int(m[3] == 3), int(m[3] < 4 and both > 0), *m[4:])
g.key('f7'); ok = [g.b('page') == 1]; g.picture('demo-mixer')
for k, p in (('f1', 0), ('f3', 1), ('f5', 2)): g.key(k); ok.append(g.b('preset') == p and right()); g.picture('demo-mixer-now') if p == 0 else 0
say(all(ok), 'the three presets'); g.key('f1'); ok = [g.ram[AT['ws_old']] == 0x90 and [many(n, 33) for n in TABLES] == kept]; g.key('f5')
g.key('b'); ok += [g.b('compare') == 1 and right() and [many(n, 33) for n in TABLES] == kept and g.b('ws_old') == 0x90]; g.key('b'); ok += [g.b('compare') == 0 and right()]; say(all(ok), 'B: now the game as it is, now his setting')
g.key('o'); n = [0, 0]
for k in range(400): g.run_frames(1); n[g.b('loop_at') >= 100] += g.b('fire')
say(g.b('looping') == 1 and n[0] > 190 and n[1] == 0, f'O: two seconds of shots, two without {n}'); g.key('o')
for l in range(8):
    top = [15, 15, 15, 4, 1, 1, 1, 16][l]; ok.append(g.b('mix_line') == l)
    for _ in range(18): g.key('crsr_right'); ok.append(right())
    v = g.b('mixer', l) if l < 7 else g.b('own_level', g.b('line')); ok.append(v == top); g.down('lshift')
    for _ in range(18): g.key('crsr_right'); ok.append(right())
    v = g.b('mixer', l) if l < 7 else g.b('own_level', g.b('line')); ok.append(v == 0); g.down('lshift', 0); g.key('crsr_down')
say(all(ok) and g.b('preset') == 3, f'every line of the mixer from end to end {sum(ok)} of {len(ok)}'); g.key('r'); say(g.b('preset') == 2 and right() and g.b('own_level', g.b('line')) == 8, 'R: as at the beginning'); g.key('+'); g.key('+'); say(g.b('own_level', g.b('line')) == 10 and right(), '+: this weapon louder')
g.key('f7'); g.picture('demo-marks'); a = g.ram[0x6000 + 7 * 40 + 19::40][:12].copy(); say(all(int(a[i]) - AT.get('x', 0) >= 17 for i in range(12)) and len(set(a)) == 4, 'the page of marks'); g.key('l'); g.picture('demo-marks-en'); g.key('l'); g.key('f7'); say(g.b('page') == 0, 'three pages')
random.seed(3); keys = [k for k in where if k not in ('lshift', 'rshift')]
for i in range(3000):
    k = random.choice(keys); g.down(k); g.run_frames(random.randint(1, 5)); g.down(k, random.random() < .05)
    if i % 40 == 0: [g.down(x, 0) for x in keys]
[g.down(x, 0) for x in keys]; g.run_frames(5); n = g.b('frame'); g.run_frames(10); say((g.b('frame') - n) & 255 == 10, '3000 keys at random: it still runs'); sys.exit(bool(bad))
