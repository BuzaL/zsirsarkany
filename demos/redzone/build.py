#!/usr/bin/env python3
"""The red zone demo: the game's own program (build/game-raw.prg, "make" builds it) with zone.s in it.
    python3 demos/redzone/build.py          -> build/redzone/redzone.prg, .d64 and redzone-raw.prg with redzone.lbl for tests"""
import os, re, subprocess, sys, math
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(HERE + '/../..'); os.chdir(ROOT); OUT = 'build/redzone'; os.makedirs(OUT, exist_ok=True)
L = {}
for l in open('build/game.lbl'): _, a, n = l.split(); L.setdefault(n[1:], set()).add(int(a, 16))
at = lambda n: next(iter(L[n])) if len(L[n]) == 1 else sys.exit(f'{n}: {len(L[n])} places')
NEED = '''disk_have round players set_level planet_stop m_damage m_step front_on hole_edge hole_mid clear_field random rocks_clear music_init music_part bar last_tick ready_bar face fall_way hp music_bar music_tick
 music_scale tmp front_xl front_x front_draw m_front read_input stop_key bomb_hit input frame ship_y ship_xh pressed stars_update too_late front_col pebbles_update pebble_last pb_on pb_at pb_lo pb_hi pb_frac
 p r bk bc q u save_x star_char pebble_left pebble_right row_lo row_hi row_layer layer_colour st_col st_frac near_char'''.split()
speed = int(re.search(r'^FRONT_SPEED\s*=\s*\$(\w+)', open('src/game/settings.inc').read(), re.M)[1], 16)
def label(n): return min(L[n]) if min(L[n]) < 0x100 else at(n)
RAW = open('build/game-raw.prg', 'rb').read(); LATE = {at('__LATE_RUN__'): at('__LATE_LOAD__'), at('__LATE2_RUN__'): at('__LATE2_LOAD__')}
def begins(n, code):                            # of several labels with this name the one with this code (it may be moved at the start)
    where = [a for a in L[n] for f in [max([r for r in LATE if r <= a], default=None)] for q in [a if f is None else a - f + LATE[f]] if RAW[q - 0x801 + 2:][:len(code)] == code]; assert len(where) == 1, (n, where); return where[0]
open(OUT + '/game.inc', 'w').write(''.join(f'{n} = ${label(n):04x}\n' for n in NEED) + f'FRONT_SPEED = {speed}\nno_menu = ${begins("no_menu", bytes([0xa2, 0, 0x20])):04x}\n')
# ---- small rocks: 8 x 8, one colour; a lump with dents, lit from the upper left, in four positions of its turn ----
def rock(seed, size, squash):
    r = np.random.default_rng(seed); ph = r.uniform(0, 6.28, 4); am = [.0, .10, .09, .06]; pits = [(r.uniform(0, 6.28), r.uniform(.25, .65), r.uniform(.8, 1.15)) for _ in range(2)]; out = []
    for t in range(4):
        rot = t * math.pi / 2; Q = 5; g = np.zeros((8, 8))
        for y in range(8 * Q):
            for x in range(8 * Q):
                u, v = (x + .5) / Q - 4, ((y + .5) / Q - 4) * squash; d = math.hypot(u, v); a = math.atan2(v, u) - rot; edge = size * (1 + sum(am[k] * math.cos(k * a + ph[k]) for k in range(1, 4)))
                if d < edge:
                    light = .80 - .42 * (u + v) / edge / 1.4 - .25 * (d / edge) ** 4
                    for pa, pd, pr in pits:
                        if math.hypot(d * math.cos(a) - pd * edge * math.cos(pa), d * math.sin(a) - pd * edge * math.sin(pa)) < pr: light -= .62
                    g[y // Q, x // Q] += max(0, light) / Q / Q
        thr = np.array([[.34, .62], [.72, .46]]); out.append(bytes(np.packbits((g > np.tile(thr, (4, 4))).astype(np.uint8), axis=1)[:, 0]))
    return out
kinds = [rock(3, 3.9, 1.0), rock(8, 3.5, 1.12), rock(12, 4.1, 1.05), rock(21, 3.2, 1.0), rock(33, 3.8, 1.25), rock(41, 2.7, 1.0)]
# ---- embers: dots spread evenly (every next one where it is farthest from all others, without edges), six densities; zone.s lets them rise ----
def spread(seed):
    r = np.random.default_rng(seed); on = []; far = lambda a, b: math.hypot(min(abs(a[0] - b[0]), 8 - abs(a[0] - b[0])), min(abs(a[1] - b[1]), 8 - abs(a[1] - b[1])))
    while len(on) < 64: on.append(max(((y, x) for y in range(8) for x in range(8) if (y, x) not in on), key=lambda c: -sum(math.exp(-far(c, o) ** 2 / 1.7) for o in on) + r.uniform(0, .02)))
    return on
def dither(n, seed): g = np.zeros((8, 8), np.uint8); [g.__setitem__(c, 1) for c in spread(seed)[:n]]; return bytes(np.packbits(g, axis=1)[:, 0])
fire = [dither(n, 5 + n) for n in (36, 27, 19, 13, 8, 5)]
sparks = [bytes(int(r.replace('.', '0').replace('#', '1'), 2) for r in k.split()) for k in ('........ ........ ........ ...##... ...##... ........ ........ ........', '........ ........ ...##... ..####.. ..####.. ...##... ........ ........',
    '........ ...#.... ..####.. ..#####. .#####.. ..####.. ....#... ........', '...#.... .#.##.#. ..####.. .######. ######## ..####.. .#.##.#. ....#...')]
halo = np.unpackbits(np.frombuffer(dither(16, 2), np.uint8)).reshape(8, 8); yy, xx = np.mgrid[0:8, 0:8]; ring = halo * (np.hypot(yy - 3.5, xx - 3.5) > 2.9)      # around a spark it glows
sparks = [bytes(np.packbits(np.unpackbits(np.frombuffer(k, np.uint8)).reshape(8, 8) | ring, axis=1)[:, 0]) for k in sparks]
rnd = np.random.default_rng(11); mix = np.concatenate([rnd.permutation(256)]); rows = rnd.permutation(256)[:25]; cols = rnd.permutation(256)[:40]
dots = [bytes([0x80, 0, 0x04, 0, 0x20, 0, 0x02, 0]), bytes([0, 0x10, 0, 0x01, 0, 0x40, 0, 0x08])]
# ---- the words at the bottom ----
sys.path.insert(0, 'endings/common'); from c64art import font
F = font(); chars = open('build/chars.bin', 'rb').read(); sets = {chars[i * 8:i * 8 + 8]: i for i in range(127, 63, -1)}
sets.update({chars[i * 8:i * 8 + 8]: i for i in range(127, 108, -1)}); LABELS = ['1 PÖTTYÖK', '2 KÖVEK VÁLTVA', '3 KÖVEK KÉTSZER', '4 PARÁZS', '5 CSAK A VONAL']; text = []; places = []
for w in LABELS:
    assert len(w) < 16; places.append(len(text))
    for c in w: b = bytes(np.packbits(F[c].astype(np.uint8), axis=1)[:, 0]); assert c == ' ' or b in sets, c; text.append(32 if c == ' ' else sets[b])
    text.append(0)
assert 32 not in [sets[k] for k in sets]
B = lambda n, d: f'{n}: .byte ' + '\n        .byte '.join(', '.join(map(str, d[i:i + 24])) for i in range(0, len(d), 24)) + '\n'
open(OUT + '/tables.inc', 'w').write(B('mix', mix.tolist()) + B('row_mix', rows.tolist()) + B('column_mix', cols.tolist()) + B('dots', list(b''.join(dots))) + B('rocks', list(b''.join(b''.join(k) for k in kinds))) + B('flames', list(b''.join(fire))) + B('sparks', list(b''.join(sparks))) + B('labels', text) + B('label_at', places))
run = lambda *a: subprocess.run(a, check=True)
run('ca65', '-g', '-I', OUT, '-o', OUT + '/zone.o', HERE + '/zone.s'); run('ld65', '-C', HERE + '/zone.cfg', '-Ln', OUT + '/zone.lbl', '-m', OUT + '/zone.map', '-o', OUT + '/unused.bin', OUT + '/zone.o')
# ---- into the game ----
raw = bytearray(open('build/game-raw.prg', 'rb').read()); o = lambda a: a - 0x801 + 2; hole = open('build/hole.bin', 'rb').read(); zone, a, b = (open(f'{OUT}/{n}.bin', 'rb').read() for n in ('holes', 'pagea', 'pageb'))
load = at('__PACKED_LOAD__'); assert at('hole3_packed') == 0xea03 and len(zone) <= 0xa03 and at('__PACKED_RUN__') == 0xe000, 'the map has changed: zone.cfg'
assert at('calm_start') == 0x9e6 and at('ask_turn') + 0xf == at('tally_met') == 0xc8d and at('tally_open') == 0xcc7, 'the map has changed: zone.cfg'
def turn(old, new, count, inside=None):         # jsr old -> jsr new, in the raw file (code that is moved at the start, too)
    s = bytes([0x20, old & 255, old >> 8]); places = [i for i in range(len(raw) - 2) if raw[i:i + 3] == s and (inside is None or o(inside[0]) <= i < o(inside[1]))]; assert len(places) == count, (hex(old), len(places))
    for i in places: raw[i + 1:i + 3] = bytes([new & 255, new >> 8])
turn(at('first_screen'), 0xe000, 1); turn(at('read_input'), 0xe003, 1); turn(at('front_update'), 0xe006, 1); turn(at('stars_update'), 0xe009, 1, (at('play_frame'), at('play_frame') + 0x100)); turn(at('draw_map'), 0xe00c, 1, (at('hole_draw'), at('hole_draw') + 0x80)); turn(at('pebbles_update'), 0xe00f, 1, (at('play_frame'), at('play_frame') + 0x100))
for n in ('turn_warning', 'check_hole', 'ship_hit'): raw[o(at(n))] = 0x60     # nobody is warned, swallowed or hurt
raw[o(load):o(load) + 0x1300] = zone + hole[len(zone):] + bytes(0x1300 - len(hole)); raw[o(0x9e6):o(0x9e6) + len(a)] = a; raw[o(0xcc7):o(0xcc7) + len(b)] = b
open(OUT + '/redzone-raw.prg', 'wb').write(raw); lbl = open('build/game.lbl').read() + open(OUT + '/zone.lbl').read(); open(OUT + '/redzone.lbl', 'w').write(lbl)
run('node', 'tools/pack.js', OUT + '/redzone-raw.prg', OUT + '/redzone.prg', '080d'); run('c1541', '-format', 'voros zona,26', 'd64', OUT + '/redzone.d64', '-write', OUT + '/redzone.prg', 'voros zona')
