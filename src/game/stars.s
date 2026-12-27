; ---------------------------------------------------------------------------
; Stars: one character each, moved by pixels through eight pictures of a dot.
; ---------------------------------------------------------------------------
.segment "CODE"
.proc stars_init
        ldx #NUM_STARS-1
        lda #1
        sta tmp
next:   lda tmp                         ; spread over the 25 rows
        sta st_row,x
        clc
        adc #7
        cmp #25
        bcc :+
        sbc #25
:       sta tmp
        jsr random
        sta st_frac,x
        jsr random
        and #31
        sta tmp+1
        jsr random
        and #7
        clc
        adc tmp+1
        sta st_col,x
        dex
        bpl next
        lda #1
.endproc
.proc stars_speed                       ; A = 0..4
        tay
        ldx #NUM_STARS-1
next:   stx save_x
        lda st_row,x
        tax
        lda row_layer,x
        tax
        lda #0
        sta tmp
        cpy #0
        beq done
        sty count
:       lda tmp
        clc
        adc layer_speed,x
        sta tmp
        dec count
        bne :-
done:   lda #CH_STAR
        cpx #2
        bne :+
        cpy #2
        bcc :+
        lda #CH_STREAK                  ; near stars get a tail when we are fast
:       ldx save_x
        sta st_char,x
        lda tmp
        sta st_speed,x
        dex
        bpl next
        rts
layer_speed: .byte 10, 24, 56           ; 32 = 1 pixel per frame
.endproc

.proc stars_update
        ldx #NUM_STARS-1
next:   lda st_frac,x
        sta tmp
        sec
        sbc st_speed,x
        sta st_frac,x
        bcc cell
        eor tmp
        and #$e0
        bne moved
        dex                             ; still the same pixel
        bpl next
        rts
moved:  sec
cell:   ldy st_row,x
        lda row_lo,y
        sta p
        lda row_hi,y
        sta p+1
        ldy st_col,x
        bcs same
        lda (p),y                       ; leave the old cell
        cmp #CH_STAR_END
        bcs :+
        lda #0
        sta (p),y
:       dey
        bpl :+
        ldy #39
:       tya
        sta st_col,x
same:   lda (p),y                       ; only empty space may show a star
        cmp #CH_STAR_END
        bcs :+
        lda st_frac,x
        lsr
        lsr
        lsr
        lsr
        lsr
        clc
        adc st_char,x
        sta (p),y
:       dex
        bpl next
        rts
.endproc
