; ---------------------------------------------------------------------------
; The dragon's breath: long beams made of characters
; ---------------------------------------------------------------------------
.segment "RODATA"
; colours from the tip backwards
beam_colour: .byte 1,1,1,7,7,7,7,8,8,10,8,2,2,2,9,9,9,9,9,9,9,9,9,9
.assert BEAM_LENGTH + BEAM_STEP < 24, error, "beam_colour is too short"

.segment "CODE"
.proc fire_beam                         ; Y = player; keeps Y
        tya
        asl
        tax
        lda bm_on,x
        beq free
        inx
        lda bm_on,x
        beq free
        rts
free:   lda #BEAM_PAUSE
        sta beam_pause,y
        lda ship_y,y                    ; the mouth is 11 lines below the sprite's top
        clc
        adc #11
        sta bm_y,x
        lda ship_y,y
        sec
        sbc #39
        pha
        and #7
        sta bm_off,x
        pla
        lsr
        lsr
        lsr
        sta bm_row,x
        beq no                          ; not into the score line
        cmp #24
        bcs no
        lda ship_xh,y
        clc
        adc #10
        lsr
        lsr
        sta bm_start,x
        sta bm_head,x
        sta bm_tail,x
        sta bm_end,x
        cmp hole_col
        bcs no
        inc bm_on,x
        lda #3
        sta sound
no:     rts
.endproc

.proc beams_update
        ldx #1
:       lda beam_pause,x
        beq :+
        dec beam_pause,x
:       dex
        bpl :--
        ldx #NUM_BEAMS-1
next:   lda bm_on,x
        beq :+
        txa                             ; every second frame
        eor frame
        lsr
        bcs :+
        jsr move_beam
:       dex
        bpl next
        rts
.endproc

.proc move_beam
        stx save_x
        ldy bm_row,x
        lda row_lo,y
        sta p
        sta r
        lda row_hi,y
        sta p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta r+1
        lda p                           ; second row
        clc
        adc #40
        sta q
        sta u
        lda p+1
        adc #0
        sta q+1
        clc
        adc #>(COLOURS - SCREEN)
        sta u+1
        ; --- new ends ---
        lda bm_tail,x
        sta tmp                         ; first column to wipe
        lda bm_head,x
        clc
        adc #BEAM_STEP
        sta bm_head,x
        cmp hole_col
        bcc :+
        lda hole_col
:       sta bm_end,x
        lda bm_head,x
        sec
        sbc #BEAM_LENGTH
        bcc keep
        cmp bm_start,x
        bcc keep
        cmp hole_col
        bcc :+
        lda #0
        sta bm_on,x
        lda hole_col
:       sta bm_tail,x
keep:   lda bm_tail,x
        sta tmp+1
        lda bm_off,x
        sta tmp+2
        ; --- wipe behind the tail ---
        lda bm_row,x
        tax
        ldy tmp
wipe:   cpy tmp+1
        bcs wiped
        lda (p),y
        cmp #CH_BEAM
        bcc :+
        cmp #CH_DROP
        bcs :+
        lda #0
        sta (p),y
        stx count
        lda row_layer,x
        tax
        lda layer_colour,x
        sta (r),y
        ldx count
:       lda tmp+2
        cmp #5
        bcc :+
        lda (q),y
        cmp #CH_BEAM
        bcc :+
        cmp #CH_DROP
        bcs :+
        lda #0
        sta (q),y
        stx count
        lda row_layer+1,x
        tax
        lda layer_colour,x
        sta (u),y
        ldx count
:       iny
        bne wipe
wiped:  ; --- draw ---
        ldx save_x
        lda bm_tail,x                   ; hit box, in the rocks' units
        asl
        asl
        clc
        adc #12
        sta bm_l,x
        lda bm_end,x
        asl
        asl
        clc
        adc #12
        sta bm_r,x
        lda bm_on,x
        beq done
        lda bm_end,x
        sta tmp+1
        lda bm_head,x
        sec
        sbc bm_tail,x
        sta tmp                         ; distance from the tip
        ldy bm_tail,x
draw:   cpy tmp+1
        bcs done
        dec tmp
        ldx tmp
        lda beam_colour,x
        sta tmp+3
        lda frame                       ; the edge ripples
        lsr
        sty count
        eor count
        and #1
        sta count
        lda tmp+2
        asl
        ora count
        tax
        lda (p),y
        cmp #CH_DROP                    ; never over letters or pictures
        bcs :+
        txa
        adc #CH_BEAM
        sta (p),y
        lda tmp+3
        sta (r),y
:       lda tmp+2
        cmp #5
        bcc :+
        lda (q),y
        cmp #CH_DROP
        bcs :+
        txa
        adc #CH_BEAM_LOW - 10
        sta (q),y
        lda tmp+3
        sta (u),y
:       iny
        bne draw
done:   ldx save_x
        rts
.endproc

.proc beams_clear
        lda #0
        sta beam_pause
        sta beam_pause+1
        ldx #NUM_BEAMS-1
:       sta bm_on,x
        dex
        bpl :-
        rts
.endproc
