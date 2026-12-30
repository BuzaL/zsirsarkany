# Zsírsárkány a böngészőben

Egyetlen HTML-fájl: benne a C64-emulátor, a játék és a vezérlés. Hálózatot nem használ.

    make                                                   # a mag lefordítása (clang, lld, binaryen, node)
    node build.js ../zsir64/build/zsirsarkany.d64 out/zsirsarkany.html
    node build.js jatek.prg out/jatek.html --title "Cím"

`.d64` esetén a lemez első programja indul. Kész `build/` mappával elég a második sor.

## Felépítés

| Fájl | Mi ez |
|---|---|
| `core/cpu.c` | 6510, minden utasítás, ciklusonként egy buszművelet |
| `core/vic.c` | 6569 (PAL), ciklusonként 8 képpont: badline, sprite-ok, keret, ütközések |
| `core/sid.c` | 6581: hullámformák, burkológörbék, szűrő, átmintavételezés |
| `core/cia.c` | két CIA: portok, billentyűzet, két joystick, időzítők |
| `core/chars.js`, `core/font.txt` | saját betűk a karakter-ROM helyén |
| `core/kernal.c` | indítás és a KERNAL-hívások pótlása: SETNAM, SETLFS, LOAD, SAVE, CHROUT, GETIN, STOP, PLOT... |
| `web/player.js`, `web/page.html` | az oldal |
| `build.js` | összerakja az egészet |

A mag kétszer van az oldalban: WebAssembly és ugyanaz sima JavaScriptként. Ha az oldal biztonsági szabálya (CSP) tiltja a WebAssemblyt, magától a másik indul. A hang AudioWorklet, ennek híján ScriptProcessor.

## Vezérlés

- Telefon: a bal félen bárhol húzható botkormány, a jobb félen bárhol tűz. Lila gomb: bomba, kék: megfordulás (ez a C64 bal Shift gombja).
- A „Billentyűk” gomb a C64 billentyűit teszi ki, nagyjából a gépen megszokott helyükön (csak a játékhoz kellőket: RETURN, SPACE, RUN/STOP, F7, SHIFT, Q, B, Z X : ; /, kurzorgombok). Ezek valódi C64-gombok a mátrixban, alattuk az áll, mit csinálnak az éppen látható képernyőn. Az ujj át is csúszhat egyikről a másikra; a SPACE játék közben dupla koppintásra beragad. F1, F3, F5 nincs, mert csak a cartridge használja.
- Ami az adott képernyőn nem csinál semmit, az szürke (`disabled`, `aria-disabled`): a Menü (RUN/STOP) és a Toplista (F7) gomb, a bomba, a megfordulás, a billentyűk. Hogy melyik képernyő látszik, azt a `where` olvassa ki a programok memóriájából; a címeket a `build.js` veszi a `.lbl` fájlokból.
- Egy koppintás addig marad lenyomva, amíg a program kétszer meg nem nézte azt a billentyűt (`keys_scanned` a magban), és amíg a menü be nem úszott; így kicsomagolás közben sem vész el.
- Névbeíráskor telefonon betűk jönnek a joystick helyére, gépen a rendes billentyűzet ír (Backspace, Enter).
- Fekvő telefonon a kép kitölti a képernyőt, a gombok félig átlátszóan rajta vannak, a menüsor a bal felső gombbal nyílik. Ahol a böngésző engedi, az első érintés teljes képernyőre vált.
- Egérrel csak a kerek tűzgomb a tűz; a képre kattintás nem az (érintőképernyőn a kép jobb fele igen).
- Gép, egyedül: nyilak, W A S D vagy a C64-kiosztás (Z X, é/á helyén ; és mellette /), tűz: szóköz vagy Enter, megfordulás: Shift vagy E, bomba: B vagy Q.
- Gép, ketten: 1. játékos W A S D, szóköz, bal Shift (vagy E), Q (vagy B); 2. játékos nyilak, Enter, jobb Shift, bomba a mellette lévő gomb vagy Backspace. Ctrl szándékosan nincs: W-vel együtt bezárná a lapot.
- Amit a játék a lemezére mentene (csúcs, egyéni beállítások), az a böngésző tárhelyére kerül, ha van ilyen.
- Kontroller (A, X, RT: tűz; B, LT: bomba; Y, LB, RB: megfordulás): az első az 1. játékosé, a második a 2.-é. Ha közben az érintőképernyőn is játszanak, egyetlen kontroller a 2. játékosé.
- A betűk és számok a C64 billentyűi is, F1, F3, F5, F7 szintén.

## Próbák

Összehasonlítás a VICE-szal (kell hozzá a `zsir64/test/vicetools`):

    python3 test/capture.py JATEK.prg BEMENET.json MAPPA 3500     # felvétel a VICE-ban
    python3 test/compare.py MAPPA JATEK.lbl                       # kép és processzoridő, képkockánként
    python3 test/sound.py MAPPA                                   # hang
    test/fuzz.sh d016 1 16 m16=07                                 # véletlen regiszterírások; m16=07: csak ezek a bitek
    python3 test/opcodes.py 1                                     # 214 utasítás a VICE ellen
    python3 test/voices.py MAPPA 900 500                          # szólamonként
    node test/engines.js JATEK.prg                                # WebAssembly és JavaScript egyforma-e
    python3 test/kernal.py LEMEZ.d64                              # betöltő: test/loader.s
    python3 test/page.py out/zsirsarkany.html kepek [csp] [x4]    # az oldal Chromiumban; x4 = négyszer lassabb gép
    python3 test/buttons.py out/zsirsarkany.html kepek [monkey 150 1]   # minden képernyőn mi szürke és mi működik, telefon állva és fektetve; monkey: véletlen koppintások
    python3 test/globe.py out/zsirsarkany.html    # a nyelvválasztó nyilakkal lapozva: magától nem választhat
    python3 test/life.py out/zsirsarkany.html                     # szünet, háttér, elvett hang, némítás, újraindítás
    python3 test/webkit.py out/zsirsarkany.html kep.png [csp]     # WebKitGTK

A felvételek a `work/` mappába kerülnek, törölhetők (egy perc játék kb. 500 MB). A SID szűrőjének számai: `test/sidmeasure.py` mér, `test/sidfit.py` és `test/sidfit2.py` illeszt, az eredmény a `sid_defaults`-ban van a `core/sid.c` végén.

## Amit nem tud

- Csak PAL C64, régi SID. Nincs lemezmeghajtó-processzor: gyorstöltők, saját lemezrutinok nem mennek, a KERNAL LOAD igen. A `LISTEN` és a `TALK` ezért „nincs ilyen eszköz” választ ad: a mi betöltőnk ebből látja, hogy a sima LOAD-ot kell használnia, és nem vár. BASIC-program nem fut, csak ami egy SYS-szel indul.
- Sor közben átírt `$d011` függőleges görgetés (FLI, VSP), `$d017` és a sprite-ok sor közbeni áthelyezése nem képpontpontos. A kevert SID-hullámformák csak közelítések. Fényceruza, CIA TOD óra nincs.
