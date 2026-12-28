# make            build everything: the game, the music program, the .sid and the .d64
# make test       play the music on an emulated 6581 and measure everything
# make run        start the game in VICE (needs the C64 ROMs)
MUSIC = build/player.o build/instruments.o build/data.o
GAME  = $(wildcard src/game/*.s src/game/*.inc) src/config.inc src/decrunch.inc build/song.inc
SONG  = tools/song.js $(wildcard tools/song/*.js) src/config.inc
all: build/game-raw.prg build/zene.prg build/zsirsarkany.sid build/zsirsarkany.d64 build/zsirsarkany.tap

# --- the game; the first language is built in, all of them become small files on the disk ---
LANGS = hu en de fr es it pt pt-br nl da no sv fi is et lv lt pl cs sk sl hr bs sr ro sq mt ga cy lb ca gl eu ht af sw so zu tr az uz id ms tl mi ru uk bg mk el he ar fa ja ko zh vi th be kk mn ka hy ur hi mr bn zh-tw am ha yo qu
empty :=
space := $(empty) $(empty)
comma := ,
build/song.inc: $(SONG) tools/song2sid.js
	node tools/song2sid.js --inc $@
build/title.bin: tools/titlepic.js tools/pack.js $(wildcard gfx/title/*.bin)
	node tools/titlepic.js
build/gfx.inc: $(LANGS:%=src/texts/%.txt) tools/gfx.js tools/letters.js tools/lz.js tools/png.js $(wildcard gfx/sheets/*.png) $(SONG) $(wildcard gfx/*.txt)
	node tools/gfx.js $(subst $(space),$(comma),$(LANGS))
build/pictures.o: build/gfx.inc
	ca65 $(DEFS) -o $@ build/pictures.s
build/game.o: build/gfx.inc $(GAME) build/title.bin
	ca65 $(DEFS) -g -I src -I src/game -I build --bin-include-dir build -o $@ src/game/game.s
build/game-raw.prg: build/game.o build/pictures.o $(MUSIC) cfg/game.cfg
	ld65 -C cfg/game.cfg -o $@ -m build/game.map -Ln build/game.lbl build/game.o build/pictures.o $(MUSIC)
# packed: loads twice as fast, unpacks itself in a few seconds (entry $080d)
build/game.prg: build/game-raw.prg tools/pack.js src/unpack.s src/decrunch.inc
	node tools/pack.js $< $@ 080d

# --- the loader: choose a language ---
build/loader.prg: tools/core.js src/loader.s src/fastload.s src/drive1541.s cfg/loader.cfg tools/loaderfont.js gfx/font.txt
	node tools/loaderfont.js
	ca65 $(DEFS) -g -I src -I build --bin-include-dir build -o build/loader.o src/loader.s
	ld65 -C cfg/loader.cfg -o $@ -m build/loader.map -Ln build/loader.lbl build/loader.o
	node tools/core.js
# the language menu: src/globe.s, loaded by it
build/globe.inc: tools/globe.js tools/tune.js tools/letters.js tools/flags.js tools/lz.js gfx/world.txt gfx/languages.txt gfx/font.txt gfx/ship.txt $(LANGS:%=src/texts/%.txt)
	node tools/globe.js
build/globe-raw.prg: src/globe.s src/tune.s cfg/globe.cfg build/globe.inc build/loader.prg
	ca65 $(DEFS) -g -I src -I build --bin-include-dir build -o build/globe.o src/globe.s
	ld65 -C cfg/globe.cfg -o $@ -m build/globe.map -Ln build/globe.lbl build/globe.o
build/menu.prg: build/globe-raw.prg tools/pack.js src/unpack.s src/decrunch.inc
	node tools/pack.js $< $@ 080d 0334

# --- the tape version: one language, one program ---
# The picture and the language come first, so the game itself has neither (TAPE). Another language: make tape LANGUAGE=de
LANGUAGE ?= hu
build/tape.prg: src/tape.s src/tape.inc cfg/tape.cfg
	ca65 -I src -o build/tape.o src/tape.s
	ld65 -C cfg/tape.cfg -o $@ build/tape.o
build/tape2-%.prg: src/tape2.s src/tape.inc src/decrunch.inc cfg/tape2.cfg build/gfx.inc build/title.bin tools/tapename.js
	node tools/tapename.js $*
	ca65 -I src -I build --bin-include-dir build -o build/tape2.o src/tape2.s
	ld65 -C cfg/tape2.cfg -o $@ build/tape2.o
build/game-tape-raw.prg: build/gfx.inc $(GAME) build/title.bin build/pictures.o $(MUSIC) cfg/game.cfg
	ca65 -g -D TAPE -I src -I src/game -I build --bin-include-dir build -o build/game-tape.o src/game/game.s
	ld65 -C cfg/game.cfg -o $@ -m build/game-tape.map -Ln build/game-tape.lbl build/game-tape.o build/pictures.o $(MUSIC)
build/game-tape.prg: build/game-tape-raw.prg tools/pack.js src/unpack.s src/decrunch.inc
	node tools/pack.js $< $@ 080d
build/zsirsarkany.tap: build/tape.prg build/tape2-hu.prg build/game-tape.prg tools/tap.js
	node tools/tap.js build/tape.prg build/tape2-hu.prg build/game-tape.prg $@
tape: build/tape.prg build/tape2-$(LANGUAGE).prg build/game-tape.prg
	node tools/tap.js $^ build/zsirsarkany-$(LANGUAGE).tap

# --- the music ---
src/music/data.s: $(SONG) tools/song2sid.js
	node tools/song2sid.js > $@
build/%.o: src/music/%.s src/config.inc
	ca65 -g -I src -o $@ $<
build/%.o: src/%.s src/config.inc
	ca65 -g -I src -o $@ $<
build/zsirsarkany.sid: $(MUSIC) build/sidheader.o cfg/sid.cfg
	ld65 -C cfg/sid.cfg -o $@ -Ln build/sid.lbl $(MUSIC) build/sidheader.o
build/zene.prg: $(MUSIC) build/main.o cfg/c64.cfg
	ld65 -C cfg/c64.cfg -o $@ -m build/prg.map -Ln build/prg.lbl build/main.o $(MUSIC)

build/mentes.prg: tools/mentes.js build/gfx.inc
	node tools/mentes.js $@
build/zsirsarkany.d64: build/loader.prg build/menu.prg build/game.prg build/zene.prg build/mentes.prg
	c1541 -format "zsirsarkany,26" d64 $@ -write build/loader.prg "zsirsarkany" -write build/menu.prg "menu" $(foreach n,1 2 3 4 5 6,-write build/flag-$(n).prg "flag.$(n)") -write build/mentes.prg "mentes" -write build/game.prg "game" $(foreach l,$(LANGS),-write build/lang-$(l).prg "lang.$(lastword $(subst -, ,$(l)))") -write build/zene.prg "zene"
test: all
	python3 tools/verify.py
run: all
	x64sc -sidenginemodel 256 -autostart build/zsirsarkany.d64
clean:
	rm -rf build/* src/music/data.s
# The same program with undocumented instructions (tools/undoc.js) in build/undoc/build; the sources stay as they are
undoc:
	rm -rf build/undoc
	node tools/undoc.js src build/undoc/src
	cp -r Makefile cfg gfx tools build/undoc/
	mkdir -p build/undoc/build
	$(MAKE) -C build/undoc all
# The version that loads the opening picture and the black hole while it runs, in build/background/build
background:
	rm -rf build/background
	mkdir -p build/background/build
	cp -r Makefile cfg gfx tools src build/background/
	$(MAKE) -C build/background background-disk DEFS="-D BACKGROUND"
build/drivecode.o: src/drivecode.s src/drive1541.s
	ca65 $(DEFS) -g -I src -o $@ src/drivecode.s
build/game-bg-raw.prg: build/game.o build/pictures.o build/drivecode.o $(MUSIC) cfg/game-bg.cfg
	ld65 -C cfg/game-bg.cfg -o $@ -m build/game.map -Ln build/game.lbl build/game.o build/pictures.o build/drivecode.o $(MUSIC)
build/game-bg.prg: build/game-bg-raw.prg tools/pack.js src/unpack.s src/decrunch.inc
	node tools/pack.js $< $@ 080d
background-disk: build/loader.prg build/menu.prg build/game-bg.prg build/zene.prg build/mentes.prg
	printf '\000\340' | cat - build/title.bin > build/logo.prg
	printf '\000\340' | cat - build/hole.bin > build/hole.prg
	c1541 -format "zsirsarkany,26" d64 build/zsirsarkany.d64 -write build/loader.prg "zsirsarkany" -write build/menu.prg "menu" $(foreach n,1 2 3 4 5 6,-write build/flag-$(n).prg "flag.$(n)") -write build/mentes.prg "mentes" -write build/game-bg.prg "game" -write build/logo.prg "logo" -write build/hole.prg "hole" $(foreach l,$(LANGS),-write build/lang-$(l).prg "lang.$(lastword $(subst -, ,$(l)))") -write build/zene.prg "zene"
.PHONY: background background-disk tape undoc all test run clean
