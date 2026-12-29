# Pictures of the pages with the most text in every language: languages.py OUTDIR   (LANGS="hu ja": only these)
# The menu for one and two players, the question after a fall, the table of the round, the warning to turn round. In the browser version's
# emulator core (webc64/test/native.py), which is fast.
import sys, os, re, ctypes
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); sys.path[:0] = [(os.environ.get('WEBC64') or ROOT + '/webc64') + '/test']
import native; from native import Core, W, H
sys.path.insert(0, HERE + '/drive'); import drive
from PIL import Image
AT = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(ROOT + '/build/game.lbl') if l.startswith('al ')}
PALETTE = [0x000000, 0xffffff, 0x813338, 0x75cec8, 0x8e3c97, 0x56ac4d, 0x2e2c9b, 0xedf171, 0x8e5029, 0x553800, 0xc46c71, 0x4a4a4a, 0x7b7b7b, 0xa9ff9f, 0x706deb, 0xb2b2b2]
class Game(Core):
    def __init__(self, lang):
        real = native.library; left = drive.language(lang)
        def library():                                       # what the disk's loader leaves must be there before the program starts
            L = real(); boot = L.boot
            def with_language(n): e = boot(n); [ctypes.memmove(L.memory() + a, d, len(d)) for a, d in left]; return e
            class Wrapped:
                def __getattr__(self, n): return with_language if n == 'boot' else getattr(L, n)
            return Wrapped()
        native.library = library
        try: super().__init__(ROOT + '/build/game-raw.prg')
        finally: native.library = real
        self.pics = []; b = self.b
        self.until(lambda: b('state') == 4 and not b('fade') and self.frame > 60); self.run_frames(30); self.shot(); self.tap(16); self.until(lambda: b('state') == 0 and b('idle')); self.run_frames(20)
    def b(self, n, i=0): return int(self.ram[AT[n] + i])
    def poke(self, n, *v): self.ram[AT[n]:AT[n] + len(v)] = v
    def tap(self, j, n=6): self.L.joy_raw(2, j); self.run_frames(n); self.L.joy_raw(2, 0); self.run_frames(8)
    def until(self, f, limit=9000, each=lambda: None):
        while not f() and limit: each(); self.run_frames(1); limit -= 1
    def shot(self): im = Image.frombytes('P', (W, H), self.pix.astype('uint8').tobytes()); im.putpalette(sum(([p >> 16, p >> 8 & 255, p & 255] for p in PALETTE), [])); self.pics.append(im.convert('RGB'))
def pages(lang):
    g = Game(lang); b = g.b; g.run_frames(40); g.until(lambda: b('last_tick') & 15 == 3); g.shot(); g.tap(1); g.tap(1); g.tap(1); g.tap(1); g.tap(8); g.tap(2); g.tap(2); g.poke('set_stage', 4); g.tap(1); g.tap(2); g.shot(); g.poke('set_stage', 0); g.tap(1); g.tap(1)
    g.until(lambda: b('menu_line') == 0, each=lambda: g.tap(1)); g.tap(8); g.run_frames(20); g.until(lambda: b('last_tick') & 15 == 3); g.shot(); g.poke('set_go_on', 0); g.tap(4); g.tap(16); g.until(lambda: b('state') == 1); g.run_frames(60); g.shot()
    g.until(lambda: b('bar') >= 43 and b('last_tick') & 15 == 12, each=lambda: (g.poke('safe', 9), g.poke('hp', 40), g.poke('ship_xh', 20))); g.shot()
    g.until(lambda: b('state') == 3, each=lambda: (g.poke('safe', 0), g.poke('hp', 1)) if b('flying') else None); g.until(lambda: b('scene') == 1); g.run_frames(70); g.shot()
    g.until(lambda: b('scene') == 2); g.run_frames(130); g.until(lambda: b('frame') & 0xf8 == 0x08); g.shot(); g.until(lambda: b('frame') & 0xf8 == 0x48); g.shot()
    return g.pics
if __name__ == '__main__':
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); langs = os.environ.get('LANGS', '').split() or re.search(r'^LANGS = (.*)', open(f'{ROOT}/Makefile').read(), re.M)[1].split()
    for k in range(0, len(langs), 6):
        rows = [pages(l) for l in langs[k:k + 6]]; sheet = Image.new('RGB', (W * len(rows[0]), H * len(rows)))
        for y, r in enumerate(rows):
            for x, p in enumerate(r): sheet.paste(p, (x * W, y * H))
        sheet.save(f'{out}/languages-{k // 6 + 1}.png'); print(langs[k:k + 6], flush=True)
