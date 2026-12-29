; Common to all parts of ending A3
.macpack longbranch
.include "a3/assets.inc"
.include "song.inc"
ROM_OFF    = $35                ; $01: RAM and the I/O chips
ALL_RAM    = $34                ; $01: RAM everywhere
MATRIX     = $4000              ; first scene: video matrix, sprites from $4400, bitmap
BITMAP     = $6000
; $D000-$EF3F the hole's pictures; then the first scene's own room:
MASK       = $f000              ; what is left of the hole, one bit for each dot (HOLE_CELLS * 8)
LINE_LO    = $f400              ; address of every line of the bitmap
LINE_HI    = $f500
STAR_BOBS  = $fb00
CLOUD_BITS = $f600
SID        = $d400
SHADOW     = $ce00              ; the player writes here instead of into the chip (see sound.s)
TEXT_AT    = $4000              ; the loader puts the texts there (docs/BEFEJEZES.md)
GLYPHS     = $3800              ; the letters, twice as big: four characters each, from the second character on
LETTERS    = 63                 ; there is room for so many
; sounds of sound.s
SFX_WHAT = 0
SFX_AHA = 1
SFX_CHOMP = 2
SFX_CHEW = 3
SFX_GULP = 4
SFX_SWELL = 5
SFX_POP = 6
SFX_RUMBLE = 7
SFX_BURP = 8
SFX_SLURP = 9
SFX_WHOOSH = 10
SFX_TWINKLE = 11
SFX_TICK = 12
SFX_BONK = 13
SFX_HICCUP = 14
SFX_TOCK = 15
.macro enter_irq                ; keep everything, chips on
        pha
        txa
        pha
        tya
        pha
        lda $01
        pha
        lda #ROM_OFF
        sta $01
.endmacro
.macro next_irq line, routine
        lda #<(line)
        sta $d012
        lda #<routine
        sta $fffe
        lda #>routine
        sta $ffff
.endmacro
