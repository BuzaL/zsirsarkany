# A következő kiadásra maradt

Amit a v33 közben a későbbi kiadásra tettünk (2026-12-30).

- **A 2. és 3. kör nehézsége.** Eddig csak örök élettel lett végigjátszva. A robot vesztesége percenként az 1., 2. és 3. körben: 20,3 / 46,2 / 53,2. A szerző szerint normál fokozaton elég erősek (2026-12-30); a könnyűt még megnézi (3. pálya, mindhárom kör).
- **Több betűhely a koreai és a két kínai nyelvnek.**
- **A pajzs rajza.** A v33-ban marad a csillogás; a gyűrű és az ellipszis terve: `concepts/pajzs`.
- **A bevezető, a menü és a loader optimalizálása.** A játék és a filmek már készen vannak, ezeket külön még nem mértük.
- **Két meghajtó** (1. oldal a 8-asban, 2. oldal a 9-esben). Akartuk, de a memóriában nincs hely: kb. 200-220 bájt kellene, a lemezes változatban a hangok után összesen kb. 100 szabad, sok darabban. Az út hozzá: a mentés tömörebb kódolása (kb. +285 bájt), akkor a mentés és a toplista-műsor változói is költöznek. A lemezen már van hely (20 blokk). A részletek: `HATTERTOLTES.md`.
- **Még kisebb lemez:** közös fájl Dél-Amerika és Óceánia zászlóinak (1 blokk), a `RED ZONE` és a toplista-műsor tömörítése (1-7 blokk). Csak számolva van, nincs kipróbálva.
- **A zenélő közreműködőknek:** `ZENESZNEK.md` (magyar) és `FOR-MUSICIANS.md` (angol): milyen dal kell, és miből tudjuk átírni.
- **Rajzok, amelyekről a szerző dönt** (a képek átnézéséből, 2026-12-31): a nyitókép és az 1. film böfögő sárkánya a 3. film sárkányainak stílusában; lángnyelvek és két hasáb a tábortűzhöz; az 1. filmben a „KICSIVEL KÉSŐBB…" előtt záródó kör ne álljon meg a sárkány arcánál.
- **A filmek sárkányai az oldalsó keretben.** A lyuk és a sárkányok a kép szélén elvágva jönnek be és mennek ki (A1 vége, érkezés). Az oldalkeret nyitásához a gépnek minden sor végén pontosan írnia kell; a képsorok első vonalán, ha ott sprite is van, a chip épp akkor állítja meg. A bolygó képe fölött ezért nem megy. Lehet viszont fentről vagy lentről bejönni: ott a keret már nyitva van.
- **Az intró zenéje már a betöltés alatt** (lemezen): a gyorstöltőhöz kellene nyúlni.
- **A bevezető 3. lapja:** az 5. és a 6. sor közel van egymáshoz.
- **Görgetés a 4. pályán.** A próba működött; a kiadás utánra maradt.
- **A vonzott tárgy (pajzs, zsír, bomba) kövesse a sárkányt több sprite-sávon át is,** akár átugorva a foglalt sávot. Így két játékosnál át lehetne vinni a társhoz. Most a szomszéd sávban ugyanannak a sprite-nak kell szabadnak lennie.
- **3. film:** a 2. és a 3. rész között a zene 1,2 mp-re megáll (1541). A „VÉGE" után egyetlen képkockára kék sáv látszik.
- **A menübe visszaérve** kb. 1 másodpercig nem indít a RETURN.
- **Böngésző:** ikon a lapfülre (`favicon.ico`).
