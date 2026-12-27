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
        cmp m_front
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
        lda #0
        sta safe,x
        sta turning,x
        lda #1                          ; its face to the left, so the pictures are in order
        sta face,x
        lda #M_WIN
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
        ldy front_col
        .repeat 25, i
        lda STILL + i*40,y
        sta SCREEN + i*40,y
        lda STILL_COLOURS + i*40,y
        sta COLOURS + i*40,y
        .endrepeat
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
:       lda last_tick                   ; it glows slowly with the beat
        and #8
        lsr
        lsr
        lsr
        tax
        lda glow,x
        ldy front_col
        .repeat 25, i
        sta COLOURS + i*40,y
        .endrepeat
        lda #CH_FRONT
        .repeat 25, i
        sta SCREEN + i*40,y
        .endrepeat
        rts
bits:   .byte %11000000, %00110000, %00001100, %00000011
glow:   .byte 10, 2
.endproc
