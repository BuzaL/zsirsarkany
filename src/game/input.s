; ---------------------------------------------------------------------------
; Joystick in port 2, or W A S D and SPACE
; ---------------------------------------------------------------------------
.segment "CODE"
.proc read_input
        lda #$ff
        sta $dc00                       ; no keyboard column selected
        lda $dc00
        eor #$ff
        and #$1f
        bne got
        ldx #4                          ; keyboard
        lda #0
        sta tmp
:       lda key_col,x
        sta $dc00
        lda $dc01
        and key_row,x
        cmp #1                          ; carry set = not pressed
        rol tmp
        dex
        bpl :-
        lda #$ff
        sta $dc00
        lda tmp
        eor #$1f
got:    sta input
        lda old_input
        eor #$ff
        and input
        sta pressed
        lda input
        sta old_input
        rts
key_col: .byte $fd, $fd, $fd, $fb, $7f   ; W S A D SPACE
key_row: .byte $02, $20, $04, $04, $10
.endproc

; 8-bit random number in A; keeps X and Y
.proc random
        inc rnd
        lda rnd+3
        eor rnd+1
        eor rnd
        sta rnd+1
        clc
        adc rnd+2
        sta rnd+2
        lsr
        clc
        adc rnd+3
        eor rnd+1
        sta rnd+3
        rts
.endproc
