# Zsírsárkány: C64-játék és zene

Írta: BLZ és Claude. PAL Commodore 64, régi SID (6581).

**Menü:** fel-le választ sort, jobbra-balra állít, a tűzgomb indít. Játék közben a RUN/STOP visz vissza ide. 15 másodperc tétlenség után megjelenik a nyitókép, aztán újra a menü.

Egy játékos: joystick a 2-es portban, vagy W A S D és szóköz. Két játékos: a második joystick az 1-es portban. Ha az egyik sárkány kiesik, a társa egy zsírcseppel visszahozhatja.

**Irányítás:** a sárkány arra lő, amerre néz. Megfordulás: húzd a botot az orrával ellentétes irányba, és közben nyomd meg a tüzet. Ha előbb tartod a tüzet, és utána mozogsz, nem fordul meg.

**A vége:** a fekete lyuk egyre jobban húz, és csak előre repülve van elég ereje a sárkánynak. Jobbról piros vonal indul: aki mögé kerül, elveszett. Ha a vonal megtette a képernyő 75%-át, a pálya kész, és jön a következő, nehezebb kör.

| Fájl | Mi ez |
|---|---|
| `build/zsirsarkany.d64` | lemezkép: `LOAD"*",8,1` majd `RUN`, a loaderben nyelvet lehet választani; a `ZENE` program csak a zenét játssza |
| `build/game.prg` | a játék egy fájlban (magát csomagolja ki). Loader nélkül, például kazettáról indítva magyarul szól |
| `build/lang-hu.prg`, `-en`, `-de`, `-fr`, `-es`, `-it` | a szövegek nyelvenként, kb. 0,6 KB; a loader a `$0400` címre tölti a játék előtt |
| `build/zsirsarkany.sid` | a zene SID-lejátszóba: 1 = az egész, 2-5 = a négy rész |

## Mit hol lehet átírni?

Átírás után `make`, és kész az új lemez.

| Mit | Hol |
|---|---|
| Sebesség, HP, sebzés, lövés, pontok, vonal | `src/game/settings.inc` |
| Mi mikor jön, a három nehézség, a lyuk mérete, helye, húzóereje | `src/game/level.s` |
| Szövegek nyelvenként | `src/texts/hu.txt` és társai; új nyelv: új fájl, plusz a kódja a `Makefile` `LANGS` sorába és a `tools/loaderfont.js`-be. A szövegek hossza szabadon változhat (egy sor legfeljebb 40 betű) |
| Sziklák, robbanás, bolygó, lyuk, forduló sárkány | `gfx/sheets/*.png`, bármelyik rajzprogrammal, lásd ott a `NOTES.md`-t |
| A sárkány, a pajzs, a betűk | `gfx/ship.txt`, `gfx/small.txt`, `gfx/font.txt` |
| Nyitókép | `gfx/title/`, csere: `tools/title.js` |
| Választható sárkányszínek | `dragon_colours` a `src/game/title.s` elején, a nevük a szövegfájlokban |
| Hangok, akkordok, tempó | `tools/song/1-slow.js`, `2-fast.js`, `3-hole.js`, `4-end.js`; dobminta: `tools/song.js` |
| Hangszínek, szűrő, vibrato, lövéshang | `src/music/instruments.s` |
| Memóriatérkép | `cfg/game.cfg` |

Ha a lyuk részébe új ütemet írsz, a `level.s` négy `hole_...` táblázatához is kell egy-egy oszlop. Ha elfelejted, a fordítás szól.

Források és szerzők: [`CREDITS.md`](CREDITS.md).

A motor felépítése: `docs/JATEKMOTOR.md`. Generált, kézzel ne módosítsd: `src/music/data.s` és minden a `build/` mappában.

## Fordítás

    make          # minden: játék, zeneprogram, .sid, .d64
    make run      # indítás VICE-ban
    make test     # a zene lemérése emulált 6581-en

Kell hozzá: ca65/ld65 (cc65 csomag, zlib licenc), Node.js (MIT), make, és a VICE `c1541` programja (GPL). A játékban idegen kód nincs.

## Próbák (Python, numpy, VICE)

    python3 test/load.py 0 2 god     # robot játszik valódi joystick-jelekkel; hány képkocka késett
    python3 test/sprites.py 0 2      # minden sprite-képpont összevetése azzal, amit a játék kért
    python3 test/languages.py ki     # kép a menüről, a játékról és a játék végéről mind a hat nyelven
    python3 test/profile.py 0 2 16   # mennyi idő jut a képkocka egyes részeire (kör, játékosok, ütem)
    python3 test/record.py ki.json 277                                        # robotmenet felvétele
    python3 test/vicetools/film.py build/game-raw.prg ki.json ki.mp4 74 f150  # film hanggal

A C64 ROM-ok helyét a `C64_ROMS` környezeti változó adja meg.
