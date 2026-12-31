# Filmek a körök között

Ha mind az öt pálya megvan (egy „nagy kör”), a statisztika után film jön: az 1. után A3, a 2. után A1 (az alagút), a 3. után a zárófilm (érkezés, tábortűz a sivatagban, búcsú). Az első két film után a játék a pontokkal együtt megy tovább, a zárófilm után meg van nyerve. Ez a lap azt írja le, mihez kell egy filmnek tartania magát. A közös számok: `src/film/film.inc`.

## A film útja

1. A statisztika alatt a háttérben bejön a filmtöltő (`src/film/kernel.s`, a lemezen `FILM LOADER`).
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
| `$1000`-`FILM_MUSIC_END`, `$C100`-`$C15F` | a játék zenéje és változói | maradjon, ha a játék zenéjét használod (ez a jó: kisebb a film, és a következő film töltése alatt is szól) |

Minden más a filmé, a nulláslap is (`$FB`-`$FC` a zenéé). A töltő a zenét ellenőrzi: ha megváltozott, a visszaút néma. (Két bájtját a lejátszó maga írja, ezeket nem nézi; ha a `player.s` máshová is ír, azt a `film_out`-ban is ki kell venni.)

**Amíg töltődik**, a töltő a `$E000`-`$F2FF` helyen ül, ezért a film egyetlen darabja sem kerülhet oda; ha kell az a hely, a film induláskor maga másol. A fájl legyen 29 KB-nál kisebb: a böngészőben egyben jön, a `$D000` alá, és ott nem írhatja felül magát (a `tools/film.js` ellenőrzi).

## Hogyan lesz belőle fájl

    node tools/film.js KI.prg BE-raw.prg [music] [text=CÍM,MAPPA]
    make FILMS="1 2 3 4"      # ezek kerülnek a lemezre és a cartridge-be: build/end1.prg ... end4.prg

- `BE-raw.prg`: a linker kimenete, mint eddig, `$0801`-től bármeddig, a belépési pont `$080D`. A hosszú, csupa nulla részekről a `tools/film.js` dönti el, bekerülnek-e (ami rövidebb): **amit a film nullának vár, azt maga törölje**.
- `music`: a zene helyén bájtra a játék zenéjének kell állnia (különben hiba), és kimarad a fájlból. Kivétel a hangerő: a játékban a zene halkabb lehet (`tools/sounds/valasztas.json`), a filmekben mindig a szerzett hangerővel szól. Ez öt táblázat és egy bájt (`FILM_MUSIC` a Makefile-ban); ami belőlük más, az a film fájljának végén jön, közvetlenül a kezdete előtt. Hazafelé a menü dallama csak akkor indul, amikor a játék a saját zenéjét már visszahozta, így dallam közben sosem változik a hangerő. Ehhez a zenét ugyanúgy kell linkelni, mint a játékban: `MUSIC` a `$1000`-en, a `FILM_MUSIC` fájljaival, abban a sorrendben, `MUSICVAR` a `$C100`-on, `MUSICENTRY` máshová. Más dallam a játék dalai közül választható: `music_part` a `MUSIC_...` számokkal.
- `text=CÍM,MAPPA`: ide kerülnek a film szövegei a választott nyelven, lásd lent.

A lemezen a nevek: `FILM-1` (A3), `FILM-2` (A1), `FILM-3` (érkezés és búcsú egy fájlban), `FILM-4` (A2, a tábortűz); a szabály mintája a `Makefile`-ban a `build/end1.prg`. Amelyik az 1-3. közül kimarad, helyette az A3 jön. Mind az 1. oldalon van, a `FILM_TRACKS` sávjain:

| Fájl | blokk |
|---|---|
| FILM-1 | 79 |
| FILM-2 | 56 |
| FILM-3 | 53 |
| FILM-4 | 77 |

A tábortűz három díja kétféle lehet: `make AWARDS=3` jelvények (ez az alap), `AWARDS=1` tárgyak (kettétört szikla, ragtapaszos szív, teli bödön); `endings/a2/awards.s`, a képeik: `awards.py`. (A tárgyak a tábortűz új elejével most nem férnek be: kb. 260 bájt hiányzik a `FLOOR` szakaszban.)

Az 1. oldalon így **24 blokk szabad**, négy nyelvvel (a magyar és az angol a könyvtár sávján van). A filmek fájljaiban nincs szöveg, az a nyelvvel jön. A böngészőnek a két oldal egymás mögött van egy fájlban (`zsirsarkany-web.d64`).

### Az 1. film (A3) ideje

| Rész | s |
|---|---|
| cím | 3,2 |
| menekül, megáll, fánk, falatok, a maradék, kis böffentés | 41 |
| „Kicsivel később...” | 2 |
| a nagy kép: kinyílik 2,4 s alatt, böfögés 3,5 s-nál, „VÉGE?” 6,9 s-nál | 9,6 |
| összesen | 56 |

A nagy kép az ütemekhez igazodik (egy ütem 88 képkocka): a történet a `finale.s` `tale` listája, a `S_BEAT` várja meg a következő ütemet, fél vagy negyed ütemet. Egy lépés legalább 10 képkockával az ütem előtt érjen oda, különben az ütem egyszer elkerülheti. A csillagok helye, színe és pályája, meg a felhő alakja: `endings/a3/tools/assets.js`; a felhő jobb széle legfeljebb a 303. pont lehet, mert rázáskor addig látszik a kép, és a 72 nyelv leghosszabb szava (hat betű) is elfér benne.

A képeket a `turn.js` és a `squeeze.js` teszi olcsóvá: csak az változik két kép között, ami tényleg más. A `price` náluk egy bájt ára: nagyobb szám = kisebb fájl, durvább kép. A képek újra: `endings/a3/art/render.sh`.

### Mikor jön, és mi van utána

Egy játék három kör. Az 1. és a 2. kör utolsó pályája után a FILM-1, illetve a FILM-2 jön, és a következő kör a **2. pályával** kezdődik (a beállításoknál az 1. pálya ilyenkor szürke). A 3. kör után a zárófilm végén a játék meg van nyerve: név a toplistára (ha van rá elég pont), a toplista-műsor, majd a menü.

### Film film után

Ha a film `film_skip` = `'3'` vagy `'4'` értékkel ugrik a `FILM_OVER`-re, a játék helyett a `FILM-3` vagy `FILM-4` jön, a szokásos csíkkal (kb. 10, illetve 5 s); a tűz (`film_skip` = 1) mindig a játékba visz vissza. Ha a kért film nincs meg, a játék jön. A zárófilm: `FILM-3` (érkezés) -> `FILM-4` (tábortűz) -> `FILM-3` (búcsú). A `FILM-3` két programja külön készül, és a `endings/common/join.py` teszi egybe: a bolygó, a sprite-ok és sok kód közös, ez 19 blokk. Hogy melyik induljon, azt a `film_skip` mondja meg: 0, vagy 2-3, ha egy film kérte.

Ha az értéke 2, a töltő zenéje (`MUSIC_MENU`) szól, és a film továbbviheti: `$d418` = `$1f`, és hívja tovább a `music_play`-t. Így a tábortűz és a búcsú alatt ugyanaz a dallam megy tovább. Csend csak a tábortűz vége és a búcsú csíkja között van (kb. 1,2 s, amíg a töltő visszajön). 3: nincs zene (böngésző), a film maga indítja el. A tábortűz a dallam következő félütemére kezdődik, hogy a cseppek ütemre essenek.

**A zárófilm zenéje egyetlen dallam a töltéstől a tábortűzig** (d-moll, 144 negyed percenként). A töltő már a 3. film csíkjánál a `MUSIC_MENU`-t indítja (`film_in`), a végén megvárja, hogy az ütem véget érjen (`wait_bar`), és az érkezés a következő ütemmel folytatja (`ev_part`, `a1.s`), akárhol tart a dallam. A film lyuka az 5. ütemre jön, innen gyorsul 266-ig, a két nyelés a 9. és a 10. ütem eleje; ezekhez a dallam 8. és 9. üteme való. A dallam nyolcütemes részekből áll, mind A-dúrral ér véget, ezért a film ott ugrik (`loop_end`, `loop_to`): oda, ahonnan épp annyi ütem van hátra, amennyi kell, aztán a 8.-ra. Utána a dallam magától megy tovább. A tempót negyedenként az `arrive.py` `PACE` listája adja, a program a `music_speed` felső bájtját írja.

Az érkezés végén a zene nem áll meg: a `hand_over` egy időzítő megszakítását indítja el (`tune_goes_on`), amely a filmtöltő visszajöveteléig viszi. Ezért a page 2 olvasója (`TAIL`, `ROMREADER`) nem némít, és beengedi a megszakítást, a töltő pedig a `chain` = `'4'` esetben nem indítja újra a dallamot. A tábortűz indulója D-dúrban zár, a búcsú megint a d-moll dallam. Az utolsó díj után a tűz már nem kilép, hanem továbbvisz a búcsúra.

Önálló programként: `node tools/film.js --alone KI-raw.prg BE-raw.prg BE.lbl text=CÍM,MAPPA`, utána `tools/pack.js`. Ehhez a filmben kell egy `leave_film: jmp FILM_OVER` és egy `alone:` címke (minta: `endings/a3/src/main.s`).

### Az érkezéstől a tábortűzig: `$D000`

Az érkezés végén a kóbor fekete lyuk elnyeli a két sárkányt, és elviszi őket; a tábortűz elején, a sivatag fölött köpi ki őket, az egyiket fent, a másikat lent, aztán távol, az égen marad (addig a képbe festett lyuk nem látszik). A lyuk és a bukfencező kis sárkányok 28 sprite-ja csak a `FILM-3`-ban van meg: a végén a hardver mögötti RAM-ba teszi őket (`$D000`-`$D6FF`, `hand_over`, `a1.s`), a `FILM-4` onnan veszi elő (`endings/a2/stray.s`). Ide a betöltő sem lemezről, sem cartridge-ből, sem a böngészőben nem nyúl; a `test/film.py ... lap3 full` ellenőrzi. Önálló programként (`make end-a2`) a film magával viszi (`endings/arrive/gen/handover.bin`). Sorrend, ha valami változik: `hole.py`, `arrive.py`, `story2.py` (`make end-pictures`).

## Amit a film tudhat

`FILM_INFO` (`$01E0`): `film_lap` (hányadik nagy kör lett kész, 1-től), `film_players`, `film_colours` (2), `film_score` (3 bájt, tízes számrendszer, az alsó elöl), `film_rocks` (2, ebben a nagy körben szétlőtt kövek), `film_falls`, `film_grease` (2, megevett zsír), `film_language`.

## Szövegek

`endings/<film>/texts/<nyelv>.txt`, soronként `név = "SZÖVEG"`, mint a `src/texts/*.txt`; mind a 72 nyelven megvan, a hiányzó az angolt kapja. A sorrendet a `hu.txt` adja. A `text=` címen ez lesz:

    .byte G                 ; hány betűkép van
    .res G * 8              ; a képek, 8 bájt mindegyik (a játék betűi, az idegen írásokéi is)
    .byte ..., 0            ; a szövegek egymás után, betűnként 1..G, a szóköz 255, mindegyik végén 0

A szövegek nem a film fájljában vannak, hanem a nyelvében (`LANGUAGES`, `LANGUAGE-LAST`, lásd `JATEKMOTOR.md`), mind a négy filmé együtt. A töltő a film előtt behozza ezt a 7-9 blokkot, kibontja a `$2800`-ra, és a film blokkjából 768 bájtot tesz a `text=` címre: ennyi helyet kell hagyni neki. Ha a nyelv nincs az 1. oldalon (írásvédett lemez), az angol jön. A cartridge ugyanezeket a fájlokat a ROM-ból olvassa. A betű 8 x 8 képpont; nagyítani a film nagyít.

A `text=` cím `$D000` alatt ne essen abba a részbe, ahol a böngészőben a film fájlja vár (a végétől lefelé, az eszköz szól).

## Kihagyás

A tűz (bármelyik joystick vagy szóköz) az első 50 képkocka után, elengedés után lenyomva vet véget a filmnek. Ezt a film figyeli, és `film_skip` = 1 mellett ugrik a `FILM_OVER`-re.

## Ahol nincs film

Kazettán, és olyan meghajtónál, ami nem futtatja a gyorstöltőt (SD2IEC, 1581): a következő kör jön, mint eddig. Ahol a LOAD láthatóan nem kerül időbe (böngésző, emulátor), ott a KERNAL tölti a filmet is. A cartridge-ben a ROM-ból jön, ugyanazzal a töltővel.

## Próba

`python3 test/film.py disk` (igazi 1541), `cart`, `browser`, `gone` (nincs lemez), `disk full mt` (végignézve, máltaiul), `disk twice` (a 2. kör végén újra), `lap2`, `lap3` (a film a 2., 3. kör után; `lap3 full`: a zárófilm mindhárom része). `test/film/demo.sh`: lemez egy apró próbafilmmel. Az utolsó pálya végét a teszt beírja, onnan minden igazi: film, kihagyás, a játék minden bájtja, a következő kör a lyukig.

`python3 test/ends.py`: mind az öt film minden képkockája (másodpercenként 50), szemetet keresve: elszakadt sorok, villanás, fekete kép, eltűnő csillag, hibás betű vagy szín a görgetésben, félbe vágott sprite, elkésett megszakítás. A zenét is figyeli: egyenletesen hívják-e, nem kezdődik-e kétszer, és minden hang az-e, amit a lejátszó magában játszana. A böngésző magjában futtatja a filmet, ami azt is megmutatja, milyen a kép sprite-ok nélkül. `disk`, `cart`, `browser`: betöltővel, ahogy a játékban van, VICE-ban képpontra ugyanaz-e; `texts all`: a stáblista mind a 72 nyelven a szövegekkel és a betűkkel összevetve; `times`: hány sor kell a 312-ből, és mennyi a tartalék; `starts`: mindegy-e, hol áll a sugár, amikor a film indul. Film változtatása után ezt mindig érdemes futtatni.

## Amire az ég alatti filmeknél figyelni kell

- **Rögzített kezdet.** Az ég mindig ugyanazzal a képkockával indul (`SKY_AT`, `sky.s`), akármeddig tartott az előkészítés. Így a csillagok, a sárkányok és a színhatárok mindig ugyanott találkoznak, lemezen és böngészőben is. Ha itt változik valami, a `test/ends.py` mondja meg, jó-e még.
- **A csillagok a tájjal állnak meg.** Sebességük (`star_go`) a bolygóé (`rise`); ha az áll, ők is. A `STAR_MORE` azért nem 0, hogy olyan helyen álljanak meg, ahol az ég színhatárait nem zavarják.
- **A lejátszó nem indulhat el önmagában.** Az ég színsávjai és a görgetés a zene második hívását a következő képkockáig is feltarthatják. Ezért a képkocka munkája megvárja (`music_busy`, `logic_due`). Ha egy hívás a másikban kezdődik, a hangok elcsúsznak.
- **A regiszterek párban járnak.** Ami `v_...` változóba kerül, az a *következő* képkockán látszik, amit közvetlenül a chipbe írunk, az azonnal. A kettőt keverve egy képkockára félkész kép látszik.
- **A 247. sor az utolsó.** Itt kér a chip utoljára sort, ezért a képpontok mindig itt érnek véget (`do_open`). A keretet a 248-250. sorban kell nyitva tartani; a 251.-ben már késő, és vele tűnnek el a keretben lévő csillagok is.
- **Az érkezés képernyője a `$4000`-n van** (`SCREEN_P`), nem a képpontok helyén, különben sötétedéskor az első sorokban látszana. Csakhogy amíg a bolygó alulról jön, a chip az utolsó sort innen olvassa betűnek. Ezért a `sky.py` úgy osztja szét a mezők színeit, hogy a számuk 0-`$18`, `$70`-`$7E` vagy legalább `$80` legyen: ezeknek ott csupa nulla a képük.
- **`COMMON`.** Az érkezés és a búcsú közös rutinjai ugyanazon a címen vannak, így a `FILM-3`-ban csak egyszer foglalnak helyet. Ezek csak olyan címre hivatkozhatnak, ami mindkettőben ugyanaz.
