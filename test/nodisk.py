#!/usr/bin/env python3
"""The disk is taken out while the game goes on, and put back: in VICE with a true 1541 (test/drive). The drive is left alone, reset or switched off meanwhile.
    python3 test/nodisk.py [hole | due | zone | vortex | film | menu | save | other | moments | slow] [plain | reset | off]       default: all of them, all three ways
hole: before a round begins; due: just after that, so the hole does not come; zone, vortex, film: before that file is wanted; menu: the show, twice;
save: a new high score while there is no disk; other: another disk is put in: nothing may be loaded from it or written to it.
slow: a drive that does not run our program, and the game alone, without a loader or a disk: that one must not wait.
moments: out for a second or for eight, another disk, or a reset, just while something is loaded or written; then a round with its hole and a new score ("at=save 5": only that).
PICTURES=DIR: photographs of what the player sees"""
import os, shutil, socket, sys, threading, time
HERE = os.path.dirname(os.path.abspath(__file__)); BUILD = os.path.join(os.path.dirname(HERE), 'build'); sys.path[:0] = [HERE + '/drive', HERE]
import drive
drive.BUILD = BUILD; drive.DISK = BUILD + '/zsirsarkany.d64'
from drive import *
import robot
PARTS = ('hole', 'due', 'zone', 'vortex', 'film', 'menu', 'save', 'other', 'moments', 'slow'); WAYS = ('plain', 'reset', 'off'); bad = 0; L = load_labels(BUILD + '/game.lbl'); F = files(drive.DISK); LOST = 0x80
L_A = int(__import__('re').search(r'^CH_0 = (\d+)', open(BUILD + '/gfx.inc').read(), 8)[1]) - 26
def say(ok, text):
    global bad; bad += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)
class Monitor:                                  # VICE's text monitor: it can change the disk and reset the drive
    def __init__(self, port): self.port, self.s = port, None
    def listen(self):                           # it tells everything that the other monitor does, and stands still when nobody listens
        while True:
            try:
                if not self.s.recv(65536): return
            except socket.timeout: pass
            except OSError: return
    def do(self, *lines):
        if not self.s: self.s = socket.create_connection(('127.0.0.1', self.port), 5); self.s.settimeout(2); threading.Thread(target=self.listen, daemon=True).start()
        for l in lines: self.s.sendall((l + '\n').encode()); time.sleep(.5)
        self.s.sendall(b'x\n'); time.sleep(.2)
class Machine:
    def __init__(self, disk=None, seconds=20, **kw):
        with socket.socket() as s: s.bind(('127.0.0.1', 0)); port = s.getsockname()[1]
        self.disk = disk or WORK + '/nodisk.d64'; disk or shutil.copy(drive.DISK, self.disk)
        self.l = l = Load(disk=self.disk, rw=True, wait=170, extra=('-remotemonitor', '-remotemonitoraddress', 'ip4://127.0.0.1:%d' % port), **kw); self.v = v = l.v; v.timeout = 60; self.m = Monitor(port); l.choose(); assert l.finish(seconds); v.labels = L; v.frame = 0; self.b = v.byte; self.pilot = robot.Robot(v)
    def close(self): self.m.s and self.m.s.close(); self.l.close()
    def until(self, f, limit, each=lambda: None):
        n = 0
        while not f() and n < limit: each(); self.v.run_frames(1); n += 1
        return n
    def shot(self, n):
        d = os.environ.get('PICTURES')
        if d: os.makedirs(d, exist_ok=True); self.v.screenshot(f'{d}/{n}.png')
    def fire(self, n=5): self.v.joy(16); self.v.run_frames(n); self.v.joy(0); self.v.run_frames(3)
    def onward(self, limit=1500):               # from the table of the round
        k = [0]
        def press(): k[0] += 1; self.v.joy(16 if k[0] % 40 < 4 else 0)
        self.until(lambda: self.b('state') in (1, 7), limit, press); self.v.joy(0)
    def menu(self): return self.b('state') == 0 and self.b('idle') and not self.b('fade') and not self.b('closed')
    def to_menu(self): self.v.joy(0, 1); self.v.joy(0, 2); self.until(lambda: self.b('state') == 4 and not self.b('fade'), 2000); self.v.run_frames(30); self.fire(); self.until(self.menu, 500); self.v.run_frames(20)
    def play(self): self.pilot.play(1); self.v.poke('safe', b'\x40\x40'); self.v.poke('hp', b'\x28\x28'); self.b('music_bar') > 40 and self.v.poke('ship_xh', bytes([min(self.b('ship_xh'), 60)]))
    def begin(self, stage, lap=0): self.v.poke('set_stage', bytes([stage])); self.v.poke('set_lap', bytes([lap])); self.fire(); self.until(lambda: self.b('state') in (1, 7), 60)
    def out(self, way):                         # the disk out, and what happens to the drive
        self.m.do('detach 8')
        if way == 'reset': self.v.run_frames(100); self.m.do('reset 8')
        if way == 'off': drive_type(self.v, 0); self.v.run_frames(100)
    def back(self, way, disk=None):
        if way == 'off': drive_type(self.v, 1541); self.v.run_frames(50)
        self.m.do('attach "%s" 8' % (disk or self.disk))
    def win(self, lap=1, stage=4):              # as test/film.py does it: the round is over, everybody has survived
        v = self.v; v.joy(0, 1); v.joy(0, 2)
        for n in ('scene', 'dim_row', 'dim_step', 'calm_time', 'no_fire', 'won'): v.poke(n, b'\0')
        v.poke('saved_count', b'\1'); v.poke('scene_next', b'\2'); v.poke('ship_mode', b'\6\6'); v.poke('state', b'\3'); self.until(lambda: self.b('scene') == 2, 900)
    def there(self, name, at=0xe000): d = F[name][1][4:]; return self.v.mem(at + 2, len(d), 'ram') == d
def drive_type(v, t): n = b'Drive8Type'; v._cmd(0x52, bytes([1, len(n)]) + n + b'\4' + t.to_bytes(4, 'little'))
waits = lambda m: m.b('state') == 7
def sign(m): return m.b('disk_missing') and m.b('state') == 7
def comes_back(m, way, what, limit=2500):       # -> seconds until f
    t = m.v.clock(); m.back(way); n = m.until(what, limit); return (m.v.clock() - t) / CPU_HZ, n < limit
def hole(way):
    m = Machine(); v = m.v; m.to_menu(); m.out(way); m.until(lambda: m.b('disk_missing'), 900); m.until(m.menu, 1500); m.begin(1); m.until(lambda: sign(m), 600); v.run_frames(40); m.shot('hole-' + way)
    say(waits(m) and m.b('disk_missing'), f'hole, {way}: no disk when the round begins: it waits'); s, ok = comes_back(m, way, lambda: m.b('state') == 1); v.run_frames(30); say(ok and m.b('music_bar') < 9 and m.b('stage') == 1 and not m.b('back_part'), f'      the round begins {s:.1f} s after the disk is back')
    n = m.until(lambda: m.b('disk_have') == 1, 1500, m.play); say(m.there('BLACK HOLE'), f'      the hole is there {n / 50.12:.1f} s later'); m.close()
def due(way):
    m = Machine(); v = m.v; m.to_menu(); m.begin(1); v.run_frames(5); m.until(lambda: m.b('music_bar') < 9, 100); m.out(way); m.until(lambda: m.b('music_bar') >= 20, 3000, m.play); score = m.v.mem('score', 3); say(m.b('disk_have') != 1 and m.b('state') == 1, f'due, {way}: the round goes on without a disk')
    v.poke('bombs', b'\2'); last = [0]; m.until(lambda: m.b('state') != 1, 3000, lambda: (last.__setitem__(0, m.b('bar') or last[0]), m.play())); bar, score = last[0], v.mem('score', 3); v.joy(0, 1); v.joy(0, 2); m.until(lambda: sign(m), 60); v.run_frames(40); m.shot('due-' + way); say(waits(m) and robot.HOLE - 1 <= bar <= robot.HOLE, f'      it waits in bar {bar}, when the hole should come')
    v.run_frames(300); s, ok = comes_back(m, way, lambda: m.b('state') == 1); say(ok and m.there('BLACK HOLE') and m.b('hp') > 0 and m.b('bombs') == 2 and v.mem('score', 3)[1:] == score[1:] and m.b('stage') == 1, f'      it goes on {s:.1f} s after the disk is back: score {v.mem("score", 3)[::-1].hex()}, stage {m.b("stage") + 1}')
    v.run_frames(20); at = m.b('music_bar'); n = m.until(lambda: m.b('hole_shown') < 4, 600, m.play); say(at == robot.HOLE and n < 600, f'      with bar {at}, and the hole is on the screen'); m.shot('due-after-' + way); n = m.until(lambda: m.b('state') != 1, 4000, m.play); say(m.b('saved_count') == 1, '      and the round can be won'); m.close()
def zone(way):
    m = Machine(); v = m.v; m.to_menu(); m.begin(1); m.until(lambda: m.b('disk_have') == 1 and not m.b('disk_state'), 1500, m.play); m.out(way); m.until(lambda: m.b('state') != 1, 6000, m.play); v.joy(0, 1); v.joy(0, 2); say(m.b('saved_count') == 1 and m.b('disk_have') == 1, f'zone, {way}: the round is played to its end without embers, the hole is still in memory')
    m.back(way); v.run_frames(300); k = [0]
    def press(): k[0] += 1; v.joy(16 if k[0] % 40 < 4 else 0)
    m.until(lambda: m.b('state') == 1 and m.b('stage') == 2, 3000, press); v.joy(0); m.until(lambda: m.b('disk_have') == 5 or m.b('state') != 1, 6000, m.play); say(m.b('disk_have') == 5 and m.b('zone_magic') == 0x5a, f'      the next round has them again: in bar {m.b("music_bar")}'); m.close()
def vortex(way):
    m = Machine(); v = m.v; m.to_menu(); m.begin(3); m.until(lambda: m.b('disk_have') == 1 and not m.b('disk_state'), 1500, m.play); m.out(way); v.poke('score', b'\x50\x34\x12'); v.poke('bombs', b'\2\0'); v.poke('hp', b'\x10\0'); m.win(); v.run_frames(100); m.shot('vortex-table-' + way); m.onward()
    m.until(lambda: sign(m), 900); v.run_frames(700); m.shot('vortex-' + way); say(sign(m) and m.b('round') == 4, f'vortex, {way}: stage 5 waits for its disk, and does not go away'); s, ok = comes_back(m, way, lambda: m.b('state') == 1); v.run_frames(40); say(ok and m.b('stage') == 4 and v.mem('score', 3)[2:] == b'\x12' and m.b('bombs') == 2 and m.b('hp') == 0x10 + 20, f'      it begins {s:.1f} s after the disk is back; score {v.mem("score", 3)[::-1].hex()}, bombs {m.b("bombs")}, grease {m.b("hp")}')
    n = m.until(lambda: m.b('hole_shown') < 4, 1000, lambda: (v.poke('safe', b'\x40\x40'), v.poke('hp', b'\x28\x28'))); say(n < 1000, '      the hole is on the screen'); m.shot('vortex-after-' + way)
    if way == 'plain':                          # and RUN/STOP leads to the menu
        m.out(way); v.poke('disk_have', b'\0'); m.win(); v.poke('round', b'\3'); m.onward(); m.until(lambda: sign(m), 1500); v.run_until(v.sym('load_frame')); v.poke('stop_key', b'\1'); v.run_frames(3); n = m.until(m.menu, 600); say(n < 600, '      RUN/STOP: the menu')
    m.close()
def film(way):
    m = Machine(); v = m.v; m.to_menu(); m.begin(4); m.until(lambda: m.b('disk_have') == 4 and m.b('state') == 1, 2500); v.run_frames(60); m.out(way); v.poke('round', b'\4'); m.win(); v.run_frames(300); m.onward(); m.until(lambda: sign(m), 900); v.run_frames(30); m.shot('film-' + way)
    say(m.b('round') in (5, 6) and waits(m), f'film, {way}: no film; stage 2 of round 2 waits for the hole'); s, ok = comes_back(m, way, lambda: m.b('state') == 1); say(ok and m.b('lap') == 1 and m.b('stage') == 1, f'      it begins {s:.1f} s after the disk is back'); m.close()
def menu(way):
    m = Machine(); v = m.v; m.to_menu(); m.out(way); show = lambda: v.mem(0xffff, 1, 'ram') == b'\xc8'; seen = []
    def look(): s = 'show' if show() else m.b('state'); seen and seen[-1] == s or seen.append(s)
    lost = m.b('lost'); m.until(lambda: False, 3600, look); say({0, 6} >= {s for s in seen if s != 4} and 'show' not in seen and 6 in seen, f'menu, {way}: 72 s without a disk: screens {seen}, late frames {m.b("lost") - lost & 255}')
    t = v.clock(); m.back(way); m.until(show, 6000); say(show(), f'      the show comes back by itself: {(v.clock() - t) / CPU_HZ:.1f} s'); m.until(lambda: not show(), 3000); m.until(show, 6000); say(show(), f'      and again, with nothing to load: {(v.clock() - t) / CPU_HZ:.1f} s'); m.shot('menu-' + way)
    m.until(m.menu, 4000); v.run_until(v.sym('title_frame')); v.poke('f7_hit', b'\1'); v.run_frames(3); m.until(show, 3000); say(show(), '      F7: the show'); m.close()
def new_score(m, name): v = m.v; v.poke('table', bytes([L_A + ord(c) - 65 for c in name]) + bytes(6 - len(name)) + b'\x50\x12\x03'); v.poke('unsaved', b'\1')
def saved(disk, name): d = files(disk)['SAVED'][1]; return bytes([L_A + ord(c) - 65 for c in name]) in d and len(d) == 67
def leave(m): m.v.run_until(m.v.sym('play_frame')); m.v.poke('stop_key', b'\1'); m.v.run_frames(3); m.until(m.menu, 3000, lambda: (m.fire(), m.v.run_frames(40)) if m.b('state') else None)
def save(way):
    m = Machine(); v = m.v; m.to_menu(); m.begin(1); v.run_frames(50); m.out(way); new_score(m, 'WEG'); leave(m); say(m.menu(), f'save, {way}: a new score without a disk: the menu'); v.run_frames(500); say(not saved(m.disk, 'WEG'), '      nothing is written yet')
    t = v.clock(); m.back(way); n = m.until(lambda: not m.b('disk_save') and not m.b('unsaved'), 4000); v.run_frames(60); m.m.do('detach 8'); say(n < 4000 and saved(m.disk, 'WEG'), f'      it is written {(v.clock() - t) / CPU_HZ:.1f} s after the disk is back'); d = files(m.disk); say([n for n in d if d[n] != F[n]] == ['SAVED'], '      and nothing else has changed'); m.close()
def other(way):
    if way != 'plain': return
    # side 2, an empty formatted disk, a disk with other files in our places (every version of the game has another ID: tools/diskid.js)
    same = WORK + '/same.d64'; subprocess.check_call(['c1541', '-format', 'other,26', 'd64', same] + [x for k in range(40) for x in ('-write', BUILD + '/zene.prg' if k < 4 else BUILD + '/hole.prg', 'x%d' % k)][:3 * 29], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    empty = WORK + '/empty.d64'; subprocess.check_call(['c1541', '-format', 'empty,26', 'd64', empty], stdout=subprocess.DEVNULL); side2 = WORK + '/side2.d64'; shutil.copy(SIDES[1], side2)
    for name, disk in (('side 2', side2), ('an empty disk', empty), ('other files', same)):
        before = open(disk, 'rb').read(); m = Machine(); v = m.v; m.to_menu(); m.begin(1); v.run_frames(50); m.out(way); new_score(m, 'WEG'); leave(m); m.back(way, disk); v.run_frames(2500); m.m.do('detach 8'); say(open(disk, 'rb').read() == before, f'other: {name}: nothing is written to it')
        v.run_frames(100); t = v.clock(); m.back(way); n = m.until(lambda: not m.b('disk_save') and not m.b('unsaved'), 4000); v.run_frames(60); m.m.do('detach 8'); say(n < 4000 and saved(m.disk, 'WEG'), f'      then our disk: written after {(v.clock() - t) / CPU_HZ:.1f} s'); m.close()
def slow(way):
    if way != 'plain': return
    b = open(drive.stub(), 'rb').read(); deaf = WORK + '/deaf.bin'; open(deaf, 'wb').write(b.replace(b'\x6c\x52\x00', b'\x60\xea\xea')); m = Machine(stubrom=deaf, seconds=400); v = m.v; m.to_menu(); say(m.b('disk_alive') == 0 and not m.b('disk_fast'), 'slow: the KERNAL loads'); m.out(way); m.fire(); m.until(lambda: sign(m), 3000); v.run_frames(300)
    say(waits(m) and m.b('disk_missing'), '      no disk when the round begins: it waits'); s, ok = comes_back(m, way, lambda: m.b('state') == 1, 3000); say(ok and m.b('disk_have') == 1, f'      the round begins {s:.1f} s after the disk is back'); m.close()
    sys.path.insert(0, os.path.dirname(BUILD) + '/webc64/test'); from native import Core
    for name in ('game-raw.prg', 'game.prg'):
        g = Core(BUILD + '/' + name); b = lambda n: int(g.ram[L[n]])
        def until(f, limit):
            while not f() and limit: g.run_frames(1); limit -= 1
            return limit > 0
        ok = until(lambda: b('state') == 4 and not b('fade'), 2000); g.run_frames(30); g.L.joy_raw(2, 16); g.run_frames(6); g.L.joy_raw(2, 0); until(lambda: b('state') == 0 and b('idle'), 900); g.run_frames(30); g.L.joy_raw(2, 16); g.run_frames(6); g.L.joy_raw(2, 0); ok = until(lambda: b('state') == 1, 300)
        for k in range(3000): g.ram[L['safe']] = 64; g.ram[L['hp']] = 40; g.run_frames(1)
        say(ok and b('state') == 1 and b('music_bar') > 41, f'      {name} alone: the round goes on without a hole, bar {b("music_bar")}')
def moments(way):
    if way != 'plain': return
    side2 = WORK + '/side2.d64'; shutil.copy(SIDES[1], side2)
    for where, what in (('menu', 'out 1'), ('menu', 'out 8'), ('menu', 'reset'), ('rest', 'side 2'), ('round', 'out 8'), ('round', 'reset'), ('ask', 'reset'), ('save 4', 'reset'), ('save 5', 'reset'), ('save 5', 'out 8')):
        if any(a.startswith('at=') for a in sys.argv) and 'at=' + where not in sys.argv: continue
        m = Machine(); v = m.v; m.to_menu(); busy = lambda: m.b('disk_state') == 3; ok = True
        if where == 'rest': m.until(lambda: False, 400)
        elif where == 'menu': ok = m.until(busy, 3000) < 3000; v.run_frames(20)
        elif where == 'ask': ok = m.until(lambda: m.b('disk_state') == 2, 3000) < 3000
        elif where == 'round': m.begin(1); ok = m.until(lambda: busy() and m.b('disk_file') == 1, 300, m.play) < 300; v.run_frames(20)
        else: m.begin(1); m.until(lambda: m.b('disk_have') == 1, 1500, m.play); new_score(m, 'WEG'); leave(m); ok = m.until(lambda: m.b('disk_state') == int(where[-1]), 3000) < 3000
        say(ok, f'moments: {where}, {what}'); last = [m.b('frame'), 0, 0]
        def still():                            # the longest time in which nothing moves
            f = m.b('frame'); last[2] = 0 if f != last[0] else last[2] + 1; last[0] = f; last[1] = max(last[1], last[2])
        play = lambda: (still(), m.b('state') == 1 and m.play())
        if what == 'reset': m.m.do('reset 8')
        else: m.m.do('detach 8'); what == 'side 2' and m.m.do('attach "%s" 8' % side2); m.until(lambda: False, 50 if what == 'out 1' else 400, play); m.back('plain')
        if where.startswith('save'): n = m.until(lambda: not m.b('disk_save') and not m.b('unsaved'), 4000, still); v.run_frames(60); m.m.do('detach 8'); say(n < 4000 and saved(m.disk, 'WEG'), f'      the score is on the disk after {n / 50:.0f} s'); m.back('plain')
        if m.b('state') != 1: m.until(lambda: not m.b('fade'), 300); m.b('state') and m.fire(); [(m.until(m.menu, 1200), m.v.run_frames(10), m.begin(1)) for _ in range(3) if m.b('state') not in (1, 7)]; assert m.b('state') in (1, 7), 'no round has begun'         # (the button may just have ended the show, which had begun by itself)
        n = m.until(lambda: m.b('state') == 1 and m.b('disk_have') == 1, 3000, play); say(n < 3000 and m.there('BLACK HOLE'), f'      the hole is there after {n / 50:.0f} s, in bar {m.b("music_bar")}')
        new_score(m, 'NEU'); leave(m); n = m.until(lambda: not m.b('disk_save') and not m.b('unsaved'), 4000, still); v.run_frames(60); m.m.do('detach 8'); say(n < 4000 and saved(m.disk, 'NEU') and [n for n in files(m.disk) if files(m.disk)[n] != F[n]] == ['SAVED'], f'      a new score is on the disk after {n / 50:.0f} s, nothing else has changed; the longest stop {last[1]} frames'); m.close()
if __name__ == '__main__':
    for p in [p for p in PARTS if p in sys.argv] or PARTS:
        for w in [w for w in WAYS if w in sys.argv] or WAYS: globals()[p](w)
    print(bad, 'wrong'); sys.exit(bad > 0)
