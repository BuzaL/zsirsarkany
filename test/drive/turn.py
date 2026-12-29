#!/usr/bin/env python3
"""The disk with two sides (src/side.s, src/remember.s): one start after the other with the same disk, in VICE with our stand-in 1541.

    python3 test/drive/turn.py [LANGUAGE:WAY ...]

WAY: swap    the disk is turned when the picture asks for it, and back again
     key     the language is there already: nobody turns anything
     hold    the same; first it waits longer than the menu does before it goes on by itself
     auto    nobody touches anything: the language of the last time
     stop    RUN/STOP instead of turning: back in the menu
     locked  as "swap", but the disk is write protected
"""
import re, shutil, socket, sys, time
from drive import *
RW = WORK + '/side1.d64'; NAMES = re.search(r'^LANGS = (.*)', open(ROOT + '/Makefile').read(), 8)[1].split(); wrong = 0
S, I, G = (load_labels('%s/%s.lbl' % (BUILD, n)) for n in ('side', 'intro', 'game'))

class Monitor:
    """VICE's text monitor, on a second port: only it can change the disk"""
    def __init__(self, port): self.port, self.s = port, None
    def attach(self, disk):
        if not self.s: self.s = socket.create_connection(('127.0.0.1', self.port), 5); self.s.settimeout(2)
        self.s.sendall(('attach "%s" 8\n' % disk).encode()); time.sleep(.5); self.s.recv(4000); self.s.sendall(b'x\n'); time.sleep(.2)

def start(name, way, port):
    with socket.socket() as s: s.bind(('127.0.0.1', 0)); port = s.getsockname()[1]
    l = Load(disk=RW, rw=way != 'locked', wait=170, extra=('-remotemonitor', '-remotemonitoraddress', 'ip4://127.0.0.1:%d' % port, *(('-controlport1device', '0', '-controlport2device', '0') if way == 'stop' else ())));   # (simulated joysticks hold the upper keyboard lines)
    v = l.v; m = Monitor(port); M = l.menu
    menu = lambda: v.byte(1) == 0x35 and v.byte(0xd01a) & 1 and v.byte(M['frame'])
    def upto(cond, seconds):
        for _ in range(int(seconds * 50)):
            if cond(): return True
            v.run_frames(1)
        return bool(cond())
    try:
        before = files(RW); joy = v.joy if way != 'stop' else lambda *a: None; joy(0, 1); joy(0, 2); assert upto(menu, 60); t0 = v.clock(); facts = []; want = NAMES.index(name)
        intro = lambda: v.mem(0xfc09, 2, 'ram') == b'ZI'; side = lambda: v.mem(0xe000, 3, 'ram') == open(BUILD + '/side.prg', 'rb').read()[2:5] and v.byte(0xd018) != 0
        if way != 'auto':
            v.run_frames(100); joy('down', 2); v.run_frames(3); joy(0, 2); v.run_frames(300 if way == 'hold' else 20)
            if v.byte(M['leaving']): facts.append('it went on by itself')
            v.poke(M['item_language'], bytes([want] * 83)); joy('fire', 2); way == 'stop' and v.poke(M['leaving'], b'\1'); t0 = v.clock(); v.run_frames(8); joy(0, 2)
        if way in ('swap', 'locked', 'stop'):
            if not upto(side, 20): return ['no turning disk']
            v.run_frames(60); v.screenshot(WORK + '/turn-%s.png' % way)
            if way == 'stop':
                v.key('stop'); v.run_frames(5); v.key('stop', False)
                return facts + ([] if upto(lambda: menu() and not side(), 40) else ['RUN/STOP does not lead back to the menu'])
            m.attach(SIDES[1])
            if not upto(lambda: v.byte(S['backwards'], 'ram') == 1, 25): return ['side 2 is not seen']
            v.run_frames(50); m.attach(RW)
        if not upto(intro, 30): return facts + ['no introduction']
        v.labels = G; upto(lambda: v.byte(l.lbl['load_from'], 'ram') == 1, 15); v.poke(I['through'], b'\1')
        if not upto(lambda: v.byte(1) == 0x35 and v.byte(0xd01a) & 1 and v.byte('state') == 4, 40): return facts + ['the game does not start']
        print('      %.2f s to the first picture of the game' % ((v.clock() - t0) / CPU_HZ))
        if v.byte('language_no') != want: facts.append('language number %d' % v.byte('language_no'))
        if any(v.mem(a, len(d), 'ram') != d for a, d in language(name) if a == 0x400): facts.append('wrong texts')
    finally: l.close(); m.s and m.s.close()
    f = files(RW); own = files(SIDES[0]); check = 0x5a
    for c in f['LANG.3'][1][2:]: check ^= c
    if way == 'locked': return facts + (['something was written'] if f != before else [])
    if f['MENTES'][1][2] != want: facts.append('MENTES has the number %d' % f['MENTES'][1][2])
    if want > 1 and (check or f['LANG.3'][1][2] != want): facts.append('LANG.3 is wrong')
    broken = [n for n in own if n not in ('LANG.3', 'MENTES') and f[n] != own[n]]
    return facts + (['damaged files: %s' % broken] if broken else [])

if __name__ == '__main__':
    shutil.copy(SIDES[0], RW)
    for k, arg in enumerate(sys.argv[1:] or 'hu:key ja:locked fr:stop fr:swap fr:auto en:hold en:auto fr:key he:swap he:auto'.split()):
        name, way = arg.split(':'); r = start(name, way, k); wrong += bool(r); print(('WRONG ' if r else 'ok    ') + arg, '; '.join(r), flush=True)
    print('%d wrong' % wrong); sys.exit(wrong > 0)
