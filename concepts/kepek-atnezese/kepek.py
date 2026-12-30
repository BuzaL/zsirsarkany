#!/usr/bin/env python3
"""Real pictures of the game's screens in Hungarian, out of build/ (after make), in the browser version's core.
    kepek.py OUTDIR [game | rounds | more | films]       each picture as OUTDIR/<name>.npy: 272 x 384 colour numbers"""
import os, sys, json, subprocess
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(HERE + '/../..'); sys.path.insert(0, ROOT + '/test')
import screens as S; from screens import *
S.PARTS = ['game']; OUT = sys.argv[1]; WHAT = sys.argv[2:] or ['game', 'rounds', 'more', 'films']; os.makedirs(OUT, exist_ok=True); silent()
f = WORK + '/kepek.json'; subprocess.check_call(['node', ROOT + '/test/screens.js', f, 'hu']); data = json.load(open(f)); X = data['texts']['hu']
def save(g, name): np.save(f'{OUT}/{name}.npy', g.pix.astype(np.uint8))
g = Game(B + 'zsirsarkany-web.d64'); g.until(lambda: g.ram[MENU['frame']] > 60 and g.ram[MENU['shown_view']] == g.ram[MENU['goal_view']], 2000); g.run_frames(30)
if 'game' in WHAT: save(g, 'nyelv')
m = g.ram; m[MENU['item']] = (list(m[MENU['item_language']:MENU['item_language'] + 83]).index(0) - int(m[MENU['first']])) & 255; g.run_frames(60)
look = Look(g, 'hu', X, data['centred']); look.shot = lambda page: save(g, page.replace(' ', '_').replace(',', '')) if 'game' in WHAT else None
to_menu(look)
def part(f):
    p = os.fork()
    if not p:
        try: f()
        except BaseException: import traceback; traceback.print_exc()
        os._exit(0)
    os.waitpid(p, 0)
def alive(): g.poke('safe', 0, 0); g.poke('hp', 40, 40); g.poke('heat', 0, 0)
def begin(stage, lap=0, colour=0, players=0, level=1, other=1):
    g.poke('set_stage', stage); g.poke('set_lap', lap); g.poke('set_players', players); g.poke('set_go_on', 0); g.poke('set_level', level); g.poke('set_colour', colour, other); g.tap(FIRE, 4)
    g.until(lambda: g.b('state') == 1 and not g.b('fade'), 900); g.run_frames(8)
def ride(frames, fire=8, joy=0):                            # it flies up and down and shoots
    for n in range(frames):
        alive(); y = g.b('ship_y'); up = getattr(g, 'up', True); g.up = up = (y > 70 if up else y > 200); g.L.joy_raw(2, (UP if up else DOWN) | (FIRE if n % 16 < fire else 0) | joy); g.run_frames(1)
        if g.b('state') != 1: break
    g.L.joy_raw(2, 0)
if 'game' in WHAT:
    part(lambda: menu(look)); part(lambda: settings(look))
    def rest(): whole(look); lost(look)
    part(rest)
    def f7(): g.key(F7); [(g.run_frames(50), save(g, f'toplista_f7_{i}')) for i in range(12)]
    part(f7)
    def grey(): g.poke('set_lap', 1); g.poke('set_stage', 1); g.run_frames(30); save(g, 'menu_2_kor'); g.key(SPACE); g.run_frames(120); save(g, 'beallitas_2_kor')
    part(grey)
if 'rounds' in WHAT:
    for stage in range(5):
        for lap in ((0, 1, 2) if stage else (0,)):
            def go():
                begin(stage, lap, colour=(stage * 2 + lap * 3) % 12, level=2)
                for i in range(14 if lap == 0 else 7): ride(170 if stage < 4 else 230); save(g, f'palya{stage + 1}_kor{lap + 1}_{i:02}')
            part(go)
    for c in range(12):                                     # all weapons
        def go():
            begin(1, 0, colour=c)
            ride(420); n = 0
            for i in range(6): ride(23, 16 if c != 8 else 8); save(g, f'fegyver{c:02}_{i}')
        part(go)
    def two():
        begin(1, 0, colour=0, players=1, other=1); g.L.joy_raw(1, FIRE)
        for i in range(6): ride(150); save(g, f'ketten_{i}')
    part(two)
    print('rounds done')
if 'more' in WHAT:                                              # the vortex, the crossing hole, the zone, falling in, turning round, the end of a round that was won
    def away():
        alive(); x, y = g.b('hole_x'), g.b('hole_high'); g.poke('ship_xh', 30 if x > 85 else 130); g.poke('ship_y', 80 if y > 130 else 200)
    def run(name, stage, lap, frames, step, each, **k):
        def go():
            begin(stage, lap, **k)
            for i in range(frames):
                each(); g.L.joy_raw(2, FIRE if i % 40 < 6 else 0); g.run_frames(1)
                if i % step == 0: save(g, f'{name}_{i:04}')
                if g.b('state') != 1 and g.b('state') != 3: break
        part(go)
    run('orveny1', 4, 0, 3000, 100, away, colour=0); run('orveny3', 4, 2, 3000, 150, away, colour=7); run('horizont', 3, 0, 4200, 150, away, colour=9); run('horizont3', 3, 2, 3600, 200, away, colour=6)
    def zone(name, stage, lap, colour):
        def go():
            begin(stage, lap, colour=colour); i = 0
            while g.b('state') == 1 and i < 9000 and not g.b('won'):
                alive(); g.poke('ship_xh', 40 if g.b('bar') < 38 else min(g.b('ship_xh'), 50)); g.L.joy_raw(2, FIRE if i % 40 < 6 else 0); g.run_frames(1); i += 1
                if g.b('bar') >= 38 and i % 60 == 0: save(g, f'{name}_{i:04}')
            for k in range(30): g.L.joy_raw(2, 0); g.run_frames(12); save(g, f'{name}_vege_{k:02}')
        part(go)
    zone('zona2', 1, 0, 0); zone('zona3', 2, 1, 7); zone('zona1', 0, 0, 0)
    def fall():
        whole(look); g.poke('ship_y', 141)
        for k in range(70): g.poke('safe', 0); g.poke('hp', 20); g.poke('ship_xh', min(g.b('ship_xh') + 2, g.b('hole_x'))) if g.b('flying') else None; g.run_frames(4); save(g, f'elnyel_{k:02}')
    part(fall)
    def turn():
        begin(0); ride(60)
        for r in range(2):
            g.L.set_key(1, 7, 1)
            for k in range(12): alive(); g.run_frames(2); save(g, f'fordul{r}_{k:02}')
            g.L.set_key(1, 7, 0); g.run_frames(50)
    part(turn)
if 'films' in WHAT:
    begin(0); g.run_frames(60)
    for lap in (1, 2, 3):
        def go():
            film_state(g, lap); k = 0
            while k < 6:
                head = bytes(g.ram[0x80d:0x81d]); n = 0
                while bytes(g.ram[0x80d:0x81d]) == head and n < 5000:
                    g.run_frames(20); n += 20
                    if n % 40 == 0: save(g, f'film{lap}{"abc"[k]}_{n:04}')
                if k > 4 or not g.entry(300) or bytes(g.ram[0x80d:0x810]) == RAW[14:17]: return
                k += 1
        part(go)
