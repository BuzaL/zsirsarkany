"""What is free, superfluous or double in every program of the game: disk, tape, cartridge, globe, introduction, loaders, films.

  python helykereso.py TREE                     all 22 programs, 4 at once, 10 to 20 seconds; details in TREE/build/helykereso/NAME.txt
  python helykereso.py TREE jatek-cart film-a1  only these
TREE: the repository with a complete build/ (make && make cart). Every program is assembled with mini13.py and compared with the one
in build/ first ("differs 0"): only then do the findings belong to it. In the details:
  free   every memory area          F  superfluous instruction (folyam.py)       I  the same code more than once (ismetles.py)
  H      a label nobody refers to, and the bytes up to the next one              A  24 or more equal bytes in a row
All of them are candidates, not proofs: look at the source, build all three versions, play. Tables are often read through another label.
"""
import collections, glob, os, re, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import mini13 as M, folyam, ismetles as ism
if len(sys.argv) < 2: sys.exit(__doc__)
F = os.path.abspath(sys.argv[1]).replace(chr(92), '/'); S = F + '/src/'; E = F + '/endings/'; B = F + '/build'; OUT = B + '/helykereso'
o = lambda f, d={}, i=(): (os.path.basename(f)[:-2] + '.o', f, d, list(i))
mus = lambda n, d={}: (n + '.o', S + 'music/%s.s' % n, d, [S[:-1]])
P = {  # name: (modules, linker file, the finished file in build/)
 'jatek-lemez': ('disk', None, 'game-raw.prg'), 'jatek-kazetta': ('tape', None, 'game-tape-raw.prg'), 'jatek-cart': ('cart', None, 'game-cart-raw.prg'),
 'foldgomb-lemez': ([o(S + 'globe.s')], 'cfg/globe.cfg', 'globe-raw.prg'), 'foldgomb-cart': ([o(S + 'globe.s', {'CART': 1})], 'cfg/globe.cfg', 'globe-cart-raw.prg'),
 'intro-lemez': ([o(S + 'intro.s')], 'cfg/intro.cfg', 'intro.prg'), 'intro-kazetta': ([o(S + 'intro.s', {'TAPE': 1})], 'cfg/intro-tape.cfg', 'intro-tape.prg'), 'intro-cart': ([o(S + 'intro.s', {'CART': 1})], 'cfg/intro.cfg', 'intro-cart.prg'),
 'betolto': ([o(S + 'loader.s')], 'cfg/loader.cfg', 'loader.prg'), 'kazetta-1': ([o(S + 'tape.s')], 'cfg/tape.cfg', 'tape.prg'), 'kazetta-2': ([o(S + 'tape2.s')], 'cfg/tape2.cfg', 'tape2.prg'),
 'cart-indito': ([o(S + 'cart.s'), o(S + 'eapi.s')], 'cfg/cart.cfg', None), 'filmbetolto-lemez': ([o(S + 'film/kernel.s', {}, [S + 'film'])], 'cfg/film.cfg', 'film.prg'), 'filmbetolto-cart': ([o(S + 'film/kernel.s', {'CART': 1}, [S + 'film'])], 'cfg/film.cfg', 'film-cart.prg'),
 'oldal2': ([o(S + 'side.s')], 'cfg/side.cfg', 'side.prg'), 'indito': ([o(S + 'start.s')], 'cfg/start.cfg', 'start.prg'),
 'zeneprogram': ([('main.o', S + 'main.s', {}, []), mus('player'), mus('instruments'), mus('data'), mus('tour')], 'cfg/c64.cfg', 'zene-raw.prg')}
W = {'WEAPON_SOUNDS': 1, 'WS_GAME': 1, 'WS_FILM': 1}; FM = [mus('player', W), mus('instruments', W), mus('data'), mus('lasers')]
def film(n, src, cfg, ki, inc, d={}): P[n] = ([o(E + src, d, [E + x for x in inc] + [B])] + FM, 'endings/' + cfg, ki)
film('film-a1', 'a1/a1.s', 'a1/a1.cfg', 'film-a1-raw.prg', ['common', 'a1']); film('film-bye', 'bye/bye.s', 'bye/bye.cfg', 'film-bye-raw.prg', ['common', 'a1'])
film('film-arrive', 'arrive/arrive.s', 'arrive/arrive.cfg', 'film-arrive-raw.prg', ['common', 'a1', 'arrive']); film('film-a2', 'a2/a2.s', 'a2/a2.cfg', 'film-a2-raw.prg', ['common', 'a2', 'a2/gen/sand', 'a2/gen/awards3'], {'AWARDS': 3})
P['film-a3'] = ([o(E + 'a3/src/%s.s' % x, {}, [E + 'a3/src', S + 'film', S[:-1], B, B + '/a3']) for x in re.search(r'A3SRC\s*=\s*(.*)', open(F + '/Makefile', encoding='utf-8').read())[1].split()] + FM, 'endings/a3/cfg/a3.cfg', 'end-a3-raw.prg')
def epit(n):
    M.DIRS[:] = {'film-a1': [E + 'a1'], 'film-bye': [E + 'a1', B], 'film-arrive': [E + 'a1', E + 'arrive'], 'film-a2': [E + 'a2', B, E + 'a2/gen/sand', E + 'a2/gen/awards3']}.get(n, [B])
    m, cfg, ki = P[n]
    b = M.build(m, F) if isinstance(m, str) else M.build('disk', F, only=m, cfg=open(F + '/' + cfg, encoding='utf-8').read())
    r = open(F + '/build/' + ki, 'rb').read() if ki else None
    return b, None if r is None else sum(x != y for x, y in zip(b.prg, r)) + abs(len(b.prg) - len(r))
ZENE = ('player', 'instruments', 'data', 'lasers', 'tour', 'weapons', 'eapi')
SZO = collections.Counter()          # every word in the tools: what one of them looks for by its name is not dead
for f in glob.glob(F + '/tools/**/*.*', recursive=True) + glob.glob(F + '/endings/**/*.js', recursive=True) + glob.glob(F + '/endings/**/*.py', recursive=True) + glob.glob(F + '/test/*.py') + glob.glob(F + '/build/*.inc') + [F + '/Makefile']:
    try: SZO.update(re.findall(r'\w+', open(f, encoding='utf-8', errors='ignore').read()))
    except OSError: pass
def refs(b):
    """the labels that are referred to, and all addresses"""
    R, adr = set(), set()
    for mn, a in b.mods:
        ad = b.modaddr(mn)
        def go(e, n=0):
            if not isinstance(e, tuple) or n > 30: return
            if e[0] == 'sym':
                y = e[1]
                while y.kind is None and y.link: y = y.link
                if id(y) not in R:
                    R.add(id(y))
                    if y.kind == 'expr': go(y.expr, n + 1)
                if y.kind in (None, 'import'): R.add(('nev', y.name))
            else:
                for x in e[1:]: go(x, n + 1)
        for sg in a.segs.values():
            for f in sg.frags:
                go(f.expr)
                if f.expr is not None:
                    try: adr.add(a.ev(f.expr, ad) & 0xffff)
                    except Exception: pass
    return R, adr
def egy(n):
    b, d = epit(n); o = open(OUT + '/%s.txt' % n, 'w', encoding='utf-8'); p = lambda *x: print(*x, file=o); S = dict(b.cfg['SEGMENTS'])
    assert not b.errors, b.errors[:3]
    p(n, 'differs', d); szab = []
    for m, c in b.cfg['MEMORY']:
        if m in b.cur: f = M.num(c['start']) + M.num(c['size']) - b.cur[m]; szab.append((m, f)); p('free %-10s $%04X %6d / %d' % (m, M.num(c['start']), f, M.num(c['size'])))
    b.code_labels = folyam.code_labels(b); zm = {x + '.o' for x in ZENE}
    f, res = folyam.analyse(b); tot = 0; db = 0
    for k, g, i, why in sorted(res, key=lambda r: (r[0], r[2][0], r[2][1])):
        if g and i[8] not in zm: tot += g; db += 1; p('F', k, g, i[0], '%04x' % i[1], i[6], i[2], why, i[7] or '')
    it = 0
    for sgs in ([ism.ALWAYS] if n.startswith('jatek') else []) + [{s} for s in S if s in b.img and not (n.startswith('jatek') and s in ism.ALWAYS)]:
        ism.tokens = lambda b, segs: sorted([i for i in b.ins if i[0] in segs and i[8] not in zm], key=lambda i: (i[0], i[1]))
        for g, L, k, tail, occ, body in ism.analyse(b, segs=sgs, mingain=3):
            it += g; p('I +%d L=%d k=%d %s' % (g, L, k, 'vege' if tail else 'szubr'), [x[6] + ('<' + x[7][-1] + '>' if x[7] else '') for x in occ][:8], '|', ' / '.join('%s %s' % (i[2], '' if i[4] is None else '$%x' % (i[4] & 0xffff)) for i in body[:6]))
    R, adr = refs(b); halott = []
    for mn, a in b.mods:
        if mn in zm: continue
        ad = b.modaddr(mn); labs = []
        def walk(sc):
            for y in sc.syms.values():
                if y.kind == 'label' and y.seg.name in b.run: labs.append(y)
            for c in sc.subs.values(): walk(c)
        walk(a.root)
        for sg in {y.seg.name for y in labs}:
            l = sorted((y.off, id(y), y) for y in labs if y.seg.name == sg); offs = sorted({x[0] for x in l}) + [a.segs[sg].size]
            for off in offs[:-1]:
                ys = [y for q, _, y in l if q == off]; v = ad(a, a.segs[sg]) + off
                if any(id(y) in R or ('nev', y.name) in R or y.name in a.exports and False for y in ys) or v in adr or any(SZO[y.name] for y in ys): continue
                veg = offs[offs.index(off) + 1]; elo = [i for i in b.ins if i[0] == sg and i[8] == mn and i[1] + i[5] == v]
                koz = not elo or elo[0][2] in ('jmp', 'rts', 'rti')          # the code before it does not run into it
                if koz: halott.append((veg - off, sg, ys[0].name, ys[0].where, any(y.name in a.exports for y in ys)))
    for h in sorted(halott, key=lambda h: -h[0]): p('H', *h)
    az = 0
    for s, im in b.img.items():
        if S[s]['type'] in ('bss', 'zp'): continue
        for m in re.finditer(rb'(.)\1{23,}', im, re.S): az += m.end() - m.start(); p('A', s, '$%04x' % (b.run[s] + m.start()), m.end() - m.start(), 'x $%02x' % m[1][0])
    o.close(); print('%-18s differs %s | F %3d bytes/%3d | I %4d | H %4d/%2d | A %5d | free: %s' % (n, '-' if d is None else d, tot, db, it, sum(h[0] for h in halott if 'bss' != S[h[1]]['type']), len(halott), az, ' '.join('%s %d' % x for x in szab if x[0] not in ('ZP', 'LOADADDR'))[:150]), flush=True)
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True); names = sys.argv[2:] or list(P)
    if len(names) == 1:
        try: egy(names[0])
        except Exception as e: print('%-18s %s: %s' % (names[0], type(e).__name__, str(e)[:160])); sys.exit(1)
    else:
        todo, run, bad = sorted(names, key=lambda n: not n.startswith('jatek')), [], 0
        while todo or run:
            while todo and len(run) < 4: run.append(subprocess.Popen([sys.executable, os.path.abspath(__file__), F, todo.pop(0)]))
            time.sleep(.2); bad += sum(p.returncode != 0 for p in run if p.poll() is not None); run = [p for p in run if p.poll() is None]
        sys.exit(bad > 0)
