"""The pilot (pilota.rs) and what it needs: the game stops once a frame, the program reads the variables, the pilot answers with a stick.
rustc -O --crate-type cdylib pilota.rs -o <ZS_WORK>/pilota.dll"""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
from jatek import *
A.clear(); RAW = {}
for _l in open(BUILD + '/game-cart.lbl'):
    if _l.startswith('al '): _, _a, _n = _l.split()[:3]; RAW.setdefault(_n[1:], []).append(int(_a, 16))
for _n, _x in RAW.items(): jo = [x for x in _x if x < 0x400 or 0xc000 <= x < 0xd000]; A[_n] = min(jo or _x) if len(_x) > 1 else _x[0]
G.update({k: x for k, x in cimkek('globe-cart').items() if k in G}); I.update({k: x for k, x in cimkek('intro-cart').items() if k in I})
def regi(z): return z[:0x73] + b'\0\0' + z[0x73:0xfe]     # the pilot knows the zero page of v32: two bytes more at $73
class Gep(Jatek):
    megall = None
    def menubol(self):                             # bekapcsolastol a menuig, egyszer; aztan pillanatkep
        self.until(self.globe, 9000); self.run(60); self.nyom(FIRE, lambda: self.g('leaving'), 100); self.until(self.intro, 6000); self.run(15); self.atlapoz()
        self.until(lambda: self.steady(0) and self.byte(A['idle']), 3000); self.run(20); self.joy(0); self.run(5)
    def lepteto(self):                             # innen a foghurok minden fordulojan all meg (a to_state-nel)
        if self.megall is None: self.cmd(0x13, struct.pack('<I', self.cp)); self.megall = self.checkpoint(A['to_state'], A['to_state'])
    def lep(self): self.resume()
    def kepkocka_mod(self):
        if self.megall is not None: self.cmd(0x13, struct.pack('<I', self.megall)); self.megall = None; self.cp = self.checkpoint(0, 0xffff); self.adv(288, 311)
    def olvas(self, tart):                         # tobb tartomany egy korben: [(cim, hossz)]
        ids = [self.send(1, struct.pack('<BHHBH', 0, a, a + n - 1, 0, self.banks['ram'])) for a, n in tart]; o = []
        for i in ids:
            while True:
                typ, err, r, d = self.packet()
                if r == i: o.append(d[2:]); break
        return o
import ctypes, time
DLL = ctypes.CDLL(os.environ.get('ZS_PILOT', WORK + '/pilota.dll')); DLL.uj.restype = ctypes.c_void_p; DLL.uj.argtypes = [ctypes.c_int, ctypes.c_uint, ctypes.c_int]
DLL.lep.restype = ctypes.c_ubyte; DLL.lep.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_void_p]; DLL.josol.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_int, ctypes.c_void_p]; DLL.vege.argtypes = [ctypes.c_void_p]
FEGYVER = 'sárkánytűz tűzkúp jégsugár géppuska lézer hullám zsírrakéta plazma sörét célkövető töltött akna'.split()
KESES = 11
def sg(x): return x - 256 if x > 127 else x
def bcd(b): return sum((x >> 4) * 10 ** (2 * i + 1) + (x & 15) * 10 ** (2 * i) for i, x in enumerate(b))
