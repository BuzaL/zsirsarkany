# Zenésznek: hogyan írj zenét a Zsírsárkányhoz

Ez a leírás annak szól, aki trackerben otthon van, C64-es programban nem. A számok a játék mostani lejátszójából és zenéjéből valók. In English: [FOR-MUSICIANS.md](FOR-MUSICIANS.md).

**Röviden:** `.xm` modult kérünk, négy csatornával: 1. dallam, 2. akkordok, 3. basszus, 4. dob. Egy ütem 16 sor, a sebesség 6. Kiindulásnak ott a [`tools/musician/template.xm`](../tools/musician/template.xm): az első pálya mostani zenéje, a játék saját hangszereiből készült mintákkal. A sablon 0-2. mintája az A felvezető, a 3-8. a mező, a 9-12. a fekete lyuk. A mostani dallamokhoz nem kell ragaszkodni, az ütemszámokhoz és a tempóhoz igen.

## 1. Milyen számok kellenek?

Minden 4/4. Az ütemeket a játék 0-tól számolja, itt is így szerepelnek.

| Szám | Hol szól | Hangulat | Ütem | Tempó (BPM) | Hossz |
|---|---|---|---|---|---|
| A felvezető | 1. és 4. pálya eleje | ébredés, rétegenként épül | 12 | 160 | 18 s |
| B felvezető | 2. pálya eleje | visszaszámlálás, gyorsul | 8 | 120 → 168 | 13,5 s |
| C felvezető | 3. pálya eleje | hosszú út, messziről jön | 16 | 160 (a 3. pályán gyorsabb, lásd lent) | 24 s |
| Mező | 1., 2., 4. pálya | sodró, küzdelmes; három rész: mező, cikázás, sűrűbb | 8 + 8 + 8 | 168, 176, 180 | 33 s |
| Fekete lyuk | 1-4. pálya vége | egyre szorítóbb | 12 + 2, zuhanás 1, csend 1 | 180 → 190 | 21,5 s |
| Örvény | 5. pálya | szédítő, végig gyorsul | 60 (három 20-as rész) | 195 → 352 | 54 s |
| Szomorú | mindenkit elnyelt a lyuk; alatta kérdés, visszaszámlálás, statisztika | halk búcsú | 12, körbe | 76 | 38 s |
| Győzelem | pálya vége, toplista, filmek | 2 ütem kiáltás, utána induló | 2 + 12, a 12 körbe | 136 | 3,5 + 21 s |
| Menü | menü, filmek egy része | nyugodt, várakozó | 24, körbe | 144 | 40 s |
| Nyelvválasztó | a legelső képernyő | könnyed, utazós; a dallam hangszere földrészenként más | 16, körbe | 125 | 31 s |

A nyelvválasztónak külön kis lejátszója van, azt kérjük utoljára, vagy maradhat.

**Egy pálya így áll össze:** felvezető, aztán mindig a 16. ütemtől a mező, a 40.-től a lyuk. A rövidebb felvezető után a számláló átugrik 16-ra.

| Ütem | Mi történik a játékban | Kötelező? |
|---|---|---|
| 0 | indul a pálya | igen |
| 4 | a 3. pályán jönnek az első kőhullámok | jó, ha itt megmozdul |
| 16 | aszteroidamező, megjönnek a nagy kövek | **igen, új rész** |
| 24 | cikázás, gyorsabb kövek | **igen, új rész** |
| 32 | sűrűbb kövek | **igen, új rész** |
| 40 | „FEKETE LYUK!” | **igen, a legnagyobb váltás** |
| 48 | 2. és 3. pálya: elindul a vörös zóna | jó, ha fokozódik |
| 52 | eseményhorizont, legerősebb húzás | **igen, új rész** |
| 54 | elnyel a lyuk: minden zuhan és lassul | **igen**; a zuhanást a lejátszó csinálja egy kitartott hangból |
| 55 | teljes csend | **igen** |

Győzelemnél az első 4 ütem alatt táncolnak a sárkányok (2 ütem kiáltás, 2 az indulóból), utána jön a statisztika.

**Amire figyelj:**
- **Bármelyik rész elejéről indulhat.** Halál után a zene a rész első ütemétől folytatódik: 0, 16, 24, 32, 40, az örvényben 0, 20, 40. Ezek az ütemek legyenek meg az előzmény nélkül is.
- **A 3. pályának nincs külön mezője:** az örvény első 24 ütemét játssza kétszer egymás után, saját tempóval: a pálya normálon 190-ről 325-re gyorsul, könnyűn 185-ről 275-re, nehezen 230-ról 366-ra. Az örvényt ezért úgy írd, hogy 185-ön és 350-en is jó legyen: fél sebességű dallam, nyolcadnál rövidebb hang ne legyen benne.
- **Csatlakozások:** az A és a B felvezető vége a mező elejére vezessen, a C-é az örvény elejére. A mező vége és az örvény 23. üteme a lyukra; az örvény 23. üteme a saját elejére is. A mostani zenében ezt az A-dúr, d-moll fordulat adja.
- **Az örvény első 32 üteme új anyag.** A 32-47. ütem a 0-15. még egyszer, két félhanggal feljebb; a 48-59. a 20-31. változatlanul. Ez helytakarékosság, kérlek, tartsd meg.
- **Közös anyag most:** ugyanaz a nyolcütemes téma szól a mezőben, a sűrűbb részben (egy hanggal feljebb), a lyukban (lassítva), az örvényben, a szomorúban és a menü végén. Jó ötlet egy ilyen témából építkezni, mert összetartja a játékot, és kevés helyet foglal.

**Szabad:** dallam, harmónia, hangnem, ritmus, dob, a részek belső felépítése. A 16 ütemnyi ablakban a felvezetők hossza is, de a pálya időtartama változik vele, ezért előbb szólj.

## 2. Mit tud a gép?

**Három szólam van, egyszerre három hang.** Ebből kettőt a játék is használ:

| Szólam | A zenében | Ki veszi el? |
|---|---|---|
| 1 | dallam | **senki, ez mindig hallatszik** |
| 2 | akkordok felbontva, vagy második dallam | a lövések: CLASSIC módban a lövés idejére teljesen (kb. 0,14 s; fegyvertől függően másodpercenként 2-4-szer, a géppuskánál 7-szer), PREMIX módban az idő háromnegyedében |
| 3 | basszus, és a dob is ezen szól | a robbanások: a közepes kb. 0,2 s, a nagy kb. 0,75 s |

Tehát ami fontos, az az 1. szólamban legyen, és a dallam a másik kettő nélkül is álljon meg. A menüben, a szomorúban és a győzelemben nincs lövés, ott a 2. szólam is teljes értékű.

- **Dob:** nem hangminta, hanem zaj és gyorsan eső hang a basszus szólamán: lábdob 70 ms, pergő 80 ms, cin 20 ms. Amíg szól, a basszus hallgat, aztán folytatja. Van egy „zap” effekt is (140 ms), az az akkordok szólamát veszi el. Egyszerre egy dob szólhat, a tizenhatod rácson. A 3. pályán, ahol a zene legalább 25%-kal gyorsabb az eredetinél, a dobok feleannyi ideig tartanak.
- **Akkord:** egy szólamon csak felbontva: tizenhatodokban, nyolcadokban vagy harmincketted futamban. A trackerek 0xy arpeggióját a lejátszó nem ismeri.
- **Hangterjedelem** (C-4 = középső C): most a basszus D-1 és F-3 között, a dallam G-4 és G-6 között, az akkord G#3 és D-6 között mozog. A chip kb. A#7-ig tud.
- **Legrövidebb hang:** harmincketted. Gyors részben a nyolcad az ésszerű határ. Triola és swing nincs, minden erre a rácsra kerül.
- **Hangerő hangonként nincs.** Hangsúlyt a magasság, a hossz, a dob és a szünet ad.
- **Magától jár:** a kitartott dallamhang 0,16 s után enyhén vibrál (kb. 6 Hz), az egymáshoz érő, legalább nyolcad hosszú dallamhangok 80 ms alatt átcsúsznak egymásba (részenként kikapcsolható), és a dallam minden hang végén levegőt vesz egy pillanatra.

**Hangszerek.** Szólamonként egy van, és részenként cserélhető, hangonként nem. Most ezek szólnak:

| Szólam, rész | Hullámforma | Pulzusszélesség | Felfutás / lecsengés | Kitartás (15-ből) |
|---|---|---|---|---|
| Dallam, a legtöbb helyen | négyszög | 19 és 68% között lebeg, 0,85 s alatt oda-vissza | 16 / 48 ms | 11-12 |
| Dallam, lyuk és horizont | fűrész, erősebb vibratóval | | 16 / 48 ms | 12-13 |
| Dallam, szomorú | háromszög | | 24 / 72 ms | 14 |
| Akkord | keskeny négyszög | 6 és 56% között, lassan (2,5 s) | 8 / 24 ms | 3-7 |
| Basszus | fűrész, a horizonton négyszög | | 8 / 24 ms | 12-15 |

Amit egy hangszeren állítani lehet: hullámforma, legkisebb pulzusszélesség, a lebegés sebessége, felfutás és lecsengés (egy közös szám, a chip egyik hibája miatt), kitartás, a vibrato mélysége. A basszusnál még a szűrő alapja és az, hogy minden hangnál mennyire nyílik ki.

- **Szűrő:** egy van, aluláteresztő, teljes rezonanciával, és csak a basszuson. Minden basszushangnál kinyílik, aztán kb. 0,1-0,2 s alatt visszazár.
- **6581 vagy 8580?** A régi chipre, a 6581-re készül. A szűrője gépenként más, ezért ne az vigye a hangzást. A 8580-on is szól, csak a basszus színe más.
- **PAL gép, 100 lépés másodpercenként:** a burkolók, csúszások, dobok 10 ms-os lépésekben mozognak. Ez nem függ a tempótól.
- **Leggyorsabb tempó** most 366 BPM (3. pálya, nehéz); e fölé ne menj.

**Mennyi fér bele?** Kevés, mert a játék majdnem betölti a gépet. Az összes kotta most 2,3 kB. Ebben 158 ütem van eltárolva, 150 különböző egyszólamú ütemből: 90 dallam, 16 akkord, 44 basszus dobbal.

- A hangok helye legfeljebb 1024 bájt, ebből 959 foglalt. Egy új dallamütem átlagosan 6 bájt, egy basszusütem 8, egy akkordütem 12.
- **Ami ismétlődik, az ingyen van, akkor is, ha az egész ütemet feljebb vagy lejjebb tolod.** Az ütem saját helye csak 6 bájt.
- Ökölszabály az egész zenére: legfeljebb kb. 90 különböző dallamütem, 45 basszus-dob ütem és 16 felbontás. Ha kevesebb, annál jobb.

## 3. Milyen formátumban küldd?

**`.xm`, vagyis FastTracker 2 modul.** Menti az [OpenMPT](https://openmpt.org) (Windows, BSD) és a [MilkyTracker](https://en.wikipedia.org/wiki/MilkyTracker) (Windows, macOS, Linux, GPL), mindkettő ingyenes.

| | |
|---|---|
| Csatornák | 1 dallam, 2 akkord vagy második dallam, 3 basszus, 4 dob. Mindegyik egyszólamú |
| Sorok | **1 ütem = 16 sor**, egy sor egy tizenhatod. Egy minta 64 sor (4 ütem); rövidebb is lehet, ha 16 többszöröse. Új rész új mintán kezdődjön |
| Sebesség | **mindig 6**, ekkor a modul BPM-je az igazi. Az örvényben 3 (`F03`) és fele akkora BPM, mert a modul 255-ig tud |
| Fájlok | számonként egy: `felvezeto-a`, `felvezeto-b`, `felvezeto-c`, `mezo`, `lyuk`, `orveny`, `szomoru`, `gyozelem`, `menu` |
| Hangnevek | a középső C a MilkyTrackerben C-4; az OpenMPT ugyanezt C-5-nek írja. A dobokat C-4-en (C-5-ön) üsd |

**Amit figyelembe veszünk:**

| Jel | Jelentése |
|---|---|
| hang, hangszer száma | a hangszerváltás részenként egyszer számít |
| key off (`===`) | szünet innentől. Enélkül a hang a következőig tart |
| `Fxx` | tempó, ütésre írva, bármelyik csatornán. Egyenletes gyorsulásnál elég a rész eleje és vége, a többit mi osztjuk el |
| `3xx` | erre a hangra csúszva érkezünk; a mértéke nem számít, mindig 80 ms |
| `ED3` | fél sorral később: ez a harmincketted |
| `Bxx` | az utolsó sorban: innen megy körbe, a megadott helytől |

**Amit nem:** hangerő, panoráma, 0xy arpeggio, 4xy vibrato, minden más effekt, saját hangminták, burkológörbék. Ha valamit nagyon szeretnél (egy hangszín, egy különleges hang), írd le szövegben: a hangszereket kézzel állítjuk.

**A hangszerek sorszáma** a sablonban: 1 dallam négyszög, 2 dallam fűrész, 3 dallam háromszög, 4 akkord, 5 basszus fűrész, 6 basszus négyszög, 7 lábdob, 8 pergő, 9 cin, 10 zap. Tartsd meg ezeket. A sablonban a dob a basszus fölött szól, a játékban helyette: kicsit szárazabb lesz.

**Más formátum is szóba jöhet:**
- **MIDI**, négy sávval ugyanígy, tizenhatodra igazítva. Jó, ha billentyűn írsz; a hangszínt nem hallod.
- **[GoatTracker 2](https://sourceforge.net/projects/goattracker2/) `.sng`:** igazi SID-szerkesztő (GPL 2). Ezzel hallod a legpontosabban a chipet, de a hangszertáblái nem felelnek meg a mieinknek, ezért csak a hangokat vennénk át. Dupla sebességgel (100 Hz) indítsd.
- **Szöveg:** soronként ütem, tizenhatod, szólam, hang, hossz.
- A `.mod` is olvasható, de a hangterjedelme szűk nekünk; inkább `.xm`.

**Őszintén: átalakító program még nincs.** A játék a dallamokat most a `tools/song/*.js` szöveges fájlokból veszi. Egy XM-ből ilyet készítő program becslésünk szerint 250-350 sor, a hibák kiírásával együtt; ezt az első beküldött számnál írnánk meg. A második fele mindig kézi munka marad: hangszerek, szűrő, tempók hangolása, helytakarékosság. Előfordulhat, hogy visszakérdezünk, vagy azt kérjük, hogy két majdnem egyforma ütem legyen egészen egyforma.

## 4. Mielőtt elküldöd

- [ ] Megvan minden rész, pontosan annyi ütemmel, amennyi a táblázatban van.
- [ ] Minden új rész új mintán kezdődik, és előzmény nélkül is jó.
- [ ] A dallam egyedül is megáll: némítsd el a 2., 3. és 4. csatornát.
- [ ] Csatornánként egy hang, tizenhatod rács, `ED3` csak ahol tényleg kell.
- [ ] A körbejáró számoknál a vége és az eleje összeér.
- [ ] A 3. pálya miatt az örvény első 24 üteme 185-ös tempóval is jó.
- [ ] Mellékeltél egy MP3-at vagy WAV-ot, hogy tudjuk, hogyan képzelted.
- [ ] Megírtad: a szám címe, a neved, ahogy a szerzők közt szerepeljen, és mi a legfontosabb, amit nem szabad elrontani.

**Így hallod vissza:** küldünk egy `.sid` fájlt és MP3-at a 6581 emulációjából, meg a játék zeneprogramját lemezképen (VICE-ban indul). Abban végighallgathatod az összes számot, és a másik oldalán lövéseket, robbanásokat is rájátszhatsz. Kezdjük egy számmal, a menüvel vagy az első mezővel: abból mindkettőnknek kiderül, működik-e.

**Jogok.** A játék nyílt forráskódú: a program MIT, a zene CC BY 4.0 licencű (`LICENSE-MUSIC.md`), és a kotta a forrás része. Ezért kell:
- a saját szerzeményed legyen, más dallama vagy hangmintája nélkül;
- írásban járulj hozzá, hogy a játékkal együtt szabadon terjeszthető és módosítható. A legegyszerűbb a CC BY 4.0, mint a többi dalnál; ha mást szeretnél, azt a forrásban külön jelöljük;
- a neved bekerül a `CREDITS.md`-be és a `.sid` fájlok szerző mezőjébe; hogy a játékban hol álljon, azt megbeszéljük. A zene a tiéd marad, másra is használhatod.

Ez nem jogi tanács; ha bizonytalan vagy, előbb beszéljük meg.
