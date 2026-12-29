# make            build everything: the game, the music program, the .sid and the .d64
# make test       play the music on an emulated 6581 and measure everything
# make run        start the game in VICE (needs the C64 ROMs)
MUSIC = build/player.o build/instruments.o build/data.o
GAME  = $(wildcard src/game/*.s src/game/*.inc) src/config.inc src/decrunch.inc build/song.inc
SONG  = tools/song.js $(wildcard tools/song/*.js) src/config.inc
$(shell mkdir -p build)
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
	ca65 -o $@ build/pictures.s
build/show.inc: tools/show.js
	node tools/show.js
build/game.o: build/gfx.inc $(GAME) build/title.bin build/show.inc
	ca65 -g -I src -I src/game -I build --bin-include-dir build -o $@ src/game/game.s
build/game-raw.prg: build/game.o build/pictures.o $(MUSIC) cfg/game.cfg
	ld65 -C cfg/game.cfg -o $@ -m build/game.map -Ln build/game.lbl build/game.o build/pictures.o $(MUSIC)
# packed: loads twice as fast, unpacks itself in a few seconds (entry $080d)
build/game.prg: build/game-raw.prg tools/pack.js src/unpack.s src/decrunch.inc
	node tools/pack.js $< $@ 080d

# --- the loader: choose a language ---
build/loader.prg: tools/core.js src/loader.s src/fastload.s src/drive1541.s cfg/loader.cfg tools/loaderfont.js gfx/font.txt
	node tools/loaderfont.js
	ca65 -g -I src -I build --bin-include-dir build -o build/loader.o src/loader.s
	ld65 -C cfg/loader.cfg -o $@ -m build/loader.map -Ln build/loader.lbl build/loader.o
	node tools/core.js
# the language menu: src/globe.s, loaded by it
build/globe.inc: tools/globe.js tools/tune.js tools/letters.js tools/flags.js tools/lz.js gfx/world.txt gfx/languages.txt gfx/font.txt gfx/ship.txt $(LANGS:%=src/texts/%.txt)
	node tools/globe.js
build/globe-raw.prg: src/globe.s src/langload.s src/unlang.s src/tune.s cfg/globe.cfg build/globe.inc build/loader.prg build/languages.bin
	ca65 -g -I src -I build --bin-include-dir build -o build/globe.o src/globe.s
	ld65 -C cfg/globe.cfg -o $@ -m build/globe.map -Ln build/globe.lbl build/globe.o
build/menu.prg: build/globe-raw.prg tools/pack.js src/unpack.s src/decrunch.inc
	node tools/pack.js $< $@ 080d 0334 c000

# --- the tape version: up to four languages, chosen while it loads, one program ---
# The picture and the languages come first, so the game itself has neither (TAPE). Others: make tape LANGUAGES="es pt"
LANGUAGES ?= hu en de fr
build/tape.prg: src/tape.s src/tape.inc cfg/tape.cfg
	ca65 -I src -o build/tape.o src/tape.s
	ld65 -C cfg/tape.cfg -o $@ build/tape.o
define TAPE2
	node tools/tapename.js $(1)
	ca65 -I src -I build --bin-include-dir build -o build/tape2.o src/tape2.s
	ld65 -C cfg/tape2.cfg -o build/tape2.prg build/tape2.o
endef
build/tape2.prg: src/tape2.s src/tape.inc src/decrunch.inc cfg/tape2.cfg build/gfx.inc build/title.bin tools/tapename.js
	$(call TAPE2,hu en de fr)
build/game-tape-raw.prg: build/gfx.inc $(GAME) build/title.bin build/pictures.o $(MUSIC) cfg/game.cfg tools/tapecfg.js
	node tools/tapecfg.js cfg/game.cfg build/game-tape.cfg
	ca65 -g -D TAPE -I src -I src/game -I build --bin-include-dir build -o build/game-tape.o src/game/game.s
	ld65 -C build/game-tape.cfg -o $@ -m build/game-tape.map -Ln build/game-tape.lbl build/game-tape.o build/pictures.o $(MUSIC)
build/game-tape.prg: build/game-tape-raw.prg tools/pack.js src/unpack.s src/decrunch.inc
	node tools/pack.js $< $@ 080d
build/zsirsarkany.tap: build/tape.prg build/tape2.prg build/game-tape.prg tools/tap.js
	node tools/tap.js build/tape.prg build/tape2.prg build/game-tape.prg $@
tape: build/tape.prg build/game-tape.prg build/gfx.inc build/title.bin
	$(call TAPE2,$(LANGUAGES))
	node tools/tap.js build/tape.prg build/tape2.prg build/game-tape.prg build/zsirsarkany-$(subst $(space),-,$(LANGUAGES)).tap
	rm build/tape2.prg

# --- the cartridge: everything in one .crt for EasyFlash ---
build/languages.bin: tools/langpack.js tools/letters.js build/gfx.inc gfx/languages.txt
	node tools/langpack.js
build/globe-cart-raw.prg: src/globe.s src/tune.s src/cart.inc cfg/globe.cfg build/globe.inc build/languages.bin
	ca65 -g -D CART -I src -I build --bin-include-dir build -o build/globe-cart.o src/globe.s
	ld65 -C cfg/globe.cfg -o $@ -m build/globe-cart.map -Ln build/globe-cart.lbl build/globe-cart.o
build/game-cart-raw.prg: build/languages.bin build/show.inc $(GAME) src/cart.inc src/unlang.s build/pictures.o $(MUSIC) cfg/game.cfg tools/cartcfg.js
	node tools/cartcfg.js cfg/game.cfg build/game-cart.cfg
	ca65 -g -D TAPE -D CART -I src -I src/game -I build --bin-include-dir build -o build/game-cart.o src/game/game.s
	ld65 -C build/game-cart.cfg -o $@ -m build/game-cart.map -Ln build/game-cart.lbl build/game-cart.o build/pictures.o $(MUSIC)
build/zsirsarkany.crt: build/game-cart-raw.prg build/globe-cart-raw.prg src/cart.s src/eapi.s cfg/cart.cfg tools/cart.js $(wildcard gfx/title/*.bin)
	node tools/cart.js
cart: build/zsirsarkany.crt

# --- the music ---
src/music/data.s: $(SONG) tools/song2sid.js
	node tools/song2sid.js > $@
build/%.o: src/music/%.s src/config.inc build/song.inc
	ca65 -g -I src -I build -o $@ $<
build/%.o: src/%.s src/config.inc build/song.inc
	ca65 -g -I src -I build -o $@ $<
build/zsirsarkany.sid: $(MUSIC) build/sidheader.o cfg/sid.cfg
	ld65 -C cfg/sid.cfg -o $@ -Ln build/sid.lbl $(MUSIC) build/sidheader.o
build/zene.prg: $(MUSIC) build/main.o cfg/c64.cfg
	ld65 -C cfg/c64.cfg -o $@ -m build/prg.map -Ln build/prg.lbl build/main.o $(MUSIC)

build/mentes.prg: tools/mentes.js build/gfx.inc
	node tools/mentes.js $@
# the two big pictures that share one place in memory: "logo" and "hole", loaded by src/game/disk.s; "top1" (there, too) and
# "top2" are the show of the high scores (src/game/show.s)
build/logo.prg: build/title.bin
	printf '\000\340' | cat - build/title.bin > $@
build/hole.prg: build/game-raw.prg
	printf '\000\340' | cat - build/hole.bin > $@
build/top1.prg: build/game-raw.prg
	printf '\000\340' | cat - build/show1.bin > $@
build/top2.prg: build/game-raw.prg
	printf '\000\117' | cat - build/show2.bin > $@
build/zsirsarkany.d64: build/top1.prg build/top2.prg build/loader.prg build/menu.prg build/game.prg build/logo.prg build/hole.prg build/zene.prg build/mentes.prg build/languages.bin tools/d64.js
	c1541 -format "zsirsarkany,26" d64 $@ -write build/loader.prg "zsirsarkany"
# (what is loaded after the choice lies on one side, in the order in which it is needed)
	node tools/d64.js $@ languages build/languages.prg 1
	node tools/d64.js $@ game build/game.prg 8 10
	c1541 -attach $@ -write build/menu.prg "menu" $(foreach n,1 2 3 4 5 6,-write build/flag-$(n).prg "flag.$(n)") -write build/mentes.prg "mentes" -write build/logo.prg "logo" -write build/hole.prg "hole" -write build/top1.prg "top1" -write build/top2.prg "top2" -write build/zene.prg "zene"
# --- three high score tables as programs of their own (endings/best) ---
BEST = $(wildcard endings/best/*.s) endings/best/best.cfg build/best/tables.inc src/game/stars.s src/game/settings.inc src/config.inc build/chars.bin build/song.inc
BEST_B1  = -D FIRE=0 -D BOUNCE=1 -D SCATTER=1 -D VICTORY=0
BEST_B3  = -D FIRE=1 -D BOUNCE=0 -D SCATTER=0 -D VICTORY=1
BEST_MIX = -D FIRE=1 -D BOUNCE=1 -D SCATTER=0 -D VICTORY=1
best: best-b1 best-b3 best-mix
best-b1: build/best-b1.d64
best-b3: build/best-b3.d64
best-mix: build/best-mix.d64
build/chars.bin: build/gfx.inc ;
build/best/tables.inc: endings/best/gfx.js tools/letters.js gfx/font.txt build/gfx.inc
	node endings/best/gfx.js
build/best/b1.o:  $(BEST)
	ca65 -g $(BEST_B1) -I src -I build --bin-include-dir build -o $@ endings/best/best.s
build/best/b3.o:  $(BEST)
	ca65 -g $(BEST_B3) -I src -I build --bin-include-dir build -o $@ endings/best/best.s
build/best/mix.o: $(BEST)
	ca65 -g $(BEST_MIX) -I src -I build --bin-include-dir build -o $@ endings/best/best.s
build/best/%-raw.prg: build/best/%.o $(MUSIC) endings/best/best.cfg
	ld65 -C endings/best/best.cfg -o $@ -m build/best/$*.map -Ln build/best/$*.lbl $< $(MUSIC)
build/best-%.prg: build/best/%-raw.prg tools/pack.js src/unpack.s src/decrunch.inc
	node tools/pack.js $< $@ 080d
	cp build/best/$*.lbl build/best-$*.lbl
build/best-%.d64: build/best-%.prg
	c1541 -format "best $*,26" d64 $@ -write $< "best $*"
.PRECIOUS: build/best/%-raw.prg build/best-%.prg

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
.PHONY: best best-b1 best-b3 best-mix cart tape undoc all test run clean
