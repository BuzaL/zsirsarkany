; ---------------------------------------------------------------------------
; Ending A2, the three awards (rocks smashed, falls survived, grease eaten). AWARDS = 1: things, 3: badges; awards.py makes gen/awards1 and gen/awards3.
; When the family is in the picture, there are three parts above it: rows 0-5 a picture in many colours, rows 6-7 the numbers, letters twice as big,
; and row 8 the awards' names. Everything is drawn while it is black on black or while nothing is to be seen: an award arrives by getting its
; colours, all of them below one picture, so none is ever seen half done. What a2.s calls:
;   award_letters   once, before the film begins: letters and big digits
;   award_place     main program, while the star's light hides everything: the three parts, no dots yet
;   award_dots      main program, again and again: the dots, once, as soon as the sky is dark
;   ev_medal        event: award A is on its way, HIT pictures later it is there
;   move_awards     once a picture, below it
; ---------------------------------------------------------------------------
.include "awards.inc"           ; (gen/awards1 or gen/awards3)
LETTERS   = $6800               ; characters; the place is free when place_first has moved the fire
BIG       = 64                  ; the first big digit's four characters: above left, right, below left, right
bright_s  = $cb00               ; the awards in brighter colours: screen, $d800
bright_c  = $cc00
GLEAM     = 5                   ; the sprites
ALL_CELLS = AWARD_CELLS + AWARD_STARS
SHOWN     = HIT + 12            ; all its colours are there

.segment "ZEROPAGE"
aw_n:         .res 1            ; which one, -1 = none
aw_t:         .res 1            ; its time
aw_dots:      .res 1            ; the dots are drawn
aw_rest:      .res 1            ; time of what they do when they are there
aw_who:       .res 1
aw_z:         .res 4

text_from     = p_t
text_to       = p_t + 2

.segment "FLOOR"
aw_dots_a:    .incbin "dots-a.bin"
aw_cells:     .incbin "cells.bin"
.segment "FIRE"                 ; (moved with the fire)
aw_dots_b     = MOVED + * - CHARS
              .incbin "dots-b.bin"
aw_colour     = MOVED + * - CHARS
              .incbin "colour.bin"
.segment "FLOOR"
aw_screen:    .incbin "screen.bin"
.segment "CODE2"
aw_first:     .byte FIRST_CELLS
aw_x:         .byte 56 + 12, 160 + 12, <(264 + 12)      ; a sprite in the middle of an award
AW_Y          = TOP + 24 - 10
middle_of:    .byte 7, 20, 33   ; its column
name_from:    .byte 1, 14, 27   ; the columns for its name: 12, one more at the most
name_ink:     .byte 6, 4, 3, 1, 7  ; (below 8: see do_letters)
count_what:   .byte film_rocks - FILM_INFO, film_falls - FILM_INFO, film_grease - FILM_INFO

.segment "INIT2"                ; (lies where the screen will be)
.proc award_letters
        ldx #0
:       lda film_text + 1,x     ; letter n is character n
        sta LETTERS + 8,x
        lda film_text + 257,x
        sta LETTERS + 8 + 256,x
        inx
        bne :-
:       lda #0                  ; no letter
        sta LETTERS,x
        inx
        cpx #8
        bne :-
        lda #0                  ; the places are stored as steps
        tax
        clc
:       adc aw_cells,x
        sta aw_cells,x
        clc
        inx
        cpx #ALL_CELLS
        bne :-
        ldx #<-1
        stx aw_n
        inx                     ; the digits, twice as big, with rounded corners
        lda #<(LETTERS + BIG * 8)
        sta glyph_at
        lda #>(LETTERS + BIG * 8)
        sta glyph_at+1
digit:  lda digit_char,x
        jsr find_text::times_8
        ldy #0
line:   sty l_t
        lda #0                  ; the line above, this one, the one below
        cpy #0
        beq :+
        dey
        lda (text_at),y
        iny
:       sta l_t+1
        lda (text_at),y
        sta l_t+2
        iny
        lda #0
        cpy #8
        bcs :+
        lda (text_at),y
:       sta l_t+3
        lda l_t+1
        jsr half
        lda l_t+3
        jsr half
        ldy l_t
        iny
        cpy #8
        bcc line
        inx
        cpx #10
        bne digit
        rts
; A = the line next to this half. A dot gets what is there and at its side, if these two are the same and the other two are not
half:   sta aw_z
        eor l_t+2
        sta aw_z+1              ; what may change
        lda l_t+1
        eor l_t+3
        sta aw_z+2              ; above and below differ
        lda l_t+2
        asl
        sta aw_z+3
        lda l_t+2
        lsr
        eor aw_z+3
        and aw_z+2
        and aw_z+1
        sta aw_z+2              ; ... left and right, too, and this is a corner: it changes at one of its sides
        lda l_t+2
        lsr
        eor aw_z
        eor #$ff
        and aw_z+2              ; the left one is like the line next to it
        eor l_t+2
        sta l_t+4
        lda aw_z+3
        eor aw_z
        eor #$ff
        and aw_z+2
        eor l_t+2
        sta l_t+5
        ldy #8                  ; one from the left, one from the right
:       asl l_t+4
        rol aw_z
        rol aw_z+1
        asl l_t+5
        rol aw_z
        rol aw_z+1
        dey
        bne :-
        lda aw_z+1
        sta (glyph_at),y
        ldy #8
        lda aw_z
        sta (glyph_at),y
        inc glyph_at
        lda glyph_at            ; the lower half: behind the two upper characters
        and #7
        bne :+
        lda glyph_at
        clc
        adc #8
        sta glyph_at
        bcc :+
        inc glyph_at+1
:       rts
.endproc

.segment "CODE2"
; the first line of a row is a line of fetching, and sprites may take the end of the line before it: $d011 has to be written in cycle 55, not later.
; $d016 has time: letters in colours below 8 look the same with it and without.
do_letters: lda #98             ; the end of row 5: letters in one colour
        ldx #$1b
        jsr end_of_line
        lda #$00
        sta D016
        jmp iq_hard
do_lower2: ldx #$10             ; (the letters of row 8 have colours below 8, they do not mind)
        stx D016
        lda #122                ; the end of row 8: the big picture
:       cmp LINE
        beq :+
        bcs :-
:       ldx #$3b
        jsr end_of_line
        jmp iq_hard
.proc end_of_line               ; line A or later
        cmp LINE
        beq :+
        bcs end_of_line
:       clc
        nop                     ; (the slide must not be too early)
        nop
        nop
        SLIDE SPLIT_AT
        stx D011
        rts
.endproc

.segment "PLACE"
.proc award_place
        ldx #0
        txa
:       .repeat 8, i            ; no dots, no letters
        sta CHARS + i * 256,x
        .endrepeat
        sta SCREEN,x
        sta SCREEN + 9 * 40 - 256,x
        sta $d800,x
        sta $d800 + 9 * 40 - 256,x
        inx
        bne :-
        ldx #39
:       lda #1
        sta $d800 + 6 * 40,x
        lda #15
        sta $d800 + 7 * 40,x
        dex
        bpl :-
        ldy #AWARD_CELLS - 1    ; brighter colours
each:   ldx #0
        tya
:       cmp aw_first+1,x
        bcc :+
        inx
        bne :-
:       txa
        asl
        asl
        asl
        asl
        sta aw_z                ; which table
        ora aw_colour,y
        tax
        lda brighter,x
        sta bright_c,y
        lda aw_screen,y
        and #15
        ora aw_z
        tax
        lda brighter,x
        sta aw_z+1
        lda aw_screen,y
        lsr
        lsr
        lsr
        lsr
        ora aw_z
        tax
        lda brighter,x
        asl
        asl
        asl
        asl
        ora aw_z+1
        sta bright_s,y
        dey
        cpy #<-1
        bne each
        sei
        lda #$7a
        sta v_d018
        lda #97
        sta iq_lo+2
        lda #120                ; (with 121 it came too late for the first line of the picture in half of all pictures)
        sta iq_lo+3
        lda #IQ_MORE + 2
        sta iq_do+2
        lda #IQ_MORE + 3
        sta iq_do+3
        lda #0
        sta iq_hi+3
        lda #4
        sta iq_end
        cli
        rts
.endproc

.segment "CODE2"
.proc award_dots
        lda flash_t
        ora aw_dots
        beq :+
        rts
:       inc aw_dots
        lda #<aw_dots_a
        sta text_from
        lda #>aw_dots_a
        sta text_from+1
        ldx #0
cell:   cpx #CELLS_A
        bne :+
        lda #<aw_dots_b
        sta text_from
        lda #>aw_dots_b
        sta text_from+1
:       lda #0                  ; its place in the picture: * 8
        sta text_to+1
        lda aw_cells,x
        .repeat 3
        asl
        rol text_to+1
        .endrepeat
        sta text_to
        lda text_to+1
        clc
        adc #>CHARS
        sta text_to+1
        cpx #AWARD_CELLS
        bcc :+
        ldy aw_cells,x          ; a star
        lda #$1f
        sta SCREEN,y
:       ldy #7
:       lda (text_from),y
        sta (text_to),y
        dey
        bpl :-
        lda text_from
        clc
        adc #8
        sta text_from
        bcc :+
        inc text_from+1
:       inx
        cpx #ALL_CELLS
        bne cell
        rts
.endproc
; colours for award X: A < 16: this one everywhere; 16: its own; 17: brighter
.proc paint
        ldy aw_first+1,x
        sty aw_z
        ldy aw_first,x
        sty aw_z+1
        ldx aw_z+1
        cmp #16
        beq own
        bcs bright
        sta aw_z+1              ; both halves
        asl
        asl
        asl
        asl
        ora aw_z+1
:       ldy aw_cells,x
        sta SCREEN,y
        sta $d800,y
        inx
        cpx aw_z
        bne :-
        rts
own:    ldy aw_cells,x
        lda aw_screen,x
        sta SCREEN,y
        lda aw_colour,x
        sta $d800,y
        inx
        cpx aw_z
        bne own
        rts
bright: ldy aw_cells,x
        lda bright_s,x
        sta SCREEN,y
        lda bright_c,x
        sta $d800,y
        inx
        cpx aw_z
        bne bright
        rts
.endproc

.proc award_sprite              ; Y = sprite 0-2, A = how far to the right of award X's middle, aw_z = how far down
        sta aw_z+1
        clc
        adc aw_x,x
        pha
        lda #0                  ; beyond 255?
        bit aw_z+1
        bpl :+
        lda #$ff
:       adc aw_high,x
        lsr
        lda s_msb
        ora aw_bit,y
        bcs :+
        eor aw_bit,y
:       sta s_msb
        lda s_en
        ora aw_bit,y
        sta s_en
        tya
        asl
        tay
        pla
        sta s_xy + GLEAM * 2,y
        lda aw_z
        clc
        adc #AW_Y
        sta s_xy + GLEAM * 2 + 1,y
        rts
aw_high: .byte 0, 0, 1
.endproc
aw_bit: .byte 1 << GLEAM, 2 << GLEAM, 4 << GLEAM

ev_medal: sta aw_n
        tax
        lda #0
        sta aw_t
        ldy count_what,x        ; how many: the game has counted them
        lda FILM_INFO,y
        sta number
        lda FILM_INFO + 1,y
        cpx #1
        bne :+
        lda #0                  ; (one byte)
:       cmp #>10000
        bcc set
        bne toobig
        ldy number
        cpy #<10000
        bcc set
toobig: lda #<9999              ; there is room for four digits
        sta number
        lda #>9999
set:    sta number+1
        rts

.proc move_awards
        ldx aw_n
        bpl :+
        rts
:       lda aw_t
        cmp #255
        beq :+
        inc aw_t
:       jsr arrives             ; A = time
        jsr at_rest
        ldy aw_t
        dey
        cpy #30
        bcc out
        beq name
        cpy #30 + COUNT_LEN
        bcc counts
out:    rts
name:   lda aw_n                ; its name, black
        clc
        adc #1
        jsr find_text
        ldx aw_n
        tya                     ; the length: half of it to the left
        lsr
        eor #$ff
        sec
        adc middle_of,x
        tax
        ldy #0
:       lda (text_at),y
        beq number_now
        cmp #255
        bne :+
        lda #0
:       sta SCREEN + 8 * 40,x
        inx
        iny
        bne :--
number_now: ldy #30
counts: tya
        and #7
        eor #30 & 7
        bne :+
        lda #5
        sei
        jsr sfx_play
        cli
        ldy aw_t
        dey
:       tya                     ; the name gets its colour
        sec
        sbc #32
        bcc :+
        lsr
        lsr
        cmp #5
        bcs :+
        tay
        lda name_ink,y
        ldx aw_n
        ldy name_from,x
        .repeat 12, i
        sta $d800 + 8 * 40 + i,y
        .endrepeat
        ldy aw_t
        dey
:       cpy #29 + COUNT_LEN
        bne :+
        lda number+1
        ldx number
        jmp show
:       lda COUNTS - 30,y       ; a part of it: number * n / 256
        sta n_t
        lda #0
        sta n_t+1
        sta n_t+2
        sta n_t+3
        ldx #8
:       asl n_t+1
        rol n_t+2
        rol n_t+3
        asl n_t
        bcc :+
        clc
        lda n_t+1
        adc number
        sta n_t+1
        lda n_t+2
        adc number+1
        sta n_t+2
        bcc :+
        inc n_t+3
:       dex
        bne :--
        lda n_t+3
        ldx n_t+2
show:   jsr decimal
        ldx #1                  ; in the middle as it is at the end
:       lda number
        cmp ten,x
        lda number+1
        sbc ten+4,x
        bcc :+
        inx
        cpx #4
        bne :-
:       txa                     ; X = how many digits
        ldx aw_n
        clc
        adc middle_of,x
        sec
        sbc #8
        tax
        ldy #0
:       lda digits,y
        bmi :+                  ; a blank in front
        asl
        asl
        ora #BIG
        sta SCREEN + 6 * 40,x
        adc #1
        sta SCREEN + 6 * 40 + 1,x
        adc #1
        sta SCREEN + 7 * 40,x
        adc #1
        sta SCREEN + 7 * 40 + 1,x
:       inx
        inx
        iny
        cpy #4
        bne :--
        rts
ten:    .byte 0, <10, <100, <1000,  0, >10, >100, >1000
.endproc

; it arrives: three sparkles meet, white light, its colours
.proc arrives
        ldy #paint_end - paint_at - 1
:       cmp paint_at,y
        beq now
        dey
        bpl :-
        bmi fly
now:    lda paint_as,y
        ldx aw_n
        jsr paint
fly:    ldy aw_t
        dey
        cpy #WAY_LEN
        bcc go
        beq hide
        rts
hide:   lda s_en
        and #<~(7 << GLEAM)
        sta s_en
        rts
go:
        lda sparkle_as,y
        sta aw_z+2
        lda way_x,y
        sta l_t
        lda way_y,y
        sta l_t+1
        ldx #2
each:   lda aw_z+2              ; picture and colour
        lsr
        lsr
        lsr
        lsr
        clc
        adc #GLEAM0
        sta s_pic + GLEAM,x
        lda aw_z+2
        and #15
        sta s_col + GLEAM,x
        stx aw_z+3
        sty l_t+3
        lda l_t+1               ; a little flatter than round
        cmp #$80
        ror
        cmp #$80
        ror
        eor #$ff
        sec
        adc l_t+1
        sta aw_z
        ldy aw_z+3
        ldx aw_n
        lda l_t
        jsr award_sprite
        lda l_t                 ; the next one: turned by a third, x = -x/2 - y * 7/8, y = x * 7/8 - y/2
        ldy l_t+1
        jsr halves
        eor #$ff
        sec
        sbc l_t+4
        pha
        lda l_t+1
        ldy l_t
        jsr halves
        sta l_t+2
        lda l_t+4
        sec
        sbc l_t+2
        sta l_t+1
        pla
        sta l_t
        ldy l_t+3
        ldx aw_z+3
        dex
        bmi :+
        jmp each
:       rts
halves: pha                     ; -> A = A / 2, l_t+4 = Y * 7/8
        tya
        cmp #$80
        ror
        cmp #$80
        ror
        cmp #$80
        ror
        eor #$ff
        sec
        sty l_t+4
        adc l_t+4
        sta l_t+4
        pla
        cmp #$80
        ror
        rts
.endproc
hide_sprites = arrives::hide
paint_at: .byte HIT, HIT + 3, HIT + 5, HIT + 10
paint_end:
paint_as: .byte 1, 7, 17, 16
sparkle_as: .repeat WAY_LEN, t  ; picture * 16 + colour
        .if t < 8
        .byte $20 + 14
        .elseif t < 15
        .byte $10 + 3
        .elseif t < HIT + 6
        .byte $00 + 1
        .elseif t < HIT + 11
        .byte $10 + 7
        .elseif t < HIT + 16
        .byte $20 + 7
        .else
        .byte $20 + 8
        .endif
        .endrepeat

.if AWARDS = 1
; the heart beats, the rock glows, grease drips from the tub
BEAT = 44                       ; pictures: two beats of the music
DROP_X = 31
.proc at_rest
        lda aw_t
        cmp #HIT - 5            ; not while one arrives: painting two would take too long
        bcc go
        cmp #SHOWN + 1
        bcc out
        bne go
        lda #12                 ; it came with the music
        sta aw_rest
go:     inc aw_rest
        lda aw_rest
        cmp #BEAT * 2
        bcc :+
        lda #0
        sta aw_rest
:       ldy #glow_end - glow_at - 1
:       cmp glow_at,y
        beq now
        dey
        bpl :-
        bmi drip
now:    lda glow_as,y
        tay
        and #3
        tax
        jsr there
        bcc drip
        tya
        lsr
        lsr
        jsr paint
drip:   ldx #2                  ; a drop falls, faster and faster
        jsr there
        bcc out
        lda aw_rest
        sec
        sbc #48
        bcc out
        cmp #30
        beq over
        bcs out
        tax
        lda drop_y,x
        sta aw_z
        lda #DROP
        sta s_pic + GLEAM + 2
        lda #7
        sta s_col + GLEAM + 2
        lda #4 << GLEAM         ; it has more than one colour
        sta $d01c
        ldx #2
        ldy #2
        lda #DROP_X
        jmp award_sprite
over:   lda #0
        sta $d01c
        jmp hide_sprites
there:  cpx aw_n                ; carry: award X is there
        bcc yes
        bne no
        lda aw_t
        cmp #WAY_LEN + 2
        rts
yes:    sec
        rts
no:     clc
out:    rts
.endproc
glow_at: .byte 0, 4, 9, 13,  BEAT + 0, BEAT + 4, BEAT + 9, BEAT + 13,  22, 32, BEAT + 22, BEAT + 32
glow_end:
glow_as: .repeat 4
        .byte 17 * 4 + 1, 16 * 4 + 1
        .endrepeat
        .repeat 2
        .byte 17 * 4 + 0, 16 * 4 + 0
        .endrepeat
drop_y: .repeat 30, t
        .byte <(t * t / 21 - 12)
        .endrepeat
.else
; a gleam runs round the badge's rim, with two smaller ones behind it; when it is back the badge flashes
GLEAM_FROM = 60
GLEAM_TAIL = 4
GLEAM_ALL = RIM_LEN + GLEAM_TAIL * 2
.proc at_rest
        lda aw_t
        cmp #GLEAM_FROM         ; the new one first
        bcc out
        bne :+
        lda #0
        sta aw_rest
        lda aw_n
        sta aw_who
:       lda aw_rest
        cmp #GLEAM_ALL + 12
        bne :+
        lda aw_n                ; then one after the other, when all three are there
        cmp #2
        bne out
        ldx aw_who
        inx
        txa
        cmp #3
        bcc last
        lda #0
last:   sta aw_who
        lda #0
        sta aw_rest
:       inc aw_rest
        ldx #2
each:   ldy aw_rest
        dey
        tya
        sec
        sbc tail,x
        bcc gone
        cmp #RIM_LEN
        bcs gone
        stx aw_z+3
        tay
        lda rim_y,y
        sta aw_z
        lda rim_x,y
        pha
        txa
        clc
        adc #GLEAM0
        sta s_pic + GLEAM,x
        lda #1
        sta s_col + GLEAM,x
        ldy aw_z+3
        ldx aw_who
        pla
        jsr award_sprite
        ldx aw_z+3
        jmp next
gone:   lda aw_bit,x
        eor #$ff
        and s_en
        sta s_en
next:   dex
        bpl each
        ldx aw_who
        lda aw_rest
        cmp #RIM_LEN
        beq flash_up
        cmp #RIM_LEN + 5
        bne out
        lda #16
        jmp paint
flash_up: lda #17
        jmp paint
out:    rts
tail:   .byte 0, GLEAM_TAIL, GLEAM_TAIL * 2
.endproc
.endif

.proc decimal                   ; A, X = number, high byte first -> digits, $ff = a blank in front
        sta n_t+2
        stx n_t+1
        ldx #0
        stx n_t
each:   ldy #255
        sec
:       iny
        lda n_t+1
        sbc ten_lo,x
        sta n_t+1
        lda n_t+2
        sbc ten_hi,x
        sta n_t+2
        bcs :-
        lda n_t+1               ; once too often
        adc ten_lo,x
        sta n_t+1
        lda n_t+2
        adc ten_hi,x
        sta n_t+2
        tya
        bne digit
        lda n_t
        bne digit
        cpx #3
        beq digit
        dey                     ; a blank
        bmi have
digit:  inc n_t
have:   tya
        sta digits,x
        inx
        cpx #4
        bne each
        rts
ten_lo: .byte <1000, 100, 10, 1
ten_hi: .byte >1000, 0, 0, 0
.endproc
