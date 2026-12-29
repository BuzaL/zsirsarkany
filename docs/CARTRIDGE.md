# Cartridge

`make cart`, kimenet: `build/zsirsarkany.crt`. VICE-ban: `x64sc -cartcrt build/zsirsarkany.crt`. Bekapcsolás után azonnal a nyelvválasztó jön, meghajtó nem kell. Ha indításkor a C= gomb le van nyomva, a cartridge kikapcsol, és a C64 a szokásos módon indul.

**Gombok** a menüben, a nyitóképen és a toplistán (játék közben nem): F7 vissza a nyelvválasztóba, F3 / F5 a következő / előző nyelv ebből a sorból: magyar, urdu, angol, német, francia, spanyol, lengyel, kínai, orosz. A lista a `tools/langpack.js` `SHORT` sorában írható át. A toplistáról váltva a menü jön.

## Miért EasyFlash

- **Mentés:** a flash ROM-ba írunk, külön eszköz nem kell hozzá. A Magic Desk olcsóbb és egyszerűbb, de csak olvasható: ott lemezre kellene menteni.
- **Méret:** minden belefér 128 KB-ba (8 bank); 64 KB kevés lenne. A mentésnek külön 64 KB-os törölhető rész kell, ezt a Magic Desk 128 KB-ja nem adja. A valódi EasyFlash kártya 1 MB-os, a többi üres marad.
- **Hol megy:** VICE-ban kipróbálva. A 1541 Ultimate leírása szerint az EasyFlash minden változatán megy, a saját flash-meghajtóját teszi a miénk helyére; a módosított `.crt`-t ott kézzel kell elmenteni (Save Cartridge). A Kung Fu Flash listájában is szerepel az EasyFlash. **Valódi gépen, Ultimate-en és Kung Fu Flash-en még nem próbáltuk.**

## Mi hol van

16 KB-os bankok, `$8000`-`$BFFF` (`$01` = `$37`). A helyeket a `tools/cart.js` osztja ki, a pontos számokat ki is írja (itt: 2026-12-29).

| Tartalom | Bájt |
|---|---|
| játék, csomagolatlanul (0,5 s alatt átmásolódik) | 45 789 |
| 72 nyelv | 35 349 |
| nyelvválasztó, zászlók | 23 999 |
| nyitókép csomagolatlanul, fekete lyuk | 14 668 |
| indító és flash-meghajtó (0. bank vége, `$B800`-tól), nyelvkicsomagoló, tartalomjegyzék (0. bank eleje) | 4 191 |
| összesen, a 131 072-ből | 123 996 |

A 8-15. bank `$8000`-`$9FFF` része a mentéseké. A 8. és 9. bank másik felében (`$A000`-`$BFFF`) van a toplista-műsor két darabja (9 191 bájt). A fekete lyuk végig a memóriában van, a nyitókép mindig a ROM-ból jön: 64 bájtos darabokban, két megszakítás között (`cart_fetch`), így a zene nem akad meg. Kör közben semmi sem töltődik.

## A nyelvek együtt

`tools/langpack.js` csomagol, `src/unlang.s` bont ki. Egyik sem függ a cartridge-től: a `build/languages.bin` lemezre is való (elöl a kezdőcímek, a méret a következőből adódik).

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

80 bájtos rekord: nyelv, menübeállítások, egyéni mód, toplista, ellenőrző bájt. Mindig a cartridge saját RAM-jában is ott van (`$DF20`), ezért F7, nyelvváltás és reset után is megmarad. Új pontszámnál vagy beállításnál a flash-be is kerül, az előző rekord mögé: 0,05 s. Kb. 800 mentés után megtelik; ekkor törli az egészet (kb. 1 s csend) és elölről kezdi. Ha nem írható, a RAM-példány marad.

A flash-meghajtó (`src/eapi.s`) saját program az EasyFlash szokásos EAPI felületével, Am29F040 típusú chiphez.

## Időmérés (VICE) és próba

Bekapcsolástól a nyelvválasztóig 1,1 s; választástól a nyitóképig 1,9 s; F7: 1,2 s; F3 / F5: 1,5 s (ebből 1,2 s a felirat).

`python3 test/cart.py [play] [keys] [all] [save] [drive]`: egy kör, gombok, reset, mind a 72 nyelv, mentés kikapcsolás után, tele flash, meghajtóval és nélküle.
