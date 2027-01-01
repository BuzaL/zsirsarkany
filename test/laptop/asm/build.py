"""The cartridge from the sources without cc65: python build.py TREE -> TREE/build/zsirsarkany.crt, game-cart.lbl
TREE: a copy of this repository with a complete build/. Made anew is what comes from src/game, src/cart.s and src/film; the rest stays"""
import os, sys, subprocess, mini13 as M
def syms(b):
    out = {}
    for mn, a in b.mods:
        ad = b.modaddr(mn)
        def walk(sc, path):
            for y in sc.syms.values():
                if y.kind == 'label': out.setdefault(path + y.name, ad(a, y.seg) + y.off)
                elif y.kind == 'const' and not path: out.setdefault('=' + y.name, y.val)
            for n, c in sc.subs.items(): walk(c, path + n + '::')
        walk(a.root, '')
    return out
def keszlet(b, build):
    """a MEMORY 'build/...' fajljai: nev -> bajtok (a szegmensekbol)"""
    if 'HOLES' not in b.img: b.img['HOLES'] = M.build('tape', build).img['HOLES']
    out = {}
    for m, d in b.cfg['MEMORY']:
        f = d.get('file', '').strip('"')
        if not f.startswith('build/'): continue
        st, sz = M.num(d['start']), M.num(d['size']); x = bytearray(sz); end = 0
        for s, q in b.cfg['SEGMENTS']:
            if q['load'] == m and s in b.img and b.img[s]: o = b.load[s] - st; x[o:o + len(b.img[s])] = b.img[s]; end = max(end, o + len(b.img[s]))
        out[f[6:]] = out.get(f[6:], b'') + bytes(x[:sz if d.get('fill') == 'yes' else end])
    return out
fa = os.path.abspath(sys.argv[1]); B = fa + '/build/'; b = M.build('cart', fa); assert not b.errors and not b.over, (b.errors[:5], b.over)
def ki(n, d):
    r = open(B + n, 'rb').read() if os.path.exists(B + n) else b''; print('%-18s %6d bajt, elter %d' % (n, len(d), sum(x != y for x, y in zip(d, r)) + abs(len(d) - len(r)))); open(B + n, 'wb').write(d)
ki('game-cart-raw.prg', bytes(b.prg))
for n, d in keszlet(b, fa).items(): ki(n, d)
open(B + 'game-cart.lbl', 'w').write(''.join('al %06X .%s\n' % (v, k.split('::')[-1]) for k, v in syms(b).items() if isinstance(v, int) and k[0] != '=')); print('szabad', M.free(b))
# a filmek betoltoje: a jatek valtozoinak uj cimeivel (enelkul a film utan elveszik a kor szama)
import re
S_ = syms(b); P_ = B + 'film-game-cart.inc'; T_ = open(P_, encoding='utf-8', newline='').read()
def cim(m):
    k = m.group(1); j = [v for q, v in S_.items() if q == k and isinstance(v, int)]
    if k == 'texts': return m.group(0)
    if len(j) != 1: print('film-game-cart.inc: nincs egyertelmu', k, j); return m.group(0)
    if '$%x' % j[0] != m.group(2): print('film-game-cart.inc:', k, m.group(2), '->', '$%x' % j[0])
    return 'G_%s = $%x' % (k, j[0])
open(P_, 'w', encoding='utf-8', newline='').write(re.sub(r'^G_(\w+) = (\$\w+)', cim, T_, flags=re.M))
f = M.build('cart', fa, only=[('film-cart.o', fa + '/src/film/kernel.s', {'CART': 1}, [fa + '/src/film', fa + '/src', fa + '/build'])], cfg=open(fa + '/cfg/film.cfg', encoding='utf-8').read()); assert not f.errors and not f.over, (f.errors[:5], f.over)
ki('film-cart.prg', bytes(f.prg))
c = M.build('cart', fa, only=[('cart.o', fa + '/src/cart.s', {}, []), ('eapi.o', fa + '/src/eapi.s', {}, [])], cfg=open(fa + '/cfg/cart.cfg', encoding='utf-8').read()); assert not c.errors and not c.over, (c.errors[:5], c.over)
for n, d in keszlet(type('X', (), dict(img={**c.img, 'HOLES': b''}, cfg=c.cfg, load=c.load))(), fa).items():
    if n != 'cart-eapi.bin': ki(n, d)               # (a kitoltese $FF, azt a kis fordito nem tudja; valtozatlan)
s = open(fa + '/tools/cart.js', encoding='utf-8').read(); a = "execFileSync(c, a, { stdio: 'inherit' })"; assert a in s; open(fa + '/tools/cart-proba.js', 'w', encoding='utf-8').write(s.replace(a, '0'))
print(subprocess.run(['node', 'tools/cart-proba.js', '1,2,3,4'], cwd=fa, capture_output=True, text=True))
