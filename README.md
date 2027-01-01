# Zsírsárkány (Grease Dragon)

C64 source of an AI-generated C64 game, co-created with me.

A shooter for the Commodore 64 (PAL, SID 6581): two players, twelve weapons, five stages in three rounds, a black hole, three films, its own music and 72 languages. Everything that the machine runs is in this repository: game, music player, fast loader, tape loader, and an emulator that plays the game in a browser (`webc64/`).

- **Play in the browser, also on a phone:** <https://buzal.github.io/zsirsarkany/> (the same as a file: `release/zsirsarkany.html`).
- **Play on a C64 or in an emulator:** `release/zsirsarkany.d64` (side 1 of the disk; `zsirsarkany-2.d64` is side 2, only needed for languages other than Hungarian, English, German and French), `release/zsirsarkany.crt` (EasyFlash cartridge) or `release/zsirsarkany.tap` (tape, in Hungarian and English), in VICE. The music for SID players: `release/zsirsarkany-sid.zip`.
- **Watch:** [the trailer](https://www.youtube.com/watch?v=Aq2z9Z49IWE); [the whole game with all three films](https://www.youtube.com/watch?v=QSqXusQeSTo) (v33, 22 minutes, played by a robot).
- **Read:** the player's booklet, 12 pages, [in English](https://github.com/BuzaL/zsirsarkany/releases/download/v33/grease-dragon-booklet.pdf) ([to print](https://github.com/BuzaL/zsirsarkany/releases/download/v33/grease-dragon-booklet-print.pdf)), [in Hungarian](https://github.com/BuzaL/zsirsarkany/releases/download/v33/zsirsarkany-konyv.pdf) ([to print](https://github.com/BuzaL/zsirsarkany/releases/download/v33/zsirsarkany-konyv-nyomtathato-fuzet.pdf)). How it was made: [`docs/booklet`](docs/booklet/README.md).
- **Music:** `make sid` writes `build/sid-release/` for SID players: all twelve tunes in one file and one by one, with their lengths (`DOCUMENTS/Songlengths.md5`, README in English). `build/zene.prg`, also on side 2 of the disk, plays every tune and every sound of the game; L switches it to English, keys: 0-9 tunes, + and - step, P pause, M music off, F7 the page with the sounds.
- **The disk:** `LOAD"*",8,1` starts with the choice of a language, `LOAD"FAST START",8,1` (then `RUN`, too) with the language of the last time and no questions. If the disk is taken out or the drive is reset while the game runs, the game goes on, shows a floppy when it needs the disk, and continues by itself when it is back. One drive is enough: a 1541, 1541-II, 1570 or 1571 loads fast, others (1581, SD2IEC) with the slow routines of the KERNAL.
- **Build:** cc65, Node.js, gcc and `c1541` (part of VICE); `make`.
- **Licence:** the program is MIT; the music and the sounds are CC BY 4.0 ([`LICENSE-MUSIC.md`](LICENSE-MUSIC.md)); some fonts are OFL: [`CREDITS.en.md`](CREDITS.en.md).
- **History:** the tags v1, v2 ... are the versions, each with its own disk in `release/`.

The rest of this page is in Hungarian.

## Zsírsárkány: C64-játék és zene

Írta: BLZ és Claude. PAL Commodore 64, régi SID (6581).

**Játékos könyvecske:** 12 oldal, [olvasáshoz](https://github.com/BuzaL/zsirsarkany/releases/download/v33/zsirsarkany-konyv.pdf) és [nyomtatáshoz](https://github.com/BuzaL/zsirsarkany/releases/download/v33/zsirsarkany-konyv-nyomtathato-fuzet.pdf) (A4, kétoldalas, a rövid él mentén fordítva). A forrása: [`docs/booklet`](docs/booklet/README.md).

**Menü:** fel-le választ sort, jobbra-balra állít. A **tűzgomb** (billentyűzeten a RETURN) mindig indít, a **szóköz** a beállításokat nyitja. 15 másodperc tétlenség után megjelenik a toplista-műsor, aztán újra a menü. (A nyitókép lemezről és kazettáról csak induláskor látszik; a cartridge-en és a böngészőben a toplistával váltakozik.) A kurzorgombok is jók.

**Gombok mindenhol:** tűz vagy RETURN = tovább, indítás, rendben. RUN/STOP = vissza, játékot sosem indít. F7 = toplista a menüből és a nyitóképről; onnan a tűz, a RETURN, a szóköz, a RUN/STOP és az F7 is a menübe visz. Ami magától jött elő (nyitókép, toplista), azt bármelyik ilyen gomb vagy a botkormány elküldi. Egy lenyomás csak egy képernyőn számít, és a menü mindig a teljes 15 másodperccel indul.

**Kiszállás:** játék közben a RUN/STOP (böngészőben Esc vagy a Menü gomb) befejezi a játékot: jön a pálya statisztikája, és ha belefér, a név a toplistára. Még egy RUN/STOP rögtön a menübe visz. Az ÖRÖK LÁNG módból is így lehet kilépni.

**Alsó sor játék közben:** `R.1 L.3` = hányadik kör (mind az öt pálya egy kör; a 2. és a 3. kör a 2. pályával kezdődik, a 3. után meg van nyerve a játék) és hányadik pálya, mellette a zene tempója és a csúcs.

A lövéshang alapból PREMIX (a zenébe keverve), a menüben CLASSIC-ra váltható. PREMIX-ben minden fegyvernek saját hangja van, CLASSIC-ban az eredeti lézerhang szól.

Két játékosnál a menüben piros CPU felirat jelzi, ha valamelyik sárkány fegyvere a Zsírrakéta: ilyenkor a játék néha belassulhat.

Gyakorláshoz a SEBZÉS a legalsó fokozaton 0: a kövek és a kavicsok nem sebeznek, a fekete lyuk és a piros vonal viszont igen.

**Beállítások:** a menüben a szóköz becsúsztatja a beállítások lapját, annak a módnak az értékeivel, amelyik a NEHÉZSÉG soron áll. Amint bármit átállítasz, a mód EGYÉNI lesz. A szóköz (vagy RUN/STOP) visszavisz a menübe, közben mentés; a tűzgomb rögtön indít.

**Toplista:** az öt legjobb pont, hatbetűs névvel; az elején öt kezdő név áll benne, őket kell legyőzni. Ha beleférsz, a játék vége után írhatod be a billentyűzeten: DEL töröl, RETURN a vége. A joystick tűzgombja elfogadja azt, ami épp ott áll (elsőre üres, később az utoljára beírt név), a RUN/STOP szintén, és rögtön a menübe visz. A menüben magától is előjön, felváltva a nyitóképpel. Aki túlél egy kört és megy tovább, annak a pontja csak a végén kerül be.

**Mentés:** a toplista és az egyéni beállítások a lemez `SAVED` fájljába kerülnek (visszalépéskor a beállításokból, illetve a játék végén). Írásvédett lemezzel, kazettáról vagy meghajtó nélkül kimarad. A böngészős változat a böngésző tárhelyére ment.

**Nyelvválasztó:** balra-jobbra a földgömb fordul egy másik földrészre, fel-le választasz nyelvet, tűzre indul. A zászlót az egyik sárkány viszi, a másik hozza, alul az ország angol neve látszik. Csak annak a földrésznek a zászlói töltődnek be, amelyiknél állsz, a többi akkor, ha épp nem nyúlsz semmihez. Forgás közben minden más megáll.

**Két lemezoldal:** az 1. oldalon van a játék magyarul, angolul, németül és franciául, a 2. oldalon a többi 68 nyelv (és a `MUSIC`, ami csak a zenét játssza). Ha más nyelvet választasz, egy forgó lemez kéri a 2. oldalt, aztán megint az 1.-t: a kért oldal száma áll szemben a címkén, alatta `1 → 2` vagy `2 → 1` mutatja, merre kell fordítani; magától észreveszi, ha megfordítottad, a RUN/STOP visszavisz a nyelvekhez. A választott nyelv az 1. oldalra íródik, ezért legközelebb már nem kell fordítani. Írásvédett lemeznél minden alkalommal kell.

- **Lemezre írás:** a `zsirsarkany.d64` egy sima, 35 sávos lemez 1. oldala, a `zsirsarkany-2.d64` a másik oldalé. Akinek elég ez a négy nyelv, annak a 2. oldal nem kell.
- **Gyorsindítás:** `LOAD"FAST START",8,1`, majd `RUN`. Egyblokkos program a `ZSIRSARKANY` után: betölti a játékot, a földgömb kimarad, és az utoljára választott nyelvvel jön a bevezető, aztán a játék. Ha még nem volt választás, vagy a nyelve nincs az 1. oldalon, magyarul indul. A földgömbhöz `LOAD"*",8,1` kell: lemezről a játék menüjéből nincs visszaút a nyelvekhez (a cartridge-ben az F1 az).
- **Ha kiveszed a lemezt, reseteled vagy kikapcsolod a meghajtót:** a játék megy tovább. Ha épp kellene valami a lemezről, egy villogó floppy látszik, és amint a lemez újra bent van, magától folytatja; pont, élet, pálya megmarad. A RUN/STOP a menübe visz. A parázs és a film kimarad, ha épp nincs lemez, a menü műsora és a nyitókép később magától visszajön, a mentés megvárja a lemezt. Másik lemezre a játék sosem ír.
- **Meghajtók:** 1541, 1541-II, 1570 és 1571 gyorsan tölt. Az 1581 és az SD2IEC a KERNAL-lal, lassan: ott az első pálya előtt kb. 10 s-ra megáll a kép és a zene. Két meghajtót nem kezel, és az 1571 sem olvassa magától a lemez másik oldalát, a miértje: `docs/HATTERTOLTES.md`.
- **VICE:** ha a lemez forog, a 8-as meghajtóba a másik lemezképet kell csatolni.
- Az 1. oldalon ne futtass `VALIDATE`-et: a `LOGO` és a `GAME` közös blokkokat használ.

**Bevezető:** a játék előtt négy lap: a történet, az irányítás, a fegyverek és a tárgyak. Közben tölt a játék. Balra-jobbra (vagy a kurzorgombokkal) oda-vissza lapozhatsz, a szóköz előre, a RUN/STOP vissza; az első és az utolsó lapon az a nyíl sötét, amerre nincs több. A tűzgomb is lapoz, az utolsó lapon indít; a RETURN bármelyik lapról rögtön indít.

**Gyorstöltő:** az első programot (13 blokk) még a gép rendes, lassú töltője hozza be. Az saját programot küld az 1541-es meghajtóba, onnantól minden gyorsan jön: a nyelvválasztó, a zászlók, választás után pedig a nyelv, a bevezető és alatta a játék. A kép közben látszik, csík mutatja, hol tart. Ha a meghajtó nem 1541-es, vagy bármi gond van, magától a sima LOAD jön. Piros keret: hiányzó vagy hibás fájl, tűz, szóköz vagy Return újra megpróbálja.

**Gombok egy játékosnál:** joystick a 2-es portban, vagy billentyűk: Z balra, X jobbra, ; (vagy :) fel, / le, szóköz a tűz (a W A S D is jó). Megfordulás: bármelyik Shift. Bomba: B vagy Q, joystick mellett a szóköz is.

**Két játékos:** két joystick, a másodiké az 1-es portban. Az 1. játékos bombája Q, megfordulása a bal Shift; a 2. játékosé K és @. Azért mások, mert a jobb Shift, a B és a szóköz ugyanazon a vonalon van, mint az 1-es joystick tűzgombja. Ketten egy C64 billentyűzetén nem lehet játszani.

 Ha az egyik sárkány kiesik, a társa visszahozhatja: elég, ha zsírt, pajzsot vagy bombát vesz fel (ezt ő is megkapja). Félig teli zsírral jön vissza. Ami zsír az egyiknek már nem fér, az a másiké.

**Irányítás:** a sárkány arra lő, amerre néz. Megfordulás: Shift, vagy csak joystickkal: gyors előre-hátra és tűz (ha jobbra néz: jobb, bal, tűz; ha balra: bal, jobb, tűz; 1 másodpercen belül, vízszintesen). A tüzet közben végig is lehet nyomni. A fekete lyuknál csak a lyuktól elfelé lehet fordulni.

A felszedhető tárgyak (zsír, pajzs, bomba) a közeli sárkány felé repülnek.

**Fegyverek:** minden sárkányszínnek más a fegyvere, a neve a menüben a szín mellett van. Színváltáskor a sárkány meg is mutatja. A fegyver melegszik (vékony vonal a zsírcsík alatt): 80% felett a sárkány lassan pulzál, ha betelik, gyorsan villog, és 1-2 másodpercig nem tud lőni.

| Szín | Fegyver |
|---|---|
| zöld | Sárkánytűz: kiegyensúlyozott |
| piros | Tűzkúp: 45 fokos, rövid robbanás előre |
| kék | Jégsugár: negyedére lassítja, amit nem tör össze; a közepes kő másodjára törik |
| sárga | Géppuska: hármas sorozatok, kicsit szór |
| fehér | Lézer: négyszer olyan gyors és hosszabb, mindenen átmegy; a közepes kőből nem marad szilánk, a nagynak egy lövés kettőt számít, de melegít |
| narancs | Zsírrakéta: 2-3 sáv szélesen talál, a gyűrűje a szomszédokat is viszi |
| türkiz | Hullám: fel-le kígyózik |
| lila | Plazmagolyó: lassú, és kb. fél képernyőnyit repül. A kicsi köveken átmegy; egy közepes elveszi az ereje felét (kisebb golyó lesz), a második megállítja; a nagyot teljes erővel egyszerre szétrobbantja, de ott véget ér |
| ezüst | Sörét: három golyó legyezőben, rövid hatótávval |
| égkék | Célkövető: a legközelebbi, előtte lévő kő felé fordul, legfeljebb 45 fokban |
| rózsaszín | Töltött: koppintásra kis lövés; kb. 0,7 másodpercig nyomva tartva a sárkány fényleni kezd, és elengedéskor nagy golyót lő, ami úgy veszti az erejét, mint a plazma |
| almazöld | Akna: kicsit előrerepül, aztán kb. 4 másodpercig kőre vár, és gyűrűvel robban; három sor magasan közben elsöpri a kavicsokat (a menüben 1 másodperc után magától) |

**Vákuumbomba:** akinek 50%-nál több zsírja van, annak a kövekből bomba is eshet, legfeljebb kettő vihető.  A növekvő gyűrű mindent összetör egy kb. fél képernyő széles körben; a kövekből ilyenkor is eshet zsír, pajzs és bomba.

**Pontok:** a pontszorzó 1 és 50 közötti szám, a pontok ennek a tizedével szorzódnak: könnyű 10, normál 20, nehéz 40, egyéni módban a beállítások döntenek (a súlyuk a `step_points` táblában, `settings.s`). A lyuknál ütemenként annál több pont jár, minél közelebb mersz maradni.

**Az öt pálya** (a menü PÁLYA sorában választható; a menü megjegyzi, meddig jutottál):

1. Csillagpor: a lyuk csak gyengén húz, piros vonal nincs, elég a dal végéig életben maradni.
2. Kőzápor: sűrűbb, szórtabb, ferdén is repülő kövek. A lyuk egyre jobban húz, és csak előre repülve van elég ereje a sárkánynak. Jobbról piros vonal indul: aki mögé kerül, elveszett. Ha a vonal megtette a képernyő 50, 60 vagy 70%-át (könnyű, normál, nehéz; itt még 15%-kal kevesebbet), a pálya kész.
3. Kőáradat: gyors kősorozatok szűk sávokban, fal réssel, lépcső, alagút. A vége olyan, mint a 2. pályán.
4. Eseményhorizont: a lyuk átrepül a képen jobbról balra: fölötte vagy alatta kell elmenni mellette, és közben megfordulni. A kövek már előtte felé kezdenek zuhanni. Piros vonal nincs.
5. Örvény: a kamera a lyuk körül kavarog, a lyuk fel-le és jobbra-balra vándorol a képen (nyolcféle mozgásból minden alkalommal három jön), a kicsi és közepes kövek minden oldalról jönnek és felé esnek. Kb. egy percig tart, közben a zene, a kövek és a lyuk is egyre gyorsabb, és egyre erősebben húz. Itt minden irányba egyformán gyors a sárkány, fordulni is mindig lehet.

A lyuk a 2. és 3. pályán az idő múlásával egyre erősebben húz: a felénél már csak megfordulva lehet előle menekülni, az elsőn finomabb. A bolygók is vonzanak, a kövek pályáját láthatóan elhajlítják. A 3. pályán a zene, és vele együtt a kövek, az elejétől a végéig egyenletesen gyorsulnak: percenként könnyűn 185-ről 275, normálon 190-ről 325, nehezen 230-ról 366 ütésre.

**A pálya vége:** győzelemkor a lyuk megáll és elhalványul, tűzijáték jön (egy másodperc után tűzgombbal átugorható), aztán a statisztika. Soronként egy kőméret (kavics, kicsi, közepes, nagy), az első oszlop az ütközés, a második a találat, legalul a halálok száma. Két játékosnál középre kerül, a jobb érték fényes. Tűzre a tévé kikapcsol, és jön a következő pálya. Az ötödik után újra az első jön, és eggyel nő a kör száma.

**Halál után:** 9-től visszaszámol a „Folytatod?”. A sárkány maga mutatja a választást: a NEM mögött szomorú, az IGEN-hez előre kirepül a képből, és a másik oldalon jön vissza. Tűz (egy másodperc után) vagy Y/N dönt, magától nem. Aki folytatja, annak a szakasz elejéről megy tovább a játék tele zsírral, de a szakasz kezdete óta szerzett pontjai a felükre csökkennek. Egy játékosnál a menü HALÁL UTÁN sorában az ÖRÖK LÁNG módot is lehet választani: ott kérdés nélkül megy tovább, a halálokat a statisztika számolja.

| Fájl | Mi ez |
|---|---|
| `build/zsirsarkany.d64` | a lemez 1. oldala: `LOAD"*",8,1` majd `RUN`, a loaderben nyelvet lehet választani; `LOAD"FAST START",8,1`: az utolsó nyelvvel, kérdés nélkül. A nagy képeket menet közben tölti és a háttérben ment, lásd `docs/HATTERTOLTES.md` |
| `build/zsirsarkany-2.d64` | a lemez 2. oldala: a többi 68 nyelv és a `MUSIC` (zeneprogram) |
| `build/zsirsarkany-web.d64` | a két oldal egymás mögött egy fájlban, csak a böngészős változatnak |
| `build/zene.prg` | külön program (a 2. oldalon is ott van): a játék minden zenéje végig, magától, és egy másik oldalon minden hangja. Gombok: `docs/ZENE.md`. Saját lemezen: `make build/zene.d64` |
| `build/game.prg` | a játék egy fájlban (magát csomagolja ki). A nyelvet a loader adja neki, nélküle üresek a feliratok |
| `build/lang-xx.prg` | egy nyelv szövegei és saját betűi a játékhoz; a következő kettő ebből készül |
| `build/l.01.prg` ... `l.72.prg` | egy-egy nyelv minden szövege tömörítve (játék, bevezető, filmek), 6-9 blokk: `tools/langfile.js`. A 2. oldalon `LANGUAGE-ES` ... `LANGUAGE-QU` a nevük, az 1. oldal négy nyelve együtt a `LANGUAGES` (20 blokk) |
| `build/zsirsarkany.crt` | cartridge (EasyFlash), `make cart`: minden nyelv, mentés a flash ROM-ba. F1 nyelvválasztó, F3 a kilenc gyors nyelv listája, F5 a következő, F6 (SHIFT + F5) az előző, lásd `docs/CARTRIDGE.md` |
| `build/zsirsarkany.tap` | kazettakép, 2,5 perc: rövid indító a szokásos formában, utána gyorsítva a nyitókép, a bevezető és a játék. Amíg a kép látszik, a számgombok választanak nyelvet (1 magyar, 2 angol). Más nyelvekkel, egytől négyig: a `TAPE_LANGS` sor a `Makefile` elején, vagy `make tape TAPE_LANGS="es pt"` |
| `build/zsirsarkany.sid` | minden zene SID-lejátszóba: 1-5 = a pályák, 6 = fekete lyuk, 7 = szomorú, 8 = győzelem, 9 = menü, 10 = nyelvválasztó, 11, 12 = a harmadik pálya könnyű és nehéz módban |
| `build/sid-release/` | `make sid`: ugyanez egyenként is, a végükön elhallgató fájlokban, hosszakkal (`DOCUMENTS/Songlengths.md5`), egy zipben; `make sid MP3=mp3`: MP3-ban is |
| `out/*.sid`, `out/*.mp3` | a robbanások változatai, régi felvételek (`python3 tools/variants.py` készíti), leírás: `out/valtozatok.md` |

## Mit hol lehet átírni?

Átírás után `make`, és kész az új lemez.

| Mit | Hol |
|---|---|
| Sebesség, HP, sebzés, lövés, pontok, vonal | `src/game/settings.inc` |
| Mi mikor jön, a nehézségek (minden sorban öt fokozat), a lyuk mérete, helye, húzóereje | `src/game/level.s` |
| Fegyverek: hossz, ütem, melegedés, színek, melyik színé melyik | `src/game/weapons.s`; a repülő golyók képe, találati mérete: `src/game/orbs.s` |
| A pályák: hullámok mintái, az átrepülő lyuk | `src/game/stages.s`; az örvény: `src/game/vortex.s` |
| Folytatás-kérdés, statisztika | `src/game/calm.s`, `src/game/ask.s`, `src/game/tally.s`; a szomorú sárkány: `gfx/sad.txt` |
| Beállítások lapja, mentés, vákuumbomba és tűzijáték | `src/game/settings.s`, `src/game/save.s`, `src/game/blast.s` |
| Szövegek nyelvenként | `src/texts/hu.txt` és társai, ellenőrzés: `node tools/checktexts.js src/texts/xx.txt`. Új nyelv: új fájl, a kódja a `Makefile` `LANGS` sorába, egy sor a `gfx/languages.txt`-be |
| A játék nevének jelentése a nyitókép alatt | `src/texts/*.txt`, `name` sor (legfeljebb 24 betű, üres is lehet) |
| A nyelvválasztó listája: név, fájl, zászló, ország | `gfx/languages.txt`; a zászlók rajza: `tools/flags.js`, a térkép: `gfx/world.txt` |
| Más írások betűi | `gfx/font-*.txt` és `gfx/font-*.hex`, az összerakásuk szabályai: `tools/letters.js` |
| Bolygók és kövek színei | `planet_palette` (`src/game/planet.s`), `rock_colours` (`src/game/level.s`) |
| A toplista fejléce | `src/texts/*.txt`, `best` sor (legfeljebb 24 betű) |
| Toplista induló nevei | `tools/mentes.js` |
| Sziklák, robbanás, bolygó, lyuk, forduló sárkány | `gfx/sheets/*.png`, bármelyik rajzprogrammal, lásd ott a `NOTES.md`-t |
| A sárkány, a pajzs, a betűk | `gfx/ship.txt`, `gfx/small.txt`, `gfx/font.txt` |
| Nyitókép | `gfx/title/`, csere: `tools/title.js` |
| Választható sárkányszínek | `dragon_colours` a `src/game/title.s` elején, a nevük a szövegfájlokban |
| **Melyik robbanás szól** | `src/config.inc` eleje: `EXPLOSIONS`, 1, 2 vagy 3 |
| Melyik pályán melyik felvezető szól | `SONGS` a `tools/song.js` elején |
| Mennyivel gyorsabb a harmadik pálya | `fast_scale` (a kezdő tempó) és `faster_bar` (ütemenként ennyivel több) a `src/game/faster.s`-ben |
| Hangok, akkordok, tempó | `tools/song/1-leadin.js`, `1-slow.js`, `2-fast.js`, `3-hole.js`, `4-sad.js`, `5-win.js`, `6-menu.js`, `7-vortex.js`; dobminta: `tools/song.js` |
| A zeneprogram feliratai, oldalai, gombjai | `tools/musicprog.js`, a program: `src/main.s` |
| Hangszínek, szűrő, vibrato, lövéshang, robbanások | `src/music/instruments.s` |
| Gyorstöltő: a C64 része, a meghajtó része | `src/fastload.s`, `src/drive1541.s`, memória: `cfg/loader.cfg` |
| Gyorsindítás, a lemezt kérő kép | `src/start.s`; `src/side.s`, `tools/side.js` |
| Nyelvválasztó | `src/globe.s`, adatai: `tools/globe.js`, memória: `cfg/globe.cfg` |
| A bevezető szövege, rajza | `src/texts/intro-xx.txt`, `tools/intro.js`, a program: `src/intro.s` |
| Melyik nyelv van az 1. oldalon, a szalagon, a cartridge gyors listáján | `ON_SIDE_1`, `TAPE_LANGS`, `QUICK` a `Makefile`-ban |
| Memóriatérkép | `cfg/game.cfg` |

Ha a lyuk részébe új ütemet írsz, a `level.s` négy `hole_...` táblázatához is kell egy-egy oszlop. Ha elfelejted, a fordítás szól.

Források és szerzők, a gyorstöltőé és a böngészős változaté is: [`CREDITS.md`](CREDITS.md), angolul: [`CREDITS.en.md`](CREDITS.en.md).

Claude-dal dolgoznál rajta? [`CLAUDE.md`](CLAUDE.md): fordítás, memória, próbák, kiadás egy lapon. A feladatleírások, amikkel a segítők dolgoztak: [`docs/PROMPTS.md`](docs/PROMPTS.md). Más C64-es játékot írnál Claude-dal? A tapasztalataink egy skillben: [`.claude/skills/c64-game-dev`](.claude/skills/c64-game-dev/SKILL.md); ebben a mappában magától él, máshová a saját `.claude/skills` mappádba másold. Mindhárom angol.

Hibák és tanulságok a készítés közben: [`docs/TANULSAGOK.md`](docs/TANULSAGOK.md), angolul: [`docs/LESSONS.md`](docs/LESSONS.md).

A motor felépítése: `docs/JATEKMOTOR.md`, a zene kezelése: `docs/ZENE.md`. Zenét írnál hozzá? [`docs/ZENESZNEK.md`](docs/ZENESZNEK.md), in English: [`docs/FOR-MUSICIANS.md`](docs/FOR-MUSICIANS.md). Generált, kézzel ne módosítsd: `src/music/data.s` és minden a `build/` mappában.

## Fordítás

    make          # minden: játék, zeneprogram, .sid, .d64
    make run      # indítás VICE-ban
    make test     # a zene lemérése emulált 6581-en
    make sid      # zenék SID-lejátszóba: build/sid-release/
    make test-music   # a .sid fájlok és a zeneprogram a játékhoz mérve
    make cart     # cartridge: build/zsirsarkany.crt
    make filmkeys # filmnéző cartridge: build/zsirsarkany-films.crt, a menüjében F1, F3, F5 = az 1., 2., 3. film
    make undoc    # ugyanez nem dokumentált utasításokkal: build/undoc/build/, a források nem változnak
    python3 tools/variants.py        # a robbanások változatai: out/*.sid és .mp3
    python3 tools/verify_tunes.py    # minden dal ellenőrzése hangról hangra, folytatás minden szakasztól
    python3 tools/verify_shots.py 5  # a lézerhangok a leggyorsabb zenében (szám nélkül: az első pályán)
    python3 tools/verify_booms.py    # a robbanások: külön, zenében, egymás ellen
    node tools/lint_tunes.js         # a dallamok összhangja

Kell hozzá: ca65/ld65 (cc65 csomag, zlib licenc), Node.js (MIT), make, és a VICE `c1541` programja (GPL). A játékban idegen kód nincs.

## Próbák (Python, numpy, VICE)

    python3 test/all.py              # az egész kör kiadás előtt (kb. 40 perc); all.py quick: a rövid, kis változtatás után
    python3 tools/free.py            # hány bájt szabad a memória egyes részein: lemez, kazetta, cartridge
    python3 test/leftover.py 30      # marad-e valamelyik lövésből szemét a képen
    python3 test/ends.py             # a filmek minden képkockája: szemét, villanás, elszakadt sor, hibás betű (disk, cart, browser: VICE-szal összevetve)
    python3 test/behind.py           # öt pálya után is bájtra ugyanaz-e a program a memóriában
    python3 test/shapes.py tape     # a három sárkány, a bolygó: pontonként olyan-e a memóriában, mint a rajzon (disk, tape, cart)
    python3 test/table.py            # a toplista-műsor: magától, F7, játék után, sokszor egymás után
    python3 test/monkey.py           # véletlen gombok véletlen pillanatokban: mindig a jó képernyő jön-e; vice, cart: VICE-ban, tape
    python3 test/tape.py             # a kazetta bevezetője VICE-ban
    python3 test/nodisk.py           # kivett lemez, reset, kikapcsolt meghajtó minden töltésnél; moments: épp töltés és mentés közben
    python3 test/calm.py             # a magára hagyott menü mindent egyszer tölt (1541, 1571, KERNAL)
    python3 test/faststart.py        # FAST START minden esetben
    python3 test/drive/turn.py       # a lemez megfordítása a nyelvválasztáskor
    python3 test/globe.py            # a nyelvválasztó: tűz nélkül semmi nem választ (core, 1541, 1571, kernal)
    python3 test/flags.py            # mind a 83 sor a saját zászlóját mutatja (web, cart, disk)
    python3 test/cart.py             # a cartridge: egy kör, F1/F3/F5/F7, reset, mind a 72 nyelv, mentés (előtte: make cart)
    python3 test/keys.py             # minden billentyű minden joystick-állással (kell hozzá a webc64 mappa)
    python3 test/load.py 0 2 god     # robot játszik valódi joystick-jelekkel; hány képkocka késett
    python3 test/sprites.py 0 2      # minden sprite-képpont összevetése azzal, amit a játék kért
    python3 test/languages.py ki     # kép a menüről, a játékról és a játék végéről minden nyelven (`LANGS="hu ja"` csak ezeken)
    python3 test/drive/run.py        # gyorstöltő valódi lemezforgással, saját pót-ROM-mal (kb. 15 perc); egy része: run.py languages
    python3 test/profile.py 0 2 16   # mennyi idő jut a képkocka egyes részeire (kör, játékosok, ütem)
    python3 test/record.py ki.json 277                                        # robotmenet felvétele
    python3 test/vicetools/film.py build/game-raw.prg ki.json ki.mp4 74 f150  # film hanggal

**A kész lemez, cartridge és kazetta próbái Windowson, VICE-ban:** [`test/laptop`](test/laptop/README.md): véletlen nyüstölés, filmek, mentés, két játékos, végigjátszó robot, videófelvevő, és egy kis fordító `cc65` nélkül. Az egész: `python test/laptop/arzenal.py 4`, kb. 40 perc.

A C64 ROM-ok helyét a `C64_ROMS` környezeti változó adja meg.

## Licenc

MIT, lásd [`LICENSE`](LICENSE). Három kivétel:

- **A zene és a hangok** (kották, hangszerek, `.sid` fájlok, felvételek): CC BY 4.0, vagyis szabadon használható, ha megnevezel minket: [`LICENSE-MUSIC.md`](LICENSE-MUSIC.md).
- Az idegen betűkből készült fájlok a `gfx/` mappában (egyszerűsített és hagyományos kínai, koreai, japán, thai, grúz, örmény, etióp, dévanágari, bengáli): SIL OFL 1.1, a szöveg és a szerzők sorai: [`gfx/OFL.txt`](gfx/OFL.txt). Önmagukban nem szabad eladni őket.
- A `wasm2js` segédkódja, amit a böngészős változat fordítása tesz a kimenetbe: Apache 2.0, [`webc64/licenses/Apache-2.0.txt`](webc64/licenses/Apache-2.0.txt).

Minden forrás és szerző: [`CREDITS.md`](CREDITS.md), angolul: [`CREDITS.en.md`](CREDITS.en.md).

Írta: BLZ és Claude.
