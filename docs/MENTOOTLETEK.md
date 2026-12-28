# Mentőötletek, ha elfogy a hely

Beépítve: a karakterek 1 KB-os másolata megszűnt a `$0400` címen (a nyitókép idejére az élő sprite-ok helyére kerül), oda költöztek a szövegek.

A többi még nincs beépítve.

- **A nyitókép helye betöltés közben is dolgozhat** (BLZ ötlete, 2026-12-28): a nyitókép csak indulás előtt kell, ezért a helyére (kb. 4,8 KB a `$D000`-es RAM-ban, és kb. 1 KB program a `picture.s`-ben) játékhoz kerülhetne egy betöltő, illetve a fekete lyuk képei. A menübe lépéskor a háttérben töltődne vissza lemezről. Kazettán ez már így van: a kép töltés közben látszik, a játékban nincs benne. Lemezen külön változat: `HATTERTOLTES.md`.
- A csillagok kibontott programja (`stars.s`) ciklussá írva kb. 0,7 KB-ot adna, kb. 4% sebességért.
- Pályák lemezről: a mentéshez már megvan a KERNAL ki-be kapcsolása (`save.s`), a lemezen kb. 120 KB szabad.
- Az indítókód helye (`$0801`-`$097F`, kb. 350 bájt) az indulás után halott: változók kerülhetnek oda.
- Képek tömörítésre hangolva: a nyitókép 4827 helyett kb. 3400-3700, a lyukak 4644 helyett kb. 3600-3900 bájt, alig látható változással (`tools/lossy/README.md`).
- A sárkány 26 képéből 8 tükörkép: másoláskor tükrözve kb. 465 bájt (becslés).
