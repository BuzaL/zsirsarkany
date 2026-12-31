# Cartridge

`make cart`, kimenet: `build/zsirsarkany.crt`. VICE-ban: `x64sc -cartcrt build/zsirsarkany.crt`. Bekapcsolás után azonnal a nyelvválasztó jön, meghajtó nem kell. Ha indításkor a C= gomb le van nyomva, a cartridge kikapcsol, és a C64 a szokásos módon indul.

**Filmnéző cartridge:** `make filmkeys`, kimenet: `build/zsirsarkany-films.crt`. Ugyanez a játék, de a menüben az F1, az F3 és az F5 a nyelvek helyett az 1., a 2. és a 3. filmet indítja; a film után a menü jön vissza. A rendes `build/zsirsarkany.crt` közben változatlan marad.

**Gombok** a menüben, a nyitóképen és a toplistán (játék közben nem): F1 a nyelvválasztó, F3 a kilenc gyors nyelv listája (1-9, vagy botkormány és tűz; F3 vagy RUN/STOP kilép), F5 a következő, F6 (SHIFT + F5) az előző ebből a sorból: magyar, urdu, angol, német, francia, spanyol, lengyel, kínai, orosz. A lista: `Makefile` `QUICK` és a `tools/langpack.js` `SHORT` sora. A nyelvválasztó után jön a bevezető; F1 után csak akkor, ha más nyelvet vagy országot választasz.

## Miért EasyFlash

- **Mentés:** a flash ROM-ba írunk, külön eszköz nem kell hozzá. A Magic Desk olcsóbb és egyszerűbb, de csak olvasható: ott lemezre kellene menteni.
- **Méret:** a játék 160 KB-ot foglal, a filmek és a nyelvek fájljai további bankokat, a `.crt` összesen 353 KB. A valódi kártya 1 MB-os. A mentésnek külön 64 KB-os törölhető rész kell.
- **Hol megy:** VICE-ban kipróbálva. A 1541 Ultimate leírása szerint az EasyFlash minden változatán megy, a saját flash-meghajtóját teszi a miénk helyére; a módosított `.crt`-t ott kézzel kell elmenteni (Save Cartridge). A Kung Fu Flash listájában is szerepel az EasyFlash. **Valódi gépen, Ultimate-en és Kung Fu Flash-en még nem próbáltuk.**

## Mi hol van

16 KB-os bankok, `$8000`-`$BFFF` (`$01` = `$37`). A helyeket a `tools/cart.js` osztja ki, a pontos számokat ki is írja (itt: 2026-12-30).

| Tartalom | Méret |
|---|---|
| játék, csomagolatlanul (0,5 s alatt átmásolódik) | kb. 46 KB |
| 72 nyelv a játéknak, kicsomagolóval | kb. 37 KB |
| nyelvválasztó, zászlók | kb. 24 KB |
| nyitókép csomagolatlanul, fekete lyuk, toplista-műsor | kb. 24 KB |
| bevezető, filmtöltő | kb. 8 KB |
| indító és flash-meghajtó (0. bank vége), tartalomjegyzék (0. bank eleje) | kb. 2,5 KB |
| a 16. banktól: négy film | kb. 75 KB |
| mögöttük a nyelvek fájljai, mint a lemezen: a bevezető és a filmek ezekből veszik a szövegüket | kb. 121 KB |

A 8-15. bank `$8000`-`$9FFF` része a mentéseké. A fekete lyuk végig a memóriában van, a nyitókép mindig a ROM-ból jön: 64 bájtos darabokban, két megszakítás között (`cart_fetch`), így a zene nem akad meg. Kör közben semmi sem töltődik.

## A nyelvek együtt

`tools/langpack.js` csomagol, `src/unlang.s` bont ki. Ezt csak a cartridge használja; a lemezen minden nyelvnek saját fájlja van (`JATEKMOTOR.md`).

| Módszer, mind a 72 nyelv | Bájt | |
|---|---|---|
| külön fájlok, mint most | 68 927 | 100% |
| külön fájlok, erősebb tömörítővel | 56 269 | 82% |
| minden betűkép egyszer, a szövegek külön | 50 007 | 73% |
| egy közös Huffman-tábla, ismétlések nélkül | 48 743 | 71% |
| közös táblák + ismétlések, nyelvenként külön | 41 419 | 60% |
| **ugyanez, egy rokon nyelvre támaszkodva** | **35 535** | **52%** |
| két lépcsőben rokon nyelvre támaszkodva | 33 594 | 49% |
| összehasonlításul: `xz`, az egész egyben | 34 856 | 51% |

Egy nyelvhez kell: a saját darabja (átlag 403, legfeljebb 569 bájt), a rokonáé, a táblák (legfeljebb 520 bájt) és az írás betűképei (legfeljebb 822). A kibontás kb. 7 KB szabad memóriát használ (ebből 1755 a program), és átlag 0,9 s. A fordítás minden nyelvet visszabont, és bájtra összeveti a `lang-xx.prg`-vel.

## Mentés

80 bájtos rekord: nyelv, menübeállítások, egyéni mód, toplista, ellenőrző bájt. Mindig a cartridge saját RAM-jában is ott van (`$DF20`), ezért F1, nyelvváltás és reset után is megmarad. Új pontszámnál vagy beállításnál a flash-be is kerül, az előző rekord mögé: 0,05 s. Kb. 800 mentés után megtelik; ekkor törli az egészet (kb. 1 s csend) és elölről kezdi. Ha nem írható, a RAM-példány marad.

A flash-meghajtó (`src/eapi.s`) saját program az EasyFlash szokásos EAPI felületével, Am29F040 típusú chiphez.

## Időmérés (VICE) és próba

Bekapcsolástól a nyelvválasztóig 1,1 s; választástól a nyitóképig 1,9 s; a bevezetőig 1,6 s; F1: 1,2 s; F5 / F6: 1,5 s (ebből 1,2 s a felirat).

`python3 test/cart.py [play] [keys] [list] [intro] [table] [all] [save] [drive]`: egy kör, gombok, F3 listája, bevezető, reset, mind a 72 nyelv, mentés kikapcsolás után, tele flash, meghajtóval és nélküle.
