# Játékmotor

## Sávok

A pálya 6 vízszintes sáv, sávonként 5 sprite jut a szikláknak, a 0-2. sprite a sárkányé: egyszerre legfeljebb 33 sprite, plusz 16 a két keretben. A szikla a saját sávjában marad (kivétel az átlós kő, lásd lent), ezért nem kell sorba rendezni semmit: minden sávhatáron egy rögzített sorú megszakítás átírja az öt sprite helyét, képét és színét (`irq.s`).

- Kis és közepes szikla: vízszintesen repül, a sávon belül legfeljebb 8 képpontot lebeg.
- Nagy szikla: 4 sprite, két szomszédos sáv első négy helyét foglalja el, és mindkét sáv ugyanazokat az értékeket tartja, így a köztük lévő megszakítás nem változtat rajta. Csak vízszintesen mozog.
- A sprite 21 sor magas, a sáv 33. `FIRST_Y` + lebegés + 21 nem lehet több `BAND_H` + 3-nál, különben a sziklák fölött csíkok villannak.

- Átlós kő: amíg két sáv között van, mindkét sáv ugyanazon a helyen, ugyanazokkal az értékekkel tartja (`cross`, `join_band`), ezért a váltás nem látszik. Ha a szomszéd hely foglalt, visszapattan.

## Két sárkány

Egy játékosnál a 0-2. sprite a láng, a farok és a fej. Két játékosnál a 0-2. sprite az első sárkány két fele és a második farka; a második feje a sávok első helyén ül, mind a hat sávban ugyanazokkal az értékekkel. Így sávonként négy hely marad a szikláknak, és láng nincs. A szín egyetlen regiszter sárkányonként, ezért bármelyik a 16-ból választható.

## Egy képkocka

| Rasztersor | Mi történik |
|---|---|
| 8 | felső kijelző (8 sprite), vissza 25 sorra |
| 36 és 192 | zene (`music_play`), a sávok megszakíthatják |
| 45 | a sárkányok sprite-jai |
| 50, 83, 116, 149, 182, 215 | sávváltás |
| 249 | 24 sorra váltás, ettől nyílik ki a keret; alsó kijelző; az elkészült képkocka élesítése |

A főprogram (`game.s`) közben a következő képkockát írja a pufferek rejtett felébe. Ha nem készül el időben, az előző kép marad még egy képkockáig, a zene ettől nem akad meg (`lost` számolja).

A számolás egy része kétfelé van osztva, és csak minden második képkockán fut: sziklák lebegése és forgása, ütközések, lövedékek, kavicsok.

## Karakterekből készül

- Csillagok (`stars.s`): soronként egy sebesség és egy szín, képpontonként mozognak 8 előre rajzolt karakterrel.
- Lövedék (`beam.s`): 13 karakter hosszú, 8 függőleges helyzetben előre rajzolva. Minden oszlopban külön magassága van (`bm_path`), ezért tudja a lyuk elgörbíteni.
- Ami a lövés és a vonal mögött van, arról másolat él `$C000`-tól, onnan áll vissza a kép.
- Kavicsok (`pebbles.s`): 6x6 képpont, 1 képpontos lépés; minden helyzetnek saját rajza van, ettől forognak is. Ha kevés az idő, egy képkockára megállnak (`PEBBLE_LINE`).
- Bolygó (`planet.s`): tíz karakteroszlop gyűrűben, a program képkockánként tíz sorát tolja el egy képponttal.
- Piros vonal (`front.s`): egyetlen karakter 25 példányban, lépésenként csak ezt az egyet kell átrajzolni.
- Fekete lyuk (`hole.s`): 4 méret, méretenként 4 fázis. A forgás a karakterkészletek váltása, ez nem kerül processzoridőbe; az új méret képkockánként 80 bájtonként töltődik be a háttérben.

## A dal vezérli

`follow_song` figyeli a `music_bar`, `music_tick`, `music_section` értékeket. A `level.s` egy oszlopa a dal egy része. Ha a sárkány elpusztul vagy elnyelik, a dal a zuhanó ütemre ugrik (42), utána csend (43), majd a kék képernyő (44).

## Memória

| Cím | Tartalom |
|---|---|
| `$0801` | indítás; `$0980` a sárkány 26 képe, innen másolódik az élő sprite-okba |
| `$1000` | zene |
| `$2800` | felirat, legnagyobb lyuk, menüszövegek, csillagok programja |
| `$4000` | 4 karakterkészlet, `$6000` képernyő, `$6400` 112 sprite-kép (mind foglalt) |
| `$8000-$BFFF` | program, táblák, képek, szövegek |
| `$C000`, `$C400` | az állókép másolata (karakterek, színek) |
| `$C800`, `$CF00` | változók |
| `$E000` | a nyitókép, utána a két kisebb lyuk képe és táblák |

Betöltéskor a nyitókép a karakterkészletek helyén vár (`$4400`), a két kisebb lyuk a változókén (`$C800`).
