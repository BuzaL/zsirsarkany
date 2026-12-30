#!/usr/bin/env python3
"""The sheets of this folder.   lapok.py BEFORE AFTER PAIRS NEWBUILD DISK NEWDISK
Folders: the pictures of kepek.py (old build, new build), those of ugyanaz.py, the new build, the pictures of lemez.py (old build, new build)"""
import sys, os, re; import numpy as np
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.abspath(HERE + '/../..'); E, U, PAIR, NEW, DISK, NEWDISK = sys.argv[1:7]; W = 1400
HEX = [0x000000, 0xffffff, 0x813338, 0x75cec8, 0x8e3c97, 0x56ac4d, 0x2e2c9b, 0xedf171, 0x8e5029, 0x553800, 0xc46c71, 0x4a4a4a, 0x7b7b7b, 0xa9ff9f, 0x706deb, 0xb2b2b2]
RGB = np.array([[p >> 16, p >> 8 & 255, p & 255] for p in HEX], np.uint8); BG, INK, OLD, FRESH = (30, 32, 44), (240, 240, 240), (255, 170, 120), (150, 240, 150)
font = lambda s, b=True: ImageFont.truetype('DejaVuSans-Bold.ttf' if b else 'DejaVuSans.ttf', s)
def pic(a, box=None, width=None, s=None):
    a = np.load(a) if isinstance(a, str) else a; x0, y0, x1, y1 = box or (0, 0, a.shape[1], a.shape[0]); i = Image.fromarray(RGB[a[y0:y1, x0:x1]]); s = s or width / i.width
    k = max(1, int(np.ceil(s))); big = i.resize((i.width * k, i.height * k), 0); w, h = round(i.width * s), round(i.height * s); return big if k == s else big.resize((w, h), Image.BOX)
e, u = lambda n, *a, **k: pic(f'{E}/{n}.npy', *a, **k), lambda n, *a, **k: pic(f'{U}/{n}.npy', *a, **k)
p = lambda n, t, *a, **k: pic(f'{PAIR}/{n}_{t}.npy', *a, **k)
class Sheet:
    def __init__(self, title, lines=()): self.im = Image.new('RGB', (W, 9000), BG); self.d = ImageDraw.Draw(self.im); self.y = 18; self.d.text((20, self.y), title, INK, font(44)); self.y += 64; [self.say(l) for l in lines]
    def say(self, t, c=(200, 205, 220), s=29): self.d.text((20, self.y), t, c, font(s, False)); assert self.d.textlength(t, font(s, False)) < W - 30, t; self.y += s + 11
    def heads(self): self.y += 4; self.d.text((20, self.y), 'MOST', OLD, font(32)); self.d.text((710, self.y), 'JAVASLAT', FRESH, font(32)); self.y += 44
    def pair(self, a, b, note=None):
        if note: self.say(note, INK)
        self.im.paste(a, (20, self.y)); self.im.paste(b, (710, self.y)); self.d.rectangle((17, self.y - 3, 20 + a.width + 2, self.y + a.height + 2), outline=OLD, width=3); self.d.rectangle((707, self.y - 3, 710 + b.width + 2, self.y + b.height + 2), outline=FRESH, width=3); self.y += max(a.height, b.height) + 20
    def one(self, a, x=20, down=True): self.im.paste(a, (x, self.y)); self.y += a.height + 18 if down else 0
    def save(self, name): self.im = self.im.crop((0, 0, W, self.y + 4)); self.im.quantize(128, dither=Image.Dither.NONE).save(f'{HERE}/{name}.png', optimize=True); print(name, self.im.size); return self.im
# ---- sprites out of a build folder
def sprites(build):
    C = {k: int(v) for k, v in re.findall(r'^(\w+) = (\d+)', open(build + '/gfx.inc').read(), re.M)}; n = C['DRAGON_FRAMES']; d = np.fromfile(build + '/dragons.bin', np.uint8)[:n * 63].reshape(3, n, 21).transpose(1, 2, 0).reshape(n, 63); b = C['SPR_BIG'] - C['SPR_FLAME']; s = np.fromfile(build + '/sprites.bin', np.uint8)[:b * 63].reshape(3, b, 21).transpose(1, 2, 0).reshape(b, 63)
    def dec(b, c): q = np.unpackbits(b).reshape(21, 24); return np.array([0, 11, c, 1])[np.repeat(q[:, ::2] * 2 + q[:, 1::2], 2, 1)]
    return C, lambda i, c: dec(d[C[i[0]] + i[1]], c), lambda n, c: dec(s[C['SPR_' + n] - C['SPR_FLAME']], c), np.fromfile(build + '/chars.bin', np.uint8).reshape(-1, 8)
def rows(build, what):
    C, D, S, ch = sprites(build); two = lambda a, b, c: np.pad(np.hstack([D(a, c), D(b, c)]), 2); T, H = 'DR_TAIL_R', 'DR_HEAD_R'
    if what == 'fly': r = [[two((T, 0), (H, 0), 5), two((T, 1), (H, 1), 5)], [two(('DR_TURN', 0), ('DR_TURN', 1), 5), two(('DR_TURN', 2), ('DR_TURN', 3), 5)], [two(('DR_SAD', 0), ('DR_SAD', 1), 5), two(('DR_SAD', 4), ('DR_SAD', 5), 5)]]
    if what == 'inks': r = [[two((T, 1), (H, 0), c) for c in q] for q in ((1, 7, 13), (15, 10, 6))]
    if what == 'items': r = [[np.pad(S(n, c), 3) for n, c in (('GREASE', 7), ('SHIELD', 3), ('BOMB', 10))]]
    if what == 'pebbles': i = C['CH_PEBBLE']; one = [np.unpackbits(ch[k].reshape(8, 1), axis=1) for k in range(i, C['CH_PEBBLE_END'])]; r = [[np.pad(np.hstack(q), 1) * c for q, c in (([one[0]], 12), ([one[2]], 8), ([one[3], one[4]], 10), ([one[7], one[8]], 15))]]
    return np.vstack([np.hstack(q) for q in r]).astype(np.uint8)
OLDB = ROOT + '/build'; small = []
def add(n, title, cost, a, b): small.append((n, title, cost, a, b))
# 1
s = Sheet('1. A kis sárkány arca', ['A nagy képeken fehér a szarva, két nagy gömbszeme van és vigyorog;', 'játék közben félszemű, zöld fülekkel. Mostantól ugyanaz a figura.']); s.heads(); s.pair(pic(rows(OLDB, 'fly'), s=6.45), pic(rows(NEW, 'fly'), s=6.45), None)
s.pair(pic(rows(OLDB, 'inks'), s=4.3), pic(rows(NEW, 'inks'), s=4.3), 'Világos színeknél is két szemmel néz ránk:'); B = (30, 60, 200, 150)
s.pair(p('sarkany0', 'e', (20, 28, 192, 108), 670), p('sarkany0', 'u', (20, 28, 192, 108), 670), 'Ugyanaz a pillanat játék közben:'); s.pair(e('film2a_0960', (90, 70, 330, 150), 670), u('film2a_0960', (90, 70, 330, 150), 670), 'A filmekben is ez a sárkány repül:')
s.one(e('picture', (105, 88, 215, 168), s=6), down=False); s.one(e('film3b_1720', (40, 108, 150, 188), s=6), 710); s.y -= 6; s.say('Ehhez igazodik: a nyitókép és a tábortűz feje (ezek nem változnak).', INK); s.save('1-sarkany')
add(1, 'A kis sárkány arca', '1 lemezblokk', p('sarkany0', 'e', (20, 28, 192, 108), 670), p('sarkany0', 'u', (20, 28, 192, 108), 670))
# 2
s = Sheet('2. A tájékoztató négy lapja', ['Itt egyszínű a sárkány: nincs hasa, foga, szarva. Betűkből is lehet', 'fehér szeme, hasa, sárga szárnya. A levélhez bekerül maga a bödön.']); s.heads(); B = (32, 36, 352, 104)
s.pair(e('introduction_1', (30, 36, 190, 104), 670), u('introduction_1', (30, 36, 190, 104), 670)); s.pair(e('introduction_1', (190, 36, 350, 104), 670), u('introduction_1', (190, 36, 350, 104), 670), 'A levél fölött: a zsír és a szomszéd bödöne a lyuk felé repül')
s.pair(e('introduction_3', (32, 30, 352, 250), 670), u('introduction_3', (32, 30, 352, 250), 670), 'A fegyverek lapja')
L = (32, 202, 352, 236); s.pair(pic(f'{DISK}/toltes_00850.npy', L, 670), pic(f'{NEWDISK}/toltes_00850.npy', L, 670), 'Töltés közben a sárga csík nem ér bele a sárga mondatba'); s.save('2-tajekoztato'); add(2, 'A tájékoztató lapjai', '39 bájt, 0 blokk', e('introduction_1', (32, 36, 352, 210), 670), u('introduction_1', (32, 36, 352, 210), 670))
# 3
s = Sheet('3. Zsír, pajzs, bomba', ['A pajzs most lapos folt kereszttel, a zsír lapított, a bomba kőnek', 'látszik. A lap mást mutat, mint a játék: szürke bombát, kék gyűrűt.']); s.heads(); s.pair(pic(rows(OLDB, 'items'), s=7.4), pic(rows(NEW, 'items'), s=7.4))
s.pair(p('felszed', 'e', (30, 120, 230, 200), 670), p('felszed', 'u', (30, 120, 230, 200), 670), 'Ugyanaz a pillanat játék közben:'); s.pair(e('introduction_4', (32, 40, 352, 200), 670), u('introduction_4', (32, 40, 352, 200), 670), 'A tárgyak lapja: ugyanaz a pajzs és ugyanaz a bomba, mint a játékban'); s.save('3-targyak'); add(3, 'Zsír, pajzs, bomba', '0 bájt', p('felszed', 'e', (30, 110, 230, 200), 670), p('felszed', 'u', (30, 110, 230, 200), 670))
# 4
s = Sheet('4. Á É Í Ó Ú: egy sorral magasabb betűk', ['Most a hosszú ékezetes nagybetű kicsi, ezért „JáTéKOSOK” látszik.', 'Egy sorral magasabban már nagybetű. A menü felirata marad, ahogy van.']); s.heads()
s.pair(e('menu', (54, 97, 264, 197), 670), u('menu', (54, 97, 264, 197), 670)); s.pair(e('introduction_1', (40, 104, 200, 200), 670), u('introduction_1', (40, 104, 200, 200), 670)); s.pair(e('settings', (54, 46, 254, 124), 670), u('settings_below', (54, 46, 254, 124), 670)); s.save('4-betuk'); add(4, 'Á É Í Ó Ú magasabb', '0 bájt', e('menu', (54, 97, 264, 197), 670), u('menu', (54, 97, 264, 197), 670))
# 5
s = Sheet('5. Kavicsok', ['A lyukas, csipkés kavics kicsiben betűnek, szívnek látszik (v, a).', 'Tömör, szabálytalan szem: kőnek látszik, és forgás közben sem vibrál.']); s.heads(); s.pair(pic(rows(OLDB, 'pebbles'), s=11), pic(rows(NEW, 'pebbles'), s=11)); s.pair(p('kavics', 'e', (170, 20, 350, 130), 670), p('kavics', 'u', (170, 20, 350, 130), 670), 'Ugyanaz a pillanat játék közben:'); s.save('5-kavicsok'); add(5, 'Kavicsok', '0 bájt', p('kavics', 'e', (170, 20, 350, 130), 670), p('kavics', 'u', (170, 20, 350, 130), 670))
# 6
s = Sheet('6. Az eltévedt fekete lyuk (érkezés)', ['Mindenhol ferde, balról fényes Gargantua; csak itt kerek céltábla.', 'Ugyanannyi sprite, ugyanakkora hely, csak a rajza más.']); s.heads(); s.pair(e('film3a_0560', (230, 45, 340, 125), 670), u('film3a_0560', (230, 45, 340, 125), 670)); s.pair(e('film3a_0560', None, 670), u('film3a_0560', None, 670)); s.one(e('horizont_2850', (150, 80, 310, 170), 670), down=False); s.one(e('film3b_1720', (262, 100, 352, 151), 670), 710); s.say('Ehhez igazodik: a 4. pálya és a tábortűz fekete lyuka (nem változnak).', INK); s.save('6-fekete-lyuk'); add(6, 'Az eltévedt fekete lyuk', '0 bájt (27-tel kevesebb)', e('film3a_0560', (150, 45, 350, 145), 670), u('film3a_0560', (150, 45, 350, 145), 670))
# 7
s = Sheet('7. Névbeírás a toplistához', ['A műsorban az első arany, a többi ezüst; a névbeírásnál a beállítások', 'öt színe (zöld, sárga, narancs) maradt. Legyen itt is arany és ezüst.']); s.heads(); s.pair(e('a_name', (100, 70, 290, 190), 670), u('a_name', (100, 70, 290, 190), 670)); s.one(e('toplista_f7_10', (40, 20, 350, 250), 670)); s.say('Ehhez igazodik: a toplista műsora (nem változik).', INK); s.save('7-nevbeiras'); add(7, 'Névbeírás', '5 bájt, 0 blokk', e('a_name', (100, 70, 290, 190), 670), u('a_name', (100, 70, 290, 190), 670))
# all of them
s = Sheet('Minden javaslat egy lapon', ['Együtt 1 lemezblokk: az 1. oldalon 5 helyett 4 marad szabadon.']); s.heads()
for n, t, c, a, b in small: s.say(f'{n}. {t}  ·  {c}', INK, 32); s.pair(a, b)
s.save('elotte-utana')
# as it is now
def grid(im, y, names, across, s, box=(24, 14, 360, 262)):
    w, h = (box[2] - box[0]) * s, (box[3] - box[1]) * s; d = ImageDraw.Draw(im); step = (im.width - 10) / across
    for k, (n, t) in enumerate(names): x, Y = 10 + int(k % across * step), y + k // across * (h + 38); im.paste(pic((n if '/' in n else f'{E}/{n}') + '.npy', box, s=s), (x, Y + 30)); d.text((x + 2, Y + 2), t, (255, 235, 150), font(21))
    return y + ((len(names) - 1) // across + 1) * (h + 38)
PARTS = [('Indulás és menü', [(f'{DISK}/toltes_00100', 'Töltés'), ('nyelv', 'Nyelvválasztó'), (f'{DISK}/lemezforditas_00875', 'Fordítsd meg a lemezt'), ('introduction_1', 'Tájékoztató 1: levél'), ('introduction_2', 'Tájékoztató 2: irányítás'), ('introduction_3', 'Tájékoztató 3: fegyverek'), ('introduction_4', 'Tájékoztató 4: tárgyak'), ('picture', 'Nyitókép'), ('menu', 'Menü'), ('menu_for_two', 'Menü, két játékos'), ('settings', 'Beállítások'), ('toplista_f7_1', 'Toplista (F7), eleje'), ('toplista_f7_10', 'Toplista, vége'), ('a_name', 'Névbeírás')]),
 ('Pályák', [('palya1_kor1_09', '1. Csillagpor'), ('palya2_kor1_08', '2. Kőzápor'), ('palya3_kor1_07', '3. Kőáradat'), ('horizont_2850', '4. Eseményhorizont'), ('orveny1_2400', '5. Örvény'), ('palya4_kor3_06', '3. kör'), ('turn_round', 'Fordulj!'), ('zona3_3600', 'Vörös zóna'), ('ketten_2', 'Két sárkány'), ('elnyel_31', 'Elnyeli a lyuk'), ('zona3_vege_13', 'Győzelem'), ('table_of_the_round', 'Pálya statisztikája'), ('the_question', 'Folytatod?')]),
 ('Fegyverek', [(f'fegyver{c:02}_{k}', t) for c, t, k in ((0, 'Sárkánytűz', 1), (1, 'Tűzkúp', 5), (2, 'Jégsugár', 1), (3, 'Géppuska', 1), (4, 'Lézer', 3), (5, 'Plazmagolyó', 1), (6, 'Zsírrakéta', 1), (7, 'Hullám', 1), (8, 'Töltött', 5), (9, 'Akna', 5), (10, 'Célkövető', 3), (11, 'Sörét', 5))]),
 ('Filmek', [('film1a_0440', 'END1: Gargantua'), ('film1a_0640', 'END1'), ('film1a_1840', 'END1: falatozás'), ('film1a_4040', 'END1: vége?'), ('film2a_0320', 'END2: alagút'), ('film2a_0960', 'END2: odaát'), ('film3a_0320', 'END3: érkezés'), ('film3a_0560', 'END3: a kis lyuk'), ('film3b_0400', 'END4: tábortűz'), ('film3b_0920', 'END4'), ('film3b_1720', 'END4: jelvények'), ('film3c_0200', 'Búcsú'), ('film3c_0760', 'Búcsú: stáblista'), ('film3c_1720', 'Búcsú: vége')])]
im = Image.new('RGB', (6 * 682 + 10, 14000), BG); y = 16
for t, names in PARTS: ImageDraw.Draw(im).text((12, y), t, INK, font(46)); y = grid(im, y + 62, names, 6, 2) + 26
sys.path.insert(0, HERE); import sprite_lap; ImageDraw.Draw(im).text((12, y), 'Sprite-ok nagyítva: szárnycsapás, fordulás, szomorú arc, zuhanás, láng, zsír, pajzs, bomba, robbanás, kövek', INK, font(40)); q = sprite_lap.sheet(OLDB); q = Image.fromarray(RGB[q]); q = q.resize((q.width * 11, q.height * 11), 0); im.paste(q, (10, y + 64)); y += 64 + q.height + 16
im = im.crop((0, 0, im.width, y)); im.quantize(64, dither=Image.Dither.NONE).save(HERE + '/attekintes.png', optimize=True); print(im.size)
