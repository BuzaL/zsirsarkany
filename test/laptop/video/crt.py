"""CRT-kep a VICE PAL/CRT-szurojenek mintajara (a felhasznalo VICE-anak kepehez illesztve, nem a VICE kodja).
crt.py BE.png KI.png [NAGYITAS=4.2]    BE: 384x272-es VICE-kep vagy 320x200-as kep. Modulkent: crt(im, z=4.2) -> kep
Szin: a paletta szinei a felhasznalo VICE-anak szineire (SZIN); fenyesseg vizszintesen lagyitva, szin jobban es a felette levo sorral atlagolva (PAL); a sorok kozott halvany csik."""
import sys
from PIL import Image, ImageFilter, ImageChops
SZIN = {}                                           # nyers -> CRT, a kepbol merve (illeszt.py)
ASP = 0.9365; LAGY = (1, 2, 1); CSIK = 0.13
try: from crt_szin import SZIN, CSIK, LAGY
except ImportError: pass
def ker(k, n=3): s = [0] * 9 if n == 3 else [0] * 25; s[n * (n // 2):n * (n // 2) + n] = k; return ImageFilter.Kernel((n, n), s, sum(k))
def crt(im, z=4.2, fazis=0.0, csik=None, lagy=None):
    im = im.convert('RGB'); W, H = im.size; csik = CSIK if csik is None else csik; lagy = lagy or LAGY
    if SZIN: c = {}; px = im.load(); [px.__setitem__((x, y), SZIN[px[x, y]]) for y in range(H) for x in range(W) if px[x, y] in SZIN]
    y, cb, cr = im.convert('YCbCr').split(); y = y.filter(ker(lagy)); szin = []
    for c in (cb, cr):
        le = Image.new('L', (W, H), 128); le.paste(c, (0, 1)); c = Image.blend(c, le, .5); szin.append(c.filter(ker((1, 2, 3, 2, 1), 5)))
    n = (round(W * z * ASP), round(H * z)); im = Image.merge('YCbCr', (y, *szin)).convert('RGB').resize(n, Image.BILINEAR)
    m = Image.new('L', (1, n[1])); d = [((i + .5) / z + fazis) % 1 for i in range(n[1])]; m.putdata([round(255 * (1 - csik * (abs(q - .5) * 2) ** 1.5)) for q in d]); return ImageChops.multiply(im, m.resize(n, 0).convert('RGB'))
if __name__ == '__main__': a = sys.argv; crt(Image.open(a[1]), float(a[3]) if len(a) > 3 else 4.2).save(a[2]); print(a[2])
