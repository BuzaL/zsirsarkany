# Zsírsárkány: who did what, and what comes from where

**Written by BLZ and Claude.** The story, the mood and the ideas for the game: BLZ. Program, music and graphics: Claude, directed by BLZ. In Hungarian: [`CREDITS.md`](CREDITS.md).

The game, the fast loader, the packer, the music player and the browser emulator are our own work. Only one piece of program comes from elsewhere: the helper code of `wasm2js` in the browser version. There are no pictures, samples or melodies by others. **There is no Commodore ROM anywhere**, neither the C64's nor the 1541's.

This list holds only what the present source really uses. Where we could not check a detail, it says so.

## Material by others, and its licences

| What | Where | From | Author, licence |
|---|---|---|---|
| Simplified Chinese characters | `gfx/font-zh.hex` | Miseki Bitmap 1.15.2, https://github.com/ItMarki/MisekiBitmap | © 2023-2024 Mark Li, SIL OFL 1.1 |
| Traditional Chinese characters | `gfx/font-tw.hex` | BoutiqueBitmap7x7, https://github.com/scott0107000/BoutiqueBitmap7x7 , based on MisakiGothic | © 2020-2022 Cen-cyun Liu (Luke Liu), © 2002-2019 Num Kadoma, SIL OFL 1.1 |
| Japanese and Korean characters | `gfx/font-ja.hex`, `gfx/font-ko.hex` | GalmuriMono7 2.40.3, https://github.com/quiple/galmuri | © 2019-2025 Lee Minseo, SIL OFL 1.1 |
| Thai, Ethiopic, Devanagari and Bengali letters, made smaller | `gfx/font-thai.txt`, `-devanagari`, `-bengali`, `gfx/font-am.hex` | GNU Unifont 15.1.01, https://unifoundry.com/unifont/ | © 1998-2023 Roman Czyborra, Paul Hardy and others, SIL OFL 1.1 |
| Georgian and Armenian letters, redrawn after the forms | `gfx/font-georgian.txt`, `gfx/font-armenian.txt` | GNU Unifont 15.1.01, https://unifoundry.com/unifont/ | © 1998-2023 Roman Czyborra, Paul Hardy and others, SIL OFL 1.1 |
| Coastlines of the globe | `gfx/world.txt` | Natural Earth, through the package world-atlas 2.0.2 | Natural Earth: public domain; world-atlas: Mike Bostock, ISC |
| Helper code in the JavaScript core of the browser version (base64 reader, memory handling) | put into the page by the build | `wasm2js`, Binaryen 108, https://github.com/WebAssembly/binaryen | WebAssembly Community Group, Apache 2.0 |

The text of the OFL and the copyright lines of the fonts: [`gfx/OFL.txt`](gfx/OFL.txt). The text of Apache 2.0: [`webc64/licenses/Apache-2.0.txt`](webc64/licenses/Apache-2.0.txt). If you pass the game on, pass these on with it. The files in `gfx/` made from the fonts stay under the OFL and must not be sold by themselves.

The Latin, Cyrillic, Greek, Hebrew, Vietnamese, Arabic and African letters, the flags, the dragon, the rocks, the planet, the black hole and the opening picture were drawn or computed by us. The layout of the Arabic letters follows Unscii 8x8 (viznut, public domain, http://viznut.fi/unscii/).

## Ideas and methods (no code was taken)

**Game**

- Sprites in bands, with one fixed interrupt for each (`irq.s`, `rocks.s`): Mike Dailly: C64 Blood Money, part 3, https://lemmings.info/c64-blood-money-part-3-sprites . He attributes the method to Andrew Braybrook.
- Turning round in flight (`ship.s`): after Uridium (Andrew Braybrook, 1986), BLZ's idea.
- Opening the border by switching between 24 and 25 rows, pitch slides, arpeggios, drums between the voices: well-known tricks of the C64.

**Fast loader**

- Memory map of the drive, the pins of its two VIAs, the values of `$1802` and `$1C02` after a reset: Commodore 1541 drive memory map, https://sta.c64.org/cbm1541mem.html (no author given).
- Steps and times of the serial bus: Michael Steil: Commodore Peripheral Bus, Part 4, https://www.pagetable.com/?p=1135 .
- Taking the GCR code apart with tables, without shifting, while reading: Linus Åkesson: GCR decoding on the fly, https://www.linusakesson.net/programming/gcr-decoding .
- The GCR code table, the disk image formats, the commands `M-R`, `M-W`, `M-E` and the principle of sending two bits at a time are common knowledge; we wrote them down without looking up a source.

**Pictures**

- Values of the 16 colours: Colodore palette, Philip “Pepto” Timmermann, https://www.colodore.com , from VICE's file `colodore.vpl`.
- Distance of colours: OKLab, Björn Ottosson (public domain). Dithering: B. E. Bayer (1973). Refining single pixels: M. Analoui and J. Allebach (1992).
- Black hole: paths of light in Schwarzschild spacetime, textbook physics. Models for its look: J.-P. Luminet (1979), https://ui.adsabs.harvard.edu/abs/1979A&A....75..228L/abstract ; O. James, E. von Tunzelmann, P. Franklin, K. S. Thorne (2015), https://arxiv.org/abs/1502.03808 ; A. Riazuelo, https://arxiv.org/abs/1511.06025 .
- Bodies: ray marching with distance functions, John C. Hart (1996), Inigo Quilez, https://iquilezles.org . Shadow behind edges: T. Luft, C. Colditz, O. Deussen (2006). Noise: Ken Perlin (2002). Light on dusty surfaces: Lommel-Seeliger formula.

Details (in Hungarian): [`gfx/title/NOTES.md`](gfx/title/NOTES.md), [`gfx/sheets/NOTES.md`](gfx/sheets/NOTES.md). Some of the papers are listed from general knowledge as well-known works; we did not open all of them.

**Browser emulator**

- How the 6510, VIC-II, SID and CIA work: well-known descriptions of the hardware, above all Christian Bauer: The MOS 6567/6569 video controller (VIC-II) and its application in the Commodore 64, and the data sheet of the 6581.
- Fine timing and the numbers of the filter come from measuring how VICE 3.7.1 behaves: the same test programs ran in both. Nothing was taken from the source code of VICE or of the reSID inside it.
- The 16 colours of the page follow the “Pepto” PAL palette, Philip Timmermann, https://www.pepto.de/projects/colorvic/ . We could not check which publication these exact numbers come from.

## Music

Our own composition, licence CC BY 4.0: [`LICENSE-MUSIC.md`](LICENSE-MUSIC.md). We compared the melody with about 20,900 pieces (the music21 collection, VGMIDI, POP909, Nottingham) and found no strong match. We did not go through the HVSC archive of SID music and ran no music recognition. This is not a legal opinion, and it does not prove originality.

## Tools (not part of the game)

| For | Tool |
|---|---|
| Building | cc65 (ca65, ld65; Ullrich von Bassewitz and others, zlib), Node.js (MIT), make |
| Disk image, tests, film | VICE and `c1541` (the VICE team, GPL), ffmpeg |
| ROM for the tests in VICE | MEGA65 Open ROMs (Paul Gardner-Stephen, Roman Standzikowski and others, LGPL 3) |
| Measuring the music, sound files | sidplayfp (Leandro Nini, Simon White, Dag Lem, Antti Lankila and others, GPL), SciPy (BSD) |
| Processor time | py65 (Mike Naberezny and others, BSD) |
| Pictures, measurements | Python, NumPy, Pillow, gcc |
| Building the browser core | clang and lld (Apache 2.0 with LLVM exception), Binaryen (Apache 2.0) |
| Tests of the browser page | Playwright (Apache 2.0), Chromium, WebKitGTK |
