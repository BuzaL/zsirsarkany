# Játékmotor

## Sávok

A pálya 6 vízszintes sáv, sávonként 5 sprite jut a szikláknak, a 0-2. sprite a sárkányé: egyszerre legfeljebb 33 sprite, plusz 16 a két keretben. A szikla a saját sávjában marad (kivétel az átlós kő, lásd lent), ezért nem kell sorba rendezni semmit: minden sávhatáron egy rögzített sorú megszakítás átírja az öt sprite helyét, képét és színét (`irq.s`).

- Kis és közepes szikla: vízszintesen repül, a sávon belül legfeljebb 8 képpontot lebeg.
- Nagy szikla: 4 sprite, két szomszédos sáv első négy helyét foglalja el, és mindkét sáv ugyanazokat az értékeket tartja, így a köztük lévő megszakítás nem változtat rajta. Csak vízszintesen mozog.
- A sprite 21 sor magas, a sáv 33. `FIRST_Y` + lebegés + 21 nem lehet több `BAND_H` + 3-nál, különben a sziklák fölött csíkok villannak.

- Átlós kő: amíg két sáv között van, mindkét sáv ugyanazon a helyen, ugyanazokkal az értékekkel tartja (`cross`, `join_band`), ezért a váltás nem látszik. Ha a szomszéd hely foglalt, visszapattan.

## Három alak

A három nehézségnek három sárkánya van: könnyű `gfx/`, normál `gfx/medium/`, nehéz `gfx/hard/` (mindegyikben `ship.txt`, `sad.txt`, `dragon-turn.png`; a könnyűé a `gfx/sheets` mappában). A saját beállítás annak az alakját tartja, amelyikből készült: ami a tizenkét beállítás több mint felénél még áll. A `tools/gfx.js` csomagolja őket (355-384 bájt egy), darabokban, ahol hely van (`SHAPE_...` a `cfg/game.cfg`-ben, a darabolás a `SPLIT` a `gfx.js`-ben); a menüben a `take_shape` (`shapes.s`) bontja ki a választottat. A beszippantott sárkány 9 képe nincs kibontva: bittérképként a `falling.inc`-ben van (267 bájt), a `copy_dragon` egyenesen a sprite-ba írja. Csak a jobbra néző képek vannak meg, a többit a `copy_dragon` másolás közben tükrözi. A toplista-műsor alatt a kibontott képek helyén program van. Mindhárom mindenhol ott van, a kazettán és a cartridge-ben is. Próba: `python3 test/shapes.py [disk|tape|cart]` a kibontott képeket pontonként összeveti a rajzokkal. A faroktűz helye alakonként: `flame_x`, `flame_down` (`ship.s`), a rajza `tools/flame.js`. A zsír csillanása: `GREASE_SHINE` (`settings.inc`; 1 = lüktet, 0 = egyik sem).

## Két sárkány

Egy játékosnál a 0-2. sprite a láng, a farok és a fej. Két játékosnál a 0-2. sprite az első sárkány két fele és a második farka; a második feje a sávok első helyén ül, mind a hat sávban ugyanazokkal az értékekkel. Így sávonként négy hely marad a szikláknak, és láng nincs. A szín egyetlen regiszter sárkányonként, ezért bármelyik a 16-ból választható.

## Egy képkocka

| Rasztersor | Mi történik |
|---|---|
| 8 | felső kijelző helye (8 sprite), vissza 25 sorra |
| 22 | a felső kijelző képei; addig az alsó sor üres sprite-jai futnak ott |
| 33 | két játékosnál színváltás a két zsírcsík között |
| 36 és 192 | zene (`music_play`), a sávok megszakíthatják |
| 45 | a sárkányok sprite-jai |
| 50, 83, 116, 149, 182, 215 | sávváltás |
| 249 | 24 sorra váltás, ettől nyílik ki a keret; alsó kijelző; az elkészült képkocka élesítése |

A főprogram (`game.s`) közben a következő képkockát írja a pufferek rejtett felébe. Ha nem készül el időben, az előző kép marad még egy képkockáig, a zene ettől nem akad meg (`lost` számolja).

A számolás egy része kétfelé van osztva, és csak minden második képkockán fut: sziklák lebegése és forgása, ütközések, lövedékek, kavicsok.

**Túlfutás (2026-12-28):** a sárkányok és a kövek sprite-jai készülnek el először, és rögtön át is adjuk őket (`ready`). Ami utána jön (lövések, találatok, bolygó, csillagok, a lyuk betöltése, kavicsok), csak karaktert és változót ír, ezért átnyúlhat a következő képkockába. Így a könnyű képkockák ideje kisegíti a nehezeket.

**Mi várhat (2026-12-30):** a bolygó, a golyók, a csillagok, a kavicsok és a parázs csak addig kezdődhet el, amíg az átadott sprite-ok még nem látszanak (`no_time_then`: `ready` még nem 0); ami már elkezdődött, átnyúlhat a 249. sor mögé. (Korábban a 8. sorig kezdődhettek.) A csillagok, a golyók és a lyuk képének betöltése nem várhat kétszer egymás után, két sárkánynál a kavicsok pedig egyáltalán nem, különben túl sokszor állnának. A lyuk képének kibontása az alsó keretben is folytatódhat, hogy a következő méret időben ott legyen. Mérve a vörös front alatt (24 kör, ugyanabból az állásból): a képkockák 20%-a helyett 6%-a késik, és a háttér összesen gyakrabban lép, mint előtte (a legnehezebb esetben, a 3. kör 3. pályáján két sárkánnyal a lyuk forgása kb. hetedével, a csillagok és a golyók kb. huszadával ritkábban).

**Megszakítások:** ami nem sáv, annak a bejárata az `EXTRA` elején álló ugrótáblában van (`jump_to`, `irq.s`). Egy sávban az üres helyek csak a 0. sort kapják; a képek mutatói utoljára íródnak, mert a sáv harmadik soráig még az előző sáv legalsó kövei látszanak. Amíg a főprogram a hardver mögé néz, a megszakítás másik bejáraton jön (`irq_behind`), így a többinek nem kell a memóriával foglalkoznia.

## Karakterekből készül

- Csillagok (`stars.s`): soronként egy sebesség és egy szín, képpontonként mozognak 8 előre rajzolt karakterrel. Minden csillagnak saját kódja van, a helye is abban áll.
- Lövedék (`beam.s`): 13 karakter hosszú, 8 függőleges helyzetben előre rajzolva. Minden oszlopban külön magassága van (`bm_path`), ezért tudja a lyuk elgörbíteni.
- A bolygó előtt a lövés a bolygó karaktereinek másolatába rajzolódik (`beam_on_planet`), lövésenként 19 karakter jut rá a bolygó gyűrűje mögött. A bolygó egy cellájához mindig ugyanaz a másolat tartozik, ezért semmi sem ugrál. A cella a lövés színét kapja, a színezés pedig egyetlen menetben megy végig az egész lövésen.
- Vákuumbomba és tűzijáték (`blast.s`): szikrakarakterekből rajzolt gyűrű az állókép fölött. Egy lépés 4 képkocka, mindegyikben minden negyedik sor. Közben a csillagok és a kavicsok lassabban mozognak, így jut rá idő.
- Ami a lövés és a vonal mögött van, arról másolat él `$C000`-tól, onnan áll vissza a kép.
- Kavicsok (`pebbles.s`): 6x6 képpont, 2 képpontos lépés, két fajta: szilánk és ék. A karaktereiket a `stone_row` rajzolja újra folyamatosan, képkockánként két sort; ettől forognak, egymással szemben. Ha kevés az idő, egy képkockára megállnak (`no_time_then`). A sugár hegye összetöri azt, amelyiknek a karakterét felülírná (`pebble_shot`).
- Vonzás (`attract` a `rocks.s`-ben): egyszerre egy tárgyat húz a közeli sárkányhoz; távolság és sebesség: `MAGNET_X`, `MAGNET_Y`, `MAGNET_SPEED`.
- Ha kevés az idő, a csillagok is megállnak egy képkockára (`no_time_then`).
- Bolygó (`planet.s`): tíz karakteroszlop gyűrűben, a program képkockánként tíz sorát tolja el egy képponttal.
- Piros vonal (`front.s`): egyetlen karakter 25 példányban, lépésenként csak ezt az egyet kell átrajzolni.
- Fekete lyuk (`hole.s`): 4 méret, méretenként 4 fázis. A forgás a karakterkészletek váltása, ez nem kerül processzoridőbe; az új méret képkockánként 80 bájtonként töltődik be a háttérben. A forgás (`hole_spin`) a sprite-ok átadása előtt lép, ezért minden megjelenő képkockában pontosan egyet, akármennyi idő jut a többire. Az új méret akkor kerül ki, amikor a sugár már elhagyta a lyukat, de még a 249. sor előtt: így a térkép és a karakterek ugyanattól a képtől érvényesek.

## A dal vezérli

`follow_song` figyeli a `music_bar`, `music_tick`, `music_section` értékeket. A `level.s` egy oszlopa a dal egy része. Ha a sárkány elpusztul vagy elnyelik, a dal a zuhanó ütemre ugrik (`BAR_SWALLOW`), utána csend (`BAR_SILENT`), majd a „Folytatod?” (`ask.s`) és a statisztika (`tally.s`) a szomorú zenével (`BAR_OVER`). Az ütemszámok a `build/song.inc`-ben vannak, és minden pályán ugyanazt jelentik, bár a felvezetők különböző hosszúak. Indítás, gyorsítás, folytatás: `ZENE.md`. Ha a gyors zene egy képkockán belül két lépést tesz, az ütés akkor sem marad ki (`follow_song`).

## Nyitókép és menü

A nyitókép tömörítve végig a memóriában van (`tools/titlepic.js`, 10 000 bájt helyett kb. 4,8 KB). Mutatáskor a karakterkészletek helyére csomagolódik ki (`picture.s`), addig a rögzített karakterek az élő sprite-ok helyén (`$7A00`) várnak, a menü elején onnan állnak vissza. Az áttűnés egy 10 bites léptetőregiszter sorrendjében halad végig az 1000 cellán, kétszer: előbb sötét színnel, 14 képkockával később a véglegessel.

A menüben egyszerre egy irány számít (`menu_stick`): a fel-le erősebb, a jobbra-balra csak rövid tartás után hat, így az érintős botkormány sem állít el semmit.

## Fegyverek

A `weapons.s` táblázataiban minden fegyver egy oszlop: hossz, szünet, hő, színsor. A legtöbb a `beam.s` sugara más számokkal; a géppuska lövései közt (0-s szín) nem rajzol semmit, a hullám magassága oszloponként a `wave_step` szerint változik. A tűzkúp a `blast.s` gyűrűje (`blast_breaks` = 2), a `blast_side` és a `cone_from` miatt csak egy szelet. Egyszerre egy gyűrű lehet, ezért a bomba megvárja a fegyverét (`bomb_wait`). Találatkor a `special_hit` dönt a jégről.

A rakétától kezdve a fegyverek golyók (`orbs.s`): sárkányonként legfeljebb három, két karaktert lépnek minden második képkockán. A képük egy lista (`shapes`, `inks`), a tulajdonságaik egy-egy oszlop: élettartam, találati szélesség és magasság, átüt-e, mekkora gyűrűvel ér véget. A bolygó előtt csak a színük látszik. Ha kevés az idő, egy képkockát várnak.

Az átütő golyók (`o_does` = PIERCES) ereje maga a fajta: `o_next` mondja meg, mivé lesz egy közepes kő után (`O_FAINT`, `O_DIM`, vagy vége). A nagy kő mindig megállítja őket; teljes erőnél a kő `big_hp` értéke előbb 1-re esik, ezért egy találattól szétrobban. A célkövető (`steer`) minden lépésben újraszámolja a meredekségét: sor / távolság, 8 bites osztással, a kő közeledése miatt negyeddel többet, legfeljebb 45 fokig. A lézer mindenen átmegy; a nagy kőnek egy találata kettőt számít (`rocks.s`, `big`).

## Pályák

A `stages.s` a kör számából kapja a pályát (`stage`): 0 bevezető, 1 szórt, 2 hullámok, 3 átrepülő lyuk, utána 1, 2, 3 ismétlődik. A `fall_way` mondja meg, merre zuhannak a kövek (0 sehova, 1 jobbra, 2 balra), ettől függ az is, honnan jönnek és merre szabad fordulni.

- Hullám (`wave_spawn`): egy bájt egy sor kő, bitenként egy sáv; `ME` a sárkány sávja. Minden kő egy hullámban egyforma és egyenesen repül.
- Az átrepülő lyuk `HOLE_PACE` képkockánként lép egy oszlopot, az órához mérve (`step_due`). A következő helyét három képkocka alatt az állóképbe rajzoljuk (`hole_prepare`), a képernyőre egyben kerül, a képkocka legelején (`hole_moves`), mielőtt a sugár odaér. A húzása a távolságtól és a módtól függ (`pull_around`).

## Tömörített képek

A felirat és a lyuk képei a `tools/lz.js` bájtos formátumában vannak, az `unlz.s` játék közben bontja ki őket, képkockánként kb. 80 bájtot. Egy lyukméret négy darab, készletenként egy; a térkép a második, a színek a harmadik készlet karakterei mögé kerülnek. Töltés közben az utolsó készlet látszik.

## Beállítások és mentés

A `level.s` `modes` táblájában minden beállításnak öt fokozata van. A könnyű mindenhol az 1., a normál a 2., a nehéz a 3. (0-tól számolva), az egyéni módban soronként más lehet. A `mode_settings` a játék elején egyszer átmásolja a kiválasztott értékeket az `m_...` változókba, menet közben senki nem nézi a módot.

A beállítások lapja először csak az állóképbe rajzolódik (`hidden`), aztán `slide_step` négy oszloponként csúsztatja be.

A `save.s` a 0., 2. és 3. lapot félreteszi, visszakapcsolja a KERNAL-t, törli és újraírja a `SAVED` fájlt (67 bájt: beállítások, régi ellenőrző bájt, toplista, új ellenőrző bájt; a régi, 21 bájtos fájlból a csúcs és a beállítások megmaradnak), majd mindent visszatesz. A loader a játék előtt a `$0334` címre tölti; ha nincs ilyen fájl vagy hibás az ellenőrző bájtja, az alapértékek maradnak.

## Szövegek és írások

Egy nyelv: a szövegek sorban, az utolsó betűjükben a 7-es bit 1, a végén a nyelv további betűinek képe, összesen 1020 bájt. A program csak a sorszámukat ismeri (`t_...`). Lemezről a `src/langload.s`, szalagról a bevezető (`src/intro.s`) már kibontva adja át, a cartridge-ben a játék maga bontja ki. Indításkor a `take_texts` (`texts.s`) felépíti a mutatótáblát. A fájl elején 4 bájt jel azt ellenőrzi, hogy ugyanahhoz a játékhoz készült-e. Ha a `GAME`-et loader nélkül indítják, nincs nyelv: a feliratok üresek.

Hol vannak a betűk, ha egy írásnak sok kell (`assign` a `tools/letters.js`-ben, `letter` és `more_letters` a játékban):

1. 19 hely mindig megvan. Ide kerül, ami a kör közben kell (a lyuk jelzése, a fordulás, az alsó sor).
2. További 62 a felirat mögötti karakterekbe, a kör alatt ezek helyén a bolygó és a lyuk képe van. A menü és a játék vége újra odaírja őket. A szövegben ezek kódja 1-62, amit betű amúgy nem használ.
3. Ha ez sem elég (kínai, koreai): a nyelvben nem szereplő V, F, G, N, T helyére is jut egy-egy.

Írásonként:

- **Cirill, görög:** a latinnal egyező alakok ugyanazt a karaktert kapják (`=` sorok a betűfájlokban).
- **Héber, arab, perzsa, urdu:** a fordítóprogram fordítja meg a sort, és ő választja ki az arab betűk alakját a szomszédok szerint. Betűnként többnyire két alak van, közös vonalon.
- **Kínai, japán, koreai:** 8 x 8-as kész jelek, csak a szövegben szereplők kerülnek a fájlba. Ezért a szövegek ugyanazokat a jeleket ismétlik.
- **Thai:** a betűk öt sor magasak, a magánhangzó és a hangsúly ugyanabban a cellában van fölöttük vagy alattuk.
- **Hindi, maráthi, bengáli:** egy cella egy mássalhangzó az alatta és fölötte lévő jelekkel, a közös felső vonal köti össze őket. Mássalhangzók összevont jele nincs.

A középre írt sorok elé a `print_at` tesz üres helyet (63-as kód, utána a darabszám).

## Memória

| Cím | Tartalom |
|---|---|
| `$0100` | ritkán használt változók `$017F`-ig, felette a verem |
| `$0200` | változók (indításkor `$0334` a mentett beállítások, `$0300` és `$0375` a nyelv saját betűi) |
| `$0400` | a választott nyelv szövegei |
| `$0801` | főciklus; `$0858`-tól az indítókód helyén a lövések útja és a kavicsok (`OLDVARS`); `$09B0`-tól a pálya utáni képernyők (`CODE3`) |
| `$1000` | zene, program, szintek, táblák `$3FFF`-ig |
| `$4000` | 4 karakterkészlet (vagy a nyitókép), `$6000` képernyő, `$6400` 112 sprite-kép |
| `$8000` | a lemezolvasás időzített ciklusa (`BURST`, laphatáron), program |
| `$C000` | mutatók a szövegekhez |
| `$C0E1` | változók (`NEAR`), a `$CBE8`-nál is van pár (`GAP2`) |
| `$C100` | a zene változói, `$C160`-tól a játéké |
| `$C43E` | program (`EXTRA`) `$C7FF`-ig, tele van (kazettán kb. 85 bájt szabad) |
| `$C800`, `$CC00` | az állókép másolata (karakterek, színek) |
| `$D000` | a hardver mögötti RAM, csak képeknek, tábláknak és olyan programnak, amelyiknek nem kell a hardver: tükrözőtábla (`$D000`), a választott sárkány 11 képe (`$D100`), felirat, a bolygó csomagolva (a kör elején a `planet_start` bontja ki), ritkán kellő táblák és program (`BEHIND`, `BEHIND2`, `BEHIND3`), csomagolt sárkányok. Tele van |
| `$E000` | a nyitókép, a lyuk négy képe (rajtuk később a vörös zóna programja), az 5. pálya a maga képével **vagy** a műsor: mindig csak az egyik, lásd `HATTERTOLTES.md` |
| `$F300`, `$F7A0` | program (`LATE`; `LATE2`, benne egy csomagolt sárkány darabja; mindkettő majdnem tele), `$FD08` két szöveg és pár változó, `$FD60` a mentés helye, `$FEF0` a csillagok táblája |

**A `$D000`-es rész:** a főprogram a `look_behind` és `look_front` között látja. Megszakítás közben is jöhet: az ilyenkor az `irq_behind` bejáraton jön, és visszakapcsol (`main_bank`). Aki saját megszakítást használ (`show_irq`), ne ezt a kettőt hívja, hanem maga kapcsoljon. Ide színes RAM-ot író ciklus nem kerülhet, mert az ilyenkor nem érhető el.

A `$3FFF` alatti rész, a `$8000`-es program és az `EXTRA` szinte tele van; új kódnak előbb helyet kell keresni (`MENTOOTLETEK.md`). A pontos számok: `build/game.map`. A kazetta térképét a `tools/tapecfg.js` készíti a lemezéből: ott a lyuk képei végig a memóriában vannak, a lemezkezelés viszont nincs.

## Az ötödik pálya (`vortex.s`)

- A lyuk (a 8 x 8-as) karakterenként lép, 8, a végén 5 képkockánként. A nyolcféle mozgás két szinusz (oszlop, sor) más-más sebességgel. A kövek minden képkockában annyit sodródnak vele, amennyit a lyuk átlagosan: ettől látszik kameramozgásnak.
- Egy lépés rajzolása négy képkockára oszlik: előbb a képernyő másolata, aztán a képernyő. Fordítva a közben eltűnő lövések a régi képet tennék vissza.
- A kövek a rendes sávokban élnek, de bármerre repülhetnek: `vortex_rocks` viszi őket fel-le, sávhatárnál a `cross` és a `join_band`. Ha a szomszéd sávban foglalt a helyük, `vx_swap` keres másikat.
- Egyszerre legfeljebb 7 kő (két játékosnál 5), a csillagok minden második képkockában lépnek: ennyi fér bele az időbe.

## Nem dokumentált utasítások

A `make undoc` a források másolatát alakítja át (`tools/undoc.js`), az eredeti érintetlen marad. Csak a minden NMOS 6510-en és 8500-on egyformán működő utasításokat használja (`lax`, `alr`, `anc`, `axs`), és csak ott, ahol bizonyíthatóan ugyanazt teszik. Eredmény: 18 bájttal kisebb program, mérhető gyorsulás nincs, mert a forró ciklusok indexelt betöltésből és tárolásból állnak, azokra nincs rövidebb nem dokumentált alak.

## Gyorstöltő

`src/fastload.s` a C64-en, `src/drive1541.s` az 1541-ben fut. A loader sima KERNAL-hívásokkal megnézi, 1541-es-e a meghajtó (`$1802` = `$1A`, `$1C02` = `$6F`), és ha igen, `M-W` és `M-E` paranccsal elindít benne egy 81 bájtos darabot, az veszi át a többit.

- **Sorrend:** a C64 megmondja, melyik sáv és melyik szektor kell, a meghajtó azt adja, vagy a sáv bármelyik másikát, amelyik előbb ér a fej alá. Egy sáv így kb. három fordulat, a lemez szektorkiosztásától függetlenül. A C64 rakja sorba a szektorokat (`$A000-$B4FF`).
- **Olvasás:** a meghajtó olvasás közben szétszedi a GCR-bájtokat nyolc táblaindexre, küldés közben alakítja bitpárokká. Külön dekódolás nincs.
- **Átvitel:** egyszerre két bit megy a CLK és a DATA vonalon. Egy szektor 33 csomag, egyenként 8 bájt. Minden csomag közvetlenül egy badline után indul, és a következő előtt véget ér, ezért maradhat bekapcsolva a kép.
- **Hiba:** a szektor és a fejléc ellenőrző összegét a C64 számolja, így az átvitel hibája is kiderül. A rossz szektort újra kéri. 16 rossz szektor vagy 3 másodperc csend után leállítja a meghajtó programját (ATN), megvárja, amíg az újraindul, és KERNAL LOAD-dal tölt.
- **Memória töltés közben:** `$CA00-$CE9F` program, `$CF00-$CF6F` táblák, `$A000-$B4FF` a sáv szektorai, `$57-$78` változók, a teljes `$0100-$01FF`. A `$0300-$0313` és `$0375-$07FF` területen a kibontott nyelv vár, ahhoz a játék töltése nem nyúl. Egy fájl legfeljebb `$9FFF`-ig érhet. Sorrend: nyelv, `SAVED` (elhagyható), játék.
- **Minden nyelvnek egy fájl** (`tools/langfile.js`): benne van a nyelv összes szövege, a játéké, a bevezetőé és a filmeké, tömörítve 6-9 blokk. A neve a lemezen `LANGUAGE-` és a nyelv kódja. Az 1. oldal négy nyelve (`ON_SIDE_1`) egy közös fájl, a `LANGUAGES`: 20 blokk a négy külön fájl 28 blokkja helyett, mert a későbbi nyelv a korábbiakra hivatkozhat; csak annyi blokkot olvas belőle, amennyi a választott nyelvig kell (7, 11, 16, 20). Ára: a német és a francia kb. 1,5 s-mal később van meg, a magyar és az angol hamarabb. A 2. oldalon ez nem kell, ott 148 blokk szabad. A `src/langload.s` tölti és bontja ki (közös rész: `src/langtake.inc`); a filmtöltő ugyanebből veszi a film szövegét.
- **Két oldal:** az 1. oldalon minden ott van, nyelvből a `Makefile` `ON_SIDE_1` sora (magyar, angol, német, francia) és a `LANGUAGE-LAST`, az utoljára választott másik. A többi nyelv a 2. oldalon van, a `MUSIC` mellett. Ha a nyelv nincs az 1. oldalon, a `src/side.s` forgó lemezt mutat (`tools/side.js` rajza, 12 x 11 karakter, az 5¼ colos lemez arányaival): megáll úgy, hogy a kért oldal van szemben, a száma a címkén, alatta `1 → 2` vagy `2 → 1`; másodpercenként megnézi a lemezt, és magától megy tovább; RUN/STOP visszavisz a nyelvválasztóba. A bevezető alatt a `src/remember.s` a nyelvet a `LANGUAGE-LAST` fájlba, a számát a `SAVED`-be írja, blokkonként a régi fölé, ezért legközelebb nem kell fordítani. Írásvédett lemezzel ez kimarad.
- **A mentett nyelv:** a nyelvválasztó azon áll, és 4 s után magától indul. Bármelyik gomb megállítja.
- **Gyorsindítás** (`src/start.s`, a lemezen `FAST START`, egy blokk): 4 bájt jelet tesz a `$02A7`-re, betölti és indítja a `ZSIRSARKANY`-t; a nyelvválasztó ezt látva nem rajzol, hanem a mentett nyelvvel rögtön továbbmegy (`at_once`). Ha a nyelv nincs az 1. oldalon, magyarul indul, nem kér lemezfordítást. A blokk másik fele a meghajtóban fut, lásd `HATTERTOLTES.md`.
- **Fájltípus:** az első program kivételével minden `SEQ` (`src/filetype.inc`), ezért sima `LOAD`-dal nem indítható. A gyorstöltőnek mindegy, a KERNAL a név végén `,S`-t kap.
- **Önkicsomagoló programok** (`tools/pack.js`, `src/unpack.s`): a `GAME` 3,8 s alatt bomlik ki (régen 5,7), a nyelvválasztó 1,6 s alatt (régen 2,3). A kicsomagoló a csomagolt adat mögött, a RAM tetején fut, a `$0100`-`$07FF` részhez nem nyúl. A formátum a régi, a `src/decrunch.inc` is olvassa: az a rövidebb, lassabb változat a futó programokba. A keresés eredményét a `build/cache` őrzi. A súly (`WEIGHT`) dönt méret és sebesség között: 0 a legkisebb, a játéké 2.
- **`LOGO` = a `GAME` vége:** a nyitókép nem tömöríthető tovább, ezért nyersen, új blokkon kezdve a `GAME` végén van, és a könyvtárban a `LOGO` név ugyanezekre a blokkokra mutat (20 blokk nyereség). Ezért a lemezen nem szabad VALIDATE-et futtatni (a közös blokkok miatt hibát jelez), sem a `GAME`-et vagy a `LOGO`-t törölni; fájlonként másolva jó marad, csak 20 blokkal több.
- **40 sáv:** a gyorstöltő és a játék háttértöltője a 36-40. sávot is olvassa, de a mostani lemezeknek nincs rá szükségük. Próba: `test/drive/run.py far`.
- **A menü alatt** a meghajtó programja tovább fut, és szektoronként küldi a zászlókat, amikor a képen nincs sprite: sprite és badline alatt a VIC megállítja a processzort, és elcsúszna a bitek időzítése. Ilyenkor a kért szektort akkor is elküldi, ha az egy másik fájllal együtt egyszer már átjött (`$20`-as bit).
- A böngészős emulátorban nincs meghajtó-processzor, ott azonnal a sima LOAD jön.

## Toplista

`table.s`. Névbeíráskor (`naming`) a `read_input` nem irányt, hanem betűt olvas (`type_key`). A nyelvi fájl harmadik részében a felirat mögött a toplista fejléce jön (`best_text`). A koreai és a kínai szövegek néhány latin betű rajzát lecserélik; ezek eredetije a nyelvi fájlban a cserebetűk mögött van, és a `latin_letters` teszi vissza a toplista idejére. Ezért ott a `best` és a `saving` szöveg nem használhat cserebetűt, ezt a `tools/checktexts.js` ellenőrzi.

**A toplista-műsor** (`show.s`, soronként egy sárkány, más-más színben, a következő akkor jön, amikor az előző félúton van; kövek, lángoló sorok) két külön darab: `$4F00` (4300 bájt, ezzel indul) és `$E000` (4309 bájt, kövek, bólogatás, repülő név; közben érkezik, lásd `HATTERTOLTES.md`). Az első a karakterkészletek és a kör változóinak helyére költözik, ezért a végén a `wipe` és a `copy_sets` állít helyre mindent. Saját megszakítása van (`show_irq`, legfeljebb 22 mozgó kép). Amíg nincs a memóriában, a `table.s` egyszerű lapja látszik; kazettáról mindig az. Magától (15 s) sárkány nélkül jön, F7-re és játék után sárkánnyal; F7-re gombnyomásig marad, játék után 40 s-ig. Aki így megnézte, annak a menü után a nyitókép jön, nem megint a toplista (`shows`). A legutóbbi beírás sora (`last_entry`, csak a memóriában) repül. Próba: `python3 test/table.py`, minden nyelv képe: `python3 test/table.py pictures MAPPA`.

## Bolygók

`planet.s`. Amíg nincs bolygó, a `planet_wait` számol vissza (8 képkockánként egyet), aztán a `planet_comes` új magasságot, színt és sebességet sorsol. Mire egy bolygó átér, a képe pontosan ötször fordul körbe a gyűrűben, ezért nem kell újra bemásolni. Páros `planet_ink` a gyors bolygó. A lyuk előtt már nem indul olyan, amelyik nem érne át. Két játékosnál csak lassú jön és csak felül, mert a lövések előtte sok időbe kerülnek. Ha kevés az idő, egy képkockára megáll (`no_time_then`). A kövek színét a `rock_tint` tolja el, a dal minden szakaszában újrasorsolva.

## Billentyűk

`src/game/input.s`. A billentyűzet mátrixában nincs dióda: három lenyomott gomb egy téglalap sarkain negyediknek is látszik. Z + bal Shift + szóköz például RUN/STOP-nak, ezért a RUN/STOP csak felengedett szóköznél számít. Az 1-es joystick a 0–4. sorok, a 2-es a 0–4. oszlopok gombjainak látszik, ezért két játékosnál a bomba és a megfordulás gombjai az 5–7. sorban vannak úgy, hogy egymást se zavarják. `test/keys.py` mindezt végigpróbálja. A `bomb_hit` és a mögötte lévő `turn_hit` egy képkockáig él, a lenyomás pillanatában.

**Melyik képernyőn mi mit csinál** (`test/monkey.py` WANT táblája ugyanez, és véletlen gombokkal próbálja):

| Képernyő | tűz, RETURN | szóköz | RUN/STOP | F7 | irányok, kurzorgombok |
|---|---|---|---|---|---|
| nyelvválasztó | indít | indít | – | – | földrész, nyelv |
| lemezfordítás | – | – | vissza a nyelvekhez | – | – |
| bevezető | tűz: tovább, a 4. lapon indít; RETURN: indít | tovább (a 4. lapon –) | vissza (az 1. lapon –) | – | balra-jobbra lapoz |
| menü | indít | beállítások | – | toplista | sor, érték |
| beállítások | indít | vissza | vissza | – | sor, érték |
| nyitókép | menü | menü | menü | menü, aztán toplista | menü |
| toplista magától | menü | menü | menü | menü | menü |
| toplista F7-re, játék után | menü | menü | menü | menü | – |
| névbeírás | kész | szóköz a névbe | kész, menü | – | – |
| játék | tűz (RETURN: –) | tűz, joystick mellett bomba | statisztika | – | repülés (kurzorgombok: –) |
| „Folytatod?” | a választott | a választott | menü | – | választ; Y, N dönt |
| statisztika | tovább | tovább | menü | – | – |
| film | tűz: vége (RETURN: –) | vége | vége | – | – |

- Az `anybody` mondja meg, nyúlt-e valaki bármihez (botkormány, szóköz, RUN/STOP, F7); ettől indul elölről a 15 másodperc, a `menu_open` és a `settings_close` is nulláról indítja.
- Az F7 nem vész el, amíg valami áttűnik: az `f7_wish` megőrzi, amíg a menü meg nem áll.
- Ami még le van nyomva, amikor a menü jön, az a menüben nem számít (`stick_line` = `STICK_WAITS`, `space_down`, `old_input`).
- A filmek ciklusra kimértek, ezért ott a RETURN figyelésére nem jut idő; a böngészőben az Enter tűzgombként így is átugorja.

## Bevezető

Négy lap a játék előtt: a történet, az irányítás, a fegyverek, a tárgyak. `tools/intro.js` rajzolja és tömöríti, `src/intro.s` mutatja; szövegei: `src/texts/intro-xx.txt`, a fegyverek neve és nyila a játékból jön. A program egy része a játék fölött marad (`$E500`-`$FFF9`, `src/introdef.inc`), ezért lapozni töltés és kicsomagolás közben is lehet. Balra-jobbra vagy a kurzorgombok lapoznak, tűz és szóköz előre, RUN/STOP vissza; játékot csak a RETURN indít és az utolsó lapon a tűz. Ahol nincs több lap, az a nyíl sötét (`arrow_inks`). Magától nem indul el semmi: ha minden bejött, a sárkány zöld lesz, és villog a RETURN jele. Kép az összes lapról: `node tools/intro.js --show MAPPA hu,en`.

Ahol a nyelv sok saját jelet kér (koreai, kínai, japán), a betűk egy része minden lapozáskor újra bekerül a karakterkészletbe.

**Színes keret:** ahol a gép fekete képernyővel bont ki valamit, a keret az épp olvasott bájtok színét mutatja. Lemezről a nyelvválasztó előtt (kb. 1,5 s) és a bevezető után, a nyitókép előtt (kb. 1,2 s; amikor a nyitókép később, a menüből jön vissza, ugyanennyi ideig csak sötét a kép, mert a színes csíkok újraindulásnak látszottak: `stripes`); szalagról a nyitókép előtt (1 s). Cartridge-ben nincs ilyen várakozás.

## Felirat a nyitóképen

A nyelvi fájl végén egy harmadik, külön csomagolt rész van: a játék nevének jelentése 24 betűre középre igazítva (`name` a szövegfájlban, a magyarban üres, ezért ott csupa szóköz: nincs elágazás). `texts.s` a `name_text`-be bontja ki, `picture.s` az alsó keret nyolc sprite-jára írja, mielőtt a kép felülírná a betűket. `sprites_low` és `sprites_top` mondja meg a megszakításnak, melyik keretben látszanak a sprite-ok; `caption` a színt a kép áttűnéséhez igazítja.

## Nyelvválasztó

`src/globe.s`, adatai: `tools/globe.js`. A földgömbnek 24 nézete van (15 fokonként). Egy nézet 7 oszlop, 112 sor, képpontonként egy bit: szárazföld vagy tenger. Az elsőt a kép előtt, a többit a háttérben számolja ki a gép a térképből (`one_line`), előbb a szomszédos földrészekig vezetőket.

A nevek görgetője (`wheel`) földrészváltáskor három nevet lép. Addig, amíg meg nem áll, két lista van egymás alatt: `seam` a régi földrész utolsó kiválasztott nevének helye, onnan kifelé a régi lista nevei jönnek (`old_first`, `old_number`, `old_item`). A zene (`src/tune.s`, hangok: `tools/tune.js`) földrészenként más hangszerrel szól, a földgömb fordulása és a töltés alatt hallgat. A botkormányt a megszakítás figyeli (`joy_new`), hogy lassú rajzolás alatt se vesszen el lökés. Ha a gyors töltés menet közben feladja, `fast` 0 lesz, és a menü is a KERNAL-lal tölti a zászlókat.

Rajzoláskor (`one_row`) minden bájtot összevet az éppen láthatóval, és csak a különbözőket írja ki. Egy nézet így kb. egy képkocka, fordulás közben két képkockánként jön egy új. Addig a sárkányok, a nevek és a töltés áll (`turning`). A földrész sárga színe csak megérkezéskor gyullad ki.

A kép felső fele bitkép (gömb, zászló), az alsó karakter. A botkormányt a megszakítás figyeli, így a rövid lökés sem vész el.

**Zászlók:** az `item_flag` minden sorhoz a zászló számát adja, az összes földrészen végigszámolva; a `flag_first` az egyes földrészek első zászlója. Egy sornak így bármennyi társa lehet (régen 32 volt a határ, és Európában 38 sor van). Repülés közben a zászló sprite-jai a 256. sor alatt is adatot kérnek (a magasságuk 8 bites), ezért olyankor ott nem indul lemezolvasás (`room`).

**Tűz a nyelvválasztóban:** joystick és billentyű együtt tűznek látszhat (le és Z, fel és F1, balra és C, jobbra és B a 2-es porton), a Shift, a kurzor le és a W együtt RETURN-nek. Ezért az egyik port iránya mellett a másik port tüze nem számít (`sticks`), a RETURN és a szóköz pedig csak akkor, ha a maga oszlopában egyedül van lenyomva. Tűznek csak az számít, ami két képkockán át le van nyomva, és előtte fent volt.

## Kazetta

A szalagon ezek vannak: (1) `src/tape.s`: a KERNAL tölti, lassú, ezért csak a gyors töltőrutin van benne. (2) `src/tape2.s`: a nyitókép, a bevezető és a szalag nyelvei; kirakja a képet, és visszahívja a töltőrutint. (3) A játék öt darabban. Az első alatt a kép látszik, és ekkor lehet nyelvet választani. Utána indul a bevezető, és minden darab után magától lapoz egyet (kb. 18 s egy lap). Ha minden bejött, a bevezető úgy működik, mint lemezről.

A nyelveket a `Makefile` elején a `TAPE_LANGS` sor adja meg, egytől négyig. A darabolást a `tools/tap.js` végzi, az első vágás helye a `TAPE_KEEP` (`src/tape.inc`). A szünetek hossza a lapok rajzolásához van mérve: 1,03 s a kép, 0,90 s a bevezető indulása, legfeljebb 0,35 s egy lap.

Egy impulzus egy bit: 224 vagy 408 ciklus, a határ 316. A különbség nagyobb, mint amennyit egy rossz sor és a sprite-ok elvesznek, ezért maradhat bekapcsolva a kép. Az alsó keretet az impulzusra váró ciklus nyitja ki.

A játékból a `TAPE` változat megy a szalagra: nincs benne nyitókép, a `$D000`-`$E2DA` terület szabad. A menü a toplistával váltakozik.
