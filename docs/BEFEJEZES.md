# Filmek a körök között

Ha mind az öt pálya megvan (egy „nagy kör”), a statisztika után film jön: az 1. után A3, a 2. után A1, a 3. után A2, aztán elölről. Film után a játék az új kör 1. pályájával megy tovább, a pont marad. Ez a lap azt írja le, mihez kell egy filmnek tartania magát. A közös számok: `src/film/film.inc`.

## A film útja

1. A statisztika alatt a háttérben bejön a filmtöltő (`src/film/kernel.s`, a lemezen `FILM`).
2. Tűzre a töltő átveszi a gépet: a játék zenéje szól tovább, egy sárkány repül a csík végén, közben jön a film, és menet közben bomlik ki. Külön kicsomagolás nincs.
3. A töltő letiltott megszakítással, `$01` = `$35` értékkel a film belépési pontjára ugrik.
4. A film a végén `jmp FILM_OVER` (`$0200`). Onnan visszajön a töltő, menet közben kibontja a `GAME` fájlt, és indul a kör.

| Igazi 1541-en, VICE-ban mérve (A3) | s |
|---|---|
| tűztől a film első képéig: repül a sárkány, szól a zene | 8,8 |
| a film után sötét, amíg a töltő visszaér | 0,8 |
| sárkány és zene, a végén 1 s csend | 13 |
| sötét, a játék indul | 1 |
| cartridge: a filmig / a filmtől a körig | 3,5 / 1,4 |
| böngésző: a filmig / a filmtől a körig | 2,8 / 7,7 |

**Miért jön vissza majdnem az egész játék:** a fájl végén lévő nyitókép már nem kell, az kimarad. A többi igen: az A3 csak a zenét és pár képet hagyja a helyén (5 KB). Ezt kihagyni kb. 1 s lenne, de ketté kellene vágni a `GAME` fájlt. A `tools/pace.js` ehelyett kiszámolja, melyik blokk mennyi munka, és a `tools/d64.js` úgy rakja le őket, hogy a lemeznek ritkán kelljen még egyet fordulnia.

## Mihez nem nyúlhat

| Cím | Mi van ott | Szabály |
|---|---|---|
| `$0158`-`$07FF` | a játék csomagja: nyelv, állás, beállítások, toplista, a visszaút | `jmp FILM_OVER` pillanatában **érintetlen**. Közben elteheted máshová, ha visszateszed (az A3 a `$0400`-`$07FF` részt teszi el) |
| `$0100`-`$0157` | a verem | az elején `ldx #FILM_STACK` / `txs` |
| `$1000`-`FILM_MUSIC_END`, `$C100`-`$C15F` | a játék zenéje és változói | maradjon, ha a játék zenéjét használod (ez a jó: kisebb a film, és a visszaúton is szól) |

Minden más a filmé, a nulláslap is (`$FB`-`$FC` a zenéé). A töltő a zenét ellenőrzi: ha megváltozott, a visszaút néma.

**Amíg töltődik**, a töltő a `$E000`-`$F2FF` helyen ül, ezért a film egyetlen darabja sem kerülhet oda; ha kell az a hely, a film induláskor maga másol. A fájl legyen 29 KB-nál kisebb: a böngészőben egyben jön, a `$D000` alá, és ott nem írhatja felül magát (a `tools/film.js` ellenőrzi).

## Hogyan lesz belőle fájl

    node tools/film.js KI.prg BE-raw.prg [music] [text=CÍM,MAPPA]
    make FILMS="1 2 3"        # ezek kerülnek a lemezre és a cartridge-be: build/end1.prg, end2.prg, end3.prg

- `BE-raw.prg`: a linker kimenete, mint eddig, `$0801`-től bármeddig, a belépési pont `$080D`. A hosszú, csupa nulla részekről a `tools/film.js` dönti el, bekerülnek-e (ami rövidebb): **amit a film nullának vár, azt maga törölje**.
- `music`: a zene helyén bájtra a játék zenéjének kell állnia (különben hiba), és kimarad a fájlból. Ehhez a zenét ugyanúgy kell linkelni, mint a játékban: `MUSIC` a `$1000`-en, `player.o instruments.o data.o` sorrendben, `MUSICVAR` a `$C100`-on, `MUSICENTRY` máshová. Más dallam a játék dalai közül választható: `music_part` a `MUSIC_...` számokkal.
- `text=CÍM,MAPPA`: ide kerülnek a film szövegei a választott nyelven, lásd lent.

A lemezen a nevek: `END1` (A3), `END2` (A1), `END3` (A2); a szabály mintája a `Makefile`-ban a `build/end1.prg`. Alapból mind a három ott van (`FILMS="1 2 3"`); amelyik kimarad, helyette az A3 jön. Az A3 104 blokk, az A1 79, az A2 54, a töltő 14. A három film a 35. sávig 12 blokkal több, mint amennyi hely most van, ezért az A1 egyelőre a 36-40. sávra kerül (`FAR=2`, 85 blokk fér oda), és a `.d64` 40 sávos; 35 sávos másolaton az A1 helyett film nélkül jön a következő kör. A 35. sávig így **67 blokk szabad**. Ha a nyelvek átkerülnek a 2. oldalra, a `Makefile`-ban `FAR ?=` (üresen), és mind a három a 36. sáv alatt lesz; ha egy film 113 blokknál nagyobb, a `t + 6` lépést is növelni kell.

Önálló programként: `node tools/film.js --alone KI-raw.prg BE-raw.prg BE.lbl text=CÍM,MAPPA`, utána `tools/pack.js`. Ehhez a filmben kell egy `leave_film: jmp FILM_OVER` és egy `alone:` címke (minta: `endings/a3/src/main.s`).

## Amit a film tudhat

`FILM_INFO` (`$01E0`): `film_lap` (hányadik nagy kör lett kész, 1-től), `film_players`, `film_colours` (2), `film_score` (3 bájt, tízes számrendszer, az alsó elöl), `film_rocks` (2, ebben a nagy körben szétlőtt kövek), `film_falls`, `film_grease` (2, megevett zsír), `film_language`.

## Szövegek

`endings/<film>/texts/<nyelv>.txt`, soronként `név = "SZÖVEG"`, mint a `src/texts/*.txt`; most `hu` és `en` van, minden más nyelv az angolt kapja. Új nyelvhez elég egy új fájl. A sorrendet a `hu.txt` adja. A `text=` címen ez lesz:

    .byte G                 ; hány betűkép van
    .res G * 8              ; a képek, 8 bájt mindegyik (a játék betűi, az idegen írásokéi is)
    .byte ..., 0            ; a szövegek egymás után, betűnként 1..G, a szóköz 255, mindegyik végén 0

A film fájljának elején van az összes nyelv, a töltő csak a választottat teszi le; egy nyelv kb. 300 bájt, 72 nyelv kb. 85 blokk lenne, ezért a fordítások előtt ezt tömöríteni kell (mint a `LANGUAGES` fájlt). Mérete nyelvenként más, legfeljebb 768 bájt; ennyi helyet kell hagyni neki. A betű 8 x 8 képpont; nagyítani a film nagyít.

A `text=` cím `$D000` alatt ne essen abba a részbe, ahol a böngészőben a film fájlja vár (a végétől lefelé, az eszköz szól).

## Kihagyás

A tűz (bármelyik joystick vagy szóköz) az első 50 képkocka után, elengedés után lenyomva vet véget a filmnek. Ezt a film figyeli, és `film_skip` = 1 mellett ugrik a `FILM_OVER`-re.

## Ahol nincs film

Kazettán, és olyan meghajtónál, ami nem futtatja a gyorstöltőt (SD2IEC, 1581): a következő kör jön, mint eddig. Ahol a LOAD láthatóan nem kerül időbe (böngésző, emulátor), ott a KERNAL tölti a filmet is. A cartridge-ben a ROM-ból jön, ugyanazzal a töltővel.

## Próba

`python3 test/film.py disk` (igazi 1541), `cart`, `browser`, `gone` (nincs lemez), `disk full mt` (végignézve, máltaiul), `disk twice` (a 2. kör végén újra), `lap2`, `lap3` (a film a 2., 3. kör után). `test/film/demo.sh`: lemez egy apró próbafilmmel. Az utolsó pálya végét a teszt beírja, onnan minden igazi: film, kihagyás, a játék minden bájtja, a következő kör a lyukig.
