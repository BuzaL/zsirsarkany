; ---------------------------------------------------------------------------
; The opening picture (gfx/title/, packed by tools/titlepic.js) and the way between it and the
; menu: cell by cell, in an order that looks random. The picture is a multicolour bitmap at
; $4000, where the characters are otherwise. Meanwhile the fixed characters wait where the live
; sprites are: nothing else is drawn while the picture is shown.
; ---------------------------------------------------------------------------
LONG_BITS  = 3                  ; the packer's settings, see src/unpack.s
SHORT_BITS = 3
.ifndef TAPE
.include "title.inc"
.include "../decrunch.inc"
.endif
FIXED_CHARS  = $4000 + SPR_LIVE * 64 ; the first DYN characters, while the picture is there
MENU_FRAMES  = 752              ; 15 seconds without anybody: from the menu back to the picture
SHOW_FRAMES  = 251              ; 5 seconds for the picture
CELLS        = 40               ; per frame
LAG          = 8                ; frames between a cell's dark and its bright step
FADE_FRAMES  = 1023 / CELLS + 1 + LAG
.assert FADE_FRAMES < 128, error, "the fade takes too long"

.segment "PACKED"
.ifndef TAPE                            ; (from tape the picture comes before the game: src/tape2.s)
picture_packed: .incbin "title.bin"
.endif

.segment "ZEROPAGE"
fade:         .res 1            ; frames of the running fade, 0 = none
fade_out:     .res 1            ; 1 = towards black
fade_level:   .res 1            ; of the cell being set: 0 black, 1 dark, 2 bright
fade_picture: .res 1            ; 1 = cells of the picture, 0 = characters
walk_lo:      .res 2            ; two walks through all cells, one LAG frames behind the other
walk_hi:      .res 2
idle:         .res 2            ; frames without anybody touching anything

.segment "LATE"
dark: .byte 0, 12, 9, 14, 6, 11, 0, 8, 9, 0, 2, 0, 11, 5, 6, 12

.segment "CODE"
.ifndef TAPE
; --- unpacking ----------------------------------------------------------------------
.proc unpack                            ; src, dst and the offset tables are set
QUIET = $d03f                   ; there is no such register
.assert >QUIET = $d0, error, "only the low byte changes (first_screen)"
.segment "ZEROPAGE"
src:          .res 2            ; the decruncher's variables
dst:          .res 2
bitbuf:       .res 1
from:         .res 2
len:          .res 2
offs:         .res 2
class:        .res 1
.segment "CODE"
        lda #$80
        sta bitbuf
        ldy #0
        decrunch_main
finish: rts
        decrunch_subs
copy_literals = copy
getbyte: lda (src),y                    ; the packed data lies behind the KERNAL, where RAM is always visible
stripes: sta QUIET                      ; at the start $d020: the screen is black, so the border shows that the machine is working. When the
                                        ; picture comes back later that would look like a reset
        inc src
        bne :+
        inc src + 1
:       rts
.endproc
offset_width  = bm_path         ; nothing is shot while the picture is there
offset_lo     = offset_width + 16
offset_hi     = offset_lo + 16
tables0: picture_tables0
tables1: picture_tables1
.endif

.ifdef WITH_PICTURE
.proc picture_open                      ; a black screen, everything ready to fade in
        jsr blank
        jsr more_letters                ; what the name means, in the lower border: as long as the letters are still there
        jsr hud_clear
        lda #<name_text
        sta q
        lda #>name_text
        sta q+1
        ldx #24
        jsr hud_text
        ldx #0
:       .repeat 4, i
        lda CHARSET + i*$100,x
        sta FIXED_CHARS + i*$100,x
        .endrepeat
        inx
        bne :-
.ifdef CART
        jsr cart_picture
.else
        ldx #47
:       lda tables0,x
        sta offset_width,x
        dex
        bpl :-
        lda #<(picture_packed + PICTURE_PART0)
        sta unpack::src
        lda #>(picture_packed + PICTURE_PART0)
        sta unpack::src+1
        lda #<CHARSET
        sta unpack::dst
        lda #>CHARSET
        sta unpack::dst+1
        jsr unpack
        ldx #47
:       lda tables1,x
        sta offset_width,x
        dex
        bpl :-
        lda #<(picture_packed + PICTURE_PART1)
        sta unpack::src
        lda #>(picture_packed + PICTURE_PART1)
        sta unpack::src+1
        lda #<STILL                     ; both kinds of colours; they come to the screen cell by cell
        sta unpack::dst
        lda #>STILL
        sta unpack::dst+1
        jsr unpack
        lda #<unpack::QUIET             ; that was the start
        sta unpack::stripes + 1
.endif
        lda #0                          ; (the interrupt sees to the border)
        jsr fill_screen
        lda #((SCREEN & $3c00) >> 6)    ; bitmap at $4000
        sta charset_bits
        sta $d018
        lda #$d8                        ; multicolour
        sta $d016
        lda #$3b
        sta screen_mode
        sta $d011
        lda #S_PICTURE
        sta state
        jsr caption
        lda #0
        sta closed
.ifndef TAPE
        sta table_half                  ; (it lay where the picture is now)
.endif
        lda #$ff                        ; only the sprites in the lower border
        sta sprites_low
        ldx #1
        stx fade_picture
        dex
        jmp fade_start
.endproc

.else
.proc picture_open                      ; only once, at the start: the menu
        ldx #0
:       .repeat 4, i
        lda CHARSET + i*$100,x
        sta FIXED_CHARS + i*$100,x
        .endrepeat
        inx
        bne :-
        lda #S_PICTURE
        sta state
        bne menu_open                   ; always
.endproc
.endif

.proc blank                             ; dark, no sprites, borders closed
        lda #$0b
        sta screen_mode
        sta $d011
        lda #0
        sta $d015
        sta sprites_low
        sta sprites_top
        sta $d020
        sta $d021
        sta border
        lda #1
        sta closed
        rts
.endproc

.ifdef WITH_PICTURE
.proc caption                           ; its colour follows the picture's fade
        lda fade
        ldx fade_out
        beq :+
        sec
        sbc #FADE_FRAMES
        eor #$ff
        adc #0                          ; (carry is clear, or fade was FADE_FRAMES)
:       lsr
        lsr
        lsr
        tax
        lda #0
        cpx #3
        bcs :+
        lda caption_colours,x
:       ldx #7
:       sta hud_colour+8,x
        dex
        bpl :-
        rts
caption_colours: .byte 15, 12, 11
.endproc

.proc picture_frame
        jsr f7_note
        jsr caption
        lda fade
        beq show
        jsr fade_step
        lda fade_out
        bne :+
        lda pressed                     ; impatient: away as soon as it is all there
        ora pressed+1
        ora stop_key
        ora f7_hit
        beq out
        lda #$7f
        sta idle+1
        bne out
:       lda fade
        bne out
        beq menu_open                   ; always; it has faded out
show:   jsr anybody
        bne leave
        jsr idle_long
        bcc out
leave:  ldx #1
        jsr fade_start
out:    rts
.endproc

.else
picture_frame = table_frame
.endif

.segment "CODE2"
.proc copy_sets                         ; the fixed characters of the first set into the others; X = 0
:       .repeat 4, i
        lda CHARSET + i*$100,x
        sta CHARSET + $800 + i*$100,x
        sta CHARSET + $1000 + i*$100,x
        sta CHARSET + $1800 + i*$100,x
        .endrepeat
        inx
        bne :-
        rts
.endproc
.segment "CODE"

; --- the menu -------------------------------------------------------------------------
; From anywhere: builds up the menu in the dark and lets it fade in.
.proc menu_open
        jsr blank
        lda state                       ; from a game: they are all still there
        cmp #S_PICTURE
        bne kept
.macro old_letters
        ldx #0                          ; four copies of the fixed characters
:       .repeat 4, i
        lda FIXED_CHARS + i*$100,x
        sta CHARSET + i*$100,x
        .endrepeat
        lda #0                          ; they lay on the live sprites, whose last rows are never drawn
        sta FIXED_CHARS,x
        sta FIXED_CHARS + $100,x
        inx
        bne :-
        jsr copy_sets
        jsr forget_pictures             ; the live sprites have to be drawn again
.endmacro
.ifdef CART
        jsr letters_back
.else
        old_letters
.endif
kept:
.ifndef TAPE
        jsr wish
.endif
        lda #0
        sta $7fff                       ; what the VIC shows in the opened borders
        lda #$c8
        sta $d016
        jsr hud_clear
        lda #ARRIVE_FROM                ; the dragons fly in
        sta arrive
        lda #$ff
        sta split_colour
        jsr title_start
.ifdef CART
        jsr cart_show                   ; (behind title_start, which may have unpacked another dragon in its place)
.endif
        ldx #0                          ; keep the colours for the fade, show none yet
        txa
        jsr fill_screen::fill_colours
        jsr hud_darken
        lda set_bits
        sta $d018
        lda #$ff
        sta $d015
        sta sprites_low
        sta sprites_top
        lda #0
        sta closed
        sta fade_picture
        sta stick                       ; what has led here is not for the lines of the menu, too
        lda #STICK_WAITS
        sta stick_line
        lda #$1b
        sta screen_mode
        sta $d011
        ldx #0
        beq fade_start                  ; always
.endproc
.ifdef CART
.proc letters_back                      ; (cart.s wants them, too)
        old_letters
        rts
.endproc
.endif

.proc hud_darken                        ; the score lines take one step towards black
        ldx #15
:       ldy hud_colour,x
        lda dark,y
        sta hud_colour,x
        dex
        bpl :-
        rts
.endproc

.proc anybody                           ; zero flag clear: somebody touches something
        lda input
        ora input+1
        ora stop_key
        ora f7_hit
        ora space_hit
        beq :+
        ldx #0
        stx idle
        stx idle+1
        cmp #0
:       rts
.endproc

.proc idle_long                         ; carry set when the time is up
        inc idle
        bne :+
        inc idle+1
:       lda idle
        ldx fade_picture
        bne :+
        cmp #<MENU_FRAMES
        lda idle+1
        sbc #>MENU_FRAMES
        rts
:       cmp #<SHOW_FRAMES
        lda idle+1
        sbc #>SHOW_FRAMES
        rts
.endproc

; --- fading ---------------------------------------------------------------------------
.proc fade_start                        ; X = 0: from black, 1: to black
        stx fade_out
        lda #FADE_FRAMES
        sta fade
        lda #1
        sta walk_lo
        sta walk_lo+1
        lda #0
        sta walk_hi
        sta walk_hi+1
        sta idle
        sta idle+1
        rts
.endproc

.proc fade_step                         ; once per frame while fade > 0
        lda #0
        sta p
        sta r
        sta bk
        sta bc
        lda #1                          ; the first walk makes cells dark
        sta fade_level
        ldx #0
        lda fade
        cmp #LAG
        bcc :+
        jsr walk
:       lda #0                          ; the second one bright, or black
        ldx fade_out
        bne :+
        lda #2
:       sta fade_level
        ldx #1
        lda fade
        cmp #FADE_FRAMES - LAG + 1
        bcs :+
        jsr walk
:       dec fade
        rts
.endproc

.proc walk                              ; X = 0, 1: CELLS cells
        lda #CELLS
        sta count
next:   ldy walk_lo,x
        jsr cell
        lsr walk_hi,x                   ; a shift register that visits 1...1023 once
        ror walk_lo,x
        bcc :+
        lda walk_lo,x
        eor #$40
        sta walk_lo,x
        lda walk_hi,x
        eor #$02
        sta walk_hi,x
:       ldy walk_lo,x
        dey
        bne :+
        lda walk_hi,x
        bne :+
        sta walk_lo,x                   ; back at the beginning: only cell 0 is left, stay there
:       dec count
        bne next
        rts
.endproc

.proc cell                              ; walk X, Y = low byte of the place; keeps X
        lda walk_hi,x
        cmp #3
        bcc :+
        cpy #$e8
        bcs none
:       ora #>COLOURS
        sta r+1
        and #3
        ora #>STILL_COLOURS
        sta bc+1
        stx save_x
        lda fade_level
        beq put
        lda (bc),y
        ldx fade_level
        dex
        bne put
        and #15
        tax
        lda dark,x
put:    sta (r),y
        lda fade_picture
        beq done
        ldx save_x                      ; the picture has two more colours in every cell
        lda walk_hi,x
        ora #>SCREEN
        sta p+1
        and #3
        ora #>STILL
        sta bk+1
        lda fade_level
        beq put2
        lda (bk),y
        ldx fade_level
        dex
        bne put2
        pha
        and #15
        tax
        lda dark,x
        sta tmp
        pla
        lsr
        lsr
        lsr
        lsr
        tax
        lda dark,x
        asl
        asl
        asl
        asl
        ora tmp
put2:   sta (p),y
done:   ldx save_x
none:   rts
.endproc
