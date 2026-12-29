# Töltés játék közben

Külön változat: `make background`, kimenet: `build/background/build/zsirsarkany.d64`. A többi változat bájtra ugyanaz marad nélküle.

A tömörített nyitókép (4827 bájt) és a fekete lyuk négy képe (4644 bájt) egy helyen osztozik (`$E000`-`$F2FF`), mert soha nem kellenek egyszerre:

| Mikor | Mi töltődik | Mennyi idő |
|---|---|---|
| indulás | a nyitókép a játékkal együtt jön | - |
| a kör eleje | a lyuk (`HOLE`) | kb. 10 s, a lyuk leghamarabb 46 s-nál jön |
| végképernyő, menü | a nyitókép (`LOGO`) | kb. 12 s, a menü 15 s után mutatná |

## Hogyan

- `src/game/disk.s`: képkockánként 16 bájt a 280. sortól, amikor nincs se rossz sor, se sprite; kb. 1100 ciklus, csak töltés közben. A `disk_want` mondja meg, mi kell, a `disk_have`, mi van ott. Hibás blokkot újra kér, lemezcserét az azonosítóból vesz észre, hiba után 3 s múlva újra próbálja.
- `src/drive1541.s`: a gyorstöltő programja a meghajtóban marad, `$FF` parancsra leállítja a motort és vár.
- **Mentés:** a `MENTES` fájl mindig egy blokk, ugyanazon a helyen. A C64 a teljes blokkot átkódolja lemezformátumra (GCR, `disk_store`), és képkockánként 5 bájtot küld belőle. A meghajtó megkeresi a szektort, és csak azt írja felül (`$FE` parancs): se törlés, se új könyvtárbejegyzés. Kb. 2 s a háttérben, a játék közben megy tovább. (A KERNAL-lal ugyanez kb. 10 s volt, állóképpel.)
- Ha nincs `MENTES` fájl a lemezen, vagy a meghajtó nem 1541, a KERNAL ment, mint régen. Ha a lemez nem olvasható vagy kicserélték, a meghajtó visszakapja a saját rendszerét, a mentés pedig a következő alkalomra marad.
- Ha a lyuk képe késik, a `hole.s` vár rá; ha a nyitókép késik, a menü a toplistát mutatja.
- Meghajtó, ami nem futtatja a programunkat (SD2IEC, 1581): az első kör előtt a KERNAL tölti be a lyukat („...” az alsó sorban), a nyitókép nem jön vissza.

## Memória

Szabad: kb. 1100 bájt `$3B91`-től, 336 `$BEB0`-tól, 236 `$FC14`-től, és a teljes 4 KB `$D000`-től. Az utolsó a hardver mögötti RAM: adatnak jó (például a végkép tömörítve), programnak nem.

## Próba

`python3 test/background.py [2] [kernal]`: VICE-ban, emulált 1541-gyel végigjátszik egy kört (töltés, lyuk, végképernyő, mentés, nyitókép, új játék).  A mentés után a lemezképet is összehasonlítja: csak a `MENTES` blokkja változhat.
