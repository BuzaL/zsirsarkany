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
        cmp #MIRRORED
        bcs :+
        cmp #DR_SWALLOW
        bcc :+
        jmp falling
:       lsr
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
falling: stx to4+1                      ; the dragon that falls: most of it is empty
        sty to4+2
        sbc #DR_SWALLOW                 ; (carry is set)
        tax
        lda fall_at,x
        adc #<fall_bytes - 1            ; (here, too)
        sta bits4+1
        sta dots4+1
        lda #>fall_bytes
        adc #0
        sta bits4+2
        sta dots4+2
        ldx #0
        ldy #0
bits4:  lda $ffff,x                     ; eight bits, for the next eight bytes; the 1 that comes behind them tells when they are over
        inx
        sec
        rol
        bne :++                         ; always
:       lda which
        asl
        beq bits4
:       sta which
        lda #0
        bcc to4
dots4:  lda $ffff,x
        inx
to4:    sta $ffff,y
        iny
        cpy #63
        bne :--
        rts
which:  .byte 0
.endproc
copy_dragon_end:                        ; (test/behind.py: up to here it changes itself)

.proc unpack_shape                      ; from lz_src; the format: tools/gfx.js
        ldy #0
        sty lz_dst
        lda #>DRAGON_DATA
        sta lz_dst+1
token:  jsr get
        tax
        beq out
        cmp #$1f                        ; it goes on somewhere else
        beq away
        lsr
        lsr
        lsr
        lsr
        lsr
        beq copy
        sta tmp                         ; plain bytes
:       jsr get
        jsr put
        dec tmp
        bne :-
copy:   txa
        and #$1f
        beq token
        sta tmp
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
away:   jsr get
        pha
        jsr get
        sta lz_src+1
        pla
        sta lz_src
        jmp token
get:    lda (lz_src),y
        inc lz_src
        bne out
        inc lz_src+1
out:    rts
put:    sta (lz_dst),y
        stx tmp+1
        ldx #0
        jsr step
        ldx tmp+1
        rts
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
side_of: .byte 1, 1, 0, 2, 2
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
        beq forget_done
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
        lda window_has                  ; in the menu the show of the high scores lies there
        cmp #WINDOW_SHOW
        bne :+
        inc window_has                  ; -> WINDOW_ELSE
        .assert WINDOW_ELSE = WINDOW_SHOW + 1, error, "WINDOW_ELSE"
:
.else
        lda shape_lo,x
        sta lz_src
        lda shape_hi,x
        sta lz_src+1
.endif
        jsr behind
        jsr unpack_shape
        jsr front_again
.endproc                                ; falls through
forget_pictures:                        ; the live sprites have to be filled again
        ldx #3
        lda #$ff
:       sta live_id,x
        sta live_old,x
        dex
        bpl :-
forget_done:
        rts
.segment "EXTRA"
shape_here:   .byte $ff                 ; the one that is unpacked; more than 2: none
.ifndef CART
shape_lo:     .lobytes shape_a, shape_c, shape_b
shape_hi:     .hibytes shape_a, shape_c, shape_b
.include "shapes.inc"
.endif
.segment "BEHIND2"
.include "falling.inc"
.segment "CODE"
