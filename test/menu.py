#!/usr/bin/env python3
"""The menu and the page of settings, in the browser version's emulator core: every line goes round in both directions, the page comes in and goes
out again with nothing left behind, the arrows are those of the table, a game begins in the round that was chosen.   python3 test/menu.py"""
import sys, os
import numpy as np
from languages import Game, AT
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
        say((b('stage'), b('lap'), b('round'), b('set_stage'), b('set_lap')) == (stage, lap, stage + 5 * lap, stage, lap), f'{lang}: round {lap + 1}, stage {stage + 1}')
        key(g, (7, 7), 8); g.until(lambda: b('state') == 0 and b('idle'), 3000, lambda: g.tap(FIRE) if g.frame % 40 == 0 and b('state') != 0 else None); g.run_frames(60)
print(bad, 'wrong'); sys.exit(bad > 0)
