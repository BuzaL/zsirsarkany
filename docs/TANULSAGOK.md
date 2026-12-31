# Tanulságok

Milyen kihívásokkal és hibákkal találkoztunk a Zsírsárkány készítése közben, és mi lett belőlük. A zárójelben az áll, ki vette észre, és melyik változatban lett kész a javítás.

- **felhasználó:** BLZ játék közben, vagy az ő kérése
- **automata teszt:** próbaprogram, robotjátékos, mérés vagy a fordítóprogram
- **átnézés:** tervezéskor, kód vagy kép átnézésekor

## Grafika

**1. A sziklák fölött csíkok villantak fel a sávok határán.** *(automata teszt, v1)*  
Ok: A sprite 21 sor magas, a sáv 33, de a kis kövek 10 sort is lebegtek, ezért belelógtak a következő sávba, amikor a megszakítás már átírta a sprite-ot.  
Javítás: A lebegés legfeljebb 6 sor, és a szabály oda van írva a kódba.

**2. A nagy szikla egy darabja eltűnt a fekete lyuknál.** *(automata teszt, v1)*  
Ok: A lyuk sprite-onként nyelte el a köveket, a nagy szikla viszont négy sprite-ból áll.  
Javítás: A nagy sziklát a lyuk nem nyeli el. A teszt azóta minden sprite-képpontot összevet azzal, amit a játék kért.

**3. Lövésdarabok maradtak a képen, amikor a lyuk közelebb lépett.** *(automata teszt, v1)*  
Ok: A lövés csak a lyuk új széléig törölte magát, a mögötte maradt karaktereket senki nem vette le.  
Javítás: A lyuk minden lépés előtt kitörli a lövés karaktereit az új széle mögül (`cut_beams`).

**4. A nagy bolygó karakterenként ugrált, nem simán úszott.** *(felhasználó, v3)*  
Ok: Kész karakterekből állt, ezért csak 8 képpontonként tudott lépni.  
Javítás: A képe tíz karakteroszlop gyűrűben, a program képkockánként tíz sorát tolja el egy képponttal.

**5. A fekete lyuknál a lövés láthatatlan falnak ütközött.** *(felhasználó, v6)*  
Ok: Minden sorban a lyuk bal szélső oszlopánál ért véget, ott is, ahol a lyuk nem is látszott.  
Javítás: A lövésnek oszloponként saját magassága van (`bm_path`), ezért a lyuk felé görbül, és csak a lyuk fekete közepén tűnik el.

**6. Az ékezetes betűk lefelé kilógtak a sorból.** *(felhasználó, v7)*  
Ok: A sima betűk alatt egy üres sor volt, az ékezetesek viszont az ékezet miatt lejjebb kezdődtek.  
Javítás: Minden betű a legalsó soron áll, az ékezet a két felső sorban van.

**7. Németül és olaszul az új csúcs felirata ráíródott a pontszámra.** *(automata teszt, v11)*  
Ok: A felirat fix oszlopban volt, a pontszám helye viszont az előtte álló szöveg hosszától függ.  
Javítás: A felirat oszlopa a pontszámhoz igazodik. A hibát a minden nyelvről készülő próbakép mutatta meg.

**8. A bolygó előtt átrepülő lövés szemetelt, és nem a saját színében látszott.** *(felhasználó, v12)*  
Ok: A bolygó is karakterekből áll, a lövés jelei és színei pedig külön menetekben kerültek a közös cellákba.  
Javítás: A lövés a bolygó karaktereinek másolatába rajzolódik, a színezés egyetlen menet, és a hegy színe előbb kerül ki, mint a jele.

**9. A gépfegyver szünetei feketére festették a bolygót.** *(felhasználó, v19)*  
Ok: A lövések közötti rész fekete színű karakter volt, és ez felülírta, ami mögötte volt.  
Javítás: A szünet a színsorban 0, és ott a program semmit nem rajzol.

**10. Az akna kint maradt a menüben, miután másik színt választottál.** *(felhasználó, v23)*  
Ok: A menüben is négy másodpercig várt egy kőre, a színváltás pedig nem törölte.  
Javítás: A menüben egy másodperc után felrobban, színváltáskor minden golyó azonnal eltűnik (`orbs_end`).

**11. A menüben a sárkányok két alsó képsora villogott.** *(felhasználó, v27)*  
Ok: Amíg a nyitókép látszik, az élő sprite-ok helyén a játék karakterei várnak, a sprite-másoló pedig a legalsó sorokat sosem írja át.  
Javítás: A menü megnyitásakor a program kitörli ezt a területet.

**12. A plazma és a célkövető golyó, vagy a csóvája, ott maradt a kép szélén.** *(felhasználó, v28)*  
Ok: A golyó hamarabb számított elhagyottnak, mint hogy a csóvája is kiért volna a képből.  
Javítás: A határ annyival kijjebb került, hogy a csóva is kiérjen. A `test/leftover.py` azóta minden fegyver után keres ott maradt karaktereket.

**13. A CPU felirat elvileg nem látszott, de ha elment mögötte valami, előtűnt.** *(felhasználó, v29)*  
Ok: Csak a színe volt fekete, a betűi ott maradtak a képernyőn.  
Javítás: Ha nem kell, szóközök kerülnek a helyére.

**14. A körben a második bolygó képe egy oszloppal elcsúszott, a jobb széle a bal oldalon jelent meg.** *(felhasználó, v30)*  
Ok: A képe gyűrűben fordul, de a bolygó 392 képpontot ment 400 helyett, ezért a gyűrű nem ért körbe pontosan.  
Javítás: Egy oszloppal tovább megy, így a képe pontosan ötször fordul körbe.

**15. A fekete lyuk szemetet hagyott maga után, és néha félkész képe látszott.** *(felhasználó, v30)*  
Ok: Gyors körben a következő méret nem töltődött be egy ütem alatt, a betöltés újraindult, a lyuk pedig közben lépett, és csak egy oszlopot törölt.  
Javítás: A lyuk minden elhagyott oszlopot töröl (`hole_edge`), a futó betöltés nem indul újra, és a kimaradt méret utána jön.

**16. A fent, a jobb szélen repülő sárkány első sora a bal szélen jelent meg.** *(automata teszt, v30)*  
Ok: A megszakítás csak az X hely alsó 8 bitjét írta, a 9. bitet a következő sáv állította be.  
Javítás: A 9. bit (`$d010`) ugyanabban a megszakításban kerül ki.

## Időzítés és sebesség

**17. A vákuumbomba robbanása alatt sok képkocka elkésett.** *(automata teszt, v12)*  
Ok: A gyűrű egy lépése három képkockára volt osztva, és a csillagok meg a kavicsok közben is teljes sebességgel mentek.  
Javítás: Egy lépés négy képkocka, a háttér pedig addig lassabban mozog (`background_waits`).

**18. Amikor a zene gyorsult, a kövek nem gyorsultak vele.** *(felhasználó, v12)*  
Ok: A kövek sebessége csak a pálya szakaszától függött, a dal tempójától nem.  
Javítás: Minden új ütemnél a `push_rocks` az ütem tempójából számolja a kövek ráadás sebességét.

**19. A kör végén, a lyuk közeledésekor belassult a játék.** *(felhasználó, v30)*  
Ok: A lyuk képe akkor is töltődött, amikor a képkockában már nem maradt rá idő.  
Javítás: A betöltés minden lépés előtt megnézi, hol tart a kép, és a 215. sornál megáll (`LOAD_END`).

**20. Két játékosnál a képkockák 11-16%-a elkésett.** *(felhasználó, v31)*  
Ok: Átlagban a képkocka 14%-a várakozás volt, de a nehéz képkockák nem kaphattak a könnyűek idejéből.  
Javítás: A sprite-ok készülnek el először, a többi munka átnyúlhat a következő képkocka 8. soráig (`OVERTIME`). Így 3-5% maradt.

## Játékmenet

**21. A játék végéről nem lehetett visszamenni a menübe.** *(felhasználó, v7)*  
Ok: A tűz mindig új kört indított, más választás nem volt.  
Javítás: A kérdés után választani lehet: igen vagy főmenü. A RUN/STOP is a menübe visz.

**22. A kicsi kövek túl keveset sebeztek.** *(felhasználó, v8)*  
Ok: Minden módban ugyanannyit, 40-ből 4 életerőt vittek el.  
Javítás: A sebzés módonként külön szám: a kis köveké 4, 6 vagy 8.

**23. Normál módban 15-20% életerőnél sem esett zsír a kövekből.** *(felhasználó, v10)*  
Ok: A biztos zsírcsepp csak 4 pont, vagyis 10% alatt járt.  
Javítás: A határ normálon 10 pontra, vagyis 25%-ra nőtt, és a véletlen csepp esélye is nagyobb.

**24. A kis kavicsokat szinte egyik fegyver sem találta el.** *(felhasználó, v19)*  
Ok: A találati magasság minden fegyvernél csak a sugár közvetlen közelére terjedt ki.  
Javítás: Fegyverenként külön magasság van (`bm_under`, `bm_wide`), és eltalálja azt a kavicsot, amelyik a sárkánynak ütközne.

**25. A célkövető lövedék csak előre vagy 45 fokban repült.** *(felhasználó, v22)*  
Ok: Az irányzéka három állás volt: egyenesen, vagy fix meredekséggel fel, illetve le.  
Javítás: Minden lépésben újraszámolja a meredekséget a kő távolságából és magasságából.

## Lemez és kazetta

**26. A játék betöltése lemezről kb. egy percig tartott.** *(felhasználó, v8)*  
Ok: A KERNAL bitenként, minden bitet nyugtázva hozza át a fájlt.  
Javítás: Saját program fut a C64-ben és az 1541-ben, egyszerre két bitet küld, rossz sorok között. A betöltés kb. 5 másodperc.

**27. A gyorstöltő próbájához nem volt használható meghajtó-ROM és hibátlan KERNAL.** *(automata teszt, v8)*  
Ok: A Commodore ROM jogvédett, a nyílt pótlék két soros hívása pedig rossz bájtot, illetve csatornát küldött.  
Javítás: Saját pót-ROM készült az 1541-hez, a KERNAL-pótlék két hibáját a teszt egy másolatban javítja. Az igazi DOS-szal a felhasználó próbálta ki.

**28. A nyelvválasztóba nem a kért szektorok érkeztek.** *(automata teszt, v24)*  
Ok: A gyorstöltő a sáv bármelyik szektorát elküldi, ami előbb ér a fej alá, a menüben viszont csak egynek van helye.  
Javítás: A kérés `$20`-as bitje azt jelenti: csak ezt az egyet.

**29. A zászlók töltése közben elromlottak a bájtok.** *(automata teszt, v24)*  
Ok: Az átvitel ciklusra pontos, de a sprite-ok képsoraiban a VIC megállítja a processzort.  
Javítás: A meghajtó csak olyan sorokban küld, ahol nincs sprite. A menü kiszámolja, melyik az utolsó ilyen.

**30. Nem 1541-es meghajtóval a nyelvválasztó elakadt.** *(automata teszt, v24)*  
Ok: A menü akkor is a gyorstöltő vezetékein várt, amikor nem volt kivel beszélnie.  
Javítás: Ilyenkor nem nyúl a buszhoz, és mindent a KERNAL tölt be.

**31. Az új kazettatöltő sosem találta meg a szalag bevezetőjét.** *(automata teszt, v30)*  
Ok: A KERNAL elindítva hagyta a CIA két időzítőjét, és a jelzésüket a program impulzusnak vette.  
Javítás: A töltő induláskor leállítja mindkét időzítőt (`$dc0e`, `$dc0f`).

**32. A kazettás töltés képe alatt nem nyílt ki az alsó keret, ezért nem látszott a töltési sáv.** *(automata teszt, v30)*  
Ok: A 251. sorban már visszaállt a 25 soros mód, így a VIC lezárta a keretet.  
Javítás: A táblázatban a 251. sor is a 24 soros értéket kapja.

**33. Kazettán sokáig semmi nem látszott, pedig a kép és a nyelv jöhetne először.** *(felhasználó, v30)*  
Ok: Az egész játék egyetlen lassú KERNAL-fájl volt.  
Javítás: Három darab lett: gyors töltőrutin, nyitókép a nyelvvel, játék. Az impulzusok 224 és 408 ciklusosak, ezért a kép bekapcsolva maradhat.

**34. A háttérben töltős változat indulás után elveszett.** *(automata teszt, v30)*  
Ok: Egy kivett memóriaterület helyén lyuk maradt, de a fájl folytonos, ezért minden utána következő rossz címre került.  
Javítás: A terület ki van töltve, így a fájl és a memóriatérkép megint egyezik.

**35. A mentés közel 10 másodpercig tartott, állóképpel.** *(felhasználó, v32)*  
Ok: A meghajtó újraindult, törölt, új fájlt és könyvtárat írt, majd visszakapta a programunkat, egyetlen blokk miatt.  
Javítás: A meghajtóban futó programunk csak a `SAVED` egy szektorát írja felül. Ez kb. 2 másodperc, és közben megy a játék.

## Zene

**36. A SID burkológörbe-hibája miatt a hangok késve szólalhatnak meg.** *(átnézés, v1)*  
Ok: A 6581 számlálója túlfuthat, ha gyorsabb beállításra váltunk.  
Javítás: Egy szólamon belül a felfutás, az esés és a lecsengés ugyanazt a számot kapja, így a hiba nem fordulhat elő.

**37. A zenébe kevert lövéshangok nem szóltak jól.** *(felhasználó, v6)*  
Ok: Az egyik a zene szünetére várt, a másikban a lövés csak külön szeletekben, a dallamhoz igazítva szólt.  
Javítás: A várakozó megoldás kikerült. A premix az eredeti lövéshangot váltogatja a zenével, 10 ms-onként 3:1 arányban.

**38. Győzelem után is a lyuk elnyelésére írt zene szólt.** *(felhasználó, v8)*  
Ok: A dalnak egyetlen befejezése volt.  
Javítás: Külön győzelmi zene készült, három változatban, és a menü is saját zenét kapott, ami nem gyorsul.

**39. A robbanás a vezérszólamban szétszabdalta a dallamot.** *(automata teszt, v8)*  
Ok: A lövések már a második szólamot használták, ezért a robbanás először a dallam helyét vette el.  
Javítás: A mérések alapján a basszus szólamából kér időt (`FX_VOICE = 2`), kis kőnél minden második hívásban.

**40. A sárkány sérülésének hangja elveszett a lövések között.** *(átnézés, v9)*  
Ok: Ugyanazon a szólamon szól, és a következő lövés azonnal elvágta.  
Javítás: A sérülés hangosabb, és elsőbbsége van. Később a zsír és a pajzs hangja is megkapta ezt.

## Irányítás és nyelvek

**41. A menüben fel-le lépés közben a beállítások is elállítódtak.** *(felhasználó, v7)*  
Ok: A kissé ferde botkormány egyszerre két iránynak számított.  
Javítás: Egyszerre egy irány él (`menu_stick`): a fel-le erősebb, az oldalirány csak rövid koppintásra vagy tartásra hat.

**42. A játék végén a „tűz” szóból minden nyelven csak három betű jelent meg.** *(felhasználó, v7)*  
Ok: A kérdés betűit a program csak a dal utolsó fél ütemében írta ki, és ennyi fért bele.  
Javítás: A kérdés fix időben kezdődik, és végig kiíródik.

**43. Nyomva tartott tűzzel a sárkány szinte sosem fordult meg.** *(felhasználó, v11)*  
Ok: Először hátra kellett húzni a botot, és csak utána tüzelni.  
Javítás: Az új mozdulat két gyors, ellentétes lökés, és közben a tűz végig nyomva lehet.

**44. Kitérés közben a robot körönként 4-5-ször véletlenül megfordult.** *(automata teszt, v11)*  
Ok: Az új mozdulat a ferde lökéseket is számolta.  
Javítás: Csak a vízszintes lökés számít, a lyuknál pedig csak tőle elfelé lehet fordulni. Körönként 1-2 maradt.

**45. A nyelvek görgetésekor idegen név gördült ki, például kínai helyett angol.** *(felhasználó, v26)*  
Ok: A tárcsa a régi nevek helyére is az új földrész listájából írt.  
Javítás: Amíg a tárcsa mozog, két lista él egymás alatt, és a `seam` jelöli a határukat.

**46. A nyelvválasztóban egyetlen lökés néha két földrészt lépett.** *(felhasználó, v26)*  
Ok: A megszakítás és a főprogram is új lökésnek látta ugyanazt.  
Javítás: A főprogram feljegyzi, amit már feldolgozott (`joy_last`).

**47. A kínai, koreai, arab, thai vagy hindi írás nem fér el a kevés szabad karakterhelyen.** *(átnézés, v26)*  
Ok: Játék közben a karakterek nagy része a bolygóé, a lyuké és a lövéseké.  
Javítás: Minden nyelvi fájl csak a saját betűit hozza, a menü szövegei a felirat karaktereinek helyét is használják. A szövegeket külön lektor nézte át, de néhányhoz anyanyelvi olvasó is kellene.

**48. A Z, a bal Shift és a szóköz együtt RUN/STOP-nak látszott, a joystick pedig billentyűnek.** *(automata teszt, v27)*  
Ok: A C64 billentyűmátrixában nincs dióda, és az 1-es joystick ugyanazokon a vezetékeken van.  
Javítás: Két játékosnál más gombok vannak, a RUN/STOP csak felengedett szóköznél él. A `test/keys.py` minden párosítást végigpróbál.

**49. Joystickkal a megfordulás véletlenszerűnek tűnt.** *(felhasználó, v28)*  
Ok: A bal-jobb és a jobb-bal is számított, így a sima kormányzás is elindíthatta.  
Javítás: Csak előre, majd hátra lökés számít, a sárkány nézési irányához képest.

**50. A névbeírásnál B-re nyomott tűz C-t írt be.** *(felhasználó, v29)*  
Ok: A léptetés egy olyan utasítás után nézte a jelzőbitet, amelyik nem állítja (`stx`).  
Javítás: A nevet billentyűzeten kell beírni, DEL töröl, RETURN fejezi be.

**51. Kínaiul a toplista TOP feliratában rossz T betű állt.** *(felhasználó, v29)*  
Ok: A sok jelet igénylő nyelvek néhány latin betű helyére is a sajátjukat teszik.  
Javítás: A toplista idejére a `latin_letters` visszateszi az eredeti betűket, és a fejléc minden nyelven le van fordítva.

**52. Az Á gomb (amerikai kiosztáson az aposztróf) megfordult, pedig felfelé kellett volna vinnie.** *(felhasználó, v32)*  
Ok: A VICE ezt a gombot valószínűleg Shift+7-ként adja át, a Shift pedig a megfordulás.  
Javítás: A 7 is felfelé visz, és Shift+7 nem fordít.

## Memória

**53. Hat nyelvhez hat teljes játékfájl volt a lemezen.** *(felhasználó, v7)*  
Ok: A szövegek bele voltak fordítva a programba.  
Javítás: Egy játékfájl van és nyelvenként egy kis szövegfájl. A magyar tartaléknak a programban is ott van, így a kazetta is működik.

**54. Alig maradt szabad memória új tartalomnak.** *(átnézés, v30)*  
Ok: A zene, a hangszerek, a táblák és a változók sok kis helyen pazaroltak.  
Javítás: Kilenc lépésben 3097 bájt szabadult fel. A legtöbbet, 1412 bájtot a zene új formátuma adta, és 171 000 hívásban minden SID-írás ugyanaz maradt.

**55. A nyitókép és a fekete lyuk képei együtt kb. 9,5 KB-ot foglaltak.** *(felhasználó, v30)*  
Ok: Mindkettő végig a memóriában volt, pedig soha nem kellenek egyszerre.  
Javítás: Egy helyen osztoznak, és a háttérben töltődnek lemezről (`src/game/disk.s`).

**56. Mind a 72 nyelvi fájlban volt egy szöveg, amit senki nem használt.** *(felhasználó, v32)*  
Ok: A `topline` sor egy korábbi menüből maradt ott.  
Javítás: Kikerült mindenhonnan, és a lefordított fájlok bájtra azonosak maradtak.

## Eszközök/ca65

**57. A bomba programja nem fordult le, pedig a hibás sor jónak látszott.** *(automata teszt, v12)*  
Ok: A `rock` címke neve megegyezett egy meglévő makróéval.  
Javítás: A címke új nevet kapott.

**58. A tesztben a bomba gombja magától lenyomva volt.** *(automata teszt, v12)*  
Ok: A VICE monitorában a joystick értéke a billentyűmátrix összes vezetékét lehúzta.  
Javítás: A bombát a teszt közvetlenül indítja, a billentyűket pedig v27 óta a saját emulátormagunk próbálja végig.

**59. A nyitókép nem jött vissza a menübe.** *(automata teszt, v30)*  
Ok: Egy beszúrt névtelen címke elnyelte a korábbi `bcs :+` ágat.  
Javítás: A címke nevet kapott (`@table`). Hosszabb rutinban ne legyen névtelen címke.

**60. Egy próbaképen hibás volt az életerőcsík és a bomba.** *(felhasználó, v30)*  
Ok: A teszt 90 életerőt írt be, de a legnagyobb érték 40, ezért a csík túlfutott.  
Javítás: A teszt 40-et ír be. A játék hibátlan volt.

## 2026. 12. 29.: folytatás, örvény, közös memória

**61. Az örvényben a lyuk néha szaggatott.** *(felhasználó, v33)*  
Ok: A lyukat két felében rajzoltuk át, és a két fél sokszor más képkockára esett, így egy pillanatra szétcsúszott.  
Javítás: A két fél mindig ugyanabban a képkockában kerül ki. Pályánként kb. 450 szétcsúszott képkockából kb. 50 maradt.

**62. A második játék elején rossz zene szólt, és rögtön jött a „Folytatod?”.** *(automata teszt, v33)*  
Ok: Az I/O mögötti RAM-ba kód került, és egy régi indító sor (`$DD02`) onnan már nem a chipbe, hanem ebbe a kódba írt. Az elrontott utasítás később a zene programját rontotta el.  
Javítás: A sor oda került, ahol a chip látszik. A `test/behind.py` öt pálya után bájtról bájtra összeveti a kódot a fájllal.

**63. A piros vonal utáni győzelemnél a statisztika helyett a „Folytatod?” jött volna.** *(automata teszt, v33)*  
Ok: Az azonnali elhalványulás után ugyanabban a képkockában még lefutott az ütemváltás, és a győzelmi zene ütemszámát zuhanásnak nézte.  
Javítás: Győzelem után az ütemváltás már nem dönthet a vereségről.

**64. Folyamatos lövésnél a „Folytatod?” azonnal nemet választott.** *(automata teszt, v33)*  
Ok: Az autofire és a még lenyomott gomb válasznak számított.  
Javítás: A gomb csak azután számít, hogy 14 képkockáig senki nem nyomta, és az első másodpercben egyáltalán nem.

**65. Két játékosra váltva a menüben „DRACHE 2 TOD” állt.** *(átnézés, v33)*  
Ok: Ugyanabban a sorban egy játékosnál hosszabb szöveg van, és a vége ott maradt.  
Javítás: Minden sor a szöveg után letörli a maradékot.

**66. Az örvényben a lyuk nem vonzotta a köveket, csak együtt mozogtak vele.** *(felhasználó, v33)*  
Ok: A húzás gyenge volt, és semmi nem fékezte a követ, ezért körbejárt vagy elszállt mellette. Csak 36%-uk esett bele.  
Javítás: Erősebb húzás és a lyuk közelében fékezés. Most 82-88% esik bele, a zsírnak kb. 80%-a.

**67. A gyors pályák zenéje olyan volt, mintha tekernék a kazettát.** *(felhasználó, v33)*  
Ok: Percenként 230-250 ütés fölött a dallam hangjai túl rövidek lettek.  
Javítás: Ezeken a pályákon a dallam fele olyan gyorsan szól, és a dob is felez. A lüktetés gyorsabb lett, a dallam mégis énekelhető maradt.

**68. A 3. pálya zenéjében ugrott a tempó.** *(felhasználó, v33)*  
Ok: Minden szakasznak saját tempója volt, és erre jött még a gyorsítás.  
Javítás: Egy alaptempó van az egész pályára, és csak a gyorsítás emeli, minden ütemben egy kicsit.

**69. Némelyik fegyverrel egy helyben állva, végig lőve is nyerni lehetett.** *(mérés robottal, v33)*  
Ok: A fegyvereket csak egyféle, jól mozgó robottal mértük, így nem látszott, hogy némelyik állva, végig lőve is nyer.  
Javítás: Háromféle játékos (mozog, állva okosan lő, állva végig lő) és háromféle ügyesség mérése, és abból hangolva a hőt és a lövések idejét.

## 2026. 12. 29-30.: filmek, bevezető, két lemezoldal, 72 nyelv

**70. A fekete lyuknál szemét töltötte ki az egész képet.** *(felhasználó, v33)*  
Ok: A toplista-műsor második fele a tartalék betűkészletek helyére töltődik. Ha közben indult a játék, az üres karakter helyén ott maradt egy darabja, és ezeket a készleteket csak a lyuk használja.  
Javítás: A kör eleje mindig rendbe teszi a készleteket. A `test/leftsets.py` mind a négy pillanatot kipróbálja.

**71. Négy szürke pont villogott a kép alján.** *(felhasználó, v33)*  
Ok: A C64C képchipje (8565) szürke pontot rajzol, valahányszor a program a keret színét írja, akkor is, ha a szín nem változik. A játék minden képkockában beírta. Mi csak a régi géppel teszteltünk, az nem csinál ilyet.  
Javítás: A keret színét csak változáskor írja. A tesztekben a `-model c64c` is szerepel.

**72. Az 5. pályán a tempó nulláról számolt újra.** *(felhasználó, v33)*  
Ok: 255 ütés fölött a szám már nem fér el egy bájton, és a túlcsordulás elveszett.  
Javítás: A számolás visszaadja az átvitelt is.

**73. Az „Örök láng” 45 nyelven elvesztette a képét.** *(felhasználó, hollandul, v33)*  
Ok: A fordítás csak azt kapta meg, mit csinál a beállítás, azt nem, hogy kép van a nevében. Így lett belőle „non-stop” és „halhatatlan sárkány”.  
Javítás: Mind a 72 nyelvet soronként összevetettük a magyarral és az angollal, 148 javítás lett belőle. A szövegek mellé mindig oda kell írni, mi benne a játék.

**74. A búcsúfilm szomáliul örökre fehér maradt.** *(automata teszt, 72 nyelv, v33)*  
Ok: Egy időzítés a kép egy nem létező sorára várt, ha épp a legutolsó sorokban indult. A szöveg hosszán múlt, mikor indul.  
Javítás: Az utolsó sorokból a következő kép elejére vár. Mind a 312 sorral kipróbáltuk.

**75. A „végig lőve” mérés mást mutatott minden alkalommal.** *(mérés, v33)*  
Ok: A futások nem voltak függetlenek: ugyanabból a pillanatból indultak, csak a robot volt más. Ezért látszott pontosnak egy véletlen eredmény.  
Javítás: Minden futás külön kör az elejétől, és mindegyik fegyver ugyanazokat a köröket kapja. Így már ötven futásból is megbízható a sorrend.

**76. A toplista-műsor az első koppanásnál megállt.** *(automata teszt, v33)*  
Ok: Helyhiány miatt egy rutin olyan memóriába került, amit a műsor indulás után felülír.  
Javítás: Oda csak az az egyszeri előkészítés kerülhet, ami már lefutott.

**77. A vörös zónánál minden ötödik képkocka késett.** *(mérés, v33)*  
Ok: Sok apróság együtt: üres helyek a sprite-osztásban, összehasonlítások sora, fölösleges másolás.  
Javítás: Egy friss szem végigmérte rutinonként: a késés 20%-ról 6%-ra csökkent, a játék és a látvány ugyanaz maradt.

**78. A búcsúban fekete doboz villant fel tükrözött betűkkel, és néha szemét is.** *(a játékos, v33)*  
Ok: Több egyforma hiba: néhány regiszter azonnal kapott új értéket, a hozzájuk tartozó többi csak egy képkockával később. Azért nem látta senki, mert a tesztek csak minden 45. képet nézték.  
Javítás: A `test/ends.py` minden egyes képet megnéz, és tudja, minek kell benne igaznak lennie. A fekete dobozt és még tíz hibát magától talált meg.

**79. Ugyanaz a film az egyik indításkor hibás volt, a másikkor nem.** *(automata teszt, v33)*  
Ok: Az időzítőt a sugárhoz igazító rutin egy ciklussal később nézett oda, ezért minden második alkalommal minden egy ciklust késett. Az ég is hol előbb, hol később indult, attól függően, meddig tartott a kicsomagolás.  
Javítás: Eggyel rövidebb utasítás, és az ég rögzített képkockával indul. Így a VICE és a saját magunk képpontra ugyanazt mutatja.

**80. A keretben a csillagok egy-egy képkockára kialudtak.** *(automata teszt, v33)*  
Ok: A keretet nyitva tartó írás a 250. sor legvégén jött; háromból egyszer ez már a 251. volt, és a keret bezárult.  
Javítás: Két sorral előbb jön.

**81. A cartridge-ben régi filmek maradtak.** *(automata teszt, v33)*  
Ok: A Makefile-ban a filmek listája lejjebb állt, mint a szabály, amelyik használta, így a make szerint a cartridge nem függött tőlük.  
Javítás: A lista az elejére került.

## 2026-12-30: mindenhol ugyanazok a gombok

**82. A beállítások után a menü hamar magától elment a nyitóképre vagy a toplistára.** *(a játékos, v33)*  
Ok: A beállítások lapja nem nyúlt a 15 másodperces órához. Aki 13 másodpercig nézte a menüt, aztán megnyitotta és becsukta őket, annak két másodperce maradt.  
Javítás: Visszatéréskor elölről indul az idő.

**83. A menü közben olyan volt, mintha a gép újraindult volna, és látszott a kicsomagolás.** *(a játékos, v33)*  
Ok: Tényleg kicsomagolt: a nyitóképet, valahányszor visszajött, 1,2 másodpercig, színes csíkokkal a keretben, pont mint betöltés után.  
Javítás: Csíkok csak induláskor; később egyszerűen sötét a kép.

**84. A joystick jobbra bezárta a toplistát, fel, le és balra nem.** *(automata teszt, v33)*  
Ok: Egyetlen „and” két dologra: az F7 bitje ugyanaz, mint a „jobbra”.  
Javítás: Két külön kérdés.

**85. Az ötödik pálya után a lap örökre megállhatott, csak a RUN/STOP vitt el onnan.** *(automata teszt, v33)*  
Ok: Arra várt, hogy a lyuk teljesen ki legyen rajzolva, a rajzolás viszont olyan jelre várt, ami csak játék közben jön. Ehhez a körnek épp egy lépés közepén kellett véget érnie, ami ritka.  
Javítás: A lap a kérdés mögött hívja a rajzolást.

**86. Egy új változó, és lefagyott a mentés.** *(automata teszt, v33)*  
Ok: A cfg/game.cfg egyik területe 4 bájttal hosszabb volt, mint a hely a következőig. A linker nem szól, ha két terület átfedi egymást.  
Javítás: A valódi hossz; innentől szól.

**87. A weben a „Menü” és a „Toplista” gomb néha nem csinált semmit.** *(a játékos, v33)*  
Ok: A gomb 0,15 másodpercig volt lenyomva, de amíg egy kép kicsomagolódik, a játék akár 1,2 másodpercig nem néz a billentyűzetre. És van, ahol a gomb nem jelent semmit.  
Javítás: Az emulátor megmondja, melyik billentyűt nézték már meg, addig lenyomva marad. Ami egy képernyőn nem jelent semmit, az szürke.

**88. Egy teszt azért bukott el, mert a sárkány túlélte.** *(automata teszt, v33)*  
Ok: A teszt elvette az utolsó erejét és várt, de a sárkánynak pajzsa volt. Egy másik akkor olvasta a nulláslapot, amikor a KERNAL használta, és olyan menüt látott, ami nem volt ott.  
Javítás: A teszt a pajzsot is elveszi, és csak lehetséges állapotnak hisz.

## 2026-12-30: lemez kivétele, reset, nyelvválasztó

**89. Hat európai nyelvnél afrikai zászló jött.** *(automata teszt a laptopon, v33)*  
Ok: A zászló száma földrész * 32 + sorszám volt, Európában viszont már 38 sor van: a 33.-tól átcsúszott a következő földrészre.  
Javítás: Végigszámolt zászlók, és egy próba, ami mind a 83 sort összeveti a rajzával lemezen, cartridge-ben és böngészőben.

**90. A nyelvválasztó néha magától választott.** *(a játékos, v33)*  
Ok: Több ok. Az 1-es porton megmozduló joystick a billentyűzet olvasása közben RETURN-nek látszott; joystick és egy billentyű együtt tűznek; érintőképernyős gépen a böngészőben a képre kattintás is tűz volt.  
Javítás: Csak az számít, ami két képkockán át le van nyomva; egyik port iránya mellett a másik tüze nem; a RETURN csak akkor, ha a maga oszlopában egyedül van lent; egérrel csak a tűzgomb a tűz.

**91. Hosszú lapozás után nem jött több zászló, csak szürke szövet.** *(automata teszt, v33)*  
Ok: A sprite magassága 8 bites, ezért ami a képernyő tetején a 8-55. sorban lóg, annak a VIC a 256. sor alatt még egyszer olvassa az adatát, és közben megállítja a processzort. Az épp jövő lemezblokk megsérült. A program 16 hiba után feladta, akármilyen ritkán jöttek.  
Javítás: Repülő zászlónál ott nem indul olvasás, és csak az egymás utáni hibák számítanak.

**92. Ha kivették a lemezt, a gyorstöltő végleg elveszett, és a játék visszaugrott a menübe.** *(a játékos, v33)*  
Ok: Négy másodperc csend után a játék elengedte a meghajtó programját, és többé nem hozta vissza; az 5. pálya lemez nélkül a menübe vitt.  
Javítás: Aki vár, az vár: floppy látszik, és időnként újra kérdez. A program a meghajtóban marad.

**93. A meghajtó resetje után a játék soha többé nem töltött, és a pontszám elveszett.** *(automata teszt a laptopon, v33)*  
Ok: A reset után a DOS szabadon hagyja a CLK vonalat, és nálunk épp ez jelentette azt, hogy „kész”.  
Javítás: Minden parancsra jönnie kell egy „foglalt” jelnek is. Ha nem jön, a játék a DOS-szal visszatölteti a saját programját. A csend nem válasz.

**94. Egy másik változat lemezéről szemét töltődött, és lefagyott a játék.** *(automata teszt, v33)*  
Ok: Minden fordítás lemezének ugyanaz volt az azonosítója, ezért a játék a sajátjának hitte.  
Javítás: Az azonosító a játék tartalmából készül.

**95. A magára hagyott menü percekig töltögetett.** *(a játékos, v33)*  
Ok: A műsor és a nyitókép egy helyen osztozik, és nyolcszor cserélték egymást, mielőtt a meghajtó pihent volna.  
Javítás: Mindkettő egyszer jön, aztán a kép az egyszerű toplistával váltakozik.

**96. A négy közös nyelv 28 blokkot foglalt, pedig sok a közös szövegük.** *(a játékos, v33)*  
Ok: Minden nyelv külön volt tömörítve.  
Javítás: Egy fájl, amelyben a későbbi nyelv a korábbiakra hivatkozhat: 20 blokk, és csak a választott nyelvig kell olvasni.

**97. A nyelvválasztó egy rövid koppintásra kettőt lépett.** *(automata teszt, v33)*  
Ok: A megszakítás csak annak hisz, amit kétszer látott. Ha a főprogram vette észre előbb a mozdulatot, a megszakítás elengedésnek, majd új lenyomásnak nézte: 60 koppintásból 45 kettőt lépett.  
Javítás: A főprogram azt is átadja a megszakításnak, amit látott. A teszt 180-szor koppint, a kép minden pillanatában.

**98. Az akkordok és a lövések csúszkáján nem lehetett különbséget hallani.** *(a játékos, v33)*  
Ok: Csak a kitartott hangerőt vették lejjebb. Ezek a hangok viszont 90 ms alatt véget érnek: a felfutásukból élnek, az pedig mindig a csúcsig megy.  
Javítás: A felfutás, a lecsengés, a kitöltés és a hullámforma is változik a szinttel. Minden csúszkát a kijövő hangon mérünk, nem a táblázatban.

**99. Az új fegyverhangok magukban jók voltak, zenével nem ültek.** *(a játékos, v33)*  
Ok: A hosszú hangot a zene többször elvágja, az ütemre várás miatt késik a lövés, a túl hangos lövés pedig elnyomja a dallamot.  
Javítás: Rövid hangok, a zenében akkorák, mint a régi lézer, mert az az elejétől jó volt. Azonnal indulnak.

**100. A tűzkúp robbanásával lövő sárkány nyomva tartott tűznél elvitte a dobot.** *(mérés, v33)*  
Ok: Az a robbanás a basszus és a dob szólamán szól: az idő kétharmada az övé lett.  
Javítás: A fegyverek csak az akkordok szólamán szólnak.

**101. Egy lövés a kör legvégén megállíthatta a játékot, amikor film következett.** *(automata teszt, v33)*  
Ok: A film programja oda kerül, ahol a fegyverek hangmotorja volt, és egy hívás még úton volt.  
Javítás: A film betöltése előtt minden várakozó hang törlődik.

**102. Egy bájt megspórolása bizonyítva volt, mégis hibás.** *(átnézés, v33)*  
Ok: „Itt X = 0”: ez a játék minden hívására igaz volt. A film programja is hívja ugyanazt a rutint, ott viszont X a veremmutató.  
Javítás: A bizonyításnak minden programot néznie kell, amely ugyanazt a memóriát használja. Ahol egy megspórolt bájt ilyesmin múlik, ott egy sor megmondja.

**103. Egy 100 másodperces befejezésből 22 állt.** *(a játékos, v33)*  
Ok: Három böfögés, egyesével jövő csillagok, és a dal hosszához igazított szünetek.  
Javítás: Egyetlen nagy böfögés, egyszerre az összes csillaggal: 56 másodperc, 23 blokkal kevesebb. Minden jelenetre megszámoltuk, mennyi változik a képernyőn.

**104. Egy ellenőrzés, amely sosem vette észre, amire készült.** *(próba egy másik gépen, v33)*  
Ok: A vörös zónának ki kellett volna hagynia munkát, ha kevés az idő. A rutin egyik címkéjét ugyanúgy hívták, mint a változót, ezért a fordító a program egy bájtját olvastatta be helyette. Szó nélkül lefordult, és jónak látszott.  
Javítás: Más nevet kapott a címke. Az ilyen ellenőrzéshez olyan próba is kell, amelyben nemet kell mondania.

**105. Két film után hét képkockányi karakterszemét.** *(minden kép átnézése, v33)*  
Ok: Előbb kapcsolt be a kép, mint hogy az első képkocka elkészült volna. A tesztek állapotokat hasonlítottak össze, nem azt, ami közben látszik.  
Javítás: Bekapcsolás előtt üres a képernyő, és jó helyre mutat. Ahol egyik rész átadja a helyét a másiknak, ott minden egyes képkockát meg kell nézni.

**106. A szebb szél megmutatott egy régebbi hibát.** *(minden kép átnézése, v33)*  
Ok: A fekete lyuk körül fekete kockákból állt a keret. Amikor eltűnt, látszani kezdett egy magányos kocka, amely addig is ott volt.  
Javítás: Egy kép javítása után az egészet kell újra megnézni, nem csak a javított helyet.

**107. Másodszor indítva lefagyott a toplista-műsor, de csak új név után.** *(a játékos, v33)*  
Ok: Az új név betűi repülnek, és a képeik a műsor saját programjára íródtak. Amíg minden alkalommal újra betöltődött, ez nem számított. Aztán a helyén hagytuk, hogy gyorsabb legyen. Tizenkétszer kipróbáltuk egymás után, de új név nélkül.  
Javítás: Új név után újra a lemezről jön. Aki megtart valamit, amit addig mindig újratöltött, annak azt is meg kell néznie, mi írja felül használat közben.

**108. A vörös zónában elesett, folytatta, és nem jött a fekete lyuk.** *(a játékos, v33)*  
Ok: A zóna programja a lyuk helyére töltődik, mert ott már soha többé nem kell. A folytatás viszont a lyuk ütemétől indul.  
Javítás: Már az esés pillanatában visszakéri, és csak azt a 7 blokkot, amelyet felülírt: 10 másodperc helyett 3,6. A „soha többé” után érdemes megkérdezni: akkor sem, ha a játékos hibázik?

**109. A film zenéje mindig jókor nyelt, amíg folyamatos nem lett.** *(a játékos, v33)*  
Ok: A dallam a film első képével indult, így a nyelések pontosan ütemre estek. Amikor a zenének a töltéstől kellett folytatódnia, a film mindig máshol kezdődött benne.  
Javítás: A dallam nyolcütemes részei ugyanazzal az akkorddal érnek véget, ott bárhová ugorhat. A film kiszámolja, honnan kell annyi ütem, amennyi a nyelésig hátravan. Mind a 24 kezdőütemmel végigpróbáltuk.

**110. A kazettás toplista lefagyott, és csak a gép próbálta ki.** *(próba, v33)*  
Ok: Egy rutin új helyre került, és a másolását „ha nem kazetta” feltétellel írtuk. A cartridge is kazettának számít a fordításban, őt akartuk kihagyni, de a kazettát is kihagytuk.  
Javítás: A feltétel azt nevezi meg, akire vonatkozik. Minden változatot újra végig kell próbálni, azt is, amelyikhez „nem nyúltunk”.

**111. Rossz változatra mondtuk, hogy hibás.** *(átnézés, v33)*  
Ok: Egy régi állapotot úgy ellenőriztünk, hogy mellé másoltuk az új fordítás fájljait. A fordító mindent késznek látott, és az újat próbáltuk ki a régi nevén.  
Javítás: Régi állapotot csak üres mappából, tiszta fordítással szabad mérni.

**112. A gép szerint néha elveszett egy gombnyomás.** *(két külön próba, v33)*  
Ok: A menü még épült, a képernyő fekete volt, de a változói már a kész menüt mutatták. A tesztek ekkor nyomtak gombot; ember ilyenkor nem nyom.  
Javítás: A teszt megvárja, amíg a menü látszik is. Mielőtt egy ritka hibát a játékban keresünk, meg kell nézni, mit csinált közben a próba.

**113. A kazetta 90 bájttól lett olvashatatlan.** *(próba, v33)*  
Ok: A betöltő minden bájtnál a nyelvválasztó gombokat is nézi, és laponként egyszer a csíkot is növeli. A kettő együtt, ugyanannál a bájtnál, alig fért bele két impulzus közé. Egy kicsit hosszabb szöveg máshová tolta a csík lépéseit, és ott már nem fért bele.  
Javítás: Annál a bájtnál, ahol a csík nő, a gombokat nem nézi. Ahol az idő számít, ott a legrosszabb esetet kell megmérni, nem azt, amelyik éppen előjön.
