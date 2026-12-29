# Mentőötletek, ha elfogy a hely

Beépítve: a karakterek 1 KB-os másolata megszűnt a `$0400` címen (a nyitókép idejére az élő sprite-ok helyére kerül), oda költöztek a szövegek.

A többi még nincs beépítve.

- Beépítve: a nyitókép és a lyuk képei egy helyen (`HATTERTOLTES.md`), a sárkány képei, a bolygó, a felirat és a ritkán kellő táblák a hardver mögötti RAM-ban.
- A csillagok kibontott programja (`stars.s`) ciklussá írva kb. 0,7 KB-ot adna, kb. 4% sebességért.
- Pályák, befejezések lemezről: a háttértöltő bármelyik fájlt be tudja hozni a `$E000`-es helyre; a lemezen kb. 100 KB szabad.
- Képek tömörítésre hangolva: a nyitókép 4827 helyett kb. 3400-3700, a lyukak 4644 helyett kb. 3600-3900 bájt, alig látható változással (`tools/lossy/README.md`).
- A sárkány 26 képéből 8 tükörkép: másoláskor tükrözve kb. 465 bájt (becslés).
