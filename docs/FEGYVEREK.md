# A lézer és az akna mérése robottal (v33)

Mérve: 2026-12-31, 336 játék, 6,8 óra játékidő, VICE 3.10. Fagyás nem volt, és mind a 347 mért újrakezdés teli (40) zsírral indult.

A robot a `test/laptop/robot/pilota.rs`. Három cartridge, csak a két fegyverben tértek el:

- `v2`: a korábbi lézer és akna („mostani").
- `v2l`: a lézer mindenen átmegy, a nagy kőnél lövésenként 1 találat; az akna 3 sorban söpri a kavicsot.
- `v2m`: mint a `v2l`, de a lézer a nagy kőnél 2 találatot ér. **Ez került a v33-ba.**

## Ajánlás

- **Lézer: `v2m`.** 13%-kal több követ öl a mostaninál, és nem túl erős: kőölésben így is a leggyengébb a mért fegyverek közt. A többi átlagát nem éri el.
- **Akna: az új mehet, de nem lett jobb.** Kőölésben, zsírban és halálban nincs kimutatható különbség a mostanihoz képest. Nem túl erős, és a lyuknál sem gyengébb.
- **Képi hiba egyik után sem maradt** (lásd lent).

## Ügyes pilóta

Fegyverenként ugyanaz a 24 játék: nehéz és normál, 1. és 2. kör, 2., 3. és 5. pálya, két mag. A ± a játékok közti szórásból számolt hiba.

| Fegyver | Megölt kő/perc | Ebből közepes | Ebből nagy | Kavics/perc | Vesztett zsír/perc | Halál/játék | Halál nélkül |
|---|---|---|---|---|---|---|---|
| **lézer, `v2m`** | **49 ± 7** | 15,8 | 2,1 | 9 | 35 ± 7 | 0,38 ± 0,26 | 21/24 |
| lézer, `v2` (mostani) | 45 ± 5 | 13,4 | 1,9 | 8 | 31 ± 7 | 0,38 ± 0,18 | 18/24 |
| lézer, `v2l` | 45 ± 6 | 14,5 | 1,9 | 9 | 41 ± 9 | 0,67 ± 0,50 | 20/24 |
| sárkánytűz, `v2` | 62 ± 8 | 17,4 | 2,1 | 15 | 31 ± 4 | 0,17 ± 0,08 | 20/24 |
| tűzkúp, `v2` | 88 ± 9 | 20,5 | 1,6 | 17 | 33 ± 9 | 0,58 ± 0,50 | 21/24 |
| akna, `v2` (mostani) | 73 ± 6 | 16,4 | 1,1 | 21 | 31 ± 6 | 0,29 ± 0,18 | 20/24 |
| akna, `v2l` (új) | 74 ± 6 | 15,7 | 1,0 | 23 | 35 ± 7 | 0,29 ± 0,15 | 20/24 |

## Átlagos pilóta

Ugyanaz a 24 játék, lassabb reakcióval (0,36 mp a 0,22 helyett).

| Fegyver | Megölt kő/perc | Vesztett zsír/perc | Halál/játék | Halál nélkül |
|---|---|---|---|---|
| **lézer, `v2m`** | **44 ± 6** | 63 ± 12 | 1,83 ± 0,72 | 14/24 |
| lézer, `v2` (mostani) | 37 ± 5 | 71 ± 12 | 2,29 ± 0,80 | 11/24 |
| lézer, `v2l` | 42 ± 6 | 70 ± 11 | 2,00 ± 0,66 | 10/24 |
| sárkánytűz, `v2` | 51 ± 6 | 64 ± 9 | 1,79 ± 0,45 | 9/24 |
| tűzkúp, `v2` | 83 ± 9 | 59 ± 10 | 1,42 ± 0,54 | 13/24 |
| akna, `v2` (mostani) | 69 ± 6 | 65 ± 12 | 1,50 ± 0,52 | 11/24 |
| akna, `v2l` (új) | 66 ± 6 | 59 ± 11 | 1,29 ± 0,43 | 12/24 |

## Páros eltérések

Azonos játékokon számolva, a két pilóta együtt (48 játék). Félkövér: a hibájának több mint kétszerese.

| Összevetés | Megölt kő/perc | Vesztett zsír/perc | Halál/játék |
|---|---|---|---|
| `v2m` lézer – mostani lézer | **+5,2 ± 1,6 (+13%)** | -2 ± 6 | -0,2 ± 0,4 |
| `v2l` lézer – mostani lézer | +2,3 ± 1,7 (+6%) | +5 ± 4 | 0,0 ± 0,3 |
| `v2m` lézer – `v2l` lézer | +2,9 ± 1,6 (+7%) | -6 ± 6 | -0,2 ± 0,5 |
| `v2m` lézer – sárkánytűz | **-9,8 ± 1,7 (-17%)** | +1 ± 6 | +0,1 ± 0,3 |
| `v2m` lézer – tűzkúp | **-38,9 ± 2,8 (-46%)** | +3 ± 6 | +0,1 ± 0,4 |
| új akna – mostani akna | -0,7 ± 1,7 (-1%) | -1 ± 4 | -0,1 ± 0,2 |
| új akna – sárkánytűz | **+13,7 ± 2,6 (+24%)** | -1 ± 5 | -0,2 ± 0,2 |
| új akna – tűzkúp | **-15,3 ± 3,1 (-18%)** | +1 ± 4 | -0,2 ± 0,3 |

Csak az ügyes pilótával a `v2m` előnye a mostani lézerhez képest +4,0 ± 2,6 (+9%), ez magában még a hibahatáron van; az átlagossal +6,4 ± 2,0 (+17%).

## Túl erős-e a `v2m` lézer?

**Nem.** Kőölésben a sárkánytűz alatt van 17%-kal, a tűzkúp alatt 46%-kal, zsírban és halálban pedig nincs kimutatható különbség. Az „átlag" itt a sárkánytüzet, a tűzkúpot és az aknát jelenti, a többi nyolc fegyvert ezen a cartridge-en nem mértem.

**Hol segít?** Nehézen +20% (normálon +4%), és főleg a 2. pályán (+20%), ahol nagy kő is van. Az 5. pályán nem segít: ott percenként 7 követ öl, a mostani lézer 8-at, a sárkánytűz 12-t, a tűzkúp 28-at, az akna 36-ot.

Ha a szerző a lézert még közelebb hozná az átlaghoz, a két lövés közti szünet (`w_pause`, most 18) látszik a legolcsóbb helynek. Ezt nem próbáltam.

## Az akna a lyuknál

A 2-3. pályán, a 40. ütem után, a két pilótával együtt, 32 játékban 22 halál volt az új és 25 a mostani aknával. A korábbi gyanú (a javított akna talán gyengébb) a mostani és az új akna közti különbségre nem vonatkozik, mert mindkettőben benne van a balra lövés javítása; azt a kérdést ez a mérés nem dönti el.

A kavicssöprés alig látszik: percenként 22 kavics a mostani 20 helyett. A 23-asban a lyuknál már nem jön kavics, az 5. pályán pedig sosem volt.

## Képes ellenőrzés

- **A `v2m` lézer átmegy egy sor kövön.** Egy lövés több követ is eltalál egymás után, közepeset is, és a nagy kő széttörésekor is továbbmegy.
- **Szemét nem maradt.** Játék közben fegyverenként 5 pályán 12-14 ezer kockát, a széleken célzott próbában további kb. 5000 kockát néztem végig a képernyő-memóriában: egyikben sem volt ottmaradt karakter. Az akna a kép bal és jobb szélén, fent és lent, a bolygónál, a lyuknál, robbanáskor és lejáratkor is teljesen eltűnt.
- **A bolygó és a lyuk színei** is a helyükön maradtak.
- **Megfigyelés:** az 5. pályán a lyuk mellett elhajló lézersugárban kis hézag látszik. A mostani lézerrel ezt nem vetettem össze.


## Mi bizonytalan

- A robot nem ember; az arányok számítanak, nem az abszolút számok.
- Vesztett zsírban csak kb. 25%-os, halálban csak ennél jóval nagyobb különbség látszana. Ezekben a „nincs különbség" azt jelenti, hogy ekkora mintán nem látszik.
- 10 játékot a 12. halálnál leállítottam, ott a valódi szám nagyobb lehet.
- Lemezen, kazettán és két játékossal nem mértem.
- A `v2l` aknája a `v2m`-ben változatlan; a statisztika a `v2l`-ről, a képes ellenőrzés a `v2m`-ről készült.
