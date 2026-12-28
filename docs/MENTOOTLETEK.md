# Mentőötletek, ha elfogy a hely

Egyik sincs beépítve.

- **A nyitókép helye betöltés közben is dolgozhat** (BLZ ötlete, 2026-12-28): a nyitókép csak indulás előtt kell, ezért a helyére (kb. 4,8 KB a `$D000`-es RAM-ban, plusz 1 KB a karakterek másolata a `$0400` címen) játékhoz kerülhetne egy betöltő, illetve a fekete lyuk képei. A menübe lépéskor a háttérben töltődne vissza lemezről. A kazettás változatban a nagy kép nem jönne vissza, csak az első indításkor látszana.
- A csillagok kibontott programja (`stars.s`) ciklussá írva kb. 0,7 KB-ot adna, kb. 4% sebességért.
- Pályák lemezről: a mentéshez már megvan a KERNAL ki-be kapcsolása (`save.s`), a lemezen kb. 120 KB szabad.
