#!/usr/bin/env python3
"""The high scores and their show (src/game/show.s) in the browser version's emulator core (webc64/test/native.py), where the disk
needs no time; test/background.py loads it from a true 1541.
    python3 test/table.py                 by itself, F7, after a game, many times in a row; then a new game must be as it should
    python3 test/table.py pictures DIR    the show in every language (LANGS="hu ja": only these): at two moments"""
import os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); sys.path[:0] = [ROOT + '/webc64/test', HERE]
from native import Core
AT = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(ROOT + '/build/game.lbl') if l.startswith('al ')}
SHIELD = min(int(l.split()[1], 16) for l in open(ROOT + '/build/game.lbl') if l.split()[2] == '.shield')           # (another label has that name, too)
file = lambda n: open(f'{ROOT}/build/{n}', 'rb').read(); raw = file('game-raw.prg'); hole = file('hole.prg')[2:]
def stars(raw, at):                                         # the places of the stars lie in their code (stars.s): the operands that it writes itself. (By chance they may be as in the file)
    c = raw[2 + at - 0x801:][:1400]; r = {c[i + 1] + 256 * c[i + 2] for i in range(1398) if c[i] in (0x8c, 0x8d)}; return {a for a in r if at <= a < at + 1400}
bad = 0; UP, DOWN, LEFT, RIGHT, FIRE = 1, 2, 4, 8, 16; F7, RETURN, SPACE, STOP = (0, 3), (0, 1), (7, 4), (7, 7)
def say(ok, text):
    global bad; bad += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)
class Game(Core):
    def b(self, n, i=0): return int(self.ram[AT[n] + i])
    def poke(self, n, *v): self.ram[AT[n]:AT[n] + len(v)] = v
    def tap(self, j, n=6): self.L.joy_raw(2, j); self.run_frames(n); self.L.joy_raw(2, 0); self.run_frames(8)
    def key(self, k, n=5): self.L.set_key(*k, 1); self.run_frames(n); self.L.set_key(*k, 0); self.run_frames(3)
    def until(self, f, limit=9000, each=lambda: None):
        n = 0
        while not f() and n < limit: each(); self.run_frames(1); n += 1
        return n
    def show(self): return self.ram[0xffff] == 0xc8
    def in_menu(self): return self.b('state') == 0 and self.b('idle') > 0 and not self.b('fade')
    def menu(self): self.until(lambda: self.b('state') == 4 and not self.b('fade') and self.frame > 60); self.run_frames(30); self.tap(FIRE); self.until(self.in_menu); self.run_frames(30)
    def code(self):                                         # what differs from the file; the player changes some of its own instructions, always the same
        return {a for lo, hi in ((AT['patterns'], AT['patterns'] + 0x200), (0x9b0, 0x1000), (0x2404, 0x4000), (0x8000, 0xc000)) for a in range(lo, hi) if self.ram[a] != raw[2 + a - 0x801]} | {
            r + i for n in ('BEHIND', 'BEHIND2', 'BEHIND3') for l, r, s in [[AT[f'__{n}_{k}__'] for k in ('LOAD', 'RUN', 'SIZE')]] for i in range(s) if self.ram[r + i] != raw[2 + l + i - 0x801]}
    def sets(self): return [bytes(self.ram[0x4000 + k * 0x800:0x4400 + k * 0x800]) for k in range(4)]
    def fly(self): self.poke('safe', 0x40, 0x40); self.poke('hp', 9, 9)
    def lose(self):                                         # every rock is where the dragon is, or it may survive after all; it may have picked up a shield, too
        self.poke('safe', 0, 0); self.poke('hp', 1, 1); self.ram[SHIELD:SHIELD + 2] = 0
        for i in range(30):
            if 0 < self.b('r_kind', i) < 4: self.ram[AT['r_cy'] + i] = self.b('ship_y'); self.ram[AT['r_xh'] + i] = min(self.b('ship_xh') + 8, 170)
PEBBLES = [int(re.search(rf'^{n} = (\d+)', open(ROOT + '/build/gfx.inc').read(), re.M)[1]) for n in ('CH_PEBBLE', 'CH_PEBBLE_END')]
def watch(g, frames, each=lambda: None):                    # the show for so long: frames, late pictures, sprites that found no room, was the dragon there?
    late, n = (g.b('lost'), g.b('dropped')), 0; dragon = False; pic = None; still = longest = 0
    while n < frames and g.show(): g.run_frames(1); each(); n += 1; now = g.pix.copy(); still = still + 1 if pic is not None and (now == pic).all() else 0; pic = now; longest = max(longest, still); dragon |= g.show() and g.b('dr_state') != 0; late = late if n != 1 else (g.b('lost'), g.b('dropped')); end = g.b('lost') if g.show() or n == 1 else end       # (the frame in which the menu takes over again may be late)
    if longest > 25: say(False, f'the show stands still for {longest} frames')
    return n, end - late[0] & 255, g.b('dropped') - late[1] & 255 if g.show() else 0, dragon
def round_of(g, stage):                                     # what a new game plays and shows
    g.poke('set_stage', stage); g.until(g.in_menu); g.tap(FIRE); g.until(lambda: g.b('state') == 1); g.until(lambda: g.b('music_bar') < 9); out = []
    for n in range(20): g.until(lambda: False, 30, g.fly); out.append((g.b('music_bar'), g.b('music_section'), g.b('music_tick')))
    return out
def end(g, points):                                         # (while the KERNAL loads something, the zero page is its own: all is 0.) The round is lost; answers the question with no; to the table of the round
    g.poke('score', *points); g.until(lambda: not g.b('flying') and g.b('state') in (1, 3), 9000, g.lose); g.until(lambda: g.b('state') == 3 and g.b('scene') == 1); g.run_frames(80); g.key((4, 7)); g.until(lambda: g.b('scene') == 2, 2000); g.run_frames(200)
def main():
    ref = Game(ROOT + '/build/zsirsarkany-web.d64'); ref.menu(); before = ref.code(); tunes = [round_of(ref, 0)]
    ref.until(lambda: ref.b('hole_shown') < 3, 6000, ref.fly); end(ref, (0, 0, 0)); own = ref.code() - before | stars(raw, AT['stars_update']) | set(range(AT['tally_add'], AT['tally_add'] + 24)) | {AT['glint_now'], AT['stone_step'] + 1, raw.index(b'\xa0\x00\x60', AT['add_score'] - 0x7ff) + 0x800}   # the game writes into some of its own instructions
    g = Game(ROOT + '/build/zsirsarkany-web.d64'); g.menu(); b = g.b; code, sets = g.code(), g.sets(); same = [i for i in range(0x400) if len({x[i] for x in sets}) == 1 and not PEBBLES[0] * 8 <= i < PEBBLES[1] * 8]       # (the game draws the pebbles anew all the time)
    def whole(when):
        g.until(g.in_menu); d = sorted(g.code() - code - own); t = g.sets(); e = [i for i in same if len({x[i] for x in t}) != 1 or t[0][i] != sets[0][i]] if b('disk_have') == 0 else [i for i in same if t[0][i] != sets[0][i]]
        say(not d and not e, f'{when}: the program and the characters are as before {[hex(x) for x in d[:6]]} {[hex(x) for x in e[:6]]}')
    # by itself
    n = g.until(g.show, 1500); n, late, lost, dragon = watch(g, 1000); say(700 < n < 800 and not dragon and not late and not lost, f'by itself: {n / 50.12:.1f} s, no dragon, {late} late, {lost} sprites without a place'); g.until(lambda: b('state') != 6); say(b('state') == 0, 'then the menu'); whole('after it')
    n = g.until(lambda: b('state') == 4, 1500); say(b('state') == 4, 'then the picture'); g.until(lambda: b('state') == 0, 2000); n = g.until(g.show, 1500); say(g.show(), 'then the show again'); g.run_frames(100); g.key(F7); g.run_frames(8); say(not g.show(), 'F7 while it is there by itself: the menu'); whole('after that'); g.run_frames(100); say(b('state') == 0, 'and only there')
    # F7
    g.key(F7); g.until(g.show, 300); n, late, lost, dragon = watch(g, 3000); say(n == 3000 and dragon and late < 3 and not lost, f'F7: it stays, with the dragon, {late} late, {lost} without a place')
    for name, leave in (('F7', lambda: g.key(F7)), ('space', lambda: g.key(SPACE)), ('return', lambda: g.key(RETURN)), ('RUN/STOP', lambda: g.key(STOP)), ('fire', lambda: g.tap(FIRE))):
        if not g.show(): g.until(g.in_menu); g.key(F7); g.until(g.show, 300); g.run_frames(60)
        leave(); g.run_frames(4); say(not g.show(), 'left with ' + name); g.until(g.in_menu, 300); g.run_frames(20); say(b('state') == 0, 'to the menu, and only there')
    for way in (UP, DOWN, LEFT, RIGHT): g.until(g.in_menu); g.key(F7); g.until(g.show, 300); g.run_frames(60); g.tap(way); say(g.show(), f'joystick {way}: it stays'); g.tap(FIRE)
    g.until(g.in_menu); g.run_frames(300); say(b('state') == 0 and b('idle') + 256 * b('idle', 1) > 290, 'the menu begins with its full time'); n = g.until(lambda: b('state') == 4, 1500); say(400 < n and b('state') == 4, 'who has just seen the table gets the picture next'); g.until(g.in_menu, 2000)
    whole('after F7')
    # many times, at many moments of a picture
    wrong = 0
    for k in range(int(os.environ.get('TIMES', 80))):
        g.until(g.in_menu); g.run_frames(k % 7); g.L.set_key(*F7, 1)
        for _ in range(k * 977 % 6000): g.L.step()
        while g.L.line() != 288: g.L.step()
        g.run_frames(3); g.L.set_key(*F7, 0); g.until(g.show, 300); t = b('burn_line'), g.pix.copy(); g.run_frames(60 + k); w = not g.show() or not (g.pix != 0).sum() > 2000 or (g.pix == t[1]).all(); wrong += bool(w); g.tap(FIRE)
    say(not wrong, f'{k + 1} times in a row, {wrong} wrong'); whole('after them')
    # after a game: a name, then the show; twice
    flown = 0
    for turn, points, line in ((1, (0x50, 0x40, 0x09), 1), (2, (0x50, 0x55, 0x05), 4)):
        tune = round_of(g, 0); say(all(x[1] == y[1] and abs((x[0] * 32 + x[2]) - (y[0] * 32 + y[2])) < 2 for x, y in zip(tune, tunes[0])), f'game {turn}: the music goes as in a first game'); say(bytes(g.ram[0xe002:0xe000 + len(hole)]) == hole[2:], 'the hole is in memory'); d = sorted(g.code() - code - own); say(not d, f'the program is whole {[hex(x) for x in d[:6]]}')
        n = g.until(lambda: b('hole_shown') < 3 or b('state') != 1, 6000, g.fly); say(b('hole_shown') < 4, f"and it is on the screen: size {b('hole_shown')} in bar {b('music_bar')}"); end(g, points)
        g.until(lambda: b('state') == 6, 600, lambda: g.frame % 30 or (g.tap(FIRE, 4) if turn == 1 else g.key(RETURN, 20))); g.run_frames(30); say(b('naming') == 1, 'a name is asked for')
        for k in ((1, 2), (3, 4)): g.key(k)
        g.key(RETURN); say([b('table', b('last_entry') + i) for i in range(2)] == [65, 66] and b('last_entry') == 9 * line, f'typed: line {line + 1}'); g.until(g.show, 300); away = [0]
        def flies(): away[0] |= b('nm_state')
        n, late, lost, dragon = watch(g, 3000, flies); say(1900 < n < 2100 and dragon and not late and not lost, f'the show: {n / 50.12:.0f} s, with the dragon, {late} late, {lost} without a place'); whole('after it'); flown |= away[0]
    say(flown, 'the new name has flown away and come back in one of them (the rocks decide)')
    n = g.until(g.show, 4000); away[0] = 0; watch(g, 1000, flies); say(away[0], 'by itself: the last name flies')
def pictures(out):
    from languages import Game as Raw; import languages; from PIL import Image
    os.makedirs(out, exist_ok=True); langs = os.environ.get('LANGS', '').split() or re.search(r'^LANGS = (.*)', open(f'{ROOT}/Makefile').read(), re.M)[1].split(); all_ = []
    for l in langs:
        g = Raw(l); g.L.set_key(*F7, 1); g.run_frames(5); g.L.set_key(*F7, 0); g.run_frames(30)
        for n, a in (('top1', 0xe000), ('top2', 0x4f00)): d = file(n + '.prg')[2:]; g.ram[a:a + len(d)] = list(d)
        g.poke('table_mode', 0); g.poke('disk_have', 2); g.poke('table_half', 1); g.until(lambda: g.ram[0xffff] == 0xc8, 100); g.pics = []; g.run_frames(150); g.shot(); g.run_frames(85); g.shot(); all_.append(g.pics); print(l, end=' ', flush=True)
    for k in range(0, len(all_), 24):
        part = [p for t in all_[k:k + 24] for p in t]; w, h = part[0].size; sheet = Image.new('RGB', (w * 6, h * -(-len(part) // 6)))
        for i, p in enumerate(part): sheet.paste(p, (i % 6 * w, i // 6 * h))
        sheet.save(f'{out}/table-{k // 24 + 1}.png')
if __name__ == '__main__':
    if sys.argv[1:2] == ['pictures']: pictures(sys.argv[2])
    else: main(); print('table:', bad, 'wrong'); sys.exit(bad > 0)
