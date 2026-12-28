# Képek tömörítésre hangolva (kísérlet, még nincs a játékban)

A program úgy cserél le egyes bájtokat a képben, hogy a tömörítő hosszabb ismétlődést találjon, de csak ott, ahol az elmosott kép (amit a szem lát) alig változik. A `mu` a csere ára: kisebb szám = kisebb fájl, durvább kép.

**Döntés (BLZ, 2026-12-28):** egyelőre eltéve. Az átvezető képernyő és a zenék döntik el, kell-e; most 2409 bájt szabad egy darabban. Javaslat, ha kell: nyitókép oszlopsorrend mu 500, lyukak mu 20, együtt kb. 1,8 KB.

| Kép | most | alig látható | erősebb |
|---|---|---|---|
| nyitókép, cellasorrend (`lossy.c`) | 4827 | 4010 (mu 500) | 3593 (mu 250) |
| nyitókép, oszlopsorrend (`lossycol.c`) | 4580 veszteség nélkül | 3719 (mu 500) | 3386 (mu 250) |
| fekete lyuk, 4 méret (`hl.c`) | 4644 | 3897 (mu 20) | 3556 (mu 10) |

Az oszlopsorrendhez a kicsomagolásnak a végén vissza kell raknia a cellákat a helyükre (becslés: 70-80 bájt program).
Használat: `gcc -O3 -march=native -ffast-math lossycol.c -o lossycol -lm`, a bemenet a `dump.js`-ből (és `perm.py ... fwd`), a méret a `size.js`-ből, a kép a `view.py`-ból jön.
