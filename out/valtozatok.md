# Zsírsárkány: zenék és hangok

Az MP3-ak egyforma hangosak, hogy könnyű legyen összehasonlítani őket; a játékban a szomorú zene kb. 3 dB-lel halkabb a többinél.
Gépi mérés alapján készültek (hangmagasság, hangerő, tempó), füllel még senki nem hallotta őket.

Minden dal egy fájlban, úgy, ahogy a játékban szól: `zsirsarkany.sid`. 1-5 = a pályák; 6 = fekete lyuk; 7 = szomorú; 8 = győzelem; 9 = menü; 10 = nyelvválasztó; 11, 12 = harmadik pálya könnyű és nehéz módban. Egyenként, hosszakkal és MP3-ban: `make sid MP3=mp3` (`docs/ZENE.md`).

A lenti MP3-ak közül a 3. pályáé állandó tempójú próbafelvétel, a játékban közben is gyorsul.

| MP3 | Mi ez |
|---|---|
| `felvezeto-2-palya2.mp3` | a 2. pálya: a „Visszaszámlálás” felvezető, utána a dal a lyukig és a zuhanásig |
| `palya3-gyors-50.mp3`, `-75`, `-100` | a 3. pálya: a „Hosszú út” felvezető, 50, 75, 100%-kal gyorsabban; a mező kétszer, kétszer, háromszor szól, hogy a pálya kb. egy perces maradjon |
| `palya5.mp3` | az örvény: a téma messziről, aztán végig gyorsulva, percenként 125 ütésről 215-re, a végén elnyeli a lyuk |
| `szomoru.mp3` | mindenki meghalt: a téma fele tempóban, lépésenként süllyedő basszussal, dob nélkül; kétszer körbe |

## Robbanások (`robbanas.sid`)

Előbb egyenként: két lövés, 2 kicsi, 2 közepes, 2 nagy, utána lövés és találat együtt. Kb. 22 mp-től sűrű csata két játékossal. A játékban az 1-es szól (`EXPLOSIONS` a `src/config.inc`-ben).

**1. Dübörgés.** A közepes éles reccsenés, a nagy háromszor olyan hosszú, mély omlás, a kicsi egy porszem.

**2. Dobos.** Lefelé csúszó, dobszerű ütések, a nagy hosszú, mély dörrenés.

**3. Játékgépes.** A közepes lépésekben ropog, a nagy kétszer robban, és szilánkok pattognak belőle.

A kicsi mindháromban fele-fele arányban váltakozik a zenével a harmadik csatornán. Kis robbanás sosem vág el nagyobbat, a lövés sem.
