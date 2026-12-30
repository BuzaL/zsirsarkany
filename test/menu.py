#!/usr/bin/env python3
"""The menu and the page of settings, in the browser version's emulator core: every line goes round in both directions, the page comes in and goes
out again with nothing left behind, the arrows are those of the table, a game begins in the round that was chosen.   python3 test/menu.py [tape]"""
import sys, os, ctypes
import numpy as np
import languages
from languages import Game, AT, ROOT, Core, native
if 'tape' in sys.argv:                               # the version for tape: its loader leaves the packed language at $0375, and there is no opening picture
    AT.clear(); AT.update({l.split()[2][1:]: int(l.split()[1], 16) for l in open(ROOT + '/build/game-tape.lbl') if l.startswith('al ')}); disk = Game
    class Game(disk):
        def __init__(self, lang):
            real, text = native.library, open(f'{ROOT}/build/lang-{lang}.prg', 'rb').read()[2:]
            def library():
                L = real(); boot = L.boot
                class Wrapped:
                    def __getattr__(self, n): return (lambda k: (boot(k), ctypes.memmove(L.memory() + 0x375, text, len(text)))[0]) if n == 'boot' else getattr(L, n)
                return Wrapped()
            native.library = library
            try: Core.__init__(self, ROOT + '/build/game-tape-raw.prg')
            finally: native.library = real
            self.pics = []; self.until(lambda: self.b('state') == 0 and self.b('idle') and not self.b('fade') and self.frame > 60); self.run_frames(20)
SPACE = (7, 4); UP, DOWN, LEFT, RIGHT, FIRE = 1, 2, 4, 8, 16; bad = 0
COUNT = [2, 12, 12, 4, 2, 5, 3, 2]; WEAPONS = [0, 1, 2, 3, 4, 7, 6, 5, 10, 11, 9, 8]                 # of a line; the weapon of a colour
EASY = [(9, 6, 8), (8, 9, 1), (7, 8, 1)]; HARD = [(4, 0, 2), (4, 2, 0), (11, 9, 3)]                    # for each mode
def say(ok, text): global bad; bad += not ok; print('ok   ' if ok else 'WRONG', text, flush=True)
def key(g, k, n=5): g.L.set_key(*k, 1); g.run_frames(n); g.L.set_key(*k, 0); g.run_frames(3)
def page(g, state):                                                      # the space bar, until the page has stopped. -> frames
    n = g.frame; key(g, SPACE); g.until(lambda: g.b('state') == state and g.b('page_slide'), 100); g.until(lambda: not g.b('page_slide'), 200); return g.frame - n
picture = lambda g: np.where(g.ram[0x6000:0x63e8] < 17, 0, g.ram[0x6000:0x63e8])                       # without the stars
def row(g, n): return [int(c) for c in g.ram[0x6000 + n * 40:0x6028 + n * 40]]
values = lambda g: [g.b('set_players', i) for i in range(8)]
for lang in ('hu', 'zh'):
    g = Game(lang); b = g.b; calm = lambda: (g.run_frames(80), g.until(lambda: b('last_tick') & 15 == 13), picture(g))[2]
    before, sets = calm(), g.ram[0x4000:0x4800].copy(); times = [page(g, 5)]; first = calm(); times.append(page(g, 0)); after = calm()
    say((before == after).all() and (g.ram[0x4000:0x4800] == sets).all(), f'{lang}: the settings and back: the menu as before'); say(not (first[40:200] == before[40:200]).all() and max(times) < 80, f'{lang}: in and out in {times} frames'); L = b('lost')
    for line, item in ((0, 0), (3, 3)):                                  # the lines of the menu
        g.until(lambda: b('menu_line') == line, 3000, lambda: g.tap(DOWN)); was = values(g)
        for d, step in ((RIGHT, 1), (LEFT, -1)):
            got = [b('set_players', item)]
            for _ in range(COUNT[item]): g.tap(d); got.append(b('set_players', item))
            say(got == [(got[0] + step * i) % COUNT[item] for i in range(COUNT[item] + 1)] and values(g) == was, f'{lang}: menu, line {line}: {got}')
    g.until(lambda: b('menu_line') == 0, 3000, lambda: g.tap(UP)); g.poke('set_players', 1); seen = set()
    for level in range(4):                                               # every colour with every mode: is the arrow right?
        for c in range(12):
            g.poke('set_level', level); g.poke('set_colour', c, (c + 5) % 12); g.tap(DOWN); g.tap(UP); mode = 1 if level == 3 else level
            for r, colour in ((11, c), (14, (c + 5) % 12)):
                w = WEAPONS[colour]; want = 1 if w in EASY[mode] else 2 if w in HARD[mode] else 0; at = [i for i in range(19, 40) if row(g, r)[i] in (192, 193)]; got = row(g, r)[at[0]] - 191 if at else 0
                if got != want or len(at) > 1: seen.add((level, w, got, want))
    say(not seen, f'{lang}: arrows {sorted(seen)}'); g.poke('set_level', 1); g.poke('set_colour', 0, 1); g.poke('set_players', 1); g.tap(DOWN)
    g.tap(RIGHT); say(b('set_colour') == 2, f'{lang}: two dragons never have the same colour: {b("set_colour")}, {b("set_colour", 1)}'); g.poke('set_players', 0); g.tap(UP); g.tap(UP); g.tap(UP); g.tap(LEFT); say(b('set_go_on') == 1, f'{lang}: one dragon: what comes after a fall'); g.tap(RIGHT)
    page(g, 5)                                                           # the page of settings
    ink = lambda: g.ram[0xcc00 + 2 * 40 + 15] & 15; pale = []            # the colour of the stage's name
    for stage, lap in ((0, 0), (0, 1), (1, 1), (0, 2), (4, 2)): g.poke('set_stage', stage); g.poke('set_lap', lap); g.tap(DOWN); pale.append(ink() == 11)
    say(pale == [False, True, False, True, False], f'{lang}: the first stage is grey in the later rounds: {pale}'); g.poke('set_stage', 0); g.poke('set_lap', 0)
    for line in range(15):
        g.until(lambda: b('set_line') == line, 3000, lambda: g.tap(DOWN)); was = values(g); steps = g.b('edit', line - 3) if line > 2 else 0
        if line < 3:
            item = line + 5; got = [b('set_players', item)]
            for _ in range(COUNT[item]): g.tap(RIGHT); got.append(b('set_players', item))
            for _ in range(COUNT[item]): g.tap(LEFT)
            say(got == [(got[0] + i) % COUNT[item] for i in range(COUNT[item] + 1)] and values(g) == was and b('set_level') == 1, f'{lang}: page, line {line}: {got}, still the same mode')
        else:
            got = []
            for d in (LEFT, RIGHT):
                for _ in range(6): g.tap(d); got.append(b('edit', line - 3))
            top = 3 if line == 11 else 4; say({got[5], got[11]} == {0, top} and b('set_level') == 3, f'{lang}: page, line {line}: {got}'); g.poke('set_level', 1)
            g.poke('edit', *[2] * 12); g.poke('custom', *[2] * 12)
    g.tap(DOWN); say(b('set_line') == 0, f'{lang}: down from the last line'); g.tap(UP); say(b('set_line') == 14, f'{lang}: up from the first line'); page(g, 0); g.poke('set_level', 1); g.tap(DOWN); say(True, f'{lang}: late {(b("lost") - L) & 255}')
    for stage, lap in ((3, 1), (0, 2), (4, 0)):                          # a game that begins there
        g.poke('set_stage', stage); g.poke('set_lap', lap); g.poke('set_go_on', 0); g.tap(FIRE); g.until(lambda: b('state') == 1 and b('music_bar') < 9, 900); g.run_frames(20)
        begun = stage or (lap > 0)                                       # (only the first round has the first stage)
        say((b('stage'), b('lap'), b('round'), b('set_stage'), b('set_lap')) == (begun, lap, begun + 5 * lap, begun, lap), f'{lang}: round {lap + 1}, stage {stage + 1}: begins with {begun + 1}')
        key(g, (7, 7), 8); g.until(lambda: b('state') == 0 and b('idle'), 3000, lambda: g.tap(FIRE) if g.frame % 40 == 0 and b('state') != 0 else None); g.run_frames(60)
if 'tape' in sys.argv:                               # and there it has everything in memory: the embers, the end of the game, the table
    g = Game('hu'); b = g.b; g.poke('set_stage', 1); g.poke('set_lap', 1); g.tap(FIRE); g.until(lambda: b('state') == 1 and b('music_bar') < 9, 900)
    def alive(): g.poke('safe', 60); g.poke('hp', 40); g.poke('ship_xh', min(b('ship_xh'), 60) if b('music_bar') > 40 else b('ship_xh'))
    g.until(lambda: b('front_on') and b('front_col') < 24 or b('state') != 1, 9000, alive); n = int((g.ram[0xc800:0xcbe8] >= 243).sum()); say(n > 200, f'the red zone: {n} cells'); g.shot(); g.pics[-1].save('/tmp/tape-zone.png')
    g.until(lambda: b('state') == 3, 3000, alive); say(b('saved_count') == 1, 'survived'); g.poke('round', 14); g.poke('score', 0x50, 0x34, 0x12); g.until(lambda: b('naming') or b('state') == 0, 6000, lambda: g.tap(FIRE) if g.frame % 60 == 0 else None)
    say(b('naming') == 1, 'after the last round: a name for the high scores'); g.tap(FIRE); g.until(lambda: b('state') == 0 and b('idle'), 3000, lambda: g.tap(FIRE) if g.frame % 60 == 0 and b('state') else None); say(b('state') == 0 and values(g)[5:7] == [0, 0], 'and the menu, which begins with the first round')
print(bad, 'wrong'); sys.exit(bad > 0)
