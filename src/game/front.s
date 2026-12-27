; ---------------------------------------------------------------------------
; The point of no return: a red front crosses the screen from right to left. Who is
; behind it falls into the hole; who is still flying when it stops has survived.
; One character is drawn anew for every step, so 25 rows move for the price of one.
; ---------------------------------------------------------------------------
FRONT_BAR = SWALLOW_BAR - 6     ; when it starts

.segment "CODE"
.proc front_start
        lda #1
        sta front_on
        lda #159
        sta front_x
        lda #0
        sta front_xl
        lda #39
        sta front_col
        jmp front_draw
.endproc

.proc front_update
        lda front_on
        bne :+
        rts
:       lda front_xl
        sec
        sbc #FRONT_SPEED
        sta front_xl
        bcs same
        dec front_x
        jsr front_draw
        lda front_x
        cmp #FRONT_END
        bne same
        jmp survived
same:   ldx players                     ; who is behind it?
next:   dex
        bmi done
        lda ship_mode,x
        bne next
        lda ship_xh,x                   ; the dragon's middle, 12 = left edge of the screen
        cmp front_x
        bcc next
        inc eaten_count
        txa
        tay
        lda #M_EATEN
        jsr ship_end
        jmp next
done:   rts
.endproc

.proc survived                          ; everybody still flying gets away
        jsr front_stop
        ldx players
next:   dex
        bmi done
        lda ship_mode,x
        bne next
        inc saved_count
        lda #<SCORE_SAVED
        sta tmp
        lda #>SCORE_SAVED
        jsr add_score
        txa
        tay
        lda #M_ESCAPE
        jsr ship_end
        jmp next
done:   rts
.endproc

.proc front_stop
        lda front_on
        beq :+
        lda #0
        sta front_on
        jmp front_wipe
:       rts
.endproc

.proc front_wipe                        ; the still picture back into its column
        ldx #0
row:    jsr set_row
        jsr other_pointers
        ldy front_col
        jsr restore_cell
        inx
        cpx #25
        bne row
        rts
.endproc

.proc front_draw
        lda front_x
        and #3
        tax
        lda bits,x                      ; the character in all four sets
        ldy #7
:       sta CHARSET + CH_FRONT*8,y
        sta CHARSET + $800 + CH_FRONT*8,y
        sta CHARSET + $1000 + CH_FRONT*8,y
        sta CHARSET + $1800 + CH_FRONT*8,y
        dey
        bpl :-
        lda front_x
        lsr
        lsr
        cmp front_col
        beq :+
        pha
        jsr front_wipe
        pla
        sta front_col
:       lda frame                       ; it glows
        lsr
        and #3
        tax
        lda glow,x
        sta tmp
        ldx #0
row:    jsr set_row
        ldy front_col
        lda #CH_FRONT
        sta (p),y
        lda p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta p+1
        lda tmp
        sta (p),y
        inx
        cpx #25
        bne row
        rts
bits:   .byte %11000000, %00110000, %00001100, %00000011
glow:   .byte 2, 10, 2, 8
.endproc
