# make            build everything: the game, the music program, the .sid and the .d64
# make test       play the music on an emulated 6581 and measure everything
# make run        start the game in VICE (needs the C64 ROMs)
MUSIC = build/player.o build/instruments.o build/data.o
# The game's own player: without the laser, with the way to the sounds of the weapons. Films keep it byte by byte (tools/film.js), so they are linked with it, too.
# The engine of those sounds and their table are only in the game; which sounds: tools/sounds/valasztas.json
GAME_MUSIC = build/player-game.o build/instruments-game.o build/data.o build/lasers.o
# The films have the same player at the same place, but the music as loud as it was composed: five tables and one byte are different.
# These come with each film's file, the game brings its own back (tools/film.js, src/film/kernel.s)
FILM_MUSIC = build/player-film.o build/instruments-film.o build/data.o build/lasers.o
GAME  = $(wildcard src/game/*.s src/game/*.inc) src/film/film.inc src/config.inc src/decrunch.inc build/song.inc build/gamesounds.inc src/music/weapon-vars.inc src/music/weapon-out.inc
# the films that go onto the disk and the cartridge (here, because the rules below look at it at once: otherwise the cartridge would keep old films)
FILMS ?= 1 2 3 4
SONG  = tools/song.js $(wildcard tools/song/*.js) src/config.inc
$(shell mkdir -p build)
.DELETE_ON_ERROR:
all: build/game-raw.prg build/zene.prg build/zsirsarkany.sid build/zsirsarkany.d64 build/zsirsarkany-2.d64 build/zsirsarkany-web.d64 build/zsirsarkany.tap

# --- the game; the first language is built in, all of them become small files on the disk ---
# those that lie on side 1 of the disk, together in one file (src/langload.s): the first ones of LANGS; all others are on side 2, one file of 6 to 9 blocks each
ON_SIDE_1 = hu en de fr
# the short list of the cartridge (F3, F5, F6); tools/langpack.js knows their flags
QUICK = hu ur en de fr es pl zh ru
# the languages of the tape, one to four, as they are numbered there; every one makes it about three seconds longer. Just for once: make tape TAPE_LANGS="es pt"
TAPE_LANGS ?= hu en
LANGS = hu en de fr es it pt pt-br nl da no sv fi is et lv lt pl cs sk sl hr bs sr ro sq mt ga cy lb ca gl eu ht af sw so zu tr az uz id ms tl mi ru uk bg mk el he ar fa ja ko zh vi th be kk mn ka hy ur hi mr bn zh-tw am ha yo qu
empty :=
space := $(empty) $(empty)
comma := ,
build/song.inc: $(SONG) tools/song2sid.js
	node tools/song2sid.js --inc $@
build/title.bin: tools/titlepic.js tools/pack.js $(wildcard gfx/title/*.bin)
	node tools/titlepic.js
build/gfx.inc: $(LANGS:%=src/texts/%.txt) tools/gfx.js tools/flame.js $(wildcard gfx/medium/* gfx/hard/*) tools/letters.js tools/lz.js tools/png.js $(wildcard gfx/sheets/*.png) $(SONG) $(wildcard gfx/*.txt)
	node tools/gfx.js $(subst $(space),$(comma),$(LANGS))
build/pictures.o: build/gfx.inc
	ca65 -o $@ build/pictures.s
build/show.inc: tools/show.js
	node tools/show.js
build/game.o: build/gfx.inc $(GAME) build/title.bin build/show.inc src/start.inc
	ca65 -g -I src -I src/game -I build --bin-include-dir build -o $@ src/game/game.s
build/game-raw.prg: build/game.o build/pictures.o $(GAME_MUSIC) build/weapons.o cfg/game.cfg
	ld65 -C cfg/game.cfg -o $@ -m build/game.map -Ln build/game.lbl build/game.o build/pictures.o $(GAME_MUSIC) build/weapons.o
# packed: loads faster, unpacks itself in under 4 seconds (entry $080d)
build/game.prg: build/game-raw.prg build/logo.prg tools/pack.js src/unpack.s src/introdef.inc
	node tools/pack.js $< $@ 080d e200 1 build/logo.prg intro

# --- the introduction, which is on the screen while the game is loading ---
INTRO_TEXTS = $(wildcard src/texts/intro-*.txt)
build/intro.inc: src/game/title.s tools/intro.js tools/letters.js tools/pack.js build/gfx.inc build/mentes.prg $(INTRO_TEXTS) $(wildcard gfx/sheets/*.png) gfx/ship.txt gfx/small.txt gfx/keycaps.txt
	node tools/intro.js
build/langcore.inc: build/globe-raw.prg tools/core.js
	node tools/core.js side
build/intro.prg: build/langfile.inc build/tune-fix.inc src/intro.s src/remember.s src/ready.inc src/introdef.inc src/decrunch.inc build/intro.inc build/loader.prg build/langcore.inc build/mentes.prg cfg/intro.cfg
	ca65 -g -I src -I build --bin-include-dir build -o build/intro.o src/intro.s
	ld65 -C cfg/intro.cfg -o $@ -m build/intro.map -Ln build/intro.lbl build/intro.o

# --- the loader: choose a language ---
build/loader.prg: tools/core.js src/loader.s src/fastload.s src/filetype.inc src/introdef.inc src/drive1541.s cfg/loader.cfg tools/loaderfont.js gfx/font.txt
	node tools/loaderfont.js
	ca65 -g -I src -I build --bin-include-dir build -o build/loader.o src/loader.s
	ld65 -C cfg/loader.cfg -o $@ -m build/loader.map -Ln build/loader.lbl build/loader.o
	node tools/core.js
# the language menu: src/globe.s, loaded by it
build/globe.inc: tools/globe.js tools/flame.js tools/tune.js tools/letters.js tools/flags.js tools/lz.js gfx/world.txt gfx/languages.txt gfx/font.txt gfx/medium/ship.txt $(LANGS:%=src/texts/%.txt)
	node tools/globe.js
build/globe-raw.prg: src/globe.s src/start.inc src/langload.s src/langtake.inc src/langplace.inc src/ready.inc src/filetype.inc src/unlang.s src/tune.s cfg/globe.cfg build/globe.inc build/loader.prg build/langfile.inc
	ca65 -g -I src -I build --bin-include-dir build -o build/globe.o src/globe.s
	ld65 -C cfg/globe.cfg -o $@ -m build/globe.map -Ln build/globe.lbl build/globe.o
# ... and its tune for the introduction
build/tune-fix.inc: build/globe-raw.prg tools/tunefix.js
	node tools/tunefix.js
build/menu.prg: build/globe-raw.prg tools/pack.js src/unpack.s
	node tools/pack.js $< $@ 080d c000

# --- the tape version: one program, its languages (TAPE_LANGS) are chosen while the opening picture stands there ---
build/tape.prg: src/tape.s src/tape.inc cfg/tape.cfg
	ca65 -I src -o build/tape.o src/tape.s
	ld65 -C cfg/tape.cfg -o $@ build/tape.o
define TAPE2
	node tools/tapename.js $(1)
	ca65 -I src -I build --bin-include-dir build -o build/tape2.o src/tape2.s
	ld65 -C cfg/tape2.cfg -o build/tape2.prg build/tape2.o
endef
build/tape2.prg: Makefile build/langfile.inc build/intro-tape.prg src/tape2.s src/tape.inc src/decrunch.inc cfg/tape2.cfg build/gfx.inc build/title.bin tools/tapename.js
	$(call TAPE2,$(TAPE_LANGS))
build/game-tape-raw.prg: build/gfx.inc $(GAME) build/title.bin build/pictures.o $(GAME_MUSIC) build/weapons.o cfg/game.cfg tools/tapecfg.js
	node tools/tapecfg.js cfg/game.cfg build/game-tape.cfg
	ca65 -g -D TAPE -I src -I src/game -I build --bin-include-dir build -o build/game-tape.o src/game/game.s
	ld65 -C build/game-tape.cfg -o $@ -m build/game-tape.map -Ln build/game-tape.lbl build/game-tape.o build/pictures.o $(GAME_MUSIC) build/weapons.o
build/game-tape.prg: build/game-tape-raw.prg tools/pack.js src/unpack.s
	node tools/pack.js $< $@ 080d e500 1 '' intro
build/intro-tape.prg: build/langfile.inc src/intro.s src/langtake.inc src/langplace.inc src/introdef.inc src/decrunch.inc build/intro.inc cfg/intro-tape.cfg
	ca65 -g -D TAPE -I src -I build --bin-include-dir build -o build/intro-tape.o src/intro.s
	ld65 -C cfg/intro-tape.cfg -o $@ -m build/intro-tape.map -Ln build/intro-tape.lbl build/intro-tape.o
build/zsirsarkany.tap: build/tape.prg build/tape2.prg build/game-tape.prg tools/tap.js
	node tools/tap.js build/tape.prg build/tape2.prg build/game-tape.prg $@
tape: build/intro-tape.prg build/langfile.inc build/tape.prg build/game-tape.prg build/gfx.inc build/title.bin
	$(call TAPE2,$(TAPE_LANGS))
	node tools/tap.js build/tape.prg build/tape2.prg build/game-tape.prg build/zsirsarkany-$(subst $(space),-,$(TAPE_LANGS)).tap
	rm build/tape2.prg

# --- the cartridge: everything in one .crt for EasyFlash ---
build/languages.bin: tools/langpack.js tools/letters.js build/gfx.inc gfx/languages.txt
	node tools/langpack.js
build/globe-cart-raw.prg: src/globe.s src/tune.s src/cart.inc cfg/globe.cfg build/globe.inc build/languages.bin
	ca65 -g -D CART -I src -I build --bin-include-dir build -o build/globe-cart.o src/globe.s
	ld65 -C cfg/globe.cfg -o $@ -m build/globe-cart.map -Ln build/globe-cart.lbl build/globe-cart.o
build/game-cart-raw.prg: build/languages.bin build/show.inc $(GAME) src/cart.inc src/unlang.s build/pictures.o $(GAME_MUSIC) build/weapons.o cfg/game.cfg tools/cartcfg.js
	node tools/cartcfg.js cfg/game.cfg build/game-cart.cfg
	ca65 -g $(FILM_KEYS) -D TAPE -D CART -I src -I src/game -I build --bin-include-dir build -o build/game-cart.o src/game/game.s
	ld65 -C build/game-cart.cfg -o $@ -m build/game-cart.map -Ln build/game-cart.lbl build/game-cart.o build/pictures.o $(GAME_MUSIC) build/weapons.o
build/intro-cart.prg: build/langfile.inc build/tune-fix.inc src/intro.s src/langtake.inc src/langplace.inc src/introdef.inc src/decrunch.inc src/cart.inc build/intro.inc cfg/intro.cfg
	ca65 -g -D CART -I src -I build --bin-include-dir build -o build/intro-cart.o src/intro.s
	ld65 -C cfg/intro.cfg -o $@ -m build/intro-cart.map -Ln build/intro-cart.lbl build/intro-cart.o
build/zsirsarkany.crt: build/langfile.inc build/intro-cart.prg build/film-cart.prg $(FILMS:%=build/end%.prg) build/game-cart-raw.prg build/globe-cart-raw.prg src/cart.s src/eapi.s cfg/cart.cfg tools/cart.js $(wildcard gfx/title/*.bin)
	node tools/cart.js $(subst $(space),$(comma),$(FILMS))
cart: build/zsirsarkany.crt
# for looking at the films: a cartridge of its own, build/zsirsarkany-films.crt, in whose menu F1, F3, F5 show the three films. The usual one stays as it is
filmkeys: cart
	cp build/zsirsarkany.crt build/usual.crt
	touch src/game/cart.s
	$(MAKE) cart FILM_KEYS='-D FILM_KEYS'
	mv build/zsirsarkany.crt build/zsirsarkany-films.crt
	touch src/game/cart.s
	$(MAKE) cart
	cmp build/zsirsarkany.crt build/usual.crt && rm build/usual.crt
.PHONY: filmkeys

# --- the music ---
src/music/data.s: $(SONG) tools/song2sid.js
	node tools/song2sid.js > $@
build/gamesounds.inc build/gameinstruments.inc build/gamesoundtab.inc: tools/sounds/valasztas.json tools/sounds/choose.py tools/sounds/table.py tools/sounds/levels.py src/music/instruments.s
	python3 tools/sounds/choose.py
WITH_WEAPONS = src/config.inc build/song.inc build/gamesounds.inc build/gameinstruments.inc src/music/weapon-vars.inc src/music/weapon-out.inc
build/player-game.o build/instruments-game.o: build/%-game.o: src/music/%.s $(WITH_WEAPONS)
	ca65 -g -D WEAPON_SOUNDS -D WS_GAME -I src -I build -o $@ $<
build/player-film.o build/instruments-film.o: build/%-film.o: src/music/%.s $(WITH_WEAPONS)
	ca65 -g -D WEAPON_SOUNDS -D WS_GAME -D WS_FILM -I src -I build -o $@ $<
build/film-music.prg: $(FILM_MUSIC) endings/a3/cfg/player.cfg
	ld65 -C endings/a3/cfg/player.cfg -o $@ $(FILM_MUSIC)
build/weapons.o: src/music/weapon-sounds-game.s build/gamesoundtab.inc $(WITH_WEAPONS)
	ca65 -g -I src -I build -o $@ $<
build/%.o: src/music/%.s src/config.inc build/song.inc
	ca65 -g -I src -I build -o $@ $<
build/%.o: src/%.s src/config.inc build/song.inc
	ca65 -g -I src -I build -o $@ $<
# for the measurements (make test): the player alone
build/player.sid: $(MUSIC) build/measure.o cfg/player.cfg
	ld65 -C cfg/player.cfg -o $@ -Ln build/sid.lbl $(MUSIC) build/measure.o
# all tunes as the game plays them, for the .sid files and the music program
build/tour.o: src/music/tour.s src/tune.s src/game/faster.s src/config.inc build/song.inc build/globe.inc
	ca65 -g -I src -I build -o $@ $<
# the .sid files to listen to: this one has all tunes; "make sid": one file for each tune as well, their lengths, a text, a .zip, all in
# build/sid-release (tools/sidrelease.py; with MP3s: make sid MP3=mp3)
build/zsirsarkany.sid: $(MUSIC) build/tour.o src/music/sidheader.s cfg/sid.cfg
	ca65 -g -I src -I build -o build/sidheader.o src/music/sidheader.s
	ld65 -C cfg/sid.cfg -o $@ -Ln build/zsirsarkany.lbl build/sidheader.o $(MUSIC) build/tour.o
sid: build/zsirsarkany.sid build/zene.d64
	python3 tools/sidrelease.py $(MP3)
	cp build/zene.d64 build/sid-release/
.PHONY: sid
# the music program: src/main.s; one PRG that unpacks itself. On its own disk: make build/zene.d64
build/musicprog.inc: tools/musicprog.js tools/letters.js tools/lz.js $(SONG) build/gfx.inc build/globe.inc src/texts/hu.txt src/texts/en.txt $(addprefix src/game/,weapons.s title.s level.s vars.s faster.s)
	node tools/musicprog.js
build/main.o: src/main.s src/game/sounds.s src/game/stars.s src/game/settings.inc src/config.inc build/song.inc build/musicprog.inc
	ca65 -g -I src -I build --bin-include-dir build -o $@ $<
build/zene-raw.prg: $(MUSIC) build/tour.o build/main.o cfg/c64.cfg
	ld65 -C cfg/c64.cfg -o $@ -m build/zene.map -Ln build/zene.lbl build/main.o $(MUSIC) build/tour.o
build/zene.prg: build/zene-raw.prg tools/pack.js src/unpack.s
	node tools/pack.js $< $@ 080d
build/zene.d64: build/zene.prg
	c1541 -format "zsirsarkany music,26" d64 $@ -write $< "music"

build/mentes.prg: tools/mentes.js build/gfx.inc
	node tools/mentes.js $@
# the two big pictures that share one place in memory: "logo" and "hole", loaded by src/game/disk.s; "top1" (there, too) and
# "top2" are the show of the high scores (src/game/show.s)
build/logo.prg: build/title.bin
	printf '\000\340' | cat - build/title.bin > $@
build/hole.prg: build/game-raw.prg
	printf '\000\340' | cat - build/hole.bin > $@
build/zone.prg: build/game-raw.prg
	printf '\000\340' | cat - build/zone.bin > $@
build/vort.prg: build/game-raw.prg tools/vortex.js
	node tools/vortex.js $@
build/top1.prg: build/game-raw.prg
	printf '\000\340' | cat - build/show1.bin > $@
build/top2.prg: build/game-raw.prg
	printf '\000\117' | cat - build/show2.bin > $@
# --- the films between the laps (docs/BEFEJEZES.md): their loader, then each film's program as one file for it. Those that are there
# go onto the disk as FILM-1 ... (build/end1.prg ...); 1 = A3, 2 = A1, 3 = the arrival, which asks for 4 = A2, which asks for the farewell; that lies in 3, too.
# Their texts come with the language (tools/langfile.js) ---
build/film-game.inc: build/game.prg build/film-music.prg tools/film.js
	node tools/film.js --game game
build/film-game-cart.inc: build/game-cart-raw.prg build/film-music.prg tools/film.js
	node tools/film.js --game game-cart
build/film-cart.prg: build/langfile.inc src/film/kernel.s src/film/film.inc src/decrunch.inc cfg/film.cfg build/film-game-cart.inc build/song.inc src/cart.inc
	ca65 -g -D CART -I src/film -I src -I build --bin-include-dir build -o build/film-cart.o src/film/kernel.s
	ld65 -C cfg/film.cfg -o $@ -m build/film-cart.map -Ln build/film-cart.lbl build/film-cart.o
build/film.prg: build/langfile.inc src/film/kernel.s src/film/film.inc src/decrunch.inc cfg/film.cfg build/film-game.inc build/song.inc
	ca65 -g -I src/film -I src -I build --bin-include-dir build -o build/film.o src/film/kernel.s
	ld65 -C cfg/film.cfg -o $@ -m build/film.map -Ln build/film.lbl build/film.o
build/end1.prg: build/end-a3-raw.prg tools/film.js tools/pack.js build/film-game.inc $(wildcard endings/a3/texts/*.txt)
	node tools/film.js $@ $< music text=4000,endings/a3/texts
build/end2.prg: build/film-a1-raw.prg tools/film.js tools/pack.js build/film-game.inc $(wildcard endings/a1/texts/*.txt)
	node tools/film.js $@ $< music text=3d00,endings/a1/texts
build/film-last-raw.prg: endings/common/join.py build/film-arrive-raw.prg build/film-bye-raw.prg
	python3 endings/common/join.py $@ build/film-arrive-raw.prg build/film-arrive-raw.lbl build/film-bye-raw.prg build/film-bye-raw.lbl
build/end3.prg: build/film-last-raw.prg tools/film.js tools/pack.js build/film-game.inc $(wildcard endings/bye/texts/*.txt)
	node tools/film.js $@ $< music text=3d00,endings/bye/texts
build/end4.prg: build/film-a2-raw.prg tools/film.js tools/pack.js build/film-game.inc $(wildcard endings/a2/texts/*.txt)
	node tools/film.js $@ $< music text=5900,endings/a2/texts
# (their first tracks on side 1. FILM-3 and FILM-2 leave a little of their last tracks to others)
FILM_TRACKS = 1 27 24 31
FILM_FILES = build/film.prg $(FILMS:%=build/end%.prg)
# --- the disk, two sides. Side 1 has everything but the languages: the first four lie on it ready to use, and there is a place for the last other
# one that was chosen. Side 2: all the others, one file each, and the program that only plays the music. zsirsarkany-web.d64 holds both sides,
# for the browser version. The first two files of side 1 and the music are programs that BASIC can start; all others are SEQ (src/filetype.inc).
# The names: a hyphen where there are several of a kind ---
build/side.inc: tools/side.js tools/png.js tools/letters.js gfx/font.txt
	node tools/side.js
build/side.prg: build/langfile.inc src/side.s src/ready.inc src/introdef.inc src/filetype.inc build/side.inc build/langcore.inc cfg/side.cfg
	ca65 -g -I src -I build -o build/side.o src/side.s
	ld65 -C cfg/side.cfg -o $@ -m build/side.map -Ln build/side.lbl build/side.o
# "FAST START": the game with the language of the last time, without the language menu
build/start.prg: src/start.s src/start.inc cfg/start.cfg
	ca65 -I src -o build/start.o src/start.s
	ld65 -C cfg/start.cfg -o $@ build/start.o
# one file for each language, with the texts of the game, of the introduction and of the films, and the first four together (tools/langfile.js)
build/intro-texts.json: build/intro.inc ;
build/langfile.inc: tools/langfile.js tools/filmtext.js tools/pack.js build/intro.inc build/languages.bin $(wildcard endings/*/texts/*.txt)
	node tools/langfile.js
DISK_FILES = $(FILM_FILES) build/start.prg build/intro.prg build/side.prg build/langfile.inc build/top1.prg build/top2.prg build/loader.prg build/menu.prg build/game.prg build/logo.prg build/hole.prg build/zone.prg build/vort.prg build/mentes.prg tools/zoneat.js tools/d64.js tools/diskid.js src/filetype.inc
CONTINENTS = n.america s.america europe africa asia oceania
FLAGS_ORDER = 3 4 2 5 1 6
SIDE_2 = $(filter-out $(ON_SIDE_1),$(LANGS))
D64 = node tools/d64.js $@
# (what is loaded after the choice lies close together, in the order in which it is needed; "logo" is the end of "game"; the languages begin beside
# the directory, where the head is when they are chosen. MENU follows the directory, the flags follow MENU, in the order in which the menu loads them:
# so the head need not run to and fro while the globe turns. The directory shows first what can be started, then the rest in the order of its use)
ORDER = "zsirsarkany" "fast start" "menu" $(CONTINENTS:%="flags-%") "languages" "language-last" "disk side" "intro" "game" "logo" "black hole" "red zone" "stage-5" \
  "high scores-1" "high scores-2" "film loader" "film-1" "film-2" "film-3" "film-4" "saved"
build/zsirsarkany.d64: $(DISK_FILES)
	c1541 -format "zsirsarkany,$$(node tools/diskid.js 1)" d64 $@ -write build/loader.prg "zsirsarkany"
	$(D64) "fast start,p" build/start.prg 18
	$(D64) intro build/intro.prg 6 10
	$(D64) game build/game.prg 8 pace
	$(D64) logo build/logo.prg =game
	$(D64) menu build/menu.prg 19
	set -e; for n in $(FLAGS_ORDER); do $(D64) "flags-$$(echo $(CONTINENTS) | cut -d ' ' -f $$n)" build/flag-$$n.prg 21 10 round; done
	set -e; for n in $(FILMS); do $(D64) film-$$n build/end$$n.prg $$(echo $(FILM_TRACKS) | cut -d ' ' -f $$n) pace; done
	$(D64) "film loader" build/film.prg 30 5 round
	$(D64) "high scores-2" build/top2.prg 23 10 round
	$(D64) "disk side" build/side.prg 5 10 round
	$(D64) languages build/languages.prg 18 6
	c1541 -attach $@  -write build/language-last.prg "language-last,s" -write build/mentes.prg "saved,s" -write build/hole.prg "black hole,s" -write build/zone.prg "red zone,s" -write build/vort.prg "stage-5,s" -write build/top1.prg "high scores-1,s"
	node tools/zoneat.js $@
	$(D64) --order $(ORDER)
build/zsirsarkany-2.d64: build/langfile.inc build/zene.prg build/game.prg tools/diskid.js
	c1541 -format "zsirsarkany 2,$$(node tools/diskid.js 2)" d64 $@ -write build/zene.prg "music" $(foreach l,$(SIDE_2),-write build/language-$(l).prg "language-$(l),s")
# both sides in one file, for the browser version
build/zsirsarkany-web.d64: build/zsirsarkany.d64 build/zsirsarkany-2.d64
	cat $^ > $@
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
build/best-%.prg: build/best/%-raw.prg tools/pack.js src/unpack.s
	node tools/pack.js $< $@ 080d
	cp build/best/$*.lbl build/best-$*.lbl
build/best-%.d64: build/best-%.prg
	c1541 -format "best $*,26" d64 $@ -write $< "best $*"
.PRECIOUS: build/best/%-raw.prg build/best-%.prg
# --- a preview of ending A3: make end-a3. Its pictures are ready-made: endings/a3/art/render.sh ---
A3SRC = main letters sound unpack card stage picture
build/a3/data.inc: endings/a3/tools/assets.js endings/a3/texts/hu.txt $(wildcard endings/a3/gfx/*) tools/pack.js tools/letters.js gfx/font.txt
	node endings/a3/tools/assets.js
build/a3/player.s: src/music/player.s
	mkdir -p build/a3
	sed -e 's/^SID = .d400/SID = $$ce00/' -e 's/"..\/config.inc"/"config.inc"/' $< > $@
	grep -q '^SID = .ce00' $@
build/a3/player.o: build/a3/player.s src/config.inc build/gamesounds.inc src/music/weapon-vars.inc src/music/weapon-out.inc
	ca65 -g -D WEAPON_SOUNDS -D WS_GAME -D WS_FILM -I src -I src/music -I build -o $@ $<
# (the film uses the game's own player; this one only says where the addresses of the SID stand in it)
build/a3/sidplaces.inc: build/a3/player.o build/film-music.prg endings/a3/cfg/player.cfg endings/a3/tools/sidplaces.js
	ld65 -C endings/a3/cfg/player.cfg -o build/a3/player-shadow.prg build/a3/player.o build/instruments-film.o build/data.o build/lasers.o
	node endings/a3/tools/sidplaces.js build/film-music.prg build/a3/player-shadow.prg $@
build/a3/%.o: endings/a3/src/%.s endings/a3/src/a3.inc build/a3/sidplaces.inc src/film/film.inc build/a3/data.inc build/song.inc src/decrunch.inc $(wildcard endings/a3/src/*.s)
	ca65 -g -I endings/a3/src -I src/film -I src -I build --bin-include-dir build -o $@ $<
build/end-a3-raw.prg: $(A3SRC:%=build/a3/%.o) $(FILM_MUSIC) endings/a3/cfg/a3.cfg
	ld65 -C endings/a3/cfg/a3.cfg -o $@ -m build/end-a3.map -Ln build/end-a3-raw.lbl $(filter %.o,$^)
build/end-a3.prg: build/end-a3-raw.prg tools/pack.js tools/film.js src/unpack.s src/decrunch.inc endings/a3/texts/hu.txt build/film-game.inc
	node tools/film.js --alone build/end-a3-alone.prg $< build/end-a3-raw.lbl text=4000,endings/a3/texts
	node tools/pack.js build/end-a3-alone.prg $@ 080d
build/end-a3.d64: build/end-a3.prg
	c1541 -format "zsirsarkany a3,a3" d64 $@ -write $< "end-a3"
end-a3: build/end-a3.prg build/end-a3.d64
.PHONY: end-a3
# --- endings to look at, each a program of its own (endings/a1, endings/a2); their pictures and paths are ready made in gen/,
# "make end-pictures" calculates them again (Python 3, numpy, Pillow) ---
END_COMMON = $(wildcard endings/common/*.inc) build/song.inc $(FILM_MUSIC)
# A1 as the game's film (build/film-a1-raw.prg, for tools/film.js) and, with one language and a stub for the loader, to look at it (end-a1)
FILM_A1 = endings/a1/a1.s endings/a1/sky.s $(wildcard endings/a1/gen/*) $(END_COMMON) src/film/film.inc
build/film-a1.o: $(FILM_A1)
	ca65 -g -I src -I build -I endings/common -I endings/a1 --bin-include-dir endings/a1 -o $@ endings/a1/a1.s
build/film-a1-raw.prg: build/film-a1.o endings/a1/a1.cfg
	ld65 -C endings/a1/a1.cfg -o $@ -m build/film-a1.map -Ln build/film-a1-raw.lbl build/film-a1.o $(FILM_MUSIC)
A1_TEXT = hu
build/end-a1-text.bin: endings/common/filmtext.py $(wildcard endings/a1/texts/*.txt)
	python3 endings/common/filmtext.py $@ endings/a1/texts/hu.txt endings/a1/texts/$(A1_TEXT).txt
build/end-a1.o: $(FILM_A1) build/end-a1-text.bin
	ca65 -g -D ALONE=1 -I src -I build -I endings/common -I endings/a1 --bin-include-dir endings/a1 --bin-include-dir build -o $@ endings/a1/a1.s
build/end-a1-raw.prg: build/end-a1.o endings/a1/a1.cfg
	ld65 -C endings/a1/a1.cfg -o $@ -m build/end-a1.map -Ln build/end-a1-raw.lbl build/end-a1.o $(FILM_MUSIC)
# the farewell: A1's second part as a film of its own (END4, behind A2)
FILM_BYE = endings/bye/bye.s $(FILM_A1)
BYE_WITH = -I src -I build -I endings/common -I endings/a1 --bin-include-dir endings/a1 --bin-include-dir build
build/film-bye.o: $(FILM_BYE)
	ca65 -g $(BYE_WITH) -o $@ endings/bye/bye.s
build/film-bye-raw.prg: build/film-bye.o endings/bye/bye.cfg
	ld65 -C endings/bye/bye.cfg -o $@ -m build/film-bye.map -Ln build/film-bye-raw.lbl build/film-bye.o $(FILM_MUSIC)
build/end-bye-text.bin: endings/common/filmtext.py $(wildcard endings/bye/texts/*.txt)
	python3 endings/common/filmtext.py $@ endings/bye/texts/hu.txt endings/bye/texts/$(A1_TEXT).txt
build/end-bye.o: $(FILM_BYE) build/end-bye-text.bin
	ca65 -g -D ALONE=1 $(BYE_WITH) -o $@ endings/bye/bye.s
build/end-bye-raw.prg: build/end-bye.o endings/bye/bye.cfg
	ld65 -C endings/bye/bye.cfg -o $@ -m build/end-bye.map -Ln build/end-bye-raw.lbl build/end-bye.o $(FILM_MUSIC)
# the arrival: the first part of the last film, in front of A2
FILM_ARRIVE = endings/arrive/arrive.s $(wildcard endings/arrive/gen/*) $(FILM_A1)
ARRIVE_WITH = -I src -I build -I endings/common -I endings/a1 -I endings/arrive --bin-include-dir endings/a1 --bin-include-dir endings/arrive
build/film-arrive.o: $(FILM_ARRIVE)
	ca65 -g $(ARRIVE_WITH) -o $@ endings/arrive/arrive.s
build/end-arrive.o: $(FILM_ARRIVE)
	ca65 -g -D ALONE=1 $(ARRIVE_WITH) -o $@ endings/arrive/arrive.s
build/film-arrive-raw.prg build/end-arrive-raw.prg: build/%-arrive-raw.prg: build/%-arrive.o endings/arrive/arrive.cfg
	ld65 -C endings/arrive/arrive.cfg -o $@ -m build/$*-arrive.map -Ln build/$*-arrive-raw.lbl $< $(FILM_MUSIC)
# A2, the campfire, the same way; its pictures: gen/sand, the desert (another campfire, among rocks: endings/a2 in commit ff9be90)
A2_PLACE = sand
# its three awards: 1 = things (rock, heart, tub), 3 = badges
AWARDS = 3
build/awards-$(AWARDS):
	mkdir -p build; rm -f build/awards-?; touch $@
FILM_A2 = endings/a2/a2.s endings/a2/place.s endings/a2/awards.s endings/a2/stray.s endings/arrive/gen/handover.bin build/awards-$(AWARDS) $(wildcard endings/a2/gen/*.* endings/a2/gen/*/*) $(END_COMMON) src/film/film.inc
A2_WITH = -I src -I build -I endings/common -I endings/a2 --bin-include-dir endings/a2 --bin-include-dir build
A2_GEN = -D AWARDS=$(AWARDS) $(foreach d,$(A2_PLACE) awards$(AWARDS),-I endings/a2/gen/$(d) --bin-include-dir endings/a2/gen/$(d))
build/film-a2.o: $(FILM_A2)
	ca65 -g $(A2_WITH) $(A2_GEN) -o $@ endings/a2/a2.s
build/film-a2-raw.prg: build/film-a2.o endings/a2/a2.cfg
	ld65 -C endings/a2/a2.cfg -o $@ -m build/film-a2.map -Ln build/film-a2-raw.lbl build/film-a2.o $(FILM_MUSIC)
A2_TEXT = hu
build/end-a2-text.bin: endings/common/filmtext.py $(wildcard endings/a2/texts/*.txt)
	python3 endings/common/filmtext.py $@ endings/a2/texts/hu.txt endings/a2/texts/$(A2_TEXT).txt
build/end-a2.o: $(FILM_A2) build/end-a2-text.bin
	ca65 -g -D ALONE=1 $(A2_WITH) $(A2_GEN) -o $@ endings/a2/a2.s
build/end-a2-raw.prg: build/end-a2.o endings/a2/a2.cfg
	ld65 -C endings/a2/a2.cfg -o $@ -m build/end-a2.map -Ln build/end-a2-raw.lbl $< $(FILM_MUSIC)
build/end-%.prg: build/end-%-raw.prg tools/pack.js src/unpack.s
	node tools/pack.js $< $@ 080d
build/end-%.d64: build/end-%.prg
	c1541 -format "ending $*,26" d64 $@ -write $< "ending-$*"
end-a1 end-a2 end-bye end-arrive: end-%: build/end-%.prg build/end-%.d64
end-pictures:
	python3 endings/a1/tunnel.py && python3 endings/a1/sprites.py && python3 endings/a1/story.py && python3 endings/a1/sky.py && python3 endings/a1/skystory.py && python3 endings/a1/skystory.py look
	python3 endings/arrive/hole.py && python3 endings/arrive/arrive.py
	python3 endings/a2/place.py sand && python3 endings/a2/sprites2.py && python3 endings/a2/story2.py && python3 endings/a2/awards.py 1 && python3 endings/a2/awards.py 3
.PRECIOUS: build/end-%.o build/end-%-raw.prg build/end-%.prg build/end-%.d64
.PHONY: end-a1 end-a2 end-bye end-arrive end-pictures

# --- a demo to choose from: a sound of its own for every weapon (src/sounds.s, src/music/weapon-sounds.s, tools/sounds/). make sounds: the disk
# build/hangok.d64, the page for the browser build/hangok.html, the recordings build/hangok.mp3, hangok-csupasz.mp3 (webc64: make) ---
build/weaponsounds.inc: tools/sounds/table.py
	python3 tools/sounds/table.py
build/sounddemo.inc: tools/sounds/demo.js tools/sounds/dragon.json build/weaponsounds.inc build/gfx.inc src/texts/hu.txt src/texts/en.txt $(addprefix src/game/,weapons.s orbs.s title.s level.s vars.s)
	node tools/sounds/demo.js
build/player-weapons.o: src/music/player.s src/music/weapon-sounds.s src/config.inc build/song.inc
	ca65 -g -D WEAPON_SOUNDS -D WS_LIVE -I src -I build -o $@ $<
build/levels.inc: tools/sounds/levels.py
	python3 $<
build/sounds.o: src/sounds.s src/sounds-mixer.s build/sounddemo.inc build/levels.inc src/game/sounds.s src/game/stars.s src/game/settings.inc
	ca65 -g -I src -I build --bin-include-dir build -o $@ $<
build/sounds-raw.prg: build/sounds.o build/player-weapons.o build/instruments.o build/data.o build/tour.o cfg/sounds.cfg
	ld65 -C cfg/sounds.cfg -o $@ -m build/sounds.map -Ln build/sounds.lbl build/sounds.o build/player-weapons.o build/instruments.o build/data.o build/tour.o
build/sounds.prg: build/sounds-raw.prg tools/pack.js src/unpack.s
	node tools/pack.js $< $@ 080d
build/hangok.d64: build/sounds.prg
	c1541 -format "zsirsarkany sound,26" d64 $@ -write $< "sounds"
build/hangok.html: build/sounds.prg build/parts.wasm build/parts.js $(wildcard tools/sounds/page*) webc64/web/player.js
	node tools/sounds/page.js $< $@
build/hangok.mp3: build/sounds.prg $(wildcard tools/sounds/*.py)
	python3 tools/sounds/recording.py
# the emulator core with a measure and a switch for each part of the sound (webc64/core/sid.c, SID_PARTS), only for this page and its tests
PARTS = -DSID_PARTS -ffast-math -Wall -Wno-dangling-else
build/parts.so: $(wildcard webc64/core/*.c)
	clang -O3 -march=native $(PARTS) -shared -fPIC -fvisibility=hidden -o $@ webc64/core/core.c
build/parts.wasm: $(wildcard webc64/core/*.c)
	clang --target=wasm32 -O3 $(PARTS) $(WASM) -o $@ webc64/core/core.c
build/parts.js: $(wildcard webc64/core/*.c)
	clang --target=wasm32 -Os -DCORE_JS $(PARTS) $(WASM) -o build/parts-js.wasm webc64/core/core.c && wasm2js -O3 build/parts-js.wasm -o $@
WASM = -nostdlib -fno-builtin-memset -fno-builtin-memcpy -mno-bulk-memory -Wl,--no-entry -Wl,--strip-all -Wl,-z,stack-size=65536
sounds: build/hangok.d64 build/hangok.html build/hangok.mp3
.PHONY: sounds
test: all build/player.sid
	python3 tools/verify.py
# the .sid files and the music program against the game itself (about ten minutes)
test-music: all sid
	python3 test/music.py
	python3 test/musicprog.py
	python3 test/sidfiles.py
.PHONY: test-music
run: all
	x64sc -sidenginemodel 256 -autostart build/zsirsarkany.d64
clean:
	rm -rf build/* src/music/data.s
# The same program with undocumented instructions (tools/undoc.js) in build/undoc/build; the sources stay as they are
undoc:
	rm -rf build/undoc
	node tools/undoc.js src build/undoc/src
	cp -r Makefile cfg gfx tools endings build/undoc/
	mkdir -p build/undoc/build
	$(MAKE) -C build/undoc all
.PHONY: best best-b1 best-b3 best-mix cart tape undoc all test run clean
