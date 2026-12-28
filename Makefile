# make            build everything: the game, the music program, the .sid and the .d64
# make test       play the music on an emulated 6581 and measure everything
# make run        start the game in VICE (needs the C64 ROMs)
MUSIC = build/player.o build/instruments.o build/data.o
GAME  = $(wildcard src/game/*.s src/game/*.inc) src/config.inc src/decrunch.inc build/song.inc
SONG  = tools/song.js $(wildcard tools/song/*.js) src/config.inc
all: build/game-raw.prg build/zene.prg build/zsirsarkany.sid build/zsirsarkany.d64 build/zsirsarkany.tap

# --- the game; the first language is built in, all of them become small files on the disk ---
LANGS = hu en de fr es it
empty :=
space := $(empty) $(empty)
comma := ,
build/song.inc: $(SONG) tools/song2sid.js
	node tools/song2sid.js --inc $@
build/title.bin: tools/titlepic.js tools/pack.js $(wildcard gfx/title/*.bin)
	node tools/titlepic.js
build/gfx.inc: $(LANGS:%=src/texts/%.txt) tools/gfx.js tools/lz.js tools/png.js $(wildcard gfx/sheets/*.png) $(SONG) $(wildcard gfx/*.txt)
	node tools/gfx.js $(subst $(space),$(comma),$(LANGS))
build/pictures.o: build/gfx.inc
	ca65 -o $@ build/pictures.s
build/game.o: build/gfx.inc $(GAME) build/title.bin
	ca65 -g -I src -I src/game -I build --bin-include-dir build -o $@ src/game/game.s
build/game-raw.prg: build/game.o build/pictures.o $(MUSIC) cfg/game.cfg
	ld65 -C cfg/game.cfg -o $@ -m build/game.map -Ln build/game.lbl build/game.o build/pictures.o $(MUSIC)
# packed: loads twice as fast, unpacks itself in a few seconds (entry $080d)
build/game.prg: build/game-raw.prg tools/pack.js src/unpack.s src/decrunch.inc
	node tools/pack.js $< $@ 080d

# --- the loader: choose a language ---
build/loader.prg: src/loader.s src/fastload.s src/drive1541.s cfg/loader.cfg tools/loaderfont.js gfx/font.txt
	node tools/loaderfont.js
	ca65 -g -I src -I build --bin-include-dir build -o build/loader.o src/loader.s
	ld65 -C cfg/loader.cfg -o $@ -m build/loader.map -Ln build/loader.lbl build/loader.o

# --- the tape version: one language, one program ---
build/tape.prg: src/tape.s build/loader.prg cfg/tape.cfg
	ca65 -I build --bin-include-dir build -o build/tape.o src/tape.s
	ld65 -C cfg/tape.cfg -o $@ build/tape.o
build/zsirsarkany.tap: build/tape.prg build/game.prg tools/tap.js
	node tools/tap.js build/tape.prg build/game.prg $@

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

build/mentes.prg: tools/mentes.js
	node tools/mentes.js $@
build/zsirsarkany.d64: build/loader.prg build/game.prg build/zene.prg build/mentes.prg
	c1541 -format "zsirsarkany,26" d64 $@ -write build/loader.prg "zsirsarkany" $(foreach l,$(LANGS),-write build/lang-$(l).prg "lang.$(l)") -write build/mentes.prg "mentes" -write build/game.prg "game" -write build/zene.prg "zene"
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
.PHONY: undoc all test run clean
