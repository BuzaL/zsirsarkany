# Zsírsárkány: C64-játék és zene

PAL Commodore 64, régi SID (6581). Joystick a 2-es portban, vagy W A S D és szóköz.

| Fájl | Mi ez |
|---|---|
| `build/zsirsarkany.d64` | lemezkép: `LOAD"ZSIRSARKANY",8` majd `RUN`; a `ZENE` program csak a zenét játssza |
| `build/zsirsarkany.prg` | a játék egy fájlban (kb. 16,6 KB, magát csomagolja ki) |
| `build/zsirsarkany.sid` | a zene SID-lejátszóba |

## Mit hol lehet átírni?

Átírás után `make`, és kész az új lemez.

| Mit | Hol |
|---|---|
| Sebesség, életek, lövés, pontok, színek | `src/game/settings.inc` |
| Mi mikor jön: sűrűség, nagy sziklák esélye, a lyuk mérete, helye, húzóereje | `src/game/level.s` |
| Szövegek (ékezettel) | `src/texts.txt` |
| A sárkány, a zsírcsepp és a betűk rajza | `gfx/ship.txt`, `gfx/small.txt`, `gfx/font.txt` |
| Sziklák, robbanás, bolygó, lyuk, felirat (számított rajz) | `tools/gfx.js`, a tetején a számokkal |
| Hangok, akkordok, dobminta, tempó | `tools/song.js` |
| Hangszínek, szűrő, vibrato, hangeffektek | `src/music/instruments.s` |
| Memóriatérkép | `cfg/game.cfg` |

A motor felépítése: `docs/JATEKMOTOR.md`. Generált, kézzel ne módosítsd: `src/music/data.s` és minden a `build/` mappában.

## Fordítás

    make          # minden: játék, zeneprogram, .sid, .d64
    make run      # indítás VICE-ban
    make test     # a zene lemérése emulált 6581-en

Kell hozzá: ca65/ld65 (cc65 csomag, zlib licenc), Node.js (MIT), make, és a VICE `c1541` programja (GPL). A játékban idegen kód nincs.

## Próbák (Python, numpy, VICE)

    python3 test/load.py 0 god       # robot játszik valódi joystick-jelekkel; hány képkocka késett
    python3 test/sprites.py 0        # minden sprite-képpont összevetése azzal, amit a játék kért
    python3 test/record.py ki.json 277                                        # robotmenet felvétele
    python3 test/vicetools/film.py build/game-raw.prg ki.json ki.mp4 74 f150  # film hanggal

A C64 ROM-ok helyét a `C64_ROMS` környezeti változó adja meg.
