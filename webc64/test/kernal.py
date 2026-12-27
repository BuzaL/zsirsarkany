"""The loader of test/loader.s on a disk image: text, key, KERNAL LOAD of both files, wildcard, error; saves pictures."""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from native import *
from PIL import Image
P = [0,0,0,255,255,255,136,57,50,103,182,189,139,63,150,85,160,73,64,49,141,191,206,114,139,84,41,87,66,0,184,105,98,80,80,80,120,120,120,148,224,137,120,105,196,159,159,159] + [0] * 720
def play(disk, key, name, frames=700):
    c = Core(disk); c.run_frames(20); txt = bytes(c.ram[0x400:0x428]); before = c.L.cpu_pc()
    if key == 'fire': c.joy(16); c.run_frames(3); c.joy(0)
    else: c.L.set_key(7, {'1': 0, '2': 3}[key], 1); c.run_frames(4); c.L.set_key(7, {'1': 0, '2': 3}[key], 0)
    c.run_frames(frames); im = Image.fromarray(c.pix.copy(), 'P'); im.putpalette(P); im.convert('RGB').save(name)
    print(key, 'screen codes', txt[:9].hex(), 'pc', hex(before), '->', hex(c.L.cpu_pc()), 'colours', len(np.unique(c.pix)))
for k in ('1', '2', 'fire'): play(sys.argv[1], k, '/tmp/k-%s.png' % k)
