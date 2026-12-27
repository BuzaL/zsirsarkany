; ---------------------------------------------------------------------------
; Player 1: joystick in port 2, or W A S D and SPACE.  Player 2: joystick in port 1.
; Bombs: Q for the first, K for the second. Who plays alone with a joystick may use the space bar as well.
; (Joystick 1 looks like keys in rows 0-4 and joystick 2 like columns 0-4: Q and K are in rows 5 and 6.)
; ---------------------------------------------------------------------------
.segment "CODE"
.proc read_input
        lda #0
        sta stop_key
        lda #$ff
        sta $dc00                       ; no keyboard column selected
        lda $dc00
        eor #$ff
        and #$1f
        sta input
        lda $dc01
        eor #$ff
        tax
        and #$1f
        sta input+1
        txa                             ; whatever is in port 1 looks like keys, so no keyboard now
        bne done
        lda input
        bne done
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
        lda #$7f                        ; RUN/STOP goes back to the menu
        sta $dc00
        lda $dc01
        eor #$ff
        and #$80
        sta stop_key
        lda #$ff
        sta $dc00
        lda tmp
        eor #$1f
        cmp #16                         ; the space bar alone: no fire button while a joystick plays
        bne :+
        ldx by_stick
        beq :+
        ldx state
        dex                             ; S_PLAY
        bne :+
        lda #0
:       sta input
        and #15
        beq keys
        lda #0
        beq who
done:   lda input
        beq keys
        lda #1
who:    sta by_stick
keys:   ldx #$7f                        ; --- bombs ---
        stx $dc00
        lda $dc01
        eor #$ff
        tay
        ldx #$ef
        stx $dc00
        lda $dc01
        ldx #$ff
        stx $dc00
        eor #$ff
        and #$20
        sta bomb_hit+1
        ldx #$40
        lda first_slot                  ; two players: joystick 1 looks like the space bar
        bne :+
        lda by_stick
        beq :+
        ldx #$50
:       stx tmp
        tya
        and tmp
        sta bomb_hit
        ldx #1
:       lda bomb_hit,x                  ; only the moment it goes down counts
        tay
        eor bomb_key,x
        and bomb_hit,x
        sta bomb_hit,x
        tya
        sta bomb_key,x
        dex
        bpl :-
        ldx #1
:       lda old_input,x
        eor #$ff
        and input,x
        sta pressed,x
        lda input,x
        sta old_input,x
        dex
        bpl :-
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
