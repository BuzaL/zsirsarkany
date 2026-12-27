# Mi honnan van a weboldalban

**Az emulátor és az oldal saját munka** (`core/*.c`, `core/chars.js`, `web/*`, `build.js`, `test/*`). Nincs benne átvett emulátorkód, és nincs benne Commodore ROM: sem KERNAL, sem BASIC, sem karakter-ROM.

| Mi | Honnan | Licenc | Hol van |
|---|---|---|---|
| A játék és a zene (`.prg`, `.d64`) | a saját projekt (`zsir64`) | saját | az oldalba ágyazva |
| Betűk a karakter-ROM helyén | a játék saját betűi (`zsir64/gfx/font.txt`) | saját | `core/font.txt`, `core/chars.inc` |
| Segédkód a JavaScript-változat elején (base64-olvasó, memóriakezelés) | a `wasm2js` program írja a kimenetébe; Binaryen 108, WebAssembly Community Group, <https://github.com/WebAssembly/binaryen> | Apache-2.0 | az oldalba ágyazva |
| A 16 szín RGB értéke | a közismert „Pepto” PAL-paletta számai, Philip Timmermann, <https://www.pepto.de/projects/colorvic/> | puszta mérési adatok | `web/player.js` |

## Tudás, nem kód

- 6502/6510, VIC-II, SID és CIA működése: közismert hardverleírások, elsősorban Christian Bauer cikke a VIC-II-ről („The MOS 6567/6569 video controller (VIC-II) and its application in the Commodore 64”) és a 6581 adatlapja.
- A finom időzítést és a 6581 szűrőjének számait a VICE 3.7.1 **viselkedésének mérése** adta: tesztprogramok futtak benne, és a képét, illetve a hangját hasonlítottuk össze a miénkkel. A VICE (GPL-2.0-or-later) és a benne lévő reSID forráskódjából semmi sem került ide.

## Csak a készítéshez és a próbákhoz (nincs az oldalban)

clang és lld 18 (Apache-2.0 LLVM-kivétellel), Binaryen 108 (Apache-2.0), Node.js (MIT), VICE (GPL-2.0-or-later), Open ROMs a VICE-próbákhoz (LGPL-3.0), Playwright (Apache-2.0), Chromium, WebKitGTK, Python, NumPy, SciPy, Pillow.
