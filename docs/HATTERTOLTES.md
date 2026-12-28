# Töltés játék közben

Külön változat: `make background`, kimenet: `build/background/build/zsirsarkany.d64`. A többi változat bájtra ugyanaz marad nélküle.

A tömörített nyitókép (4827 bájt) és a fekete lyuk négy képe (4644 bájt) egy helyen osztozik (`$E000`-`$F2FF`), mert soha nem kellenek egyszerre:

| Mikor | Mi töltődik | Mennyi idő |
|---|---|---|
| indulás | a nyitókép a játékkal együtt jön | - |
| a kör eleje | a lyuk (`HOLE`) | kb. 10 s, a lyuk 54 s-nál jön |
| végképernyő, menü | a nyitókép (`LOGO`) | kb. 12 s, a menü 15 s után mutatná |

## Hogyan

- `src/game/disk.s`: képkockánként 16 bájt a 280. sortól, amikor nincs se rossz sor, se sprite; kb. 1100 ciklus, csak töltés közben. A `disk_want` mondja meg, mi kell, a `disk_have`, mi van ott. Hibás blokkot újra kér, lemezcserét az azonosítóból vesz észre, hiba után 3 s múlva újra próbálja.
- `src/drive1541.s`: a gyorstöltő programja a meghajtóban marad, `$FF` parancsra leállítja a motort és vár.
- Mentés előtt a program kilép a meghajtóból, utána a játék visszaküldi (a másolata a `$D000`-es RAM-ban van).
- Ha a lyuk képe késik, a `hole.s` vár rá; ha a nyitókép késik, a menü a toplistát mutatja.
- Meghajtó, ami nem futtatja a programunkat (SD2IEC, 1581): az első kör előtt a KERNAL tölti be a lyukat („...” az alsó sorban), a nyitókép nem jön vissza.

## Memória

Szabad: 1869 bájt `$38B3`-tól, 236 `$FC14`-től, 448 `$FD30`-tól, és 3070 `$D400`-tól. Az utolsó a hardver mögötti RAM: adatnak jó (például a végkép tömörítve), programnak nem. A nyereség 4644 bájt, ebből kb. 1,9 KB a töltő program és a meghajtó programjának másolata.

## Próba

`python3 test/background.py [2] [kernal]`: VICE-ban, emulált 1541-gyel végigjátszik egy kört (töltés, lyuk, végképernyő, mentés, nyitókép, új játék). A mentést valódi 1541-es rendszerrel (DOS) még ki kell próbálni, a teszt helyettesítő ROM-ot használ.
