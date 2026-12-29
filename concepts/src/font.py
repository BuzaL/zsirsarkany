# Turns the letters of gfx/font.txt into a web font for the headings of the page: font.py OUT.woff
import sys
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
G = {}; names = []; rows = []
for l in open('gfx/font.txt', encoding='utf8'):
    l = l.rstrip('\n')
    if l.startswith('@') and len(l) > 1: names = list(l[1:]); rows = []
    elif names and l and set(l) <= set('.# '):
        rows.append(l.split(' '))
        if len(rows) == 8:
            for k, n in enumerate(names): G[n] = [r[k] for r in rows]
            names = []
WANT = 'ABCDEFGHIJKLMNOPQRSTUVWXYZÁÉÍÓÖŐÚÜŰ0123456789:.!?,-*/'
U = 128; order = ['.notdef', 'space']; cmap = {32: 'space'}; glyphs = {}; adv = {'.notdef': (U * 7, 0), 'space': (U * 5, 0)}
glyphs['.notdef'] = glyphs['space'] = TTGlyphPen(None).glyph()
for c in WANT:
    n = 'u%04X' % ord(c); order.append(n); cmap[ord(c)] = n
    if c.lower() != c: cmap[ord(c.lower())] = n
    pen = TTGlyphPen(None); used = [x for r in G[c] for x in range(8) if r[x] == '#']; left = min(used); right = max(used)
    for y, r in enumerate(G[c]):
        x = 0
        while x < 8:
            if r[x] != '#': x += 1; continue
            s = x
            while x < 8 and r[x] == '#': x += 1
            a, b, t = (s - left) * U, (x - left) * U, (7 - y + 1) * U
            for i, p in enumerate([(a, t - U), (a, t), (b, t), (b, t - U)]): (pen.moveTo if i == 0 else pen.lineTo)(p)
            pen.closePath()
    glyphs[n] = pen.glyph(); adv[n] = ((right - left + 2) * U, 0)
f = FontBuilder(1024, isTTF=True); f.setupGlyphOrder(order); f.setupCharacterMap(cmap); f.setupGlyf(glyphs); f.setupHorizontalMetrics(adv)
f.setupHorizontalHeader(ascent=1024 + 64, descent=-128); f.setupNameTable({'familyName': 'Zsirbetu', 'styleName': 'Regular'})
f.setupOS2(sTypoAscender=1088, sTypoDescender=-128, usWinAscent=1088, usWinDescent=128, sCapHeight=896); f.setupPost(); f.font.flavor = 'woff'; f.save(sys.argv[1])
