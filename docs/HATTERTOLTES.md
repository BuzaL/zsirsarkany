# Töltés játék közben

2026-12-29 óta minden lemezes változat így működik.

A tömörített nyitókép (4827 bájt) és a fekete lyuk négy képe (4644 bájt) és a toplista-műsor első fele egy helyen osztozik (`$E000`-`$F2FF`), mert soha nem kellenek egyszerre:

| Mikor | Mi töltődik | Mennyi idő |
|---|---|---|
| indulás | a nyitókép a játékkal együtt jön | - |
| a kör eleje | a lyuk (`HOLE`) | kb. 10 s, a lyuk leghamarabb 46 s-nál jön |
| ha a lyuk harmadik mérete már látszik | a vörös zóna (`ZONE`, `src/game/zone.s`) az első három lyukkép helyére | 6 blokk |
| az 5. pálya | az örvény mozgása (`VORT`, `src/game/vortex.s`) | 10 blokk |
| egy vesztett kör statisztikája, menü | a toplista-műsor (`TOP2`, `TOP1`) | kb. 19 s; addig az egyszerű toplista látszik |
| az 5. pálya megnyert körének statisztikája | a filmtöltő (`FILM`), lásd `BEFEJEZES.md` | kb. 6,5 s |
| menü a toplista után | a nyitókép (`LOGO`) | kb. 10 s, a menü 15 s után mutatja |

Ha senki nem nyúl a menühöz, a műsor és a kép felváltva jön; nyolc lap után a meghajtó pihen. Ha a műsor egyszer kellett (F7, vagy magától jött volna), a menü nem dobja el a felét: jön tovább, amíg meg nem nézték. Az egyszerű toplista alatt három pont jelzi, hogy tölt; utána magától megjelenik.

## Hogyan

- `src/game/disk.s`: képkockánként 16 bájt a 280. sortól, amikor nincs se rossz sor, se sprite; kb. 1100 ciklus, csak töltés közben. A `disk_want` mondja meg, mi kell, a `disk_have`, mi van ott. Hibás blokkot újra kér, lemezcserét az azonosítóból vesz észre, hiba után 3 s múlva újra próbálja.
- **`ZONE` és `FILM` helye:** a loader táblájában nincs nekik sor. A `HOLE` első két bájtja a `ZONE`, a `VORT`-é a `FILM` első blokkjára mutat, ezt a `tools/zoneat.js` írja a lemezképbe. Ezért a lemezt lemezképként kell másolni, nem fájlonként. Rossz mutató nem okoz bajt: a zóna, illetve a film kimarad.
- `src/drive1541.s`: a gyorstöltő programja a meghajtóban marad, `$FF` parancsra leállítja a motort és vár.
- **Mentés:** a `MENTES` fájl mindig egy blokk, ugyanazon a helyen. A C64 a teljes blokkot átkódolja lemezformátumra (GCR, `disk_store`), és képkockánként 5 bájtot küld belőle. A meghajtó megkeresi a szektort, és csak azt írja felül (`$FE` parancs): se törlés, se új könyvtárbejegyzés. Ugyanígy írja a bevezető a választott nyelvet (`LANG`, `src/remember.s`). Kb. 2 s a háttérben, a játék közben megy tovább. (A KERNAL-lal ugyanez kb. 10 s volt, állóképpel.)
- Ha nincs `MENTES` fájl a lemezen, vagy a meghajtó nem 1541, a KERNAL ment, mint régen. Ha a lemez nem olvasható vagy kicserélték, a meghajtó visszakapja a saját rendszerét, a mentés pedig a következő alkalomra marad.
- Ha a lyuk képe késik, a `hole.s` vár rá; ha a nyitókép késik, a menü a toplistát mutatja.
- Meghajtó, ami nem futtatja a programunkat (SD2IEC, 1581): az első kör előtt a KERNAL tölti be a lyukat („...” az alsó sorban), a nyitókép nem jön vissza. Kivétel: ahol a KERNAL-betöltés láthatóan nem kerül időbe (emulátor, a böngészős változat), ott a menü előtt az is betöltődik (`disk_fast`).

## Próba

`python3 test/background.py [2] [kernal] [f7] [vortex]`: VICE-ban, emulált 1541-gyel végigjátszik egy kört (töltés, lyuk, végképernyő, mentés, toplista-műsor, nyitókép, új játék).  A mentés után a lemezképet is összehasonlítja: csak a `MENTES` blokkja változhat.
