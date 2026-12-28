# Zsírsárkány: ki mit csinált, mi honnan jön

**Írta: BLZ és Claude.** A történet, a hangulat és a játékötletek (űrjáték C64-re, fekete lyuk, hosszú lövedék, kavicsok karakterből, két sárkány, premix lövéshang, megfordulás, görbülő lövés, piros átesési vonal, HP és pajzs, nehézségi módok, keret, nyelvválasztó): BLZ. Program, zene, grafika: Claude, BLZ irányításával.

**Idegen programkód, kép, hangminta vagy dallam nincs a játékban.** Az alábbi forrásokból ötlet, módszer vagy mérce jött. Ha egy szerzőt vagy licencet nem tudtunk ellenőrizni, azt odaírtuk.

## Ötletek és módszerek a játékhoz

| Mit | Hol | Forrás és szerző |
|---|---|---|
| Sávokra osztott sprite-ok, sávonként rögzített megszakítással | `src/game/irq.s`, `rocks.s` | Mike Dailly: C64 Blood Money, part 3 (2024), https://lemmings.info/c64-blood-money-part-3-sprites . Ő a Ballistix régebbi megoldását írja le, a módszert Andrew Braybrooknak tulajdonítja. Kód nem került át |
| Háttérismeret a rendezéses multiplexerről (végül nem ezt használjuk) | tervezés | Lasse Öörni (Cadaver): Sprite multiplexing, https://cadaver.github.io/rants/sprite.html ; licenc nincs megadva |
| Áttekintés arról, meddig jutottak mások (36 sprite) | tervezés | Fabrizio Caruso, Flavio Pasqualin, Antonino Porcino: C64_Multiplexer_C_LIB, https://github.com/Fabrizio-Caruso/C64_Multiplexer_C_LIB . Kód nem került át |
| Megfordulás menet közben | `ship.s` | Az Uridium (Andrew Braybrook, 1986) mintájára, BLZ ötlete. A rajz és a program saját |
| Alsó és felső keret nyitása | `irq.s` | Közismert C64-es trükk (24/25 soros mód váltása a 249. sorban). BLZ egy Rabies nevű demót is küldött mintának, de a linket nem sikerült megnyitni, abból semmi nincs benne |
| Hangmagasság-csúsztatás, arpeggio, dob a szólamok között | `src/music/` | A 80-as évek SID-zenéinek közös eszközei. Saját lejátszó, kód máshonnan nincs |

## Grafika

A nyitókép: `gfx/title/`, a rajzlapok: `gfx/sheets/`. Mindkettő saját 3D-s számításból és kézi rajzból készült. Az összes felhasznált módszer és cikk ott van felsorolva: [`gfx/title/NOTES.md`](gfx/title/NOTES.md) és [`gfx/sheets/NOTES.md`](gfx/sheets/NOTES.md). A fontosabbak:

- Fekete lyuk: J.-P. Luminet (1979), https://ui.adsabs.harvard.edu/abs/1979A&A....75..228L/abstract ; O. James, E. von Tunzelmann, P. Franklin, K. S. Thorne (2015), https://arxiv.org/abs/1502.03808 ; A. Riazuelo, https://arxiv.org/abs/1511.06025
- Színek: Colodore-paletta, Philip „Pepto” Timmermann, https://www.colodore.com (a szerző nevét hálózaton nem tudtuk megerősíteni)
- Színtávolság: OKLab, Björn Ottosson (közkincs)
- Pontozás: B. E. Bayer (1973); választható még: R. Ulichney, R. Floyd és L. Steinberg, M. Analoui és J. Allebach
- Árnyék az élek mögött: T. Luft, C. Colditz, O. Deussen (2006). Távolságfüggvények: John C. Hart (1996), Inigo Quilez, https://iquilezles.org

Betűk és térkép:

| Mi | Honnan | Szerző, licenc |
|---|---|---|
| Kínai (egyszerűsített) jelek | Miseki Bitmap 1.15.2, https://github.com/ItMarki/MisekiBitmap | Mark Li, SIL OFL 1.1 |
| Kínai (hagyományos) jelek | BoutiqueBitmap7x7, https://github.com/scott0107000/BoutiqueBitmap7x7 | Cen-cyun / Luke Liu, szabadon használható, módosítható, terjeszthető |
| Koreai és japán jelek | GalmuriMono7 2.40.3, https://github.com/quiple/galmuri | Lee Minseo, SIL OFL 1.1 |
| Thai, grúz, örmény, etióp, dévanágari, bengáli betűk, kisebbre húzva | GNU Unifont 15.1.01, https://unifoundry.com/unifont/ | Roman Czyborra, Paul Hardy és mások, SIL OFL 1.1 |
| Az arab betűk elrendezése | Unscii 8x8, http://viznut.fi/unscii/ (közkincs), amely a Sakhr MSX gépek betűit követi | viznut; a miénk saját rajz |
| Latin, cirill, görög, héber, vietnami betűk, zászlók | saját rajz | |
| Világtérkép a földgömbhöz | Natural Earth (közkincs), a world-atlas 2.0.2 csomagból | world-atlas: Mike Bostock, ISC |

Az OFL szövege: `gfx/OFL.txt`. Ha a játékot továbbadod, ez is járjon vele.

A nem latin írások régi gépeken: a japán C64 és a VIC-1001 katakanája, az MSX arab, koreai és orosz betűkészletei adták az ötletet.

A cikkek egy részét közismert alapműként, emlékezetből soroltuk fel, nem mindet nyitottuk meg.

## Zene

Saját szerzemény. A dallamot kb. 20 900 darabbal vetettük össze (music21-gyűjtemény, VGMIDI, POP909, Nottingham). Erős egyezés nem volt. A leghasonlóbbak, mind gyenge vagy gyenge-közepes:

1. Hide and Go Seek (ír jig, O'Neill 1903): az első 9 hang lépései, más ritmussal
2. Gerudo Valley (Zelda: Ocarina of Time): csak az akkordmenet
3. St. Elmo és Shunster's hornpipe (Ryan's Mammoth Collection): skála és akkordbontás
4. Muss i denn (német népdal): a befejezés első 6 hangja
5. Fatalize (Tales of Symphonia), Tell the Truth 2001 (Phoenix Wright): a cikázó technika

A HVSC SID-archívumot nem néztük át, hangfelismerőt nem futtattunk. Ez nem jogi vélemény, és nem bizonyítja az eredetiséget.

## Eszközök (nem részei a játéknak)

| Eszköz | Mire | Szerző, licenc |
|---|---|---|
| cc65 (ca65, ld65) 2.19 | fordítás | Ullrich von Bassewitz és mások, zlib |
| VICE 3.7.1 | próba, lemezkép (`c1541`), film | a VICE csapata, GPL |
| MEGA65 Open ROMs | a VICE indítása a próbákhoz | Paul Gardner-Stephen, Roman Standzikowski, LGPL 3 |
| sidplayfp 2.6.2 (libsidplayfp, reSIDfp) | a zene lemérése, MP3 | Leandro Nini, Simon White, Dag Lem, Antti Lankila és mások, GPL |
| py65 | processzoridő mérése | Mike Naberezny és mások, BSD |
| Node.js, Python, numpy, Pillow, gcc, ffmpeg | képek, mérések, film | saját nyílt licencük szerint |
| music21 10.5.2 | zeneelemzés | Michael Scott Asato Cuthbert és mások, BSD |

## Böngészős változat

Az emulátormag (6510, VIC-II, SID, CIA) és az oldal saját munka, a `webc64/` mappában. Commodore ROM nincs benne. A részletes lista: `webc64/CREDITS-web.md`. A fontosabbak:

- A JavaScript-tartalék elején a `wasm2js` program segédkódja van: Binaryen, WebAssembly Community Group, https://github.com/WebAssembly/binaryen , Apache-2.0
- A VIC-II működéséhez: Christian Bauer: The MOS 6567/6569 video controller (VIC-II) and its application in the Commodore 64
- Színek: Pepto PAL-paletta, Philip Timmermann, https://www.pepto.de/projects/colorvic/

A tömörítő (`tools/pack.js`, `src/unpack.s`) saját, LZ77-alapú módszerrel.
