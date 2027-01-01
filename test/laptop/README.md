# The tests of the laptop

v33 was made by two Claudes: one wrote and built the game in the cloud, the other one tried every version on a Windows laptop, in VICE with the original ROMs. These are the tools of the second one. They look at the finished files of a version (disk, cartridge, tape) from the outside, through the binary monitor of VICE. The random player `nyustol.py` is the one that found most, for example that the cartridge stopped after the last film and a new high score.

File names, comments and output are mostly Hungarian.

## What it needs

Windows, VICE 3.10, Python 3 with Pillow (tried with 3.14). For some of them also Node.js, Rust (the pilot), ffmpeg (the video), Edge (the browser version).

    export ZS_VICE='C:/path/to/VICE/bin'       the folder with x64sc.exe and c1541.exe; cmd: set ZS_VICE=..., PowerShell: $env:ZS_VICE = '...'
    make && make cart && make tape             the tests read the labels in build/
    python test/laptop/pack.py                 release/ and build/ -> the version under test (ZS_PACK)
    python test/laptop/arzenal.py 4            everything, four at once: about 40 minutes, 6-8 hours of C64 time
    python test/laptop/arzenal.py 4 only=ment  only the tests with this in their name

A finished version from elsewhere: a folder with `1-oldal.d64`, `2-oldal.d64`, `jatek.crt`, `jatek.tap` and its own `build/`, and `ZS_PACK` set to it; `pack.py` is not needed then. One `arzenal.py` at a time for each `ZS_WORK`.

Everything is written to `build/laptop` (or `ZS_WORK`): copies of the disks, logs, pictures. Snapshots of VICE hold the C64's ROMs: do not publish them.

`arzenal.py` starts VICE without a window and below normal priority, and only stops what it has started.

## The tests

| File | What it tries |
|---|---|
| `nyustol.py`, `nyustol2.py` | plays at random: dies, goes on, leaves, types names, watches the show, presses anything; the second one mostly with two players. Finds: stopped program, JAM, changed program code, missing hole or red zone |
| `film.py`, `film3.py`, `felvill.py` | the films to their end, music and levels; film 3 picture by picture (`make filmkeys`), and what flashes for 1 to 3 frames |
| `filmnev.py` | a name after the last film |
| `nevgomb.py`, `nevrepules.py`, `tancolo.py`, `kazetta_f7.py` | the high scores: which button leads there, how a name flies, leaving the show |
| `ment_lemez.py`, `ment_cart.py` | saving, on a 1541, 1571, 1581 (`lemez81.py` makes that disk) and on the cartridge |
| `ketten_*.py` | two players: points after going on, who comes back with what, what is left of the grease |
| `lyuk_*.py`, `fordul1.py`, `fordul4.py` | how hard the black hole draws, who can still get away, when the dragon can turn round |
| `nyelvek.py`, `foldgomb.py`, `intro.py` | the 72 languages, the globe, the introduction from disk, cartridge and tape |
| `vt.py`, `jatek.py`, `utak.py` | VICE by remote control, the ways through the game, the folders |
| `dis6502.py` | a small disassembler with the labels of a build |

## robot/: a pilot that plays the whole game

`pilota.rs` sees what the game has in its variables, looks two seconds ahead, and answers with a stick, 11 frames late like a human. It changes nothing in the memory. `vegigjatszo.py` plays from power on to the high scores on "hard" and continues when it has fallen.

    rustc -O --crate-type cdylib test/laptop/robot/pilota.rs -o build/laptop/pilota.dll
    python test/laptop/robot/vegigjatszo.py v 4 31 warp       weapon 0-11, a number for the chance, without "warp" at real speed

It also measured the weapons: `docs/FEGYVEREK.md`.

## video/: the video of a whole game

    python test/laptop/robot/felvevo.py build/laptop/out 1 1 5          weapon, level, number: every frame, every cycle of the SID (8 GB)
    python test/laptop/video/kodol.py build/laptop/out out.mp4          1080p with the look of a CRT; ZS_ELES=1: without

This is how <https://www.youtube.com/watch?v=QSqXusQeSTo> was made.

    python test/laptop/video/trailer.py                                 the trailer: 17 parts from the game, captions, cut, sound

And this is how <https://www.youtube.com/watch?v=Aq2z9Z49IWE> was made (with the version before v33). `trailer.py --csak-vagas` only cuts again.

## asm/: the game without cc65

`mini13.py` is an assembler and linker in Python for as much of ca65 and ld65 as this game uses. The programs for disk, tape and cartridge came out byte for byte like those of cc65 for v33; `build.py` makes the whole cartridge. They are for trying a change on a machine without cc65. `build/` has to be there, complete.

    python test/laptop/asm/mini13.py . build          all three, compared with build/*-raw.prg, and how many bytes are free
    python test/laptop/asm/build.py COPY_OF_THE_REPOSITORY

Two more look for bytes, with the same parser: `folyam.py` finds superfluous instructions by following flags and registers through the whole program, `ismetles.py` code that stands there more than once. v33 still has candidates.

    python test/laptop/asm/folyam.py . disk
    python test/laptop/asm/ismetles.py . cart 5

`helykereso.py` does both for all 22 programs (the game three times, globe, introduction, loaders, films), and lists the free bytes, labels nobody refers to and long runs of equal bytes.

    python test/laptop/asm/helykereso.py .

## browser/: the browser version

    node test/laptop/browser/hajt.js https://buzal.github.io/zsirsarkany/ web      globe, introduction, menu, a stage: ten pictures
