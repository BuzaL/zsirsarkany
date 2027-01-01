# Zsírsárkány: notes for Claude (and for anybody who changes the code)

A C64 game (PAL, SID 6581, also 8580) in ca65 assembler, for disk, tape, EasyFlash cartridge and the browser, in 72 languages. The README (Hungarian) says where everything is; `docs/JATEKMOTOR.md` how the engine works, `docs/LESSONS.md` what went wrong before. Read the lessons of the part you are going to change first.

## Language
Comments in the source: English. Documents, messages to the author: Hungarian, simple words. Texts of the game: all 72 files in `src/texts`, and `node tools/checktexts.js src/texts/xx.txt` must say "fits".

## Build
    make                 disk, tape, .sid, the disk for the browser       needs cc65 2.19, Node.js, gcc, c1541 (VICE)
    make cart            EasyFlash cartridge                              make filmkeys: the one that shows the films (F1, F3, F5)
    python3 tools/free.py            free bytes in every memory area, for disk, tape and cartridge
    make -C webc64                   the emulator core, for the tests and the browser (clang, lld, binaryen)
    cd webc64 && node build.js ../build/zsirsarkany-web.d64 OUT.html      the browser version
A clean build gives the files in `release/` byte for byte. That is the first thing to try on a new machine.

Look for `error`, `overflow` and `range` in the output of make: a message is easily lost among the others. An old version is measured only from an empty folder (`git archive TAG | tar -x -C EMPTY`), never with the `build/` of another one beside it.

Generated, never edit by hand: `src/music/data.s`, everything in `build/`.

## Memory
- A few bytes are free in the code areas. Run `tools/free.py` before and after every change, and give the numbers for all three versions.
- The disk, the tape and the cartridge are laid out differently. For the assembler the cartridge is a tape, too: both `TAPE` and `CART` are defined. "Only the tape" is `.ifdef TAPE` and inside it `.ifndef CART`.
- Areas share memory: picture, hole, red zone, show of the high scores and films take turns. Before you keep something in memory, ask what writes over it, also when the player dies, goes back to the menu or starts again.
- `X is 0 here` has to be true for every program that shares the routine, the films as well. Write such a condition beside the code.
- No unnamed labels (`:`) in long routines, and no label named like a variable or macro.

## Tests
- `python3 test/all.py quick` after a small change (about 5 minutes), `python3 test/all.py` before a release (about 40 minutes on two processors). Single ones: see the README.
- Most of them run in `webc64`'s core, some in VICE (Linux, `x64sc`, `xvfb`, numpy, Pillow). `C64_ROMS`: a folder with `kernal_generic.rom`, `basic_generic.rom`, `chargen_openroms.rom`, for example `bin` of <https://github.com/MEGA65/open-roms>. Commodore's ROMs and snapshots that hold them never go into the repository.
- The finished files in VICE on Windows, with the original ROMs: `test/laptop/README.md`.
- Run long tests in a copy of the tree, so that building goes on without disturbing them.
- A new test has to catch the fault once: try it on the state before the repair.
- When a test fails, look at what the test did first (wrong moment, a joystick plugged in between two reads, a poked value the game cannot have). Then at the game. Both happened often.
- Rare faults were found by pressing anything at any time (`monkey.py`, `test/laptop/nyustol.py`); faults of pictures by looking at every single frame, not at samples.
- Say what has not been tried. Nobody has tried v33 on a real C64 yet.

## Repairs and releases
- One change, one commit, with the reason in the message. The author decides about drawings, sounds and how hard the game is.
- A new lesson goes into both `docs/TANULSAGOK.md` and `docs/LESSONS.md`, with the same number: what was seen, cause, fix.
- Before a release: clean build from `git archive`, the whole round of tests on exactly these files, the same bytes in `release/`, tag `vNN`.
- Never push, tag or publish without the author's yes, never with `--force`. Show him first what goes up.
- Names of children, paths of private folders and accounts never go into the repository.
