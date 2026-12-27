# A nyitókép

Eredeti kép a játékhoz (BLZ és Claude). Minden képpontját a `title3d.c` számolja képletekből: nincs benne letöltött kép, 3D-modell, betűkészlet vagy más játék figurája. A sárkány a játék saját hőse (`gfx/ship.txt` nyomán), a felirat betűi ehhez a képhez készültek.

| Fájl | Mi ez |
|---|---|
| `title-render.png` | a számolt kép, 1280x800 |
| `title-c64.png`, `title-c64-3x.png` | ahogy a C64 mutatja, 320x200 és háromszoros nagyításban |
| `bitmap.bin` | 8000 bájt, többszínű bitkép (Koala-sorrend) |
| `screen.bin` | 1000 bájt, képernyő-RAM: `%01` a felső, `%10` az alsó négy bit |
| `colour.bin` | 1000 bájt, szín-RAM: `%11` |
| `title3d.c` | a kép programja |
| `title.opts` | az átalakító beállításai ehhez a képhez |
| `viewer.s` | próbaprogram: bitkép $E000, képernyő $C400, 3-as VIC-bank |

**Háttérszín és keret: 0 (fekete).** VIC: `$D011=$3B`, `$D016=$18`, `$D018=$18`, `$DD00` alsó két bitje 0. Sprite nincs a képben. A bitkép a `$FF3F` címig tart, a `$FFFA`-tól induló vektorokhoz nem ér hozzá. A 10000 bájt deflate-tel kb. 5,2 KB.

## Újraszámolás és csere (a projekt mappájából)

    gcc -O3 -march=native -ffast-math -fopenmp gfx/title/title3d.c -o /tmp/title3d -lm
    /tmp/title3d /tmp/title.ppm 1280 3          # néhány perc; próbához elég: 640 2
    ffmpeg -i /tmp/title.ppm gfx/title/title-render.png
    node tools/title.js gfx/title/title-render.png gfx/title @gfx/title/title.opts

Más kép: `node tools/title.js sajat.png mappa`. Bármilyen méretű, nem váltottsoros (interlaced) PNG jó. A `title.opts`-ot ilyenkor hagyd el, mert abban ennek a képnek a részletei vannak. A kapcsolók leírása a `title.js` elején van.

## Mi alapján készült

A módszereket magunk programoztuk le, idegen kód nincs benne. A cikkek a módszer forrásai, szöveg vagy kód nem került át belőlük.

| Mit | Hol | Forrás |
|---|---|---|
| A 16 szín RGB-értéke (alap) | `title.js` | Colodore-paletta, Philip „Pepto” Timmermann, https://www.colodore.com/ ; az értékek a VICE `colodore.vpl` fájljából (a VICE GPL) |
| A választható másik paletta | `title.js` | Pepto PAL-paletta, ugyanő, http://www.pepto.de/projects/colorvic/ ; a VICE `pepto-pal.vpl` fájljából |
| Érzékelés szerinti színtávolság | `title.js` | OKLab, Björn Ottosson, 2020, közkincs (public domain); a két átszámító mátrix innen való |
| Fényelhajlás | `title3d.c`, `sky` | a Schwarzschild-téridő fénypályái (Binet-egyenlet, tankönyvi fizika); a témáról: A. Riazuelo: Seeing relativity I., https://arxiv.org/abs/1511.06025 |
| Fényesebb, felénk forgó korongoldal | `title3d.c`, `sky` | relativisztikus Doppler-hatás és gravitációs vöröseltolódás, tankönyvi fizika |
| Testek távolságfüggvényből, sugárléptetés | `title3d.c` | sphere tracing, John C. Hart, 1996; a lágy összeolvasztás és a gyors ellipszoid közismert képletei Inigo Quilez nyomán, https://iquilezles.org/ |
| Sötét szegély a közelebbi élek mögött | `title3d.c`, `main` | T. Luft, C. Colditz, O. Deussen: Image enhancement by unsharp masking the depth buffer, SIGGRAPH 2006 |
| Rendezett pontozás (ez van a képen) | `title.js` | Bayer-mátrix, B. E. Bayer, 1973 |
| Választható pontozások | `title.js` | void-and-cluster, R. Ulichney, 1993; hibaszétosztás, R. Floyd és L. Steinberg, 1976 |
| Képpontonkénti finomítás | `title.js` | direct binary search, M. Analoui és J. Allebach, 1992 |

Ami nem fizika, hanem rajz: a korong színei a C64 barna–narancs–sárga–fehér sorát követik, a Doppler-hatás a valódinál gyengébb, a fotongyűrű vastagabb, a nagyobb csillagok és a sárkány fényei kézzel elhelyezettek.

Eszközök: gcc, Node.js, ffmpeg, cc65 (`viewer.s`), VICE 3.7.1. A VICE képe képpontra egyezik a `title-c64.png`-vel.
