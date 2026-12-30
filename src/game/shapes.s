; ---------------------------------------------------------------------------
; The dragon has three shapes, one for each mode: easy, normal, hard. The player's own mode keeps the shape of the one it was made
; from: that is the step which more than half of its settings still have. tools/gfx.js packs them; the one that is chosen lies
; unpacked at DRAGON_DATA. Only pictures that look to the right are there: the others are mirrored while they are copied.
; ---------------------------------------------------------------------------
MIRRORED = $80                          ; + number of a picture
.segment "MIRROR"
mirror_pairs: .res 256                  ; a byte with its four dots the other way round

.segment "BOOT3"
.proc make_mirror                       ; start-up code
        ldx #0
next:   stx tmp
        lda #0
        ldy #4
:       asl
        asl
        sta tmp+1
        lda tmp
        and #3
        ora tmp+1
        lsr tmp
        lsr tmp
        dey
        bne :-
        sta mirror_pairs,x
        inx
        bne next
        rts
.endproc

.segment "BEHIND2"                      ; (jsr behind first)
.proc copy_dragon                       ; picture A (+ MIRRORED) to X + 256 * Y, where a sprite begins
        sta which
        lsr
        lsr
        and #$1f
        clc
        adc #>DRAGON_DATA
        pha
        lda which
        ror
        ror
        ror
        and #$c0
        .assert <DRAGON_DATA = 0, lderror, "the dragon's pictures have to begin with a page"
        bit which
        bmi other
        sta from+1                      ; two bytes per turn: both halves
        ora #32
        sta from2+1
        pla
        sta from+2
        sta from2+2
        sty to+2
        sty to2+2
        txa
        sta to+1
        ora #32
        sta to2+1
        ldy #31
from:   lda $ffff,y
to:     sta $ffff,y
from2:  lda $ffff,y
to2:    sta $ffff,y
        dey
        bpl from
        rts
other:  sta m0+1                        ; the other way round: the left byte of a row to the right
        ora #1
        sta m1+1
        eor #1 ^ 2
        sta m2+1
        pla
        sta m0+2
        sta m1+2
        sta m2+2
        sty t0+2
        sty t1+2
        sty t2+2
        txa
        sta t2+1
        ora #1
        sta t1+1
        eor #1 ^ 2
        sta t0+1
        ldy #60
m0:     ldx $ffff,y
        lda mirror_pairs,x
t0:     sta $ffff,y
m1:     ldx $ffff,y
        lda mirror_pairs,x
t1:     sta $ffff,y
m2:     ldx $ffff,y
        lda mirror_pairs,x
t2:     sta $ffff,y
        dey
        dey
        dey
        bpl m0
        rts
which:  .byte 0
.endproc
copy_dragon_end:                        ; (test/behind.py: up to here it changes itself)

.ifdef WITH_PICTURE
.proc show_dragon                       ; for the show of the high scores: both sides of it, 16 pictures as sprites. The place of the unpacked one is free then
        .assert (CHARSET + SPR_LIVE * 64) .mod 256 = 0, error, "SPR_LIVE has to begin a page"
        ldx #0
:       stx shape_here
        txa
        ror
        ror
        ror
        and #$c0
        sta tmp
        txa
        lsr
        lsr
        clc
        adc #>(CHARSET + SPR_LIVE * 64)
        tay
        lda dragon_pics,x
        ldx tmp
        jsr copy_dragon
        ldx shape_here
        inx
        cpx #16
        bne :-
        stx shape_here                  ; (none)
        rts
dragon_pics:  .byte DR_TAIL0, DR_TAIL1, DR_TAIL2, DR_HEAD, DR_HEAD + 1
              .byte DR_TAIL0 | MIRRORED, DR_TAIL1 | MIRRORED, DR_TAIL2 | MIRRORED, DR_HEAD | MIRRORED, (DR_HEAD + 1) | MIRRORED
              .byte DR_HALF_L, DR_HALF_R, DR_FRONT, DR_FRONT | MIRRORED, DR_HALF_R | MIRRORED, DR_HALF_L | MIRRORED
.endproc
.endif

.proc unpack_shape                      ; from lz_src; the format: tools/gfx.js
        ldy #0
        sty lz_dst
        lda #>DRAGON_DATA
        sta lz_dst+1
token:  jsr get
        tax
        beq out
        bmi copy
        stx tmp
:       jsr get
        jsr put
        dec tmp
        bne :-
        beq token
copy:   and #$7f
        bne :+
        jsr get                         ; it goes on somewhere else
        tax
        jsr get
        stx lz_src
        sta lz_src+1
        bne token                       ; always
:       sta tmp
        inc tmp
        jsr get
        sta tmp+1
        lda lz_dst
        sec
        sbc tmp+1
        sta lz_from
        lda lz_dst+1
        sbc #0
        sta lz_from+1
:       lda (lz_from),y
        jsr put
        ldx #lz_from - lz_dst
        jsr step
        dec tmp
        bne :-
        beq token
get:    lda (lz_src),y
        inc lz_src
        bne out
        inc lz_src+1
out:    rts
put:    sta (lz_dst),y
        ldx #0
step:   lda lz_dst,x                    ; one row down, to the next column, to the next picture
        and #$3f
        cmp #60
        lda #3
        bcc add
        lda lz_dst,x
        and #2
        bne pic
        lda #<-59 - 1                   ; (carry is set, and gone again: the high byte stays)
        adc lz_dst,x
        sta lz_dst,x
        rts
pic:    lda #2 - 1                      ; (carry is set)
add:    adc lz_dst,x
        sta lz_dst,x
        bcc :+
        inc lz_dst+1,x
:       rts
.endproc

.segment "CODE"
.proc take_shape                        ; every frame in the menu: is it still the right one?
        ldx set_level
        cpx #CUSTOM
        bne chosen
        lda #0
        sta tmp
        sta tmp+1
        ldy #SETTINGS-1
:       ldx custom,y                    ; 0-1, 2, 3-4: easy, normal, hard
        lda side_of,x
        beq :+
        tax
        inc tmp-1,x
:       dey
        bpl :--
        ldx #1
        lda tmp
        cmp #SETTINGS / 2 + 1
        bcc :+
        dex
:       lda tmp+1
        cmp #SETTINGS / 2 + 1
        bcc chosen
        inx
chosen: cpx shape_here
        beq out
        stx shape_here
.ifdef CART                             ; they lie in the ROM: by way of a place that is free outside of a round
        txa
        clc
        adc #ITEM_SHAPES
        ldx #<CL_STREAM
        ldy #>CL_STREAM
        stx lz_src
        sty lz_src+1
        jsr cart_fetch
.else
        lda shape_lo,x
        sta lz_src
        lda shape_hi,x
        sta lz_src+1
.endif
        look_behind
        jsr unpack_shape
        look_front
        ldx #3                          ; the sprites have to be filled again
        lda #$ff
:       sta live_id,x
        sta live_old,x
        dex
        bpl :-
out:    rts
side_of: .byte 1, 1, 0, 2, 2
.endproc
.segment "EXTRA"
shape_here:   .byte $ff                 ; the one that is unpacked; more than 2: none
.ifndef CART
.ifdef TAPE
shape_b = shape_c                       ; no room for the third one: hard looks like normal
.endif
shape_lo:     .lobytes shape_a, shape_c, shape_b
shape_hi:     .hibytes shape_a, shape_c, shape_b
.include "shapes.inc"
.endif
