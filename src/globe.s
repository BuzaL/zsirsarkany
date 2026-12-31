; ---------------------------------------------------------------------------
; The language menu. The first program on the disk (loader.s) loads it; it ends by handing the
; chosen language to the same fast loader (fastload.s, still at $CA00), which loads the game.
;
; Left and right turn the globe to another continent, up and down choose a language, fire starts.
; One dragon carries the old flag away, the other one brings the new one. When the choice changes
; on the way the flag rolls up, changes, and unrolls. Everything goes on while the flags are
; being loaded: they come in between, in lines without sprites (see "stream").
;
; What is shown is made by tools/globe.js from gfx/world.txt, gfx/languages.txt and tools/flags.js.
;
; The picture: lines 0-95 are a multicolour bitmap at $E000 (upper half of the globe, flag), the
; rest are characters at $F000 (lower half, names). Both halves use the same bits and colours:
; 01 blue, 10 light blue, 11 the colour of the cell. Eight sprites above carry the dragon, the
; ropes and the finer parts of a flag, four below are the lens over the chosen name.
; ---------------------------------------------------------------------------
.segment "TABLES"
.include "globe.inc"
.ifndef CART
.include "core.inc"
.include "filetype.inc"             ; addresses inside the fast loader
.include "start.inc"
.include "menu-languages.inc"
menu_languages
.else                           ; cartridge: the flags are here from the start, nothing has to be loaded (src/cart.s)
.include "cart.inc"
.include "unlang.inc"
menu_languages
fast = one                      ; (not 0)
one:    .byte 1
.endif

SCREEN  = $c000
BITMAP  = $e000
CHARS   = $f000
SPRITES = $f800                 ; pictures 224 to 239
left_half = $c400               ; tables: four bits -> four wide pixels
right_half = $c500
COLOURS = $d800
SERIAL  = $dd00
DATA_LO = $20

NEAR    = $0400                 ; the continent next to each point, 32 lines of 64 half bytes
VIEW    = $3b80                 ; 24 views, 7 columns of 112 lines each, one bit for a wide pixel
ARCS    = $8500                 ; 56 lines of 56 (every 64): column of the map under each point of the globe
MAP     = $9300                 ; the map, 8 rows in each byte; 8 pages with 128 + 64 columns
FLAG    = $9b00                 ; the flag being shown, see tools/flags.js
SECTOR  = $9f00                 ; what the drive sends: 264 bytes
NAMES   = $a008                 ; eight names as pictures, 10 bytes x 8 lines
PACKS   = $a300                 ; the flags of all continents, packed
.assert VIEW + VIEWS*7*2*RADIUS <= ARCS, error
.assert PACKS_SIZE <= $1d00, error
.import __ONCE_LOAD__
.assert __ONCE_LOAD__ <= VIEW, lderror, "the program is too long: move VIEW and what follows it"

GLOBE_ROW = 5
GLOBE_COL = 2
FLAG_COL = 23
LIST_COL = 24                   ; the names above and below the lens: 10 cells
FLAG_X  = FLAG_COL * 8 + 24     ; as a sprite sees it
; characters
C_GLOBE = 1
C_ABOVE = 99                    ; 10 x 2, down the columns
C_BELOW = 119                   ; 10 x 4
C_TOP   = 99                    ; at the end the upper half of the globe becomes characters too
C_LAND  = 159                   ; the country: 24 x 1
C_TITLE = 197
C_NAME  = 208
C_FRAME = 218
C_ARROW = 226
C_STAR  = 230                   ; the same dot at eight places
C_BAR   = 240                   ; fastload.s
BAR     = SCREEN + 22*40 + 10
; keys
UP = 1
DOWN = 2
LEFT = 4
RIGHT = 8
FIRE = 16

.segment "ZP" : zeropage
p:      .res 2
q:      .res 2
r:      .res 2
s:      .res 2
tmp:    .res 4
half:   .res 1                  ; 0 = the upper half of the picture is next or being shown
frame:  .res 1                  ; counts pictures
last:   .res 1
dt:     .res 1                  ; pictures since the last turn of the main loop
cont:   .res 1                  ; continent, 0 = the western most
item:   .res 1                  ; line of the list, 0 = the first one of this continent
first:  .res 1                  ; the number of that one among all
number: .res 1                  ; how many the continent has
wheel:  .res 1                  ; how far the names still have to roll, in lines (signed)
wheel_new: .res 1               ; they must be drawn
seam:   .res 1                  ; while another continent's names roll in: where the last one of the old names is, else 0
old_item: .res 1
old_first: .res 1
old_number: .res 1
list_first: .res 1
list_number: .res 1
held:   .res 1                  ; direction, and how long
held_time: .res 1
fired:  .res 1
scanning: .res 1               ; the keyboard is being read: $dc00 belongs to it
joy_last: .res 1
joy_new: .res 1
joy_was: .res 1
idle:   .res 1                  ; pictures since the last key, up to 255
; globe
shown_view: .res 1
goal_view: .res 1
draw_view: .res 1
draw_row: .res 1
redraw: .res 1                  ; row to be coloured + 1, 0 = none
drawn:  .res 1                  ; 0 = the screen does not show shown_view
make_view: .res 1               ; being computed
make_line: .res 1               ; 112 = none
made:   .res 1                  ; how many of "order" have been looked at
mask:   .res 1
bits:   .res 1
bytes:  .res 1
; flag
flag_is: .res 1                 ; what hangs there: number of the flag, counted through all continents; $ff = nothing
flag_want: .res 1
cloth:  .res 1                  ; 1 = only grey cloth, the flag has not been loaded
way:    .res 1                  ; 0 = it hangs, 1 = away, 2 = it comes
pos:    .res 1                  ; 0 = in its place, FLY = out of sight
roll:   .res 1                  ; 0 = open, ROLL = rolled up
who:    .res 1                  ; which dragon
flag_new: .res 1                ; it must be drawn
from:   .res 1                  ; lines it covers now
to:     .res 1
top:    .res 1
open:   .res 1
thick:  .res 1
leaving: .res 1
turn:   .res 1
; country
land_is: .res 1                 ; number of its name, $ff = none
land_pos: .res 1                ; 0 = in its place, 8 = below the screen
land_text: .res 2
land_length: .res 1
; stream
wire:   .res 1                  ; 0 = the drive waits, 1 = it looks for the sector, 2 = it sends, $80 = given up
pack:   .res 1                  ; continent whose flags are coming
burst:  .res 1
sum:    .res 1
count:  .res 1
into:   .res 2
again:  .res 1                  ; $80: the sector came damaged
errors: .res 1
patience: .res 1
lens_at: .res 1
quiet:  .res 1                  ; the last line without sprites at the top of the picture
stack:  .res 1
; tune
tp:     .res 2
silent: .res 1                  ; <> 0: no music now
; sky
drift:  .res 1                  ; how fast the stars go, in 1/16 pixels to the left (signed)

.segment "TUNE"
.include "tune.s"
.include "tune.inc"
t_left: .res 3
t_length: .res 3
t_note: .res 3
t_chord: .res 3
t_instr: .res 3
t_wave: .res 3
t_age:  .res 3
t_at_lo: .res 3
t_at_hi: .res 3
t_freq: .res 2
t_tmp:  .res 1
t_clock: .res 1
.import __TUNE_LOAD__
.segment "FAR"
.include "countries.inc"
.import __FAR_LOAD__
.segment "EDGE"
.include "edge.inc"
.import __EDGE_LOAD__

.segment "LOADADDR"
        .word $0801
.segment "CODE"
        .word next, 2026
        .byte $9e, "2061", 0            ; SYS 2061
next:   .word 0
        .assert * = $080d, error

start:  sei
        ldx #$ff
        txs
        lda #$35                        ; RAM everywhere, only the chips stay visible
        sta $01
        lda #$7f
        sta $dc0d
        lda $dc0d
        lda #0
        sta $d011
        sta $d015
        sta $d01a
        tax
:       sta $02,x                       ; our variables
        inx
        cpx #$55
        bne :-
.ifndef CART
        ldx #MARK_LENGTH - 1            ; has FAST START been here (src/start.s)?
:       lda MARK_AT,x
        cmp fast_mark,x
        bne @globe
        dex
        bpl :-
        jmp at_once
@globe:
.endif
        jsr prepare
        jsr still_picture
        jsr tune_init
.ifdef CART
        ldx RECORD + REC_CONTINENT      ; the last choice
.else
        jsr saved_choice                ; to X and first_item
.endif
        jsr enter
.ifdef CART
        lda RECORD + REC_LINE
.else
        lda first_item
.endif
        sta item
        lda #0
        sta wheel
        ldx cont
        lda cont_view,x
        sta goal_view
        sta shown_view
        jsr begin_view                  ; the first view at once
:       jsr one_line
        lda make_line
        cmp #2*RADIUS
        bne :-
        lda goal_view
        jsr begin_draw
:       jsr one_row
        lda draw_row
        cmp #14
        bne :-
        lda #1
        sta redraw
:       jsr colour_row
        lda redraw
        bne :-
        lda #$ff
        sta flag_is
        lda #2                          ; the first flag comes
        sta way
        lda #FLY
        sta pos
        jsr wanted
        sta flag_is
        jsr dress
        lda fast
        bne :+
        lda #$80                        ; no such drive
        sta wire
        jsr slow_first
:       jsr begin_picture

main:   lda shown_view
        cmp goal_view
        beq :+
        jsr turning
        lda frame
        sta last
        jmp main
:       lda #0
        sta silent
        lda frame
        cmp last
        beq main
        sec
        sbc last
        ldx frame
        stx last
        cmp #4
        bcc :+
        lda #4
:       sta dt
        clc
        adc idle
        bcc :+
        lda #$ff
:       sta idle
        jsr move_flag
        lda flag_new                    ; the flag first: the beam is far away from it now
        beq @stream
        inc turn
        lda wire
        beq @flag
        bmi @flag
        lda turn                        ; but the drive gets its turn too
        lsr
        bcc @stream
@flag:  jsr draw_flag
        jmp @rest
@stream:
        jsr stream
        jsr dragons                     ; it flaps its wings
@rest:  jsr keys
.ifndef CART
        jsr as_before
.endif
        lda shown_view                  ; another continent: the globe first, everything else stands still
        cmp goal_view
        beq :+
        jmp main
:
        jsr move_wheel
        lda wheel_new
        beq :+
        jsr draw_wheel
:       jsr move_country
        jsr stars
        lda leaving
        beq @globe
        lda pos
        cmp #FLY
        bne @globe
        lda way
        bne @globe
        jmp finish
@globe: jsr globe
        lda fast
        bne :+
        jsr slow_later
:       jmp main

; ===========================================================================
; The picture
; ===========================================================================
begin_picture:
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        lda #<nothing
        sta $fffa
        lda #>nothing
        sta $fffb
        lda #251
        sta $d012
        lda #1
        sta half
        lda #$3b
        sta $d011
        lda #$08
        sta $d018
        lda #$18
        sta $d016
        lda #1
        sta $d01a
        sta $d019
        cli
        rts
nothing: rti

irq:    pha
        txa
        pha
        tya
        pha
        lda #1
        sta $d019
        lda half                        ; (not the line: after a burst it may be late)
        eor #1
        sta half
        beq @end
                                        ; from here on characters: change behind the end of line 146
:       lda $d012
        cmp #146
        bcc :-
        ldx #9
:       dex
        bne :-
        lda #$1b
        ldx #$0c
        sta $d011
        stx $d018
        lda #251
        sta $d012
        ldx #3                          ; the lens
:       txa
        clc
        adc #232
        sta SCREEN + $3f8,x
        lda #13
        sta $d027,x
        dex
        bpl :-
        ldx #6
:       lda lens_x,x
        sta $d000,x
        lda #50 + 120
        sta $d001,x
        dex
        dex
        bpl :-
        lda #$0c
        sta $d010
        lda #$0f
        sta $d017
        sta $d01d
        sta $d015
        lda #0
        sta $d01c
        jmp @out
@end:   lda #$3b
        sta $d011
        lda #$08
        sta $d018
        lda #145
        sta $d012
        jsr show_top
        inc frame
        lda silent
        bne :+
        jsr tune_play
:
        lda scanning                    ; joystick: note every new press, however long the main loop takes
        bne @out
        jsr sticks
        tax
        and joy_was                     ; (what has been there for two pictures)
        stx joy_was
        tax
        eor joy_last
        stx joy_last
        and joy_last
        ora joy_new
        sta joy_new
@out:   pla
        tay
        pla
        tax
        pla
        rti
show_top:                               ; the eight sprites above
        ldx #7
:       lda top_picture,x
        sta SCREEN + $3f8,x
        lda top_colour,x
        sta $d027,x
        dex
        bpl :-
        ldx #15
:       lda top_place,x
        sta $d000,x
        dex
        bpl :-
        lda top_msb
        sta $d010
        lda top_big_x
        sta $d01d
        lda top_big_y
        sta $d017
        lda #$03
        sta $d01c
        lda top_on
        sta $d015
        rts
lens_x: .byte 176, 0, 224, 0, <272, 0, <320
top_picture: .byte 227, 224, 228, 230, 231, 236, 237, 238
top_colour:  .byte 5, 5, 7, 8, 8, 0, 0, 0
top_place:   .byte <256,0, 232,0, 214,0, FLAG_X,0, <(FLAG_X+48),0, 0,0, 0,0, 0,0
top_msb:     .byte 0
top_on:      .byte 0
top_big_x:   .byte $18
top_big_y:   .byte 0

; --- tables and pictures that need to be made only once ---
.segment "ONCE"
prepare:
        lda #0                          ; everything empty: $8700-$c3ff, $d800-$dbff, $e000-$ffff
        tay
        sta p
        ldx #>ARCS
.ifdef CART
        lda #>PACKS                     ; the flags are there already
        jsr clear
        ldx #$c0
.endif
        lda #$c4
        jsr clear
        ldx #$d8
        lda #$dc
        jsr clear
        ldx #$e0
        lda #0
        jsr clear
        ldx #0
:       lda sprites,x
        sta SPRITES,x
        lda sprites+$100,x
        sta SPRITES+$100,x
        .repeat 4, i
        lda near + i*$100,x
        sta NEAR + i*$100,x
        .endrepeat
        .repeat 3, i
        lda __TUNE_LOAD__ + i*$100,x
        sta $c600 + i*$100,x
        .endrepeat
        .repeat 3, i
        lda __FAR_LOAD__ + i*$100,x
        sta $fc00 + i*$100,x
        .endrepeat
        lda __EDGE_LOAD__,x
        sta $ef00,x
        lda __FAR_LOAD__ + $2fa,x       ; (not over the vectors)
        sta $fc00 + $2fa,x
        inx
        bne :-
.ifndef CART
        lda #$34                        ; what loads the language later waits behind the I/O chips
        sta $01
        ldy #LANGS_PAGES
@langs: lda __LANGS_LOAD__,x
@wait:  sta LANGS_WAIT,x
        inx
        bne @langs
        inc @langs+2
        inc @wait+2
        dey
        bne @langs
        lda #$35
        sta $01
.endif
        stx $d020
        stx $d021
        stx $d01b
        lda #6
        sta $d022
        lda #14
        sta $d023
        lda #11
        sta $d025
        lda #1
        sta $d026
; the map: 128 columns of 8 bytes -> 8 pages, and the first 64 columns once more behind them
        lda #<map
        sta p
        lda #>map
        sta p+1
        ldx #0
@column:
        ldy #7
@byte:  tya
        clc
        adc #>MAP
        sta @to+2
        sta @to2+2
        lda (p),y
@to:    sta MAP,x
        cpx #64
        bcs :+
@to2:   sta MAP+128,x
:       dey
        bpl @byte
        lda p
        clc
        adc #8
        sta p
        bcc :+
        inc p+1
:       inx
        bpl @column
; the arcs: how far round the globe is the map's column that lies under a point
        lda #0
        sta tmp                         ; line, from the middle
        lda #<ARCS
        sta p
        lda #>ARCS
        sta p+1
@line:  ldx tmp
        lda step_hi,x                   ; half a step to begin with
        lsr
        sta tmp+2
        lda step_lo,x
        ror
        sta tmp+1
        lda #0
        sta tmp+3
@point: ldx tmp+2
        cpx #65
        bcc :+
        ldx #64
:       lda arc,x
        pha
        clc
        adc #32
        pha
        lda tmp+3
        clc
        adc #28
        tay
        pla
        sta (p),y
        lda #27
        sec
        sbc tmp+3
        tay
        pla
        eor #$ff
        clc
        adc #32                         ; 31 - arc
        sta (p),y
        ldx tmp
        lda tmp+1
        clc
        adc step_lo,x
        sta tmp+1
        lda tmp+2
        adc step_hi,x
        bcc :+
        lda #$80
:       bpl :+
        lda #$7f
:       sta tmp+2
        inc tmp+3
        lda tmp+3
        cmp #28
        bne @point
        lda p
        clc
        adc #64
        sta p
        bcc :+
        inc p+1
:       inc tmp
        lda tmp
        cmp #RADIUS
        bne @line
        ldx #0                          ; four bits -> four wide pixels
@wide:  txa
        ldy #8
:       asl                             ; two bits of the result for each one
        php
        rol tmp
        rol tmp+1
        plp
        rol tmp
        rol tmp+1
        dey
        bne :-
        lda tmp+1
        sta left_half,x
        lda tmp
        sta right_half,x
        inx
        bne @wide
; where the packed flags of every continent go
        lda #<PACKS
        sta p
        lda #>PACKS
        sta p+1
        ldx #0
:       lda p
        sta base_lo,x
        clc
        adc pack_lo,x
        sta p
        lda p+1
        sta base_hi,x
        adc pack_hi,x
        sta p+1
        inx
        cpx #CONTINENTS
        bne :-
        lda #$ff
        ldx #7
:       sta slot_item,x
        dex
        bpl :-
        lda #2*RADIUS
        sta make_line
        lda #<-STAR_DRIFT
        sta drift
        lda #$ff
        sta land_is
        lda #8
        sta land_pos
        rts
clear:  sta tmp                         ; pages X to A - 1; Y = 0
@page:  stx p+1
        lda #0
:       sta (p),y
        iny
        bne :-
        inx
        cpx tmp
        bne @page
        rts

; --- what never moves ---
still_picture:
        ldx #7                          ; the frame's characters, the arrows, the stars
:       .repeat 12, i
        lda frame_chars + i*8,x
        sta CHARS + (C_FRAME + i) * 8,x
        .endrepeat
        dex
        bpl :-
        ldx #7
        lda #1
:       sta star_line,x                 ; (used further down)
        asl
        dex
        bpl :-
        ldx #0                          ; eight dots, each in line 3 of its character
        ldy #0
:       lda star_line,x
        sta CHARS + C_STAR*8 + 3,y
        tya
        clc
        adc #8
        tay
        inx
        cpx #8
        bne :-
        ldx #87                         ; the heading, twice as big: one dot becomes one wide pixel, two lines high
@heading: txa                           ; (character * 8 + line)
        and #4
        beq :+
        lda #<320                       ; the lower half of the letters: a row further down
:       clc
        adc #<(BITMAP + 320)
        sta p
        lda #>(BITMAP + 320)
        adc #0
        sta p+1
        txa
        and #4
        beq :+
        inc p+1
:       txa
        and #$78
        asl
        sta tmp
        txa
        and #3
        asl
        ora tmp
        tay
        stx tmp
        lda title,x
        pha
        tax
        lda left_half,x
        sta (p),y
        iny
        sta (p),y
        tya
        clc
        adc #7
        tay
        pla
        tax
        lda right_half,x
        sta (p),y
        iny
        sta (p),y
        ldx tmp
        dex
        bpl @heading
        jmp upper_half
.segment "CODE"
upper_half:                             ; (also when the picture comes back after a pause)
        ldx #0
        txa
:       sta SCREEN,x
        sta SCREEN + $e0,x
        inx
        bne :-
        ldx #21
:       lda #$55
        sta SCREEN + 40,x
        sta SCREEN + 80,x
        lda #5
        sta COLOURS + 40,x
        sta COLOURS + 80,x
        dex
        bpl :-
        ldx #13
:       lda #$6e
        .repeat 7, i
        sta SCREEN + (GLOBE_ROW + i) * 40 + GLOBE_COL,x
        .endrepeat
        dex
        bpl :-
        ldx #0                          ; the lower half of the globe
        lda #C_GLOBE
@cell:  .repeat 7, i
        sta SCREEN + (GLOBE_ROW + 7 + i) * 40 + GLOBE_COL,x
        clc
        adc #1
        .endrepeat
        inx
        cpx #14
        bne @cell
        ldx #0                          ; the names
        lda #C_ABOVE
:       sta SCREEN + 12*40 + LIST_COL,x
        clc
        adc #1
        sta SCREEN + 13*40 + LIST_COL,x
        adc #1
        inx
        cpx #10
        bne :-
        ldx #0
        lda #C_BELOW
:       .repeat 4, i
        sta SCREEN + (19 + i) * 40 + LIST_COL,x
        clc
        adc #1
        .endrepeat
        inx
        cpx #10
        bne :-
        ldx #9
:       lda #6
        sta COLOURS + 12*40 + LIST_COL,x
        sta COLOURS + 21*40 + LIST_COL,x
        sta COLOURS + 22*40 + LIST_COL,x
        lda #3
        sta COLOURS + 13*40 + LIST_COL,x
        sta COLOURS + 19*40 + LIST_COL,x
        sta COLOURS + 20*40 + LIST_COL,x
        dex
        bpl :-
        ldx #23
:       txa
        clc
        adc #C_LAND
        sta SCREEN + 24*40 + 8,x
        lda #7
        sta COLOURS + 24*40 + 8,x
        dex
        bpl :-
        ldx #19                         ; the frame of the lens
:       lda #C_FRAME + 4
        sta SCREEN + 14*40 + 19,x
        lda #C_FRAME + 5
        sta SCREEN + 18*40 + 19,x
        lda #0
        sta SCREEN + 15*40 + 19,x
        sta SCREEN + 16*40 + 19,x
        sta SCREEN + 17*40 + 19,x
        dex
        bpl :-
        lda #C_FRAME
        sta SCREEN + 14*40 + 18
        lda #C_FRAME + 1
        sta SCREEN + 14*40 + 39
        lda #C_FRAME + 2
        sta SCREEN + 18*40 + 18
        lda #C_FRAME + 3
        sta SCREEN + 18*40 + 39
        ldx #21
:       lda #1
        sta COLOURS + 14*40 + 18,x
        sta COLOURS + 18*40 + 18,x
        dex
        bpl :-
        ldx #80
:       lda #C_FRAME + 6
        sta SCREEN + 15*40 + 18,x
        lda #C_FRAME + 7
        sta SCREEN + 15*40 + 39,x
        lda #1
        sta COLOURS + 15*40 + 18,x
        sta COLOURS + 15*40 + 39,x
        txa
        sec
        sbc #40
        tax
        bpl :-
        ldx #0                          ; single characters: address, character, colour
:       lda singles+1,x
        beq :+
        sta p+1
        lda singles,x
        sta p
        ldy #0
        lda singles+2,x
        sta (p),y
        lda p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta p+1
        lda singles+3,x
        sta (p),y
        inx
        inx
        inx
        inx
        bne :-
:       rts
.macro single row, column, code, colour
        .word SCREEN + row * 40 + column
        .byte code, colour
.endmacro
singles:
        single 20, 7, C_ARROW, 3
        single 20, 10, C_ARROW + 1, 3
        single 13, 38, C_ARROW + 2, 3
        single 19, 38, C_ARROW + 3, 3
        .word 0
.segment "ONCE"
frame_chars:
        .byte 0, 0, 0, 0, 0, 0, %00000001, %00000010          ; corners
        .byte 0, 0, 0, 0, 0, 0, %10000000, %01000000
        .byte %00000010, %00000001, 0, 0, 0, 0, 0, 0
        .byte %01000000, %10000000, 0, 0, 0, 0, 0, 0
        .byte 0, 0, 0, 0, 0, 0, $ff, 0
        .byte 0, $ff, 0, 0, 0, 0, 0, 0
        .byte 2, 2, 2, 2, 2, 2, 2, 2
        .byte 64, 64, 64, 64, 64, 64, 64, 64
        .byte %00001000, %00011000, %00111000, %01111000, %00111000, %00011000, %00001000, 0   ; arrows
        .byte %00010000, %00011000, %00011100, %00011110, %00011100, %00011000, %00010000, 0
        .byte 0, %00010000, %00111000, %01111100, %11111110, 0, 0, 0
        .byte 0, %11111110, %01111100, %00111000, %00010000, 0, 0, 0

; ===========================================================================
.segment "CODE"
; The globe
; ===========================================================================
globe:  lda redraw                      ; light the continent, compute further views, as long as there is time
        beq @make
        jsr colour_row
        jmp @more
@make:  jsr make_views
        bcs @done
@more:  lda frame
        cmp last
        bne @done
        lda $d011                       ; stop a little before the picture ends, so that the next flag is in time
        bmi globe
        lda $d012
        cmp #225
        bcc globe
        cmp #251
        bcs globe
@done:  rts

; It turns: everything else waits. One view in two pictures.
TURN_PICTURES = 2
STAR_RUSH = 96                  ; 1/32 pixels for the farthest stars, the nearest ones three times as much
STAR_DRIFT = 3
turning:
        lda silent
        bne :+
        inc silent
        jsr tune_hush
:       lda frame
        sta last
        jsr next_view
        bcs @make
        pha
        lda tmp                         ; to the east: the stars go to the right
        bmi :+
        lda #STAR_RUSH
        .byte $2c
:       lda #<-STAR_RUSH
        sta drift
        pla
        jsr begin_draw
        lda #1
        sta redraw
@row:   jsr one_row
        lda draw_row
        cmp #14
        bne @row
        jsr stars
        lda #<-STAR_DRIFT
        sta drift
@wait:  lda frame
        sec
        sbc last
        cmp #TURN_PICTURES
        bcc @wait
@go:    lda #TURN_PICTURES
        sta dt
        jmp keys
@make:  jsr make_views                  ; not computed yet: quickly now
        lda frame
        cmp last
        beq @make
        lda #1
        sta dt
        jmp keys

next_view:                              ; the next step from shown_view to goal_view: A; carry set: there is none yet
        lda goal_view
        sec
        sbc shown_view
        bcs :+
        adc #VIEWS
:       ldy #1                          ; Y = to the east
        cmp #VIEWS / 2 + 1
        bcc :+
        ldy #$ff
:       sty tmp
        ldx shown_view
@step:  txa
        clc
        adc tmp
        bpl :+
        lda #VIEWS - 1
:       cmp #VIEWS
        bcc :+
        lda #0
:       tax
        lda have,x
        bne @yes
        cpx goal_view
        bne @step
        sec
        rts
@yes:   txa
        clc
        rts

; Drawing takes about one picture. The bytes of a view are compared with those of the view on the screen: most of them are
; the same. One line of code for all 14 cells of a line, two for each byte of a view; Y = line of the globe.
begin_draw:                             ; view A
        sta draw_view
        tay
        lda view_lo,y
        sta p
        lda view_hi,y
        sta p+1
        ldy shown_view
        lda view_lo,y
        sta q
        lda view_hi,y
        sta q+1
        lda #0
        sta draw_row
        ldy #$f0                        ; beq
        lda drawn
        bne :+
        ldy #$24                        ; the first time nothing may be left out: bit
:       ldx #0
@pair:  tya
        sta pair_0 + 6,x
        lda p
        sta pair_0 + 1,x
        clc
        adc #2*RADIUS
        sta p
        lda p+1
        sta pair_0 + 2,x
        adc #0
        sta p+1
        lda q
        sta pair_0 + 4,x
        clc
        adc #2*RADIUS
        sta q
        lda q+1
        sta pair_0 + 5,x
        adc #0
        sta q+1
        txa
        clc
        adc #PAIR
        tax
        cpx #7*PAIR
        bne @pair
        lda #<(BITMAP + GLOBE_ROW * 320 + GLOBE_COL * 8)
        sta s
        lda #>(BITMAP + GLOBE_ROW * 320 + GLOBE_COL * 8)
        sta s+1
        ldy #8
set_target:                             ; the first cell at s, the next one Y bytes further
        sty tmp
        ldx #0
@cell:  lda s
        sta pair_0 + 19,x
        clc
        adc tmp
        sta s
        lda s+1
        sta pair_0 + 20,x
        adc #0
        sta s+1
        lda s
        sta pair_0 + 31,x
        clc
        adc tmp
        sta s
        lda s+1
        sta pair_0 + 32,x
        adc #0
        sta s+1
        txa
        clc
        adc #PAIR
        tax
        cpx #7*PAIR
        bne @cell
        rts

one_row:                                ; one row of cells of draw_view
        lda draw_row
        asl
        asl
        asl
        tay
        clc
        adc #8
        sta last_line+1
.macro pair k
        lda $ffff,y                     ; the new view
        cmp $ffff,y                     ; the one on the screen
        beq :+
        tax
        lda left_half,x
        and land + 2*k*2*RADIUS,y
        eor sea + 2*k*2*RADIUS,y
        sta $ffff,y
        lda right_half,x
        and land + (2*k+1)*2*RADIUS,y
        eor sea + (2*k+1)*2*RADIUS,y
        sta $ffff,y
:
.endmacro
pair_0: pair 0
pair_1: pair 1
        pair 2
        pair 3
        pair 4
        pair 5
        pair 6
PAIR = pair_1 - pair_0
        .assert PAIR = 33, error
        iny
last_line: cpy #0
        beq :+
        jmp pair_0
:       inc draw_row
        lda draw_row
        cmp #7
        beq @middle
        bcs @lower
        ldx #0                          ; one row down in the bitmap; the lines count on: 320 - 8
@down:  .repeat 2, i
        lda pair_0 + 19 + i*12,x
        clc
        adc #<312
        sta pair_0 + 19 + i*12,x
        lda pair_0 + 20 + i*12,x
        adc #>312
        sta pair_0 + 20 + i*12,x
        .endrepeat
        txa
        clc
        adc #PAIR
        tax
        cpx #7*PAIR
        bne @down
        rts
@middle:                                ; from here on characters, numbered down the columns
        lda #<(CHARS + C_GLOBE*8 - RADIUS)
        sta s
        lda #>(CHARS + C_GLOBE*8 - RADIUS)
        sta s+1
        ldy #7*8
        jmp set_target
@lower: cmp #14
        bne :+
        lda draw_view
        sta shown_view
        sta drawn
        inc drawn                       ; (not 0)
:       rts

plain:                                  ; while it turns no continent is lit
        ldx #13
:       lda #5
        .repeat 7, i
        sta COLOURS + (GLOBE_ROW + i) * 40 + GLOBE_COL,x
        .endrepeat
        lda #13
        .repeat 7, i
        sta COLOURS + (GLOBE_ROW + 7 + i) * 40 + GLOBE_COL,x
        .endrepeat
        dex
        bpl :-
        rts

colour_row:                             ; row "redraw" - 1: is the chosen continent near the middle of the cell?
        ldx redraw
        dex
        lda colour_lo,x
        sta s
        lda colour_hi,x
        sta s+1
        lda cells_lo,x
        sta p
        lda cells_hi,x
        sta p+1
        stx draw_view
        lda cell_lat,x                  ; 32 bytes for each line of it
        lsr
        lsr
        lsr
        clc
        adc #>NEAR
        sta q+1
        lda cell_lat,x
        .repeat 5
        asl
        .endrepeat
        sta q
        ldy shown_view
        lda view_rot,y
        sta tmp
        ldx cont
        lda cont_number,x
        sta tmp+1
        ldx draw_view
        lda #0
        cpx #7                          ; characters: + 8
        bcc :+
        lda #8
:       sta tmp+2
        ldy #13
@colour:
        lda (p),y
        clc
        adc tmp
        and #127
        lsr
        lsr
        sty tmp+3
        tay
        lda (q),y
        bcs :+
        lsr
        lsr
        lsr
        lsr
:       and #7
        ldy tmp+3
        cmp tmp+1
        beq @chosen
        lda #5
        bne :+
@chosen: lda #7
:       ora tmp+2
        sta (s),y
        dey
        bpl @colour
        inc redraw
        lda redraw
        cmp #15
        bne :+
        lda #0
        sta redraw
:       rts

make_views:                             ; carry set: nothing left to do
        lda make_line
        cmp #2*RADIUS
        bne @line
        ldx goal_view                   ; the one that is needed now first, then all in good order
        lda have,x
        beq @begin
@next:  ldx made
        cpx #VIEWS
        beq @none
        inc made
        lda order,x
        tax
        lda have,x
        bne @next
@begin: txa
        jsr begin_view
@line:  jsr one_line
        clc
        rts
@none:  sec
        rts
begin_view:                             ; view A
        sta make_view
        tax
        lda #0
        sta make_line
        lda view_rot,x
        .repeat 8, i
        sta .ident(.sprintf("point%d", i)) + 4
        .endrepeat
        rts

one_line:                               ; line make_line of view make_view: about 1200 cycles
        lda make_line
        cmp #RADIUS
        bcs :+
        eor #$ff
        adc #RADIUS                     ; 55 - line; carry is set now
        bcs :++
:       sbc #RADIUS                     ; carry is set
:       tax                             ; X = lines from the middle
        lda first_byte,x
        sta tmp
        txa                             ; 64 bytes each
        lsr
        lsr
        clc
        adc #>ARCS
        .repeat 8, i
        sta .ident(.sprintf("point%d", i)) + 2
        .endrepeat
        txa
        lsr
        ror
        ror
        and #$c0
        .repeat 8, i
        sta .ident(.sprintf("point%d", i)) + 1
        .if i < 7
        adc #1                          ; carry is clear
        .endif
        .endrepeat
        ldx make_line
        lda lat_row,x
        tay
        lsr
        lsr
        lsr
        clc
        adc #>MAP
        .repeat 8, i
        sta .ident(.sprintf("point%d", i)) + 5
        .endrepeat
        tya
        and #7
        tay
        lda bit_mask,y
        sta mask
        lda tmp                         ; the bytes of this line: tmp to 6 - tmp
        asl
        tax
        lda times_112,x
        clc
        ldy make_view
        adc view_lo,y
        sta p
        lda times_112+1,x
        adc view_hi,y
        sta p+1
        ldx tmp                         ; what lies outside is empty on both sides
        beq @inside
        jsr outside
@inside:
        lda #7
        sec
        sbc tmp
        sbc tmp
        sta bytes
        lda tmp
        asl
        asl
        asl
        tay
next_byte:
.macro point name
name:   ldx ARCS,y
        lda MAP,x
        and mask
        cmp #1
        rol bits
.endmacro
        point point0
        point point1
        point point2
        point point3
        point point4
        point point5
        point point6
        point point7
        sty tmp
        ldy make_line
        lda bits
        sta (p),y
        lda p
        clc
        adc #2*RADIUS
        sta p
        bcc :+
        inc p+1
:       lda tmp
        clc
        adc #8
        tay
        dec bytes
        beq :+
        jmp next_byte
:        inc make_line
        lda make_line
        cmp #2*RADIUS
        bne :+
        ldx make_view
        inc have,x
:       rts
outside:                                ; X bytes in front of p, and X behind the middle ones: 0
        ldy make_view
        lda view_lo,y
        clc
        adc make_line
        sta q
        lda view_hi,y
        adc #0
        sta q+1
        ldy #0
        sty tmp+1                       ; column
@next:  lda tmp+1
        cmp tmp
        bcc @empty
        eor #$ff
        clc
        adc #7                          ; 6 - column
        cmp tmp
        bcs @further
@empty: lda #0
        sta (q),y
@further:
        lda q
        clc
        adc #2*RADIUS
        sta q
        bcc :+
        inc q+1
:       inc tmp+1
        lda tmp+1
        cmp #7
        bne @next
        rts
bit_mask: .byte 128, 64, 32, 16, 8, 4, 2, 1
times_112: .word 0, 112, 224, 336, 448, 560, 672
order:  .byte 6, 20, 3, 23, 5, 21, 2, 4, 0, 22, 9, 18, 8, 7, 19, 12, 15, 10, 17, 11, 13, 16, 14, 1
have:   .res VIEWS
view_lo: .repeat VIEWS, i
        .byte <(VIEW + i*7*2*RADIUS)
        .endrepeat
view_hi: .repeat VIEWS, i
        .byte >(VIEW + i*7*2*RADIUS)
        .endrepeat
colour_lo: .repeat 14, i
        .byte <(COLOURS + (GLOBE_ROW + i) * 40 + GLOBE_COL)
        .endrepeat
colour_hi: .repeat 14, i
        .byte >(COLOURS + (GLOBE_ROW + i) * 40 + GLOBE_COL)
        .endrepeat
cells_lo: .repeat 14, i
        .byte <(cell_column + i * 14)
        .endrepeat
cells_hi: .repeat 14, i
        .byte >(cell_column + i * 14)
        .endrepeat

; ===========================================================================
; The flag and the dragons
; ===========================================================================
wanted:                                 ; A = the flag of the chosen line
        lda item
        clc
        adc first
        tax
        lda item_flag,x
        sta flag_want
        rts

dress:                                  ; flag_is is what the dragon carries from now on: unpack it, or take grey cloth
        inc flag_new
        lda flag_is
        jsr arrived
        bcc @here
        lda #1
        sta cloth
        lda #ROLL
        sta roll
        ldx #0
        lda #$55
:       sta FLAG,x
        sta FLAG+$100,x
        sta FLAG+$1a0,x
        inx
        bne :-
        lda #$cf
        sta FLAG+756
        lda #0
        sta FLAG+757
        rts
@here:  lda #0
        sta cloth
        lda base_lo,x                   ; its place in the pack: first the low bytes of all, then the high ones
        sta p
        lda base_hi,x
        sta p+1
        lda flag_is
        sec
        sbc flag_first,x
        tay
        lda (p),y
        clc
        adc p
        sta q
        tya
        clc
        adc pack_flags,x
        tay
        lda (p),y
        adc p+1                         ; carry is clear or belongs to the low byte: see below
        sta q+1
        lda q                           ; (the low byte's carry)
        cmp p
        bcs :+
        inc q+1
:       lda #<FLAG
        sta r
        lda #>FLAG
        sta r+1
@token: ldy #0                          ; see tools/lz.js; there is only one part
        lda (q),y
        beq @ready
        inc q
        bne :+
        inc q+1
:       cmp #$40
        bcs @copy
        tax
        sta tmp
:       lda (q),y
        sta (r),y
        iny
        dex
        bne :-
        lda tmp
        clc
        adc q
        sta q
        bcc @on
        inc q+1
        bcs @on
@copy:  sbc #$80 - 3                    ; 3 to 66 bytes
        tax
        sta tmp
        lda r
        sec
        sbc (q),y                       ; so far back
        sta s
        lda r+1
        sbc #0
        sta s+1
        inc q
        bne :+
        inc q+1
:       lda (s),y
        sta (r),y
        iny
        dex
        bne :-
@on:    lda tmp
        clc
        adc r
        sta r
        bcc @token
        inc r+1
        bne @token
@ready: rts

arrived:                                ; is the picture of flag A here? Carry clear: yes, X = its continent
        ldx #CONTINENTS
:       dex
        cmp flag_first,x
        bcc :-
        sbc flag_first,x
        tay
        iny                             ; the next flag in the pack
        lda state,x
        cmp #2
        beq @yes
        cmp #1
        bne @no
        lda begun,x
        beq @no
        tya
        cmp pack_flags,x
        bcs @no                         ; (the last one needs the whole file)
        lda base_lo,x
        sta p
        lda base_hi,x
        sta p+1
        lda (p),y                       ; where the next one begins
        clc
        adc p
        sta q
        php
        tya
        clc
        adc pack_flags,x
        tay
        plp
        lda (p),y
        adc p+1
        sta q+1
        lda place_lo,x                  ; so far has the file come
        cmp q
        lda place_hi,x
        sbc q+1
        bcc @no
@yes:   clc
        rts
@no:    sec
        rts

move_flag:                              ; dt pictures further
        lda dt
        sta tmp+3
@again: jsr @step
        dec tmp+3
        bne @again
        rts
@step:  lda way
        beq @hangs
        inc flag_new
        cmp #1
        bne @comes
        lda pos
        cmp #FLY
        beq @gone
        inc pos
        rts
@gone:  lda leaving
        beq :+
        lda #0
        sta way
        rts
:       lda #2                          ; the other dragon brings the next one
        sta way
        lda who
        eor #1
        sta who
        lda flag_want
        sta flag_is
        lda #0
        sta roll
        jmp dress
@comes: dec pos
        bne @hangs
        lda #0
        sta way
@hangs: lda leaving
        beq :+
        lda #1
        sta way
        rts
:       lda flag_is
        cmp flag_want
        bne @other
        lda cloth
        beq @unroll
        lda flag_is
        jsr arrived
        bcs @rest
        jmp dress
@unroll:
        lda roll
        beq @rest
        dec roll
        inc flag_new
@rest:  rts
@other: lda way
        ora roll
        bne :+
        lda #1                          ; it hangs open: take it away
        sta way
        rts
:       lda roll                        ; it is on its way: roll it up and change it
        cmp #ROLL
        beq :+
        inc roll
        inc flag_new
        rts
:       lda flag_want
        sta flag_is
        jmp dress

draw_flag:
        lda #0
        sta flag_new
        ldx pos
        lda fly_y,x
        sta top                         ; may be above the screen
        ldx roll
        lda roll_open,x
        sta open
        lda roll_thick,x
        sta thick
        jsr dragons
        sei                             ; they must move together with the flag: at once, if they are not on the screen now
        lda $d011
        bmi :+
        lda $d012
        cmp #50
        bcc :+
        cmp #251
        bcc :++
:       jsr show_top
:       cli
        jsr colours
        ldx #0                          ; X = line of the picture
        lda top
        bmi :+
        tax
:       stx tmp                         ; first line of the new place
        lda top
        clc
        adc open
        clc
        adc thick
        bpl :+
        lda #0
:       sta tmp+1                       ; behind its last one
        ldx from                        ; the lines that it leaves
@old:   cpx to
        bcs @lines
        cpx tmp
        bcc @wipe
        cpx tmp+1
        bcs @wipe
        ldx tmp+1
        bne @old                        ; (tmp+1 > X, so not 0)
@wipe:  lda line_lo,x
        sta s
        lda line_hi,x
        sta s+1
        jsr empty_line
        inx
        bne @old
@lines: lda tmp
        sta from
        lda tmp+1
        sta to
        lda from
@line:  cmp to
        bcs @done
        sta tmp+2
        tay
        lda line_lo,y
        sta s
        lda line_hi,y
        sta s+1
        tya
        sec
        sbc top                         ; the flag's own line
        cmp open
        bcs @roll
        tax
        jsr flag_line
        jmp @next
@roll:  sbc open                        ; the roll: dark edges, between them what lies on it, upside down
        beq @dark
        clc
        adc #1
        cmp thick
        beq @dark
        sta tmp+3
        lda thick
        sec
        sbc tmp+3
        clc
        adc open
        cmp #56
        bcc :+
        lda #55
:       tax
        jsr flag_line
        jmp @next
@dark:  jsr empty_line
@next:  lda tmp+2
        clc
        adc #1
        bne @line
@done:  rts

flag_line:                              ; line X of the flag to s
        .repeat 12, i
        lda FLAG + i*56,x
        ldy #i*8
        sta (s),y
        .endrepeat
        rts
empty_line:
        lda #0
        .repeat 12, i
        ldy #i*8
        sta (s),y
        .endrepeat
        rts

colours:                                ; of the cells that it touches now
        lda top
        bpl :+
        lda #0
:       lsr
        lsr
        lsr
        sta tmp                         ; row
@row:   lda tmp
        asl
        asl
        asl
        sec
        sbc top
        bmi :+
        cmp open
        bcc :+
        cmp thick                       ; (only to have a limit: nothing below the roll)
:       clc
        adc #4
        bpl :+
        lda #0
:       cmp #56
        bcc :+
        lda #55
:       lsr
        lsr
        lsr
        tax                             ; row of the flag
        ldy tmp
        lda flag_colour_lo,y
        sta s
        sta r
        lda flag_colour_hi,y
        sta s+1
        sec
        sbc #>(COLOURS - SCREEN)
        sta r+1
        .repeat 12, i
        lda FLAG + 672 + i*7,x
        ldy #i
        sta (s),y
        .endrepeat
        lda FLAG + 756
        ldy #11
:       sta (r),y
        dey
        bpl :-
        inc tmp
        lda tmp
        asl
        asl
        asl
        sec
        sbc top
        sbc open
        bmi :+
        cmp thick
        bcs :++
:       jmp @row
:       rts

; --- the sprites above: dragon, ropes, the finer parts of the flag ---
dragons:
        lda #$1f
        sta tmp                         ; which are to be seen
        lda #%00010001                  ; (left of 256 or right)
        sta tmp+1
        lda #$18
        sta top_big_x
        lda #0
        sta top_big_y
        ldx who
        lda dragon_colour,x
        sta top_colour
        sta top_colour+1
        lda frame
        lsr
        lsr
        and #1
        tax
        clc
        adc #228
        sta top_picture+2
        lda flame_colour,x
        sta top_colour+2
        lda frame
        lsr
        lsr
        lsr
        and #3
        tax
        lda wings,x
        sta top_picture+1
        lda top
        clc
        adc #29
        sta top_place+7
        sta top_place+9
        clc
        adc bob,x
        sec
        sbc #8
        sta top_place+1
        sta top_place+3
        adc #0                          ; (carry is set) the flame one line further down, where the body ends
        sta top_place+5
        lda top
        clc
        adc #22 + 128                   ; signed: above line 8 nothing can be seen
        cmp #128 + 8
        bcs :+
        lda #0
        sta tmp
:       ldx FLAG+757                    ; the emblem's sprites: the last one in the list is in front
        stx tmp+2
        beq @done
        lda #<(FLAG+758)
        sta p
        lda #>(FLAG+758)
        sta p+1
@part:  dec tmp+2                       ; its sprite: 5 + what is left
        jsr emblem
        lda tmp+2
        bne @part
@done:  lda tmp
        sta top_on
        lda tmp+1
        sta top_msb
        lda #0                          ; for the drive: a burst may begin in lines 3, 11, 19 ... and needs seven
        ldx top                         ; lines without sprites, the uppermost of which stands in line top + 22
        cpx #96
        bcs :+
        txa
        adc #22 - 12                    ; (carry is clear)
        and #$f8
        ora #4
:       sta quiet
        rts

emblem: ldx tmp+2
        ldy #2
        lda (p),y
        and #15
        sta top_colour+5,x
        lda (p),y
        and #$80
        beq :+
        lda big_bit,x
        ora top_big_x
        sta top_big_x
        lda big_bit,x
        ora top_big_y
        sta top_big_y
        lda #1
:       sta tmp+3                       ; twice as big
        txa
        asl
        tax
        ldy #0
        lda (p),y
        clc
        adc #FLAG_X
        sta top_place+10,x
        lda #0
        rol
        pha
        iny
        lda (p),y
        clc
        adc top
        clc
        adc #50
        sta top_place+11,x
        eor #$80
        cmp #128 + 8
        ldx tmp+2
        pla
        beq :+
        lda big_bit,x
        ora tmp+1
        sta tmp+1
:       bcc :+                          ; (carry: from the comparison)
        lda big_bit,x
        ora tmp
        sta tmp
:       lda sprite_lo,x                 ; the picture: only the lines that have not been rolled up
        sta q
        lda #>(SPRITES + 12*64)
        sta q+1
        ldy #1
        lda open
        sec
        sbc (p),y                       ; so many of them
        bcs :+
        lda #0
:       ldx tmp+3
        beq :+
        lsr
:       cmp #21
        bcc :+
        lda #21
:       sta count
        asl
        adc count
        sta count                       ; bytes
        lda p
        clc
        adc #3
        sta p
        bcc :+
        inc p+1
:       ldy #0
@byte:  cpy count
        bcs @empty
        lda (p),y
        sta (q),y
        iny
        bne @byte
@empty: lda #0
:       cpy #63
        beq :+
        sta (q),y
        iny
        bne :-
:       lda p
        clc
        adc #63
        sta p
        bcc :+
        inc p+1
:       rts
big_bit: .byte $20, $40, $80
sprite_lo: .byte <(SPRITES + 12*64), <(SPRITES + 13*64), <(SPRITES + 14*64)
        .assert >(SPRITES + 12*64) = >(SPRITES + 14*64 + 62), error
dragon_colour: .byte 5, 2
flame_colour: .byte 7, 8
wings:  .byte 224, 225, 226, 225
bob:    .byte 0, 1, 1, 0
line_lo: .repeat 96, i
        .byte <(BITMAP + (i / 8) * 320 + FLAG_COL * 8 + (i & 7))
        .endrepeat
line_hi: .repeat 96, i
        .byte >(BITMAP + (i / 8) * 320 + FLAG_COL * 8 + (i & 7))
        .endrepeat
flag_colour_lo: .repeat 13, i
        .byte <(COLOURS + i * 40 + FLAG_COL)
        .endrepeat
flag_colour_hi: .repeat 13, i
        .byte >(COLOURS + i * 40 + FLAG_COL)
        .endrepeat

; ===========================================================================
; The names: a wheel, and a lens over its middle
; ===========================================================================
move_wheel:                             ; quickly at first, then gently
        lda wheel
        beq @done
        inc wheel_new
        ldy dt
@step:  lda wheel
        beq @rest
        bmi @up
        lsr
        lsr
        lsr
        clc
        adc #1
        eor #$ff
        sec
        adc wheel
        sta wheel
        jmp @next
@up:    eor #$ff
        clc
        adc #1
        lsr
        lsr
        lsr
        clc
        adc #1
        adc wheel
        sta wheel
@next:  dey
        bne @step
        lda wheel
        bne @done
@rest:  lda #0
        sta seam
@done:  rts

no_name:
        lda #<blank
        sta p
        lda #>blank
        sta p+1
        rts
name_at_line:                           ; A = lines below the top of the chosen name (signed): p = the picture's line
        sta tmp+2
        and #15
        cmp #8
        bcs no_name
        sta tmp+3
        lda tmp+2
        cmp #$80
        ror
        cmp #$80
        ror
        cmp #$80
        ror
        cmp #$80
        ror                             ; which name: ... -1, 0, 1 ...
name_line:                              ; A = name relative to the chosen one, tmp+3 = line of it
        ldy item                        ; of which list?
        sty tmp+2
        ldy first
        sty list_first
        ldy number
        ldx seam
        beq @new
        bmi @above
        dex                             ; the old continent's names lie below: from seam - 1 on
        stx count
        cmp #$80
        bcs @new
        cmp count
        bcs @old
        bcc @new
@above: inx                             ; above: up to seam + 1
        stx count
        cmp #$80
        bcc @new
        cmp count
        beq @old
        bcs @new
@old:   sec
        sbc seam
        ldy old_item
        sty tmp+2
        ldy old_first
        sty list_first
        ldy old_number
@new:   cpy #1
        bne :+
        cmp #0
        bne no_name
:       sty list_number
        cpy #4                          ; few names: none of them twice, at least when all is at rest
        bcs :+
        ldx wheel
        bne :+
        cmp #2
        beq no_name
        cpy #2
        bne :+
        cmp #$ff
        beq no_name
:       clc
        adc tmp+2
:       bpl :+
        clc
        adc list_number
        bmi :-
:       cmp list_number
        bcc :+
        sbc list_number
        bcs :-
:       clc
        adc list_first
        jsr picture_of
        ldy tmp+3
        lda p
        clc
        adc times_10,y
        sta p
        bcc :+
        inc p+1
:       rts

draw_wheel:
        lda #0
        sta wheel_new
        ldx #0                          ; above the lens: 16 lines, the name's place is 24 lines higher
@above: stx tmp
        txa
        sec
        sbc #120 - 96
        sec
        sbc wheel
        jsr name_at_line
        ldx tmp
        .repeat 10, i
        ldy #i
        lda (p),y
        sta CHARS + (C_ABOVE + i*2) * 8,x
        .endrepeat
        inx
        cpx #16
        bne @above
        ldx #0                          ; below: 32 lines
@below: stx tmp
        txa
        clc
        adc #152 - 136
        sec
        sbc wheel
        jsr name_at_line
        ldx tmp
        .repeat 10, i
        ldy #i
        lda (p),y
        sta CHARS + (C_BELOW + i*4) * 8,x
        .endrepeat
        inx
        cpx #32
        bne @below
; the lens: 12 lines, each twice as high; the names pass at one and a half of the speed
        lda wheel                       ; * 3 / 4
        cmp #$80
        ror
        sta tmp+1
        cmp #$80
        ror
        clc
        adc tmp+1
        clc
        adc #2
        eor #$ff
        clc
        adc #1
        sta tmp+1                       ; line of the chosen name in the first line of the lens
        ldx #0
        stx lens_at
@lens:  ldx #0
        lda tmp+1
:       bmi @before
        cmp #12
        bcc @found
        sbc #12
        inx
        bne :-
@before:
        clc
        adc #12
        dex
        cmp #$80                        ; (the sign of the line, not of the name's number)
        bcs @before
@found: cmp #8
        bcs @gap
        sta tmp+3
        txa
        jsr name_line
        jmp :+
@gap:   lda #<blank
        sta p
        lda #>blank
        sta p+1
:       ldx lens_at
        .repeat 10, i
        ldy #i
        lda (p),y
        sta SPRITES + 8*64 + (i / 3) * 64 + (i .mod 3),x
        .endrepeat
        inc tmp+1
        inx
        inx
        inx
        stx lens_at
        cpx #36
        bne @lens
        rts

picture_of:                             ; name A as a picture: p. The last eight are kept.
        sta tmp+2
        and #7
        tax
        lda slot_lo,x
        sta p
        lda slot_hi,x
        sta p+1
        lda slot_item,x
        cmp tmp+2
        bne :+
        rts
:       lda tmp+2
        sta slot_item,x
        ldy #79
        lda #0
:       sta (p),y
        dey
        bpl :-
        ldx tmp+2
        lda name_lo,x
        sta q
        lda name_hi,x
        sta q+1
        lda name_left,x
        sta bits                        ; how far right
        ldy #0
@letter:
        lda (q),y
        sty bytes
        pha
        and #$7f
        tax
        sta mask
        lda #0
        sta r+1
        lda mask
        asl
        rol r+1
        asl
        rol r+1
        asl
        rol r+1
        clc
        adc #<letters
        sta r
        lda r+1
        adc #>letters
        sta r+1
        lda bits
        lsr
        lsr
        lsr
        sta s                           ; byte of the picture
        ldy #0
@line:  lda (r),y
        sty s+1
        sta count
        lda #0
        sta stack
        lda bits
        and #7
        beq @fits
        tax
        lda count
:       lsr
        ror stack
        dex
        bne :-
        sta count
@fits:  ldy s
        lda count
        ora (p),y
        sta (p),y
        iny
        lda stack
        beq :+
        ora (p),y
        sta (p),y
:       lda s
        clc
        adc #10
        sta s
        ldy s+1
        iny
        cpy #8
        bne @line
        ldx mask
        lda letter_width,x
        clc
        adc bits
        sta bits
        ldy bytes
        iny
        pla
        bpl @letter
        rts
slot_lo: .repeat 8, i
        .byte <(NAMES + i*80)
        .endrepeat
slot_hi: .repeat 8, i
        .byte >(NAMES + i*80)
        .endrepeat
slot_item: .res 8
times_10: .byte 0, 10, 20, 30, 40, 50, 60, 70
blank:  .res 10

; ===========================================================================
; The stars: they drift slowly to the left; while the globe turns they rush the other way. They hide behind everything else:
; a star is only drawn into an empty cell. The upper ones are bitmap, the lower ones characters.
; ===========================================================================
STARS_UP = 7
STARS = 16
stars:  ldx #STARS-1
@star:  lda star_shown,x                ; the column where it is now, $ff = hidden
        bmi @move
        tay
        jsr star_cell
        cpx #STARS_UP
        bcs @low
        lda (p),y
        cmp #$bc
        bne @move
        lda #0
        sta (p),y
        jsr star_bits
        lda #0
        sta (q),y
        beq @move
@low:   lda (p),y
        cmp #C_STAR
        bcc @move
        cmp #C_STAR + 8
        bcs @move
        lda #0
        sta (p),y
@move:  ldy star_depth,x                ; nearer ones are faster
        lda #0
        sta tmp+1
        lda drift
        bpl :+
        dec tmp+1
:       sta tmp
@add:   lda star_x,x
        clc
        adc tmp
        sta star_x,x
        lda star_c,x
        adc tmp+1
        sta star_c,x
        dey
        bpl @add
        cmp star_end,x                  ; off the screen: in again on the other side
        bcc @in
        cmp #$80
        lda #0
        bcc :+
        lda star_end,x
        sbc #1                          ; (carry is set)
:       sta star_c,x
@in:    lda #$ff
        sta star_shown,x
        ldy star_c,x
        jsr star_cell
        lda (p),y
        bne @hidden
        tya
        sta star_shown,x
        cpx #STARS_UP
        bcs @char
        lda #$bc
        sta (p),y
        lda star_x,x
        rol
        rol
        rol
        and #3
        sta tmp
        jsr star_bits
        stx tmp+1
        ldx tmp
        lda star_pair,x
        ldx tmp+1
        sta (q),y
        jmp @hidden
@char:  lda star_x,x
        lsr
        lsr
        lsr
        lsr
        lsr
        clc
        adc #C_STAR
        sta (p),y
        lda p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta p+1
        lda star_colour,x
        sta (p),y
@hidden:
        dex
        bmi :+
        jmp @star
:       rts
star_cell:                              ; p = its row on the screen
        lda star_lo,x
        sta p
        lda star_hi,x
        sta p+1
        rts
star_bits:                              ; q + Y = its byte in the bitmap; Y = column
        lda #0
        sta q+1
        tya
        asl
        asl
        asl
        rol q+1
        clc
        adc star_bit_lo,x
        sta q
        lda q+1
        adc star_bit_hi,x
        sta q+1
        ldy #0
        rts
star_lo: .lobytes SCREEN, SCREEN+2*40, SCREEN+3*40, SCREEN+4*40, SCREEN+6*40, SCREEN+8*40, SCREEN+9*40
        .lobytes SCREEN+13*40, SCREEN+19*40, SCREEN+21*40, SCREEN+21*40, SCREEN+22*40, SCREEN+23*40, SCREEN+23*40, SCREEN+24*40, SCREEN+24*40
star_hi: .hibytes SCREEN, SCREEN+2*40, SCREEN+3*40, SCREEN+4*40, SCREEN+6*40, SCREEN+8*40, SCREEN+9*40
        .hibytes SCREEN+13*40, SCREEN+19*40, SCREEN+21*40, SCREEN+21*40, SCREEN+22*40, SCREEN+23*40, SCREEN+23*40, SCREEN+24*40, SCREEN+24*40
star_bit_lo: .lobytes BITMAP+3, BITMAP+2*320+5, BITMAP+3*320+2, BITMAP+4*320+6, BITMAP+6*320+4, BITMAP+8*320+1, BITMAP+9*320+5
star_bit_hi: .hibytes BITMAP+3, BITMAP+2*320+5, BITMAP+3*320+2, BITMAP+4*320+6, BITMAP+6*320+4, BITMAP+8*320+1, BITMAP+9*320+5
star_c: .byte 17, 3, 20, 9, 1, 19, 21,  20, 5, 1, 19, 13, 37, 7, 3, 35
star_x: .byte 0, 64, 128, 30, 200, 90, 160,  10, 90, 150, 220, 40, 70, 180, 120, 250
star_end: .byte 22, 22, 22, 22, 22, 22, 22,  40, 40, 40, 40, 40, 40, 40, 40, 40
star_depth: .byte 0, 1, 0, 2, 0, 1, 0,  0, 1, 2, 0, 1, 0, 2, 1, 0
star_colour: .res STARS_UP
        .byte 6, 3, 1, 6, 3, 6, 1, 3, 6
star_shown: .res STARS, $ff
star_pair: .byte $40, $20, $08, $01
star_line: .res 8

; ===========================================================================
; The country at the lower edge: the old name sinks out of the screen, the new one rises
; ===========================================================================
move_country:
        lda wheel                       ; first the names, one thing after the other
        beq :+
        rts
:       lda item
        clc
        adc first
        tax
        lda item_country,x
        cmp land_is
        beq @rise
        ldy land_pos
        cpy #8
        beq @new
        inc land_pos
        jmp draw_country
@rise:  lda land_pos
        bne :+
        rts
:       dec land_pos
        jmp draw_country
@new:
find_country:                           ; number A: an empty place for it, and where its text is
        sta land_is
        tax                             ; look for its name: the texts lie one after the other
        lda #<countries
        sta land_text
        lda #>countries
        sta land_text+1
@text:  ldy #$ff
:       iny
        lda (land_text),y
        bpl :-
        iny
        sty land_length
        dex
        bmi @found
        tya
        clc
        adc land_text
        sta land_text
        bcc @text
        inc land_text+1
        bcs @text
@found: lda #0                          ; its cells empty
        ldx #24*8
:       sta CHARS + C_LAND*8 - 1,x
        dex
        bne :-
        rts

draw_country:
        lda land_is
        bmi @out
        lda #24                         ; only the cells in the middle that it needs
        sec
        sbc land_length
        lsr
        asl
        asl
        asl
        clc
        adc #<(CHARS + C_LAND*8)
        sta q
        lda #>(CHARS + C_LAND*8)
        adc #0
        sta q+1
        lda #0
        sta tmp                         ; letter
        ldx land_length
@cell:  ldy tmp
        lda (land_text),y
        and #$7f
        asl
        asl
        asl
        clc
        adc #<capitals
        sta p
        lda #>capitals
        adc #0
        sta p+1
        lda p                           ; sunk by so many lines
        sec
        sbc land_pos
        sta p
        bcs :+
        dec p+1
:       ldy #7
@line:  lda (p),y
        cpy land_pos
        bcs :+
        lda #0
:       sta (q),y
        dey
        bpl @line
        lda q
        clc
        adc #8
        sta q
        bcc :+
        inc q+1
:       inc tmp
        dex
        bne @cell
@out:   rts

; ===========================================================================
; Joystick 2 or 1, cursor keys, W A S D, Z X ; /; space, return
; ===========================================================================
.segment "FAR"
sticks:                                 ; A = what the joysticks do. X changes.
        lda $dc00                       ; port 2
        and #$1f
        eor #$1f
        beq @one
        tax
        lda $dc01
        and #$1f
        eor #$1f
        beq @two
        lda $dc00                       ; both at once: a direction of one and the fire of the other is no fire, because a joystick together with a
        and $dc01                       ; key looks the same (down in port 2 and Z, up and F1, left and C, right and B)
        eor #$ff
        and #$1f
        cmp #FIRE
        beq :+
        and #15
:       rts
@one:   lda $dc01
        and #$1f
        eor #$1f
        rts
@two:   txa
        rts
.segment "CODE"
keys:   lda #$ff
        sta $dc00
        inc scanning
        ldx #0
        lda joy_new                     ; pressed since the last time, maybe already let go
        stx joy_new
        beq @now
        sta tmp
        and #15
        beq :+
        stx held
:       lda tmp
        and #FIRE
        beq @joystick
        lda fired
        beq @joystick
        lda #1                          ; (the interrupt has seen it twice)
        sta fired
        bne @joystick                   ; always
@now:   jsr sticks
        sta joy_last                    ; seen: the interrupt must not note the same press again
        sta joy_was                     ; (nor take it for let go, because it has not seen it twice yet: one push went two lines)
        sta tmp
        bne @joystick
        ldx $dc01
        inx
        beq :+
@joystick:
        jmp @have                       ; (whatever is in port 1 looks like keys, so no keyboard now)
:       ldx #KEYS-1
@key:   lda key_column,x
        sta $dc00
        lda $dc01
        eor #$ff
        cpx #2                          ; space and return only alone in their column: with another key there it may be three keys that look
        bcs @any                        ; like four (shift, cursor down and W are RETURN, too)
        cmp key_row,x
        bne :+
        beq @hit                        ; always
@any:   and key_row,x
        beq :+
@hit:   lda key_means,x
        ora tmp
        sta tmp
:       dex
        bpl @key
        lda #$fd                        ; cursor keys: with shift the other way
        sta $dc00
        lda $dc01
        and #$80
        beq @shift
        lda #$bf
        sta $dc00
        lda $dc01
        and #$10
        bne @cursor
@shift: ldx #LEFT
        ldy #UP
        bne :+
@cursor:
        ldx #RIGHT
        ldy #DOWN
:       lda #$fe
        sta $dc00
        lda $dc01
        lsr
        lsr
        lsr
        bcs :+
        pha
        txa
        ora tmp
        sta tmp
        pla
:       asl
        asl
        asl
        bmi @have
        tya
        ora tmp
        sta tmp
@have:  lda #$ff
        sta $dc00
        lda #0
        sta scanning
        lda leaving
        bne @out
        lda tmp                         ; fire, return, space count when they have been up and are down in two pictures: a joystick in port 1 that
        and #FIRE                       ; begins to move while the keyboard is being read looks like a key
        beq :+
        lda fired
        beq :++                         ; (it was down before the menu came)
        dec fired
        bne :++
        inc leaving                     ; the choice has been made
        rts
:       lda #2
        sta fired
:       lda tmp
        and #15
        bne @moved
        sta held
@out:   rts
@moved: ldx #0
        stx idle
.ifndef CART
        stx as_last
.endif
        cmp held
        beq @held
        sta held
        ldx #18
        stx held_time
        bne @go
@held:  lda held_time
        sec
        sbc dt
        sta held_time
        bpl @out
        lda #5                          ; held down: again and again
        sta held_time
@go:    lda number                      ; (only one language here: up and down do nothing)
        sta tmp+1
        lda held
        lsr
        bcs @up
        lsr
        bcs @down
        lsr
        bcs @left
        ldx cont                        ; to the east
        inx
        cpx #CONTINENTS
        bcc :+
        ldx #0
:       lda #48
        bne @enter
@left:  ldx cont
        dex
        bpl :+
        ldx #CONTINENTS-1
:       lda #<-48
@enter: pha
        lda item                        ; the names of this continent roll out first
        sta old_item
        lda first
        sta old_first
        lda number
        sta old_number
        jsr enter
        pla
        sta wheel
        asl                             ; 48 lines = three names: the old one is number -3 or 3 now
        lda #<-3
        bcc :+
        lda #3
:       sta seam
        jmp @list
@down:  dec tmp+1
        beq @stay
        ldx item
        inx
        cpx number
        bcc :+
        ldx #0
:       stx item
        lda seam
        beq :+
        dec seam
:       lda #16
        bne @roll
@up:    dec tmp+1
        beq @stay
        ldx item
        bne :+
        ldx number
:       dex
        stx item
        lda seam
        beq :+
        inc seam
:       lda #<-16
@roll:  clc
        adc wheel
        cmp #64                         ; not too far behind
        bcc :+
        cmp #<-64
        bcs :+
        lda wheel
:       sta wheel
@list:  inc wheel_new
        jmp wanted
@stay:  rts
.segment "EDGE"                        ; space, return, W A S D, Z X ; : / as in the game
key_column: .byte $7f, $fe, $fd, $fd, $fd, $fb, $fd, $fb, $bf, $df, $bf
KEYS = * - key_column
key_row:    .byte $10, $02, $02, $04, $20, $04, $10, $80, $04, $20, $80
key_means:  .byte FIRE, FIRE, UP, LEFT, DOWN, RIGHT, LEFT, RIGHT, UP, UP, DOWN
.segment "CODE"

enter:                                  ; continent X; the same language as before, if it has it
        lda item
        clc
        adc first
        tay
        lda name_lo,y
        sta tmp
        lda name_hi,y
        sta tmp+1
        stx cont
        lda cont_view,x
        sta goal_view
        lda #1
        sta redraw
        lda goal_view
        cmp shown_view
        beq :+
        txa
        pha
        jsr plain
        pla
        tax
:
        lda cont_first,x
        sta first
        tay
        lda cont_count,x
        sta number
        lda #0
        sta item
        ldx number
:       lda name_lo,y
        cmp tmp
        bne :+
        lda name_hi,y
        cmp tmp+1
        beq @same
:       iny
        inc item
        dex
        bne :--
        lda #0
        sta item
@same:  inc wheel_new
        ldx cont
        jsr tune_lead
        jmp wanted

; ===========================================================================
; The drive: flags come while everything else goes on. It speaks the protocol of drive1541.s; the
; times inside a burst are those of fastload.s. A burst needs seven lines without badlines, sprites
; and interrupts: there are enough of them between line 213 and the top of the next picture.
; ===========================================================================
.ifdef CART
stream  = nothing_to_do
slow_later = nothing_to_do
slow_first = nothing_to_do
nothing_to_do: rts
.else
stream: lda wire
        bmi @out
        bne @go
        jsr choose_pack
        bcs @none
        jsr ask
        lda wire
        bmi @out
@go:    cmp #1
        bne @receive
        bit SERIAL                      ; ready?
        bvs @ready
        lda patience
        clc
        adc dt
        sta patience
        cmp #240
        bcc @out
        lda #$80                        ; nothing for almost five seconds: no flags then
        sta wire
@out:   rts
@none:  jmp drive_rest
@ready: lda #2
        sta wire
        lda #33
        sta burst
        lda #0
        sta sum
        lda #<SECTOR
        sta into
        lda #>SECTOR
        sta into+1
@receive:
        jsr room
        bcs @out
        jsr one_burst
        dec burst
        bne @receive
        jmp sector_here

.segment "FAR"
room:                                   ; carry clear: there is room for a burst now
        lda $d011
        bpl @upper
        lda top_on                      ; lines 256 to 311: a sprite that hangs above line 56 (the flag comes or goes) is read there, too
        beq @yes
        lda top
        cmp #FLAG_Y - 1
        bcc @low
        cmp #96
        bcc @yes
@low:   lda $d012
        cmp quiet
        rts
@upper: lda $d012
        cmp #213
        bcs @yes
        cmp quiet
        rts
@yes:   clc
        rts
.segment "BURST"
one_burst:
        sei
        tsx
        stx stack
        ldx #7                          ; the eight bytes go to the bottom of the stack page
        txs
        ldy #0
        ldx #DATA_LO
@burst: lda $d012                       ; the badlines are lines 51, 59, ... 243
        and #7
        cmp #3
        bne @burst
        nop
        nop
        stx SERIAL                      ; 0: the drive locks on to these edges
        dec a:unused
        sty SERIAL                      ; 10
        nop
        nop
        stx SERIAL                      ; 18
        nop
        nop
        sty SERIAL                      ; 26
        lda #$47
        sta count
        nop
        nop
@byte:  lda SERIAL                      ; 39; 50 cycles for each byte
        lsr
        lsr
        eor SERIAL                      ; + 8
        lsr
        lsr
        dec count
        bit count                       ; V until the eighth byte
        eor SERIAL                      ; + 24
        lsr
        lsr
        eor SERIAL                      ; + 32
        pha
        eor a:unused
        sta a:unused
        bvs @byte
        .assert >* = >@byte, error, "the loop must not cross a page"
        ldx stack
        txs
        cli
        ldx #7
:       lda $0100,x
        sta (into),y
        iny
        dex
        bpl :-
        lda into
        clc
        adc #8
        sta into
        bcc :+
        inc into+1
:       rts
unused: .byte 0
.segment "CODE"

drive_rest:                             ; all flags are here: the drive may switch its motor and light off, until the next command
        lda resting                     ; (once)
        bne @out
        ldx #CONTINENTS-1
:       lda state,x
        cmp #2
        bcc @out
        dex
        bpl :-
        lda #$ff
        jsr send_byte
        lda #0
        sta SERIAL
        inc resting
@out:   rts
resting: .byte 0

choose_pack:                            ; X = pack = a continent that should be loaded; carry set: none
        ldx cont
        lda state,x
        cmp #2
        bcc @this
        lda leaving
        bne @none
        lda idle                        ; nobody touches anything: the others too, the nearest first
        cmp #60
        bcc @none
        ldy #CONTINENTS-1
@next:  lda cont
        clc
        adc neighbours,y
        cmp #CONTINENTS
        bcc :+
        sbc #CONTINENTS
:       tax
        lda state,x
        cmp #2
        bcc @this
        dey
        bpl @next
@none:  sec
        rts
@this:  stx pack
        clc
        rts
neighbours: .byte 0, 3, 4, 2, 5, 1

ask:    ldx pack                        ; the next sector of this file
        lda state,x
        bne @go_on
        lda blocks + F_FLAGS,x
        bne :+
        lda #3                          ; there is no such file
        sta state,x
        rts
:       lda first_t + F_FLAGS,x
        sta track,x
        lda first_s + F_FLAGS,x
        sta sector,x
        lda base_lo,x
        sta place_lo,x
        lda base_hi,x
        sta place_hi,x
        lda #0
        sta begun,x
        lda #1
        sta state,x
@go_on: lda track,x
        jsr send_byte
        ldx pack
        lda sector,x
        ora #$20                        ; only this one, please
        ora again
        jsr send_byte
        lda #0
        sta again
        sta patience
        sta SERIAL
        lda #1
        sta wire
        ldx #0                          ; it answers "busy" at once
:       bit SERIAL
        bvc :+
        dex
        bne :-
        lda #$80
        sta wire
:       rts

; SECTOR: 0-3 the header (8, checksum, sector, track), 4 = 7, 5-260 the sector, 261 its checksum
sector_here:
        lda #0
        sta wire
        ldx pack
        lda SECTOR+4
        cmp #7
        bne @bad
        lda SECTOR+3
        cmp track,x
        bne @bad
        lda SECTOR+2
        cmp sector,x
        bne @bad
        lda #0
        tay
:       eor SECTOR+5,y
        iny
        bne :-
        cmp SECTOR+261
        beq @good
@bad:   lda #$80
        sta again
        inc errors
        lda errors
        cmp #16
        bcc :+
        lda #$80
        sta wire
:       rts
@good:  lda #0                          ; (only errors one after the other count)
        sta errors
        lda place_lo,x
        sta q
        lda place_hi,x
        sta q+1
        ldy #2                          ; the first two bytes of a file are its address
        lda begun,x
        bne :+
        ldy #4
:       inc begun,x
        lda SECTOR+5
        sta track,x
        bne @full
        lda SECTOR+6                    ; the last sector: index of its last byte
        clc
        adc #1
        bne :+
@full:  lda #0
:       sta tmp                         ; behind the last byte, 0 = 256
        lda SECTOR+6
        sta sector,x
        lda q                           ; q - Y, so that Y counts for both
        sty tmp+1
        sec
        sbc tmp+1
        sta q
        bcs :+
        dec q+1
:       lda SECTOR+5,y
        sta (q),y
        iny
        cpy tmp
        bne :-
        tya                             ; Y = 0: 256
        clc
        adc q
        sta place_lo,x
        lda q+1
        adc #0
        cpy #0
        bne :+
        clc
        adc #1
:       sta place_hi,x
        lda track,x
        bne :+
        lda #2                          ; all here
        sta state,x
:       rts

.endif
.ifndef CART
state:  .res CONTINENTS                 ; 0 = not here, 1 = on its way, 2 = here, 3 = there is none
.else
state:  .res CONTINENTS, 2
.endif
track:  .res CONTINENTS
sector: .res CONTINENTS
place_lo: .res CONTINENTS
place_hi: .res CONTINENTS
begun:  .res CONTINENTS
base_lo: .res CONTINENTS
base_hi: .res CONTINENTS

.ifndef CART
; --- another drive than a 1541: the KERNAL loads, and nothing moves meanwhile ---
slow_first:                             ; before the picture is there: if it takes no time, get everything
        lda #$ff
        sta $dd04
        sta $dd05
        sta $dd06
        sta $dd07
        lda #$11
        sta $dd0e
        lda #$51                        ; timer B counts timer A: 65 ms
        sta $dd0f
        ldx cont
        jsr slow_load
        lda $dd06
        cmp #$ff - 3
        bcc @out
        ldx #CONTINENTS-1
:       txa
        pha
        lda state,x
        bne :+
        jsr slow_load
:       pla
        tax
        dex
        bpl :--
@out:   rts
slow_later:
        ldx cont
        lda state,x
        bne @out
.ifndef CART
        lda as_last                     ; nobody has touched anything, and the menu will go on by itself: no pause in which it does not see that somebody does
        bne @out
.endif
        lda way                         ; when all has come to rest
        ora wheel
        bne @out
        lda idle
        cmp #40
        bcc @out
        lda redraw
        bne @out
        sei
        jsr tune_hush
        lda #0
        sta $d01a
        jsr freeze
        ldx cont
        jsr slow_load
        lda #$ff                        ; "freeze" has put the globe into the characters of the country's name, too: clear them all, it rises again
        sta land_is
        lda #8
        sta land_pos
        jsr upper_half
        lda #0                          ; the globe's upper half has gone: draw everything
        sta drawn
        lda shown_view
        jsr begin_draw
@row:   jsr one_row
        lda draw_row
        cmp #14
        bne @row
        lda #1
        sta redraw
        jsr draw_country
        inc flag_new
        inc wheel_new
        lda frame
        sta last
        jmp begin_picture
@out:   rts
slow_load:                              ; the flags of continent X
        stx pack
        lda #3
        sta state,x
        lda base_lo,x
        sta place_lo,x
        lda base_hi,x
        sta place_hi,x
        lda #$37
        sta $01
        lda pack_name_at,x
        clc
        adc #<pack_names
        sta q
        lda #0
        adc #>pack_names
        tay
        lda pack_name_at+1,x
        sec
        sbc pack_name_at,x
        ldx q
        jsr $ffbd                       ; SETNAM
        lda #1
        ldx device
        ldy #0                          ; to the address in X and Y
        jsr $ffba                       ; SETLFS
        ldy pack
        ldx place_lo,y
        lda place_hi,y
        tay
        lda #0
        jsr $ffd5                       ; LOAD
        sei
        bcs :+
        ldx pack
        lda #2
        sta state,x
:       lda #$35
        sta $01
        lda #$7f
        sta $dc0d
        lda $dc0d
        rts
pack_names:                             ; as in src/fastload.s
pack_1: .byte "FLAGS-N.AMERICA", FILE_SUFFIX
pack_2: .byte "FLAGS-S.AMERICA", FILE_SUFFIX
pack_3: .byte "FLAGS-EUROPE", FILE_SUFFIX
pack_4: .byte "FLAGS-AFRICA", FILE_SUFFIX
pack_5: .byte "FLAGS-ASIA", FILE_SUFFIX
pack_6: .byte "FLAGS-OCEANIA", FILE_SUFFIX
pack_7:
pack_name_at: .byte 0, pack_2 - pack_names, pack_3 - pack_names, pack_4 - pack_names, pack_5 - pack_names, pack_6 - pack_names, pack_7 - pack_names
.endif

; ===========================================================================
; The choice has been made
; ===========================================================================
finish: lda #1
        sta silent
        jsr tune_hush
        lda wire                        ; let the drive finish its sector
        beq @still
        bmi @still
        lda #1
        sta dt
        jsr stream
        lda frame
:       cmp frame
        beq :-
        bne finish
@still: sei
.ifdef CART
        lda item
        clc
        adc first
        tax
        lda item_language,x
        ldx cont
        ldy item
        jmp BOOT_INTRO
.else
        lda #0
        sta $d01a
        jsr freeze
        lda item
        clc
        adc first
        tax
        txa
        ora #$80
        sta place_no
        lda item_language,x
        jsr langs_there
goes_on: ldx #F_SAVE                     ; the next job: the introduction, which goes on with the game; without one the game
        ldy #F_GAME
        lda fast
        beq :+                          ; (nobody has read the directory)
        lda blocks + F_INTRO
        beq :++
:       ldx #F_INTRO
        ldy #F_INTRO
:       stx load_from
        sty load_to
        lda #1
        sta langs_todo
        lda fast
        beq :+
        jmp langs_fast
:       lda #$37
        sta $01
        lda #$81
        sta $dc0d
        cli
        jmp stage2
.endif

.ifndef CART
langs_there:                            ; language A. What brings it waits behind the I/O chips: to its place
        pha
        lda #$34
        sta $01
        ldy #LANGS_PAGES
        ldx #0
langs_from: lda LANGS_WAIT,x
@to:    sta LANGS_RUN,x
        inx
        bne langs_from
        inc langs_from+2
        inc @to+2
        dey
        bne langs_from
        lda #$35
        sta $01
        pla
        sta langs_number
        sta language
        rts
.segment "ONCE"
; --- without the globe: the loader's picture stays, the language is that of the last time. If nobody has chosen one, or it would have to come from the
; other side of the disk: Hungarian (src/langload.s) ---
at_once:
        lda #0
        sta MARK_AT                     ; only once
        lda #<__LANGS_LOAD__            ; (it has not been moved yet)
        sta langs_from + 1
        lda #>__LANGS_LOAD__
        sta langs_from + 2
        jsr saved_item
        bcc :+
        ldy #HOME_ITEM
:       tya
        ora #$80
        sta place_no
        ldx #CONTINENTS                 ; its instrument is that of the continent, the last one that does not begin behind the line
:       dex
        tya
        sec
        sbc cont_first,x
        bcc :-
        stx cont
        lda item_language,y
        pha
        ldx #0                          ; the names and letters of the countries: to their place, and the tune for the introduction
:       .repeat 3, i
        lda __TUNE_LOAD__ + i*$100,x
        sta $c600 + i*$100,x
        .endrepeat
        .repeat 3, i
        lda __FAR_LOAD__ + i*$100,x
        sta $fc00 + i*$100,x
        .endrepeat
        lda __FAR_LOAD__ + $2fa,x       ; (not over the vectors)
        sta $fc00 + $2fa,x
        inx
        bne :-
        lda item_country,y              ; its country stands above the bar
        jsr find_country                ; (land_pos is 0: it has risen)
        jsr draw_country
        ldx cont
        jsr tune_lead
        ldx #23
:       txa
        clc
        adc #C_LAND
        sta SCREEN + 20*40 + 8,x
        lda #1
        sta COLOURS + 20*40 + 8,x
        dex
        bpl :-
        pla
        jsr langs_there
        inc langs_at_once
        lda #$1b
        sta $d011
        jmp goes_on
fast_mark: start_mark
.segment "CODE"
; --- the choice of the last time, the first byte of SAVED: the line of the menu + $80, or in files of older versions the number of the language;
; $ff if there is none. Y = line, carry set: none ---
saved_item:
        lda SAVED + 1
        cmp #'S'
        bne @none
        lda SAVED
        bpl @old
        and #$7f
        tay
        cpy #ITEMS
        rts
@old:   ldy #0
:       lda item_language,y
        cmp SAVED
        beq @found
        iny
        cpy #ITEMS
        bne :-
@none:  sec
        rts
@found: clc
        rts
; --- the menu begins there, and goes on by itself after some seconds
; if nobody touches anything ---
SAVED = $0334
AS_BEFORE = 200                         ; frames
saved_choice:
        ldx #FIRST_CONTINENT
        jsr saved_item
        bcs @out
        ldx #CONTINENTS
:       dex                             ; the last continent that does not begin behind it
        tya
        sec
        sbc cont_first,x
        bcc :-
        sta first_item
        inc as_last
@out:   rts
as_before:
        lda as_last
        beq :+
        lda idle
        cmp #AS_BEFORE
        bcc :+
        lda #0
        sta as_last
        inc leaving
:       rts
first_item: .byte FIRST_ITEM
as_last:  .byte 0
freeze:                                 ; everything becomes characters, so that nobody needs to look after the picture
        lda #0
        sta $d015
        sta $d011
        ldx #111
:       .repeat 7, i
        lda BITMAP + (GLOBE_ROW + i) * 320 + GLOBE_COL * 8,x
        sta CHARS + (C_TOP + i*14) * 8,x
        .endrepeat
        dex
        bpl :-
        ldx #87
:       lda title,x
        sta CHARS + C_TITLE*8,x
        dex
        bpl :-
        ldx #0
        txa
:       sta SCREEN,x                    ; the upper half empty, and the lists of names
        sta SCREEN + $e0,x
        inx
        bne :-
        ldx #9
:       sta SCREEN + 12*40 + LIST_COL,x
        sta SCREEN + 13*40 + LIST_COL,x
        sta SCREEN + 19*40 + LIST_COL,x
        sta SCREEN + 20*40 + LIST_COL,x
        sta SCREEN + 21*40 + LIST_COL,x
        sta SCREEN + 22*40 + LIST_COL,x
        dex
        bpl :-
        ldx #23
:       sta SCREEN + 24*40 + 8,x        ; no country
        dex
        bpl :-
        sta SCREEN + 13*40 + 38         ; no arrows any more
        sta SCREEN + 19*40 + 38
        sta SCREEN + 20*40 + 7
        sta SCREEN + 20*40 + 10
        ldx #10                         ; (the heading as small as the name now)
:       txa
        clc
        adc #C_TITLE
        sta SCREEN + 44,x
        lda #5
        sta COLOURS + 44,x
        dex
        bpl :-
        ldx #13
:       txa
        clc
        adc #C_TOP
        .repeat 7, i
        sta SCREEN + (GLOBE_ROW + i) * 40 + GLOBE_COL,x
        clc
        adc #14
        .endrepeat
        .repeat 7, i
        lda COLOURS + (GLOBE_ROW + i) * 40 + GLOBE_COL,x
        ora #8
        sta COLOURS + (GLOBE_ROW + i) * 40 + GLOBE_COL,x
        .endrepeat
        dex
        bmi :+
        jmp :-
:       lda item                        ; the name in the middle of the lens
        clc
        adc first
        jsr picture_of
        ldx #0
@column:
        txa
        asl
        asl
        asl
        clc
        adc #<(CHARS + C_NAME*8)
        sta q
        lda #>(CHARS + C_NAME*8)
        adc #0
        sta q+1
        stx tmp
        ldy #0
@line:  sty tmp+1
        lda times_10,y
        clc
        adc tmp
        tay
        lda (p),y
        ldy tmp+1
        sta (q),y
        iny
        cpy #8
        bne @line
        txa
        clc
        adc #C_NAME
        sta SCREEN + 16*40 + LIST_COL,x
        lda #1
        sta COLOURS + 16*40 + LIST_COL,x
        inx
        cpx #10
        bne @column
        ldx #0                          ; characters for the bar: 0 to 8 columns lit
        ldy #0
@glyph: lda #0                          ; a thin one: it stands close to the text above it and the key below it
        sta CHARS + C_BAR*8,y
        sta CHARS + C_BAR*8 + 1,y
        sta CHARS + C_BAR*8 + 6,y
        sta CHARS + C_BAR*8 + 7,y
        lda #$ff
        sta CHARS + C_BAR*8 + 2,y
        sta CHARS + C_BAR*8 + 5,y
        lda lit,x
        sta CHARS + C_BAR*8 + 3,y
        sta CHARS + C_BAR*8 + 4,y
        tya
        clc
        adc #8
        tay
        inx
        cpx #9
        bne @glyph
        ldx #7                          ; and the dots for a drive that is slow
:       lda dot,x
        sta CHARS + (C_BAR + 9) * 8,x
        dex
        bpl :-
        lda #C_BAR + 9
        sta dots
        lda #7
        ldx #19
:       sta COLOURS + (BAR - SCREEN),x
        dex
        bpl :-
        lda #$0c
        sta $d018
        lda #$1b
        sta $d011
        rts
dot:    .byte 0, 0, 0, 0, 0, $18, $18, 0
lit:    .byte 0, $80, $c0, $e0, $f0, $f8, $fc, $fe, $ff
.endif

.ifndef CART
.import __LANGS_LOAD__
.include "langload.s"
LANGS_PAGES = >(langs_end - LANGS_RUN + $ff)
.segment "CODE"
.endif

; ===========================================================================
sea:    .incbin "globe-sea.bin"
land:   .incbin "globe-land.bin"
.segment "ONCE"
near:   .incbin "globe-near.bin"
map:    .incbin "globe-map.bin"
sprites: .incbin "globe-sprites.bin"
