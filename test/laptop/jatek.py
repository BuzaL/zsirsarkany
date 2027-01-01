"""Kozos lepesek: inditas, foldgomb, bevezeto, menu, palya."""
import re, subprocess, json, shutil
from vt import *
MAPPA = PACK; BUILD = PACK + '/build'; SRC = REPO + '/'
def cimkek(n, build=BUILD): return {l.split()[2][1:]: int(l.split()[1], 16) for l in open('%s/%s.lbl' % (build, n)) if l.startswith('al ')}
A = cimkek('game')
KI = KEP = WORK + '/kepek'
STATES = {0: 'menu', 1: 'jatek', 2: 'csend', 3: 'vege', 4: 'nyitokep', 5: 'beallitasok', 6: 'toplista', 7: 'toltes'}
def zpvars(path, begin, end):
    s = open(SRC + path).read(); s = s[s.index(begin) + len(begin):]; s = s[:s.index(end)]; o = {}; a = 2
    for m in re.finditer(r'^(\w+):\s+\.res (\d+)', s, re.M): o[m[1]] = a; a += int(m[2])
    return o
G = zpvars('src/globe.s', '.segment "ZP" : zeropage', '.segment "TUNE"')
I = zpvars('src/intro.s', '.segment "ZP" : zeropage', '.ifdef ALONE')
LANGS = re.search(r'^LANGS = (.*)', open(SRC + 'Makefile').read(), re.M)[1].split()
G.update({k: x for k, x in cimkek('globe').items() if k in G}); I.update({k: x for k, x in cimkek('intro').items() if k in I})
def d64files(d):                                # nev -> az elso blokk (sorszam), tartalom
    at = lambda t, s: sum(21 if k < 18 else 19 if k < 25 else 18 if k < 31 else 17 for k in range(1, t)) + s
    o = {}; t, s = 18, 1
    while t:
        p = at(t, s) * 256
        for e in range(p, p + 256, 32):
            if d[e + 2] & 7 in (1, 2):
                a, b = d[e + 3], d[e + 4]; first = at(a, b); c = b''
                while a: q = at(a, b) * 256; a, b = d[q], d[q + 1]; c += d[q + 2:q + 256] if a else d[q + 2:q + b + 1]
                o[d[e + 5:e + 21].split(b'\xa0')[0].decode('latin1')] = (first, c)
        t, s = d[p], d[p + 1]
    return o
def items():                                    # a foldgomb sorai: (foldresz, sor, nev, nyelv, orszag)
    o = []; c = -1; i = 0
    for l in open(SRC + 'gfx/languages.txt', encoding='utf-8'):
        l = l.strip()
        if l.startswith('@'): c += 1; i = 0
        elif l and not l.startswith('#'): p = [x.strip() for x in l.lstrip('> ').split('|')]; o.append((c, i, *p)); i += 1
    return o
class Jatek(Vice):
    t = lambda self: self.frame / 50.125
    def g(self, n): return self.byte(G[n])
    def b(self, n): return self.byte(A[n])
    def until(self, f, limit, step=1):
        n = 0
        while n < limit:
            if f(): return True
            self.run(step); n += step
        return bool(f())
    def globe(self): return self.byte(1, 'cpu') == 0x35 and self.byte(0xd01a, 'io') & 1 and self.mem(0x80d, 5) == b'\x78\xa2\xff\x9a\xa9' and self.g('frame') > 3
    def intro(self): return self.mem(0xfc09, 2) == b'ZI' and self.byte(0xd011, 'io') & 16 != 0
    def game(self):                                  # a jatek programja fut: az o megszakitasa (vagy a toplista-musore) el
        m = self.mem(0x80d, 11); m = m[:3] + m[6:] if m[3:6] == b'\xa2\xff\x9a' else m; irq = int.from_bytes(self.mem(0xfffe, 2), 'little')
        return m[0] == 0x4c and m[3] == 0xa5 and m[5:7] == b'\xd0\xfc' and (irq in (A['irq'], A.get('irq_behind')) or irq >> 8 in (0xe0, 0xc8)) and self.byte(0xd01a, 'io') & 1
    def steady(self, s): return self.game() and self.b('state') == s and not self.b('fade')
    def nyom(self, bits, f, limit=600):              # nyomva tartja, amig f igaz nem lesz -> hany kepkockaig tartott (vagy None)
        t = self.frame; self.joy(bits); ok = self.until(f, limit); n = self.frame - t; self.joy(0); self.run(3); return n if ok else None
    def bevezeto(self, kepek=None, say=print):       # vegig a negy lapon, aztan a jatek a nyitokepig vagy a menuig
        page = lambda: self.byte(I['page'])
        for p in range(4):
            if kepek: self.run(12); self.pic(kepek + '%d' % (p + 1))
            if p < 3: n = self.nyom(RIGHT, lambda: page() == p + 1, 3000); say('  bevezeto %d. lap, a gomb %s kepkocka utan hatott' % (page() + 1, n)); self.until(lambda: self.byte(I['held']) == 0, 3000)
        ok = self.nyom(FIRE, lambda: self.byte(I['through']) or self.game(), 3000); say('  tuz az utolso lapon: %s kepkocka' % ok)
        return self.until(self.game, 9000)
    def atlapoz(self):                              # vegig a bevezeton. Minden nyomas elott megvarja, hogy a bevezeto a felengedest is eszrevegye (held = 0)
        fel = lambda: self.until(lambda: self.byte(I['held']) == 0, 1500)
        while self.byte(I['page']) < 3 and self.intro(): fel(); q = self.byte(I['page']); self.nyom(RIGHT, lambda: self.byte(I['page']) != q, 1500)
        fel(); self.nyom(FIRE, lambda: self.byte(I['through']) or self.game(), 1500)
        if not self.until(self.game, 7000): raise ViceError('a jatek nem indult el a bevezeto utan')
        if not self.menube(): raise ViceError('nem jott a menu')
    def menube(self):                                # a nyitokeprol a menube
        self.until(lambda: self.steady(4) or self.steady(0), 3000)
        if self.b('state') == 4: self.run(20); self.nyom(FIRE, lambda: self.b('fade_out') or self.b('state') == 0, 100)
        return self.until(lambda: self.steady(0) and self.mem(A['idle'], 2) != bytes(2), 1500)
    def pic(self, name): self.shot(KI + '/' + name + '.png')
def meghajto(name, typ, lemez='1-oldal.d64', ports=(0, 37), extra=(), img=None, text=False):
    d = img or (disk(name + '.d81', WORK + '/lemez/1581.d81') if typ == '1581' else disk(name + '.d64', MAPPA + '/' + lemez))   # .d64-gyel a VICE csendben 1541-II-re valtana
    return Jatek(name, ['-drive8type', typ, '-drive8truedrive', '-drive8idle', '0', '-attach8rw', '-autostart', d, *extra], console=True, ports=ports, text=text)
