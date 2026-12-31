# Töltés játék közben

2026-12-29 óta minden lemezes változat így működik.

A tömörített nyitókép, a fekete lyuk négy képe, az 5. pálya programja, a vörös zóna és a toplista-műsor első fele egy helyen osztozik (`$E000`-`$F2FF`), mert soha nem kellenek egyszerre:

| Mikor | Mi töltődik | Mennyi idő |
|---|---|---|
| indulás | a nyitókép a játékkal együtt jön | - |
| a kör eleje | a lyuk (`BLACK HOLE`), vele a rajzoló programja (`hole_steps`) | kb. 10 s, a lyuk leghamarabb 46 s-nál jön |
| a 2. és 3. pálya, amikor a lyuk harmadik képe már kibontva a helyén van | a vörös zóna programja (`RED ZONE`), a lyuk már nem kellő képeire | a 46. ütemre ott van, a front a 48.-ban jön |
| a 4. pálya megnyert körének statisztikája, vagy az 5. pálya indítása a menüből | az 5. pálya programja és képe (`STAGE-5`) | kb. 5,5 s; ha várni kell rá, a csík látszik |
| egy vesztett kör statisztikája, menü | a toplista-műsor (`HIGH SCORES-2`, `HIGH SCORES-1`) | kb. 9 s után indul (addig az egyszerű toplista látszik), a második fele kb. 18 s-ra van bent |
| az 5. pálya megnyert körének statisztikája | a filmtöltő (`FILM LOADER`), lásd `BEFEJEZES.md` | kb. 6,5 s |

**A műsor két részben jön.** Az első (`HIGH SCORES-2`, `$4F00`) a betűk, a sárkányok, a tűz, a hang és a megszakítás: ezzel már elindul. A második (`HIGH SCORES-1`, `$E000`) a kövek, a bólogatás és a repülő név: ez a műsor alatt érkezik, a műsor megszakítása a 280. sornál ugyanúgy hívja a `disk_frame`-et, mint a játéké. A `rest` változó mondja meg, megvan-e. Cartridge-en az elsőt a menü előre betölti, a másodikat a műsor hozza, képkockánként 192 bájtot.

A műsor egyszer töltődik be, és a helyén marad, amíg egy kör el nem kezdődik (2026-12-31 óta). Futás közben szétköltözik és felülírja a saját betöltött példányát; a végén a `show.s` `put_back` mindent visszarak, a változók kezdőértékével együtt, így a következő F7-re azonnal indul. A nyitókép ugyanezt a helyet kérné, ezért lemezen csak induláskor látszik. Ahol a töltés nem kerül időbe (böngésző), és a cartridge-en, ott továbbra is váltakoznak. Az egyszerű toplista alatt három pont jelzi, hogy tölt; utána magától megjelenik.

## Hogyan

- `src/game/disk.s`: képkockánként 16 bájt a 280. sortól, amikor nincs se rossz sor, se sprite; kb. 1100 ciklus, csak töltés közben. A `disk_want` mondja meg, mi kell, a `disk_have`, mi van ott. Hibás blokkot újra kér, lemezcserét az azonosítóból vesz észre, hiba után 3 s múlva újra próbálja, aztán egyre ritkábban, legfeljebb 20 s-onként. Minden fordítás lemezének saját azonosítója van (`tools/diskid.js`), így egy másik változat lemezéről sem tölt.
- `src/drive1541.s`: a gyorstöltő programja a meghajtóban marad, `$FF` parancsra leállítja a motort és vár.
- **Mentés:** a `SAVED` fájl mindig egy blokk, ugyanazon a helyen. A C64 a teljes blokkot átkódolja lemezformátumra (GCR, `disk_store`), és képkockánként 5 bájtot küld belőle. A meghajtó megkeresi a szektort, és csak azt írja felül (`$FE` parancs): se törlés, se új könyvtárbejegyzés. Ugyanígy írja a bevezető a választott nyelvet (`LANGUAGE-LAST`, `src/remember.s`). Kb. 2 s a háttérben, a játék közben megy tovább. (A KERNAL-lal ugyanez kb. 10 s volt, állóképpel.)
- Írás előtt a `SAVED` blokkját el is olvassa: a mi lemezünk-e, és az a fájl áll-e ott. Írás után megkérdezi, él-e még a programunk; ha nem (közben reset volt), újra kiírja. Ha nincs `SAVED` fájl a lemezen, vagy a meghajtó nem futtatja a programunkat, a KERNAL ment, mint régen.
- Ha a lyuk képe késik, a `hole.s` vár rá; ha a nyitókép késik, a menü a toplistát mutatja.
- Meghajtó, ami nem futtatja a programunkat (SD2IEC, 1581): az első kör előtt a KERNAL tölti be a lyukat („...” az alsó sorban), a nyitókép nem jön vissza. Kivétel: ahol a KERNAL-betöltés láthatóan nem kerül időbe (emulátor, a böngészős változat), ott a menü előtt az is betöltődik (`disk_fast`).

## Ha nincs lemez, vagy a meghajtót resetelték

Semmi nem visz vissza a menübe, és semmi nem áll meg örökre (`disk_missing`, `disk_alive`):

| Mikor hiányzik | Mit lát a játékos |
|---|---|
| a kör indításakor (a lyuk nincs bent) | az alsó sor fölött villogó floppy (`disk_sign`); ha a lemez megvan, magától indul a kör; RUN/STOP: menü |
| a kör közben, mire a lyuk kellene | ugyanez a floppy, utána a kör ugyanattól az ütemtől megy tovább, ponttal, élettel, bombával |
| az 5. pálya előtt | a statisztika után floppy, aztán az 5. pálya |
| parázs, film | kimarad, legközelebb újra próbálja |
| menü | egyszerű toplista; a műsor és a nyitókép magától visszajön |
| mentés | megvárja a lemezt, közben lehet játszani |

- **Kivett lemez:** a programunk a meghajtóban marad, 8-9 s után feladja a keresést, a játék pedig időnként újra kér.
- **Reset, ki- és bekapcsolás:** a programunk elveszett. Minden parancs után „foglalt” jelnek kell jönnie a CLK vonalon (`disk_answers`); a reset utáni DOS ezt nem adja, ebből vesszük észre (`LOST`). Ekkor a `revive` a megszakításból, képkockánként egy bájttal két DOS-parancsot küld: `I0`, aztán egy `M-E`, amelynek 34 bájtos programja a parancspufferben fut. Ez beolvassa a `FAST START` blokkját (18. sáv, 2. szektor), annak második fele pedig a `ZSIRSARKANY` 2-5. blokkjából visszahozza a meghajtóprogramot (`src/start.s`; hogy ezek hol vannak, azt a `tools/zoneat.js` írja bele). Kb. 6 s, a zene és a kép közben megy.
- **Film alatt** ez nincs meg: ha ott resetelik a meghajtót, a filmtöltő piros kerettel megáll.
- A programunkat nem futtató meghajtónál (`disk_alive` = 0) a KERNAL próbálkozik 5 s-onként. Ha a játékot a betöltő nélkül indították (`build/game.prg` magában, `no_loader`), nincs mire várni: a kör lyuk nélkül megy, az 5. pálya a menübe visz.

## Két meghajtó, 1571, 1581

- **Két meghajtó: nincs.** Kb. 200-220 bájt és 1-2 blokk kellene: a 9-es keresése, amíg még a KERNAL beszél (a `ZSIRSARKANY` fájlban 9 bájt szabad), a 8-as programjának elengedése (minden ATN megszakítja), KERNAL LOAD a másikról, aztán a 8-as programjának visszahozása. Váltásonként kb. 3 s és a betöltés. Csak az első nyelvválasztásnál spórolna egy fordítást, mert utána a `LANGUAGE-LAST` az 1. oldalon van.
- **1571:** úgy fut rajta a programunk, mint egy 1541-esen. A megfordított lemez 2. oldalát a második feje nem tudja olvasni: ahhoz képest visszafelé forog. Külön `.d71` kellene, amelyen a második oldal nyelvei a 36-70. sávon vannak: kb. 35-40 bájt a meghajtóprogramban (11 szabad), más képfájl-készítő és próbák.
- **1581 (`.d81`):** kód nélkül működik, a fájlokat kell egy `.d81`-re másolni (a két oldal együtt is ráfér), de a KERNAL tölt: a laptopos mérés szerint 42,5 s a földgömbig, 141 s a játékig, és nincs parázs. Az első kör előtt kb. 10 s-ra megáll a zene és a kép (három pont látszik): a KERNAL alatt nem megy a megszakítás, máskor tölteni csak áthelyezné ezt a szünetet.

## Két fájl, amelyet a betöltő nem ismer

A gyorstöltő táblájában csak `LOGO`, `BLACK HOLE`, `HIGH SCORES-1`, `HIGH SCORES-2` és `STAGE-5` van. A `RED ZONE` helye (sáv, szektor) a `BLACK HOLE` első két bájtjában áll, a `FILM LOADER` helye a `STAGE-5` első két bájtjában; a `tools/zoneat.js` írja bele a kész lemezképbe. Aki a fájlokat egyenként másolja át egy másik lemezre, annál ez nem stimmel: a játék ezt észreveszi, és akkor nincs parázs, illetve film, de más baj nem történik.

**Ha a vörös zónában esik el az utolsó sárkány,** a kör a lyuk ütemétől folytatódhat, tehát a lyuk azonnal kell. A zóna programja ezért már az esés pillanatában megállítja a vonalat, és visszakéri a `BLACK HOLE`-t (`hole_again`). Csak az az eleje jön vissza, amelyet a zóna felülírt: 7 blokk, 3,6 s (`disk_end`: ettől a laptól a fájl még ott van). Ha a játékos gyorsabb, a kör a töltőcsíkkal várja meg. A `BLACK HOLE` elején két ugrás ugyanott van, ahol a zónáé: az első képkocka ezeket írja felül, és valaki épp úton lehet hozzájuk. Próba: `test/fallen.py`.

Az 1. pályán nincs vörös zóna, ott nem is töltődik be.

**A toplista-műsor** új név után nem maradhat a helyén: a repülő név betűinek képei a saját programjára íródnak. Ilyenkor a végén nem rak vissza semmit, hanem újra kéri a lemezről, de csak az első részt (kb. 9 s; `table_half` 7. bitje). Próba: `test/namefly.py`.

Ahol a KERNAL-betöltés nem kerül időbe (`disk_fast`, a böngészős változat), ott a `RED ZONE` az utolsó előtti lyuk kibontása közben jön; ilyenkor két képkockára eltűnnek a sprite-ok. Lassú meghajtónál, ami nem futtatja a programunkat (SD2IEC, 1581), nincs parázs.

## Próba

`python3 test/background.py [2] [kernal] [f7] [vortex]`: VICE-ban, emulált 1541-gyel végigjátszik egy kört (töltés, lyuk, végképernyő, mentés, toplista-műsor, nyitókép, új játék).  A mentés után a lemezképet is összehasonlítja: csak a `SAVED` blokkja változhat.

`python3 test/zone.py [disk|cart|browser|bad]`: a vörös zóna; `python3 test/film.py disk lap3 full`: a játék vége a teljes zárófilmmel.

`python3 test/nodisk.py [hole due zone vortex film menu save other moments slow] [plain reset off]`: a lemez kivétele és visszatétele minden töltésnél, közben magára hagyott, resetelt vagy kikapcsolt meghajtóval; `other`: idegen lemezre semmi nem íródik; `moments`: a kivétel és a reset épp egy blokk olvasása vagy írása közben. `python3 test/calm.py`: a magára hagyott menü minden fájlt egyszer tölt. Az 1571 és a KERNAL-os eset a saját pót-ROM-unkkal megy (`test/drive`).
