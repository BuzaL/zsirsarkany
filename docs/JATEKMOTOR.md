# Játékmotor

## Sávok

A pálya 6 vízszintes sáv, sávonként 5 sprite jut a szikláknak, a 0-2. sprite a sárkányé: egyszerre legfeljebb 33 sprite. A szikla a saját sávjában marad, ezért nem kell sorba rendezni semmit: minden sávhatáron egy rögzített sorú megszakítás átírja az öt sprite helyét, képét és színét (`irq.s`).

- Kis és közepes szikla: vízszintesen repül, a sávon belül legfeljebb 6 képpontot lebeg.
- Nagy szikla: 4 sprite, két szomszédos sáv első négy helyét foglalja el, és mindkét sáv ugyanazokat az értékeket tartja, így a köztük lévő megszakítás nem változtat rajta. Csak vízszintesen mozog.
- A sprite 21 sor magas, a sáv 31. `FIRST_Y` + lebegés + 21 nem lehet több `BAND_H` + 3-nál, különben a sziklák fölött csíkok villannak.

## Két sárkány

Egy játékosnál a 0-2. sprite a láng, a farok és a fej. Két játékosnál a 0-2. sprite az első sárkány két fele és a második farka; a második feje a sávok első helyén ül, mind a hat sávban ugyanazokkal az értékekkel. Így sávonként négy hely marad a szikláknak, és láng nincs. A szín egyetlen regiszter sárkányonként, ezért bármelyik a 16-ból választható.

## Egy képkocka

| Rasztersor | Mi történik |
|---|---|
| 32 és 188 | zene (`music_play`), a sávok megszakíthatják |
| 55, 86, 117, 148, 179, 210 | sávváltás |
| 245 | az elkészült képkocka élesítése, a sárkány sprite-jai |

A főprogram (`game.s`) közben a következő képkockát írja a pufferek rejtett felébe. Ha nem készül el időben, az előző kép marad még egy képkockáig, a zene ettől nem akad meg (`lost` számolja).

A számolás egy része kétfelé van osztva, és csak minden második képkockán fut: sziklák lebegése és forgása, ütközések, lövedékek, kavicsok.

## Karakterekből készül

- Csillagok (`stars.s`): soronként egy sebesség és egy szín, képpontonként mozognak 8 előre rajzolt karakterrel.
- Lövedék (`beam.s`): 13 karakter hosszú, 8 függőleges helyzetben előre rajzolva.
- Kavicsok (`pebbles.s`): 6x6 képpont, 2 képpontos lépés vízszintesen, 4 függőlegesen; minden helyzetnek saját rajza van, ettől forognak is. Képkockánként a felük mozog, és ha kevés az idő, egy képkockára megállnak (`PEBBLE_LINE`).
- Fekete lyuk (`hole.s`): 4 méret, méretenként 4 fázis. A forgás a karakterkészletek váltása, ez nem kerül processzoridőbe; az új méret képkockánként 80 bájtonként töltődik be a háttérben.

## A dal vezérli

`follow_song` figyeli a `music_bar`, `music_tick`, `music_section` értékeket. A `level.s` egy oszlopa a dal egy része. Ha a sárkány elpusztul vagy elnyelik, a dal a zuhanó ütemre ugrik (42), utána csend (43), majd a kék képernyő (44).

## Memória

| Cím | Tartalom |
|---|---|
| `$0801` | indítás |
| `$1000` | zene |
| `$2800-$3DFF` | felirat és a nagy lyuk képe |
| `$4000` | 4 karakterkészlet, `$6000` képernyő, `$6400` 104 sprite-kép (112 fér el) |
| `$8000` | program, táblák, képek, szövegek (`$C7FF`-ig nőhet) |
| `$C800`, `$CF00` | változók; nulláslap `$02-$52`, a zenéé `$FB-$FC` |
