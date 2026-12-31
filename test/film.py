#!/usr/bin/env python3
"""The film behind a lap (docs/BEFEJEZES.md): the last round of a lap is won (its end is poked), the button starts the film, and the next round has to be as
it would have been without one.
    python3 test/film.py disk [full] [mt]  true 1541, fast loader: skipped with fire, or "full": to its end; a language, like "de" or "fi": in that one (not on side 1: as if it had been saved there)
        twice                              and once more behind the second lap (also with cart)
    python3 test/film.py gone              the disk is taken out before the film is loaded: the next round comes without it, and waits for the disk
    python3 test/film.py cart [full]       the cartridge
    python3 test/film.py browser           the browser version's emulator core, where LOAD takes no time
Another word: "lap2", "lap3": the film behind that lap (default: the first). After the third the game is won: a name in the high scores, then
the menu; "low": with too few points for that; "easy", "normal", "hard": with that level (another dragon), not with the player's own settings.
DISK=file: another disk. Pictures: /tmp/film-*.png"""
import json, os, re, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); B = ROOT + '/build/'
sys.path[:0] = [HERE + '/drive', HERE]
TWICE = 'twice' in sys.argv; WHAT = (sys.argv[1:] or ['disk'])[0]; FULL = 'full' in sys.argv; ALL, QUICK = (re.search(r'^%s = (.*)' % n, open(ROOT + '/Makefile').read(), re.M)[1].split() for n in ('LANGS', 'ON_SIDE_1')); LANG = next((a for a in sys.argv[1:] if a in ALL), 'hu'); LOW = 'low' in sys.argv; LAP = 3 if 'lap3' in sys.argv else 2 if 'lap2' in sys.argv else 1; bad = 0
STATE = 1 if LAP < 3 else 0 if LOW else 6     # after the film: the next round, the menu, the table
def say(ok, text):
    global bad; bad += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)
labels = lambda n: {l.split()[2][1:]: int(l.split()[1], 16) for l in open(B + n) if l.startswith('al ')}
CART = WHAT == 'cart'; G = labels('game-cart.lbl' if CART else 'game.lbl'); K = labels('film-cart.lbl' if CART else 'film.lbl'); RAW = open(B + ('game-cart-raw.prg' if CART else 'game-raw.prg'), 'rb').read()
OWN = {int(l.split()[1], 16) + 1 for l in open(B + ('game-cart.lbl' if CART else 'game.lbl')) if l.split()[2] in ('.keep_x', '.keep_y')}    # (more than one place has these names)
from table import stars; OWN |= stars(RAW, G['stars_update']) | set(range(G['copy_dragon'], G['copy_dragon_end']))     # and the places of the stars, and of the dragons (test/shapes.py looks at what comes out)
VORTEX, HOLD = 4, {'score': b'\x50\x34\x12', 'bombs': b'\2\1', 'last_name': b'ABCDE\0', 'custom': bytes([1, 3] * 6), 'unsaved': b'\1', 'saved_place': b'\xd0'}
SETTINGS = b'\1\3\6\3\1'                       # two players, their colours, level, what comes after a fall
for i, n in enumerate(('easy', 'normal', 'hard')): SETTINGS = SETTINGS[:3] + bytes([i]) + SETTINGS[4:] if n in sys.argv else SETTINGS
if LOW: HOLD['score'] = b'\x50\x34\x00'
PEBBLES = [int(re.search(rf'^{n} = (\d+)', open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'build', 'gfx.inc')).read(), re.M)[1]) for n in ('CH_PEBBLE', 'CH_PEBBLE_END')]
KEEP = ('score', 'bombs', 'last_name', 'custom', 'unsaved', 'saved_place')
if 'cart' in sys.argv: KEEP = KEEP[:-1]     # (there the settings are kept another way)

class Machine:                                  # what the two emulators have in common
    def peek(self, n, k=1): return self.mem(G[n] if isinstance(n, str) else n, k)
    def b(self, n): return self.peek(n)[0]
    def until(self, cond, limit, each=lambda: None):
        n = 0
        while not cond() and n < limit: each(); self.run(1); n += 1
        return n
    def press(self, n=4): self.fire(1); self.run(n); self.fire(0)
    def fly(self): self.poke('safe', b'\x40\x40'); self.poke('hp', b'\x28\x28')
    def program(self):                          # places where the program is not as in the file: the game writes into some of its own instructions
        out = set()
        for lo, hi in ((0x9b0, 0x1000), (0x1100, 0x4000), (0x8000, 0xc000)): m = self.mem(lo, hi - lo); out |= {lo + i for i in range(hi - lo) if m[i] != RAW[2 + lo - 0x801 + i]}
        for n in ('BEHIND', 'BEHIND2', 'BEHIND3', 'LATE', 'LATE2', 'EXTRA'):
            l, r = G[f'__{n}_LOAD__'], G[f'__{n}_RUN__']; s = {'LATE': 0x480, 'LATE2': 0x540, 'EXTRA': 0x310}.get(n) or G[f'__{n}_SIZE__']; m = self.mem(r, s); out |= {r + i for i in range(s) if m[i] != RAW[2 + l - 0x801 + i]}
        return out
    def fixed(self): return [self.mem(0x4000 + k * 0x800, 0x400) for k in range(4)], self.mem(0x4000 + 109 * 8, 152), self.mem(G['texts'], 0x3fc), self.mem(G['name_text'], 48)

class VICE(Machine):
    def __init__(self): self.v = None
    def mem(self, a, n=1): return self.v.mem(a, n, 'ram')
    def poke(self, n, d): self.v.poke(G[n] if isinstance(n, str) else n, d)
    def run(self, n): self.v.run_frames(n)
    def fire(self, on): self.v.joy(16 if on else 0)
    def shot(self, n): self.v.screenshot(f'/tmp/film-{WHAT}-{n}.png')
    def time(self): return self.v.clock() / 985248
    def pc_at(self, a): self.v.run_until(a)
    def io(self, a): return self.v.byte(a, 'io')

if WHAT in ('disk', 'gone'):
    import drive
    from drive import Load
    drive.BUILD = B[:-1]; drive.DISK = os.environ.get('DISK') or B + 'zsirsarkany.d64'
    import robot
    if LANG not in QUICK:
        chain = drive.files(drive.DISK)['LANGUAGE-LAST'][0]; d = bytearray(open(drive.DISK, 'rb').read()); new = open(B + 'language-%s.prg' % LANG, 'rb').read()
        for i, (t, s) in enumerate(chain): part = new[i * 254:i * 254 + 254]; o = drive.AT(t, s) + 2; d[o:o + len(part)] = part
        drive.DISK = drive.WORK + '/film.d64'; open(drive.DISK, 'wb').write(d); drive.LANGS = QUICK + [LANG]
    m = VICE(); l = Load(disk=drive.DISK, wait=170, line=drive.LANGS.index(LANG), extra=('-controlport1device', '0')); m.v = v = l.v; l.choose(); print('      loaded in %.1f s' % l.finish(25)); v.labels = G; v.frame = 0; robot.start(v, 1, False)
elif CART:
    sys.argv = ['cart.py', 'nothing']; src = open(HERE + '/cart.py').read(); src = src[:src.index('def play():')]; exec(src.replace('__file__', repr(HERE + '/cart.py')))
    import robot
    bad = 0; m = VICE(); m.v = v = start(); choose(v); to_menu(v)
else:
    sys.path.insert(0, ROOT + '/webc64/test')
    from native import Core
    class Browser(Machine):
        def __init__(self): self.g = Core(os.environ.get('DISK') or B + 'zsirsarkany-web.d64'); self.n = 0
        def mem(self, a, n=1): return bytes(self.g.ram[a:a + n])
        def poke(self, n, d): a = G[n] if isinstance(n, str) else n; self.g.ram[a:a + len(d)] = list(d)
        def run(self, n): self.g.run_frames(n); self.n += n
        def fire(self, on): self.g.L.joy_raw(2, 16 if on else 0)
        def shot(self, n): pass
        def time(self): return self.n / 50.12
    m = Browser(); idle = lambda s: m.b('state') == s and not m.b('fade'); M = labels('globe.lbl'); m.until(lambda: m.mem(M['frame'])[0] > 60, 2000); m.g.ram[M['item_language']:M['item_language'] + 83] = [ALL.index(LANG)] * 83; m.press(6); m.until(lambda: idle(4) and m.n > 60, 4000); m.run(30); m.press(6); m.until(lambda: idle(0) and m.b('idle'), 2000); m.run(30)

# ---- the last round of the first lap begins ----
m.poke('set_players', SETTINGS + bytes([VORTEX])); m.poke('set_go_on', b'\1'); m.press(); m.until(lambda: m.b('state') == 1 and m.b('music_bar') < 9, 1500)
for n in KEEP: m.poke(n, HOLD[n])
m.run(5); m.until(lambda: m.b('disk_have') == 4 if not CART else True, 1500, m.fly); m.run(60); own, letters = m.program() | set(range(G['tally_add'], G['tally_add'] + 24)) | OWN, m.fixed(); m.fly()
table = m.peek('table', 45); m.poke('hp', b'\x17\x09')
for n in ('scene', 'dim_row', 'dim_step', 'calm_time', 'no_fire', 'won'): m.poke(n, b'\0')
m.poke('lap', bytes([LAP - 1])); m.poke('round', bytes([LAP * 5 - 1])); m.poke('lap_rocks', b'\x34\1\7\x21\0'); m.poke('score', HOLD['score']); m.poke('bombs', HOLD['bombs']); m.poke('saved_count', b'\2'); m.poke('scene_next', b'\2'); m.poke('ship_mode', b'\6\6'); m.poke('state', b'\3')
m.until(lambda: m.b('scene') == 2, 900); t = m.time(); lost = m.b('lost')
if CART: m.run(200)
else: n = m.until(lambda: m.b('disk_have') == 6, 900); say(m.b('disk_have') == 6, 'the loader came behind the table: %.1f s, late frames %d' % (n / 50.12, m.b('lost') - lost & 255)); m.run(max(0, 140 - n))
m.shot('table'); score, hp = m.peek('score', 3), m.peek('hp', 2)
if WHAT == 'gone':                              # the drive finds no sync mark any more (src/drive1541.s: "bit HEAD" in "sync")
    a = labels('loader.lbl')['sync'] + 5; assert drive.drive_mem(v, a, 3) == b'\x2c\x00\x1c'; [drive.drive_poke(v, a + i, x) for i, x in enumerate(b'\xa9\x80\xea')]
m.press(); t = m.time()

# ---- the film ----
if WHAT == 'gone':
    m.run(100); m.shot('loading'); n = m.until(lambda: m.b('state') == 7 and m.b('disk_missing'), 3000); say(n < 3000, 'no film: the next round after %.1f s; it waits for the disk, because of the hole (test/nodisk.py)' % (m.time() - t)); m.run(30); m.shot('again')
    say(m.b('round') == 6 and m.peek('score', 3)[1:] == score[1:] and m.program() <= own, 'round 2, stage 2, the score; %d places of the program are different %s' % (len(m.program() - own), [hex(x) for x in m.program() - own][:4])); m.v.close(); print(bad, 'wrong'); sys.exit(bad > 0)
film = lambda: m.mem(0x80d, 3) != RAW[2 + 12:2 + 15]
if WHAT == 'browser': n = m.until(lambda: m.mem(K['entry'], 2) == b'\x0d\x08', 1500)
else: v.run_until(0x80d); v._advance_to(100, 200); v._advance_to(288, 311); m.shot('begins')
say(film(), 'the film begins %.1f s after the button' % (m.time() - t))
where, folder = re.search(r'^build/end%d\.prg:.*\n.* text=(\w+),(\S+)' % LAP, open(ROOT + '/Makefile').read(), re.M).groups(); want = bytes(json.loads(subprocess.check_output(['node', '-p', 'JSON.stringify(require("./tools/filmtext.js").block("%s", "%s"))' % (folder, LANG)], cwd=ROOT)))
levels = lambda: m.mem(G['inst_wave'], 165) + m.mem(G['drum_least'], 1); place = lambda b, at: b[G['inst_wave'] - at:][:165] + b[G['drum_least'] - at:][:1]; FILMS, GAMES = place(open(B + 'film-music.prg', 'rb').read(), 0x1000), place(RAW, 0x7ff)
say(levels() == FILMS, 'the music has the levels it was composed with: %d bytes are not as in the game' % sum(a != b for a, b in zip(FILMS, GAMES))); tune = []
def home():                                     # on the way back: when does the menu's tune begin, and has the game brought its own levels before?
    if not tune and m.mem(K['homeward'], 1) == b'\1' and m.mem(K['tune_on'], 1) == b'\1' and m.mem(0xe000, 1) == b'\x4c' and not back(): tune.append((m.time() - t, levels() == GAMES))
say(m.mem(int(where, 16), len(want)) == want, 'its texts: %s, %d bytes' % (LANG, len(want))); info = m.mem(0x1e0, 14)
number = ALL.index(LANG)
say(info[:12] == bytes([LAP, 2, 7, 8]) + score + b'\x34\1\7\x21\0' and info[12] == number and info[13] == 0, 'what it knows: ' + info.hex())
bundle = m.mem(0x1b0, 0x3d), m.mem(0x200, 0x600); back = lambda: m.mem(0xfffe, 2) == G['irq'].to_bytes(2, 'little') and m.b('state') == STATE and m.mem(0x80d, 3) == RAW[14:17]
if FULL: m.run({1: 2400, 2: 1000, 3: 700}[LAP]); m.shot('film')
else:
    m.run(30); m.press(8); m.run(5); say(m.mem(0x1ed, 1) == b'\0' and film(), 'fire at once does nothing'); m.run(60); m.shot('film'); m.press(6)
t = m.time()
over = lambda: 0x160 <= v.pc < 0x300 or back()                    # (the cartridge's reader is so quick that one look in each frame may miss it)
part = 1; HAND = open(ROOT + '/endings/arrive/gen/handover.bin', 'rb').read(); handed = lambda: say(m.mem(0xd000, len(HAND)) == HAND, '      what the arrival has left for it is there: %d bytes' % len(HAND))
while WHAT != 'browser':
    n = m.until(over, 6000); say(n < 6000, 'the film is over %.1f s later' % (m.time() - t)); t = m.time(); more = 0 if back() else m.mem(0x1ed, 1)[0]
    if more < 50: break                    # (0, 1; or the digit of the film that follows)
    tick, still, most, seen = None, 0, 0, 0                # ("entry" still has its value from the last film)
    while not seen or m.mem(K['entry'], 2) != b'\x0d\x08':
        if not seen and m.mem(0x1ed, 1) == b'\2': seen = 1; m.v.poke(K['entry'], b'\0\0')
        m.run(1); q = m.peek('music_tick'); still = still + 1 if q == tick else 0; tick = q; most = max(most, still)
        if m.time() - t > 60: break
    m.run(2); say(levels() == FILMS, 'this film has them, too'); print('      the music stood still for %.1f s' % (most / 50.12)); say(film() and m.mem(0x1ed, 1) == b'\2', 'END%c follows after %.1f s' % (more, m.time() - t)); more == 52 and handed(); part += 1; m.run(600); m.shot('part%d' % part); t = m.time() - 600 / 50.12
if WHAT == 'browser' and FULL:
    for more in (b'4', b'3')[:2 * (LAP == 3)]: n = m.until(lambda: m.mem(0x1ed, 1) == more, 6000); m.until(lambda: m.mem(0x1ed, 1)[0] in (2, 3), 1500); n = m.until(lambda: m.mem(K['entry'], 2) == b'\x0d\x08', 1500); say(n < 1500, 'END%s follows' % more.decode()); more == b'4' and handed(); part += 1
if not CART:
    if WHAT == 'browser': m.until(lambda: m.mem(0x1ed, 1) == (b'\0' if FULL else b'\1') and m.mem(0xe000, 1) == b'\x4c', 4000)
    skip = m.mem(0x1ed, 1)[0]; say(skip == (not FULL), 'film_skip = %d' % skip); now = m.mem(0x1b0, 0x3d), m.mem(0x300, 0x500); d = [hex(a + i) for a, x, y in ((0x1b0, now[0], bundle[0]), (0x300, now[1], bundle[1][0x100:])) for i in range(len(x)) if x[i] != y[i]]; say(not d, 'the game\'s bundle: %d bytes are different %s' % (len(d), d[:9]))
if LAP == 3:                                    # the game is won
    n = m.until(back, 2500, home); m.run(1); WHAT == 'disk' and say(tune and tune[0][1], 'on the way back the tune begins with the game\'s levels, after %.1f s' % (tune or [(-1,)])[0][0]); say(levels() == GAMES, 'the game\'s levels are back'); say(n < 2500, ('the menu' if LOW else 'a name for the high scores') + ' %.1f s after the film' % (m.time() - t)); m.run(60); m.shot('won')
    if not LOW:
        say(m.b('naming') == 1 and m.peek('table', 9) == HOLD['last_name'] + score, 'the first line of the table: %s' % m.peek('table', 9).hex()); m.press(); n = m.until(lambda: m.b('naming') == 0, 50)
        if WHAT == 'disk': n = m.until(lambda: m.mem(0xffff, 1) == b'\xc8', 1500); say(n < 1500, 'the show, %.1f s later' % (n / 50.12)); m.run(100); m.shot('show')
        m.until(lambda: m.b('state') == 0 and m.b('idle') and not m.b('fade'), 200, lambda: (m.press(), m.run(40)) if m.b('state') else None)     # (where LOAD takes no time the show comes now, behind the table)
    n = m.until(lambda: m.b('state') == 0 and m.b('idle') and not m.b('fade'), 600); m.run(80); m.shot('menu'); say(n < 600, 'the menu'); say((m.b('set_stage'), m.b('set_lap')) == (0, 0) and m.peek('set_players', 5) == SETTINGS, 'it begins with the first stage; settings as before')
    own |= set(range(G['cart_record'], G['save_game'])) if CART else set(); wrong = sorted(m.program() - own - {G['stone_step'] + 1, G['glint_now']}); say(not wrong, 'the program: %d places are different %s' % (len(wrong), [hex(x) for x in wrong[:6]])); now = m.fixed(); say(now[1:] == letters[1:], 'letters and texts of the language')
    m.press(); n = m.until(lambda: m.b('state') == 1 and m.b('music_bar') < 9, 300); m.run(30); say((m.b('round'), m.b('lap'), m.b('stage')) == (0, 0, 0) and m.peek('score', 3)[1:] == b'\0\0', 'a new game'); m.shot('new'); print(bad, 'wrong'); sys.exit(bad > 0)
n = m.until(back, 2500, home); m.run(1); WHAT == 'disk' and say(tune and tune[0][1], 'on the way back the tune begins with the game\'s levels, after %.1f s' % (tune or [(-1,)])[0][0]); say(levels() == GAMES, 'the game\'s levels are back'); say(n < 2500, 'the next round %.1f s after the film' % (m.time() - t)); m.until(lambda: m.b('lap') == LAP and m.b('ready_bar') < 60 and not m.b('fade'), 100); m.run(15); lost = m.b('lost')

# ---- the next round ----
say((m.b('round'), m.b('stage'), m.b('lap')) == (LAP * 5 + 1, 1, LAP), 'round %d: lap %d, stage %d' % (m.b('round'), m.b('lap'), m.b('stage')))
say(m.peek('score', 3)[1:] == score[1:] and all(m.peek(k, len(HOLD[k])) == HOLD[k] for k in KEEP[2:]), 'score %s, name, own settings, unsaved, place' % m.peek('score', 3)[::-1].hex())
say(m.b('bombs') == 2 and m.peek('hp', 2) == bytes(min(40, x + 20) for x in hp), 'bombs %s (the test\'s joystick 1 looks like the second dragon\'s key), grease %s' % (list(m.peek('bombs', 2)), list(m.peek('hp', 2))))
say(m.peek('set_players', 5) == SETTINGS and m.b('set_go_on') == 1 and m.b('players') == 2, 'settings'); say(m.peek('table', 45) == table, 'the table'); say(m.peek('lap_rocks', 5) == bytes(5), 'the counters of the lap begin again')
if WHAT == 'disk': say(m.b('disk_alive') == 1, 'our program is still in the drive')
m.run(40); m.shot('again'); d = m.until(lambda: m.b('disk_have') == 1 if not CART else True, 1500, m.fly); hole = open(B + ('cart-hole.bin' if CART else 'hole.bin'), 'rb').read(); say(m.mem(0xe002, len(hole) - 2) == hole[2:], 'the hole is there after %.1f s' % (d / 50.12)); m.run(60)
wrong = sorted(m.program() - own - {G['stone_step'] + 1, G['glint_now']}); say(not wrong, 'the program: %d places are different %s' % (len(wrong), [hex(x) for x in wrong[:6]]))
now = m.fixed(); say(now[1:] == letters[1:], 'letters and texts of the language'); d = [i for k in range(4) for i in range(0x400) if now[0][k][i] != letters[0][k][i] and not PEBBLES[0] * 8 <= i < PEBBLES[1] * 8]     # (the game draws the pebbles anew all the time); say(not d, 'four character sets: %d bytes are different' % len(d))
if WHAT != 'browser':
    pilot = robot.Robot(v); v.keep_port1 = True
    def play(): pilot.play(1); m.poke('safe', b'\x40\x40'); m.v.frame += 0
    b0 = m.b('music_bar'); n = 0
    while m.b('music_bar') < robot.HOLE + 8 and m.b('state') == 1 and n < 5000: play(); n += 1
    v.keep_port1 = False; v.joy(0, 1); v.joy(0, 2)
    m.shot('hole'); say(m.b('state') == 1 and m.b('hole_shown') < 4, 'played to bar %d, state %d, the hole is on the screen: size %d, late frames %d' % (m.b('music_bar'), m.b('state'), m.b('hole_shown'), m.b('lost') - lost & 255)); 
    if TWICE:                     # the second lap ends: the same again (without a film of its own the first one comes)
        if not CART: v.run_until(v.sym('play_frame')); m.poke('disk_want', b'\4'); m.until(lambda: m.b('disk_have') == 4 and not m.b('disk_state'), 900, m.fly)          # (its program, which the end of the last stage needs, and it says where the film loader is)
        m.fly(); m.poke('round', b'\x09'); m.poke('stage', b'\4'); m.poke('lap', b'\1')
        for n in ('scene', 'dim_row', 'dim_step', 'calm_time', 'no_fire', 'won'): m.poke(n, b'\0')
        m.poke('saved_count', b'\2'); m.poke('scene_next', b'\2'); m.poke('ship_mode', b'\6\6'); m.poke('state', b'\3'); m.until(lambda: m.b('scene') == 2, 900); m.until(lambda: CART or m.b('disk_have') == 6, 900); m.run(200)
        m.press(); v.run_until(0x80d); v._advance_to(100, 200); v._advance_to(288, 311); say(m.mem(0x1e0, 1) == b'\2' and film(), 'the second lap: a film again'); m.run(120); m.press(6); n = m.until(back, 2500); m.until(lambda: m.b('lap') == 2, 100); m.run(40); m.shot('third'); say((m.b('round'), m.b('stage'), m.b('lap')) == (11, 1, 2), 'and round %d, lap %d' % (m.b('round'), m.b('lap')))
    m.v.close()
else:
    m.until(lambda: m.b('hole_shown') < 3, 5000, m.fly); say(m.b('hole_shown') < 3, 'played on, the hole is on the screen in bar %d' % m.b('music_bar'))
print(bad, 'wrong'); sys.exit(bad > 0)
