# Zsírsárkány: ki mit csinált, mi honnan jön

**Írta: BLZ és Claude.** A történet, a hangulat és a játékötletek: BLZ. Program, zene, grafika: Claude, BLZ irányításával. Angolul: [`CREDITS.en.md`](CREDITS.en.md).

A játék, a gyorstöltő, a tömörítő, a zenelejátszó és a böngészős emulátor saját munka. Átvett program csak egy van: a `wasm2js` segédkódja a böngészős változatban. Átvett kép, hangminta vagy dallam nincs. **Commodore ROM sehol nincs benne**, sem a C64-é, sem az 1541-é.

Ez a lista csak azt tartalmazza, amit a mostani forrás tényleg használ. Ha egy adatot nem tudtunk ellenőrizni, oda van írva.

## Átvett anyagok és licencük

| Mi | Hol | Honnan | Szerző, licenc |
|---|---|---|---|
| Egyszerűsített kínai jelek | `gfx/font-zh.hex` | Miseki Bitmap 1.15.2, https://github.com/ItMarki/MisekiBitmap | © 2023-2024 Mark Li, SIL OFL 1.1 |
| Hagyományos kínai jelek | `gfx/font-tw.hex` | BoutiqueBitmap7x7, https://github.com/scott0107000/BoutiqueBitmap7x7 , a MisakiGothic alapján | © 2020-2022 Cen-cyun Liu (Luke Liu), © 2002-2019 Num Kadoma, SIL OFL 1.1 |
| Japán és koreai jelek | `gfx/font-ja.hex`, `gfx/font-ko.hex` | GalmuriMono7 2.40.3, https://github.com/quiple/galmuri | © 2019-2025 Lee Minseo, SIL OFL 1.1 |
| Thai, etióp, dévanágari, bengáli betűk, kisebbre húzva | `gfx/font-thai.txt`, `-devanagari`, `-bengali`, `gfx/font-am.hex` | GNU Unifont 15.1.01, https://unifoundry.com/unifont/ | © 1998-2023 Roman Czyborra, Paul Hardy és mások, SIL OFL 1.1 |
| Grúz és örmény betűk, a formák nyomán újrarajzolva | `gfx/font-georgian.txt`, `gfx/font-armenian.txt` | GNU Unifont 15.1.01, https://unifoundry.com/unifont/ | © 1998-2023 Roman Czyborra, Paul Hardy és mások, SIL OFL 1.1 |
| A földgömb partvonalai | `gfx/world.txt` | Natural Earth, a world-atlas 2.0.2 csomagból | Natural Earth: közkincs; world-atlas: Mike Bostock, ISC |
| Segédkód a böngészős változat JavaScript-magjában (base64-olvasó, memóriakezelés) | a fordítás teszi az oldalba | `wasm2js`, Binaryen 108, https://github.com/WebAssembly/binaryen | WebAssembly Community Group, Apache 2.0 |

Az OFL szövege és a betűk szerzői jogi sorai: [`gfx/OFL.txt`](gfx/OFL.txt). Az Apache 2.0 szövege: [`webc64/licenses/Apache-2.0.txt`](webc64/licenses/Apache-2.0.txt). Ha továbbadod a játékot, ezek is járjanak vele. A betűkből készült `gfx/` fájlok az OFL alatt maradnak, és nem szabad önmagukban eladni őket.

A latin, cirill, görög, héber, vietnami, arab és afrikai betűk, a zászlók, a sárkány, a sziklák, a bolygó, a fekete lyuk és a nyitókép saját rajz vagy saját számítás. Az arab betűk elrendezéséhez az Unscii 8x8 (viznut, közkincs, http://viznut.fi/unscii/) volt a minta.

## Ötletek és módszerek (kód nem került át)

**Játék**

- Sávokra osztott sprite-ok, sávonként rögzített megszakítással (`irq.s`, `rocks.s`): Mike Dailly: C64 Blood Money, part 3, https://lemmings.info/c64-blood-money-part-3-sprites . Ő a módszert Andrew Braybrooknak tulajdonítja.
- Megfordulás repülés közben (`ship.s`): az Uridium mintájára (Andrew Braybrook, 1986), BLZ ötlete.
- A keret kinyitása a 24 és 25 soros mód váltásával, hangmagasság-csúsztatás, arpeggio, dob a szólamok között: közismert C64-es fogások.

**Gyorstöltő**

- A meghajtó memóriatérképe, a két VIA lábai, `$1802` és `$1C02` alapértéke: Commodore 1541 drive memory map, https://sta.c64.org/cbm1541mem.html (szerző nincs megadva).
- A soros busz lépései és idői: Michael Steil: Commodore Peripheral Bus, Part 4, https://www.pagetable.com/?p=1135 .
- A GCR-kód eltolás nélküli, táblázatos szétszedése olvasás közben: Linus Åkesson: GCR decoding on the fly, https://www.linusakesson.net/programming/gcr-decoding .
- A GCR-kódtábla, a lemezkép-formátumok, az `M-R`, `M-W`, `M-E` parancs és a két bites átvitel elve közismert, ezeket emlékezetből írtuk.

**Kép**

- A 16 szín értéke: Colodore-paletta, Philip „Pepto” Timmermann, https://www.colodore.com , a VICE `colodore.vpl` fájljából.
- Színtávolság: OKLab, Björn Ottosson (közkincs). Pontozás: B. E. Bayer (1973). Képpontonkénti finomítás: M. Analoui és J. Allebach (1992).
- Fekete lyuk: fénypályák Schwarzschild-téridőben, tankönyvi fizika. A látvány mintája: J.-P. Luminet (1979), https://ui.adsabs.harvard.edu/abs/1979A&A....75..228L/abstract ; O. James, E. von Tunzelmann, P. Franklin, K. S. Thorne (2015), https://arxiv.org/abs/1502.03808 ; A. Riazuelo, https://arxiv.org/abs/1511.06025 .
- Testek: sugárléptetés távolságfüggvényekkel, John C. Hart (1996), Inigo Quilez, https://iquilezles.org . Árnyék az élek mögött: T. Luft, C. Colditz, O. Deussen (2006). Zaj: Ken Perlin (2002). Poros felszín fénye: Lommel-Seeliger-képlet.

A részletek: [`gfx/title/NOTES.md`](gfx/title/NOTES.md), [`gfx/sheets/NOTES.md`](gfx/sheets/NOTES.md). A cikkek egy részét közismert alapműként, emlékezetből soroltuk fel, nem mindet nyitottuk meg.

**Böngészős emulátor**

- A 6510, a VIC-II, a SID és a CIA működése: közismert hardverleírások, elsősorban Christian Bauer: The MOS 6567/6569 video controller (VIC-II) and its application in the Commodore 64, és a 6581 adatlapja.
- A finom időzítést és a szűrő számait a VICE 3.7.1 viselkedésének mérése adta: ugyanaz a próbaprogram futott mindkettőben. A VICE és a benne lévő reSID forráskódjából semmi nem került át.
- Az oldal 16 színe a „Pepto” PAL-paletta nyomán, Philip Timmermann, https://www.pepto.de/projects/colorvic/ . Hogy a számok melyik közlésből valók, azt nem tudtuk ellenőrizni.

## Zene

A zene licence CC BY 4.0: [`LICENSE-MUSIC.md`](LICENSE-MUSIC.md). Saját szerzemény. A dallamot kb. 20 900 darabbal vetettük össze (a music21 gyűjteménye, VGMIDI, POP909, Nottingham), és erős egyezés nem volt. A HVSC SID-archívumot nem néztük át, hangfelismerőt nem futtattunk. Ez nem jogi vélemény, és nem bizonyítja az eredetiséget.

## Eszközök (nem részei a játéknak)

| Mire | Eszköz |
|---|---|
| Fordítás | cc65 (ca65, ld65; Ullrich von Bassewitz és mások, zlib), Node.js (MIT), make |
| Lemezkép, próbák, film | VICE és `c1541` (a VICE csapata, GPL), ffmpeg |
| ROM a VICE-próbákhoz | MEGA65 Open ROMs (Paul Gardner-Stephen, Roman Standzikowski és mások, LGPL 3) |
| Zene lemérése, hangfájlok | sidplayfp (Leandro Nini, Simon White, Dag Lem, Antti Lankila és mások, GPL), SciPy (BSD) |
| Processzoridő | py65 (Mike Naberezny és mások, BSD) |
| Képek, mérések | Python, NumPy, Pillow, gcc |
| A böngészős mag fordítása | clang és lld (Apache 2.0, LLVM-kivétellel), Binaryen (Apache 2.0) |
| A böngészős oldal próbái | Playwright (Apache 2.0), Chromium, WebKitGTK |
