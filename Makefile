# make            build everything: the game, the music program, the .sid and the .d64
# make test       play the music on an emulated 6581 and measure everything
# make run        start the game in VICE (needs the C64 ROMs)
MUSIC = build/player.o build/instruments.o build/data.o
GAME  = $(wildcard src/game/*.s src/game/*.inc) src/config.inc build/gfx.inc build/song.inc
SONG  = tools/song.js $(wildcard tools/song/*.js)
all: build/zsirsarkany.prg build/zene.prg build/zsirsarkany.sid build/zsirsarkany.d64

# --- the game ---
build/song.inc: $(SONG) tools/song2sid.js
	node tools/song2sid.js --inc $@
build/gfx.inc: tools/gfx.js tools/png.js $(wildcard gfx/sheets/*.png) $(SONG) src/texts.txt $(wildcard gfx/*.txt)
	node tools/gfx.js
build/pictures.s: build/gfx.inc
build/pictures.o: build/pictures.s
	ca65 -o $@ $<
build/game.o: $(GAME)
	ca65 -g -I src -I src/game -I build --bin-include-dir build -o $@ src/game/game.s
build/game-raw.prg: build/game.o build/pictures.o $(MUSIC) cfg/game.cfg
	ld65 -C cfg/game.cfg -o $@ -m build/game.map -Ln build/game.lbl build/game.o build/pictures.o $(MUSIC)
# packed: loads three times faster, unpacks itself in a few seconds (entry $080d)
build/zsirsarkany.prg: build/game-raw.prg tools/pack.js src/unpack.s
	node tools/pack.js $< $@ 080d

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

build/zsirsarkany.d64: build/zsirsarkany.prg build/zene.prg
	c1541 -format "zsirsarkany,26" d64 $@ -write build/zsirsarkany.prg "zsirsarkany" -write build/zene.prg "zene"
test: all
	python3 tools/verify.py
run: all
	x64sc -sidenginemodel 256 -autostart build/zsirsarkany.d64
clean:
	rm -f build/* src/music/data.s
.PHONY: all test run clean
