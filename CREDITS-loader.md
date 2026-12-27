# A gyorstöltő forrásai

A C64 és a meghajtó programja (`src/fastload.s`, `src/drive1541.s`) és a próbákhoz írt pót-ROM (`test/drive/stubrom.s`) saját munka: Claude, BLZ kérésére. Kódot máshonnan nem vettünk át. Commodore ROM-ot nem töltöttünk le és nem használtunk, a ROM listáját tartalmazó könyvet, tárolót nem nyitottuk meg.

| Mit vettünk belőle | Forrás | Szerző | Licenc |
|---|---|---|---|
| A meghajtó memóriatérképe, a két VIA lábai, `$1802` és `$1C02` alapértéke, `$22` = a fej sávja | Commodore 1541 drive memory map, https://sta.c64.org/cbm1541mem.html | a lapon nincs megadva | a lapon nincs megadva |
| A soros busz lépései és idői | Commodore Peripheral Bus, Part 4: Standard Serial, https://www.pagetable.com/?p=1135 | Michael Steil | a lapon nincs megadva |
| 26, 28, 30, 32 ciklus jut egy bájtra; az ötlet, hogy a GCR-kódot eltolás nélkül, maszkolva is lehet táblaindexnek használni, és több tábla elfér egymás hézagaiban | GCR decoding on the fly, https://www.linusakesson.net/programming/gcr-decoding | Linus Åkesson; Krill és Ninja munkájára hivatkozik | a lapon nincs megadva |
| Ugyanerről összefoglaló, sebességbecslés | GCR decoding on the fly on the 1541, https://scammerslair.blogspot.com/2019/11/gcr-decoding-on-fly-on-1541.html | több idézett szerző | a lapon nincs megadva |
| Áttekintés a gyorstöltőkről, a két bit egyszerre módszer | Fast loader, https://en.wikipedia.org/wiki/Fast_loader | a Wikipédia szerzői | CC BY-SA |
| A KERNAL-hívások viselkedése a próbákban | MEGA65 Open ROMs, forrás és bináris, https://github.com/MEGA65/open-roms | Paul Gardner-Stephen, Roman Standzikowski és mások | LGPL 3 |

A GCR-kódtábla, a `.d64` és a `.g64` formátum, a sebességzónák, az `M-R`, `M-W`, `M-E` parancs és a két bites átvitel elve közismert, ezeket emlékezetből írtuk, külön forrást nem nyitottunk meg hozzájuk. A mintának kért régi „Very Soft Load” programot nem láttuk, abból semmi nincs benne.

A próbák eszköze: VICE 3.7.1 (a VICE csapata, GPL), cc65 (Ullrich von Bassewitz és mások, zlib), Python (PSF).
