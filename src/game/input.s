; ---------------------------------------------------------------------------
; Player 1: joystick in port 2, or keys: Z X left and right, ; (or :) and / up and down, or W A S D; space fires.
; Player 2: joystick in port 1.
; Alone:       bomb B or Q (with a joystick the space bar as well), turning round: either shift key.
; Two players: bomb Q and K, turning round: left shift and @.
; 7 is up as well: VICE turns the key right of ; (' on an American keyboard, A' on a Hungarian one) into shift and 7. So a
; shift key together with the 7 does not turn anybody round.
; Joystick 1 looks like keys in rows 0-4 and joystick 2 like columns 0-4, that is why two players have other keys: the right
; shift key and B are in row 4, just as the first joystick's button. Three keys at the corners of a rectangle look like four.
; ---------------------------------------------------------------------------
.segment "CODE"
.segment "CODE3"
.proc keys_down                          ; A = column to look at -> the keys down in it. Keeps X, Y
        sta $dc00
        lda $dc01
        eor #$ff
        rts
.endproc
.segment "CODE"
.proc read_input
        lda #0
        sta stop_key
        sta space_hit
        sta f7_hit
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
        ldy state                       ; while a round is played there is mostly no key at all: one look at all the columns
        dey                             ; S_PLAY
        bne look
        sty $dc00
        txa
        eor $dc01
        cmp #$ff
        bne look
        txa                             ; (joystick 1 alone looks like none of the keys of two players)
        beq no_key
        ldy first_slot
        beq look
        cmp #$20
        bcs look
no_key: lda input
        beq :+
        lda #1
        sta by_stick
:       lda #0
        ldx #3
:       sta bomb_hit,x
        sta bomb_key,x
        dex
        bpl :-
        jmp moment
look:   txa                             ; whatever is in port 1 looks like keys, so no keyboard now
        ora input
        bne done
        lda naming                      ; somebody enters a name: letters, no directions
        beq :+
        jsr type_key
        jmp keys
:       ldx #KEYS-1                     ; keyboard
:       lda key_col,x
        sta $dc00                       ; (keys_down, written out)
        lda $dc01
        and key_row,x
        bne :+
        lda key_bit,x
        ora input
        sta input
:       dex
        bpl :--
        ldx state
        dex                             ; S_PLAY
        beq no_menu
        lda #$fe                        ; in the menus F7 shows the high scores,
        jsr keys_down
        tay
        and #F7_BIT
        cmp f7_down
        sta f7_down
        beq :+
        sta f7_hit
:       jsr cursor_keys
        tya                             ; return is a button, too ...
        and #2
        beq :+
        lda input
        ora #16
        sta input
:       inx                             ; ... and the space bar opens and closes the settings
        jsr space_key
no_menu:
        lda #$7f                        ; RUN/STOP goes back to the menu; not while the space bar is down: that and two
        jsr keys_down                      ; other keys (Z and the left shift key) look like RUN/STOP
        and #$90
        cmp #$80
        bne :+
        sta stop_key
:       lda input
        cmp #16                         ; the space bar alone: no fire button while a joystick plays
        bne :+
        ldx by_stick
        beq :+
        ldx state
        dex                             ; S_PLAY
        bne :+
        stx input
:       and #15
        beq keys
        lda #0
        beq who
done:   lda input
        beq keys
        lda #1
who:    sta by_stick
keys:   lda #$fd                        ; --- turning round and bombs ---
        jsr keys_down
        and #$80                        ; left shift
        sta turn_hit
        lda #$7f
        jsr keys_down
        tay
        and #$40                        ; Q
        sta bomb_hit
        lda first_slot
        bne two
        lda input                       ; the button of a joystick 1 that nobody asked for looks like B and shift
        bne :+
        lda input+1
        bne edges
:       lda by_stick
        beq :+
        tya
        and #$10                        ; space
        ora bomb_hit
        sta bomb_hit
:       lda #$f7
        jsr keys_down
        and #$10                        ; B
        beq :+
        sta bomb_hit
        bne edges                       ; (joystick 2 to the right: then B looks like the right shift key, too)
:       lda #$bf
        jsr keys_down
        and #$10                        ; right shift
        ora turn_hit
        sta turn_hit
        jmp edges
two:    lda #$ef
        jsr keys_down
        and #$20                        ; K
        sta bomb_hit+1
        lda #$df
        jsr keys_down
        and #$40                        ; @
        sta turn_hit+1
edges:  ldx #3                          ; bomb_hit and turn_hit: only the moment it goes down counts
:       lda bomb_hit,x
        tay
        eor bomb_key,x
        and bomb_hit,x
        sta bomb_hit,x
        tya
        sta bomb_key,x
        dex
        bpl :-
        lda input+1                     ; (joystick 1 upwards looks like a 7)
        lsr
        bcs :+
        lda #$f7
        jsr keys_down
        lsr
        bcc :+
        lda #0                          ; not before the shift key has been released, though
        sta turn_hit
:
moment: lda #$ff
        sta $dc00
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
; Z X ; / W S A D : SPACE 7
key_col: .byte $fd, $fb, $bf, $bf, $fd, $fd, $fd, $fb, $df, $7f, $f7
KEYS = * - key_col
.segment "RODATA"
key_row: .byte $10, $80, $04, $80, $02, $20, $04, $04, $20, $10, $01
key_bit: .byte 4, 8, 1, 2, 1, 2, 4, 8, 1, 16, 1
.segment "CODE"
.endproc

.segment "TITLES"                       ; (room for some variables)
space_hit:    .res 1            ; the space bar has gone down in the menu or on the page of settings
space_down:   .res 1
f7_hit:       .res 1            ; F7 has gone down (not while a round is played)
f7_down:      .res 1
F7_BIT = 8
.segment "EXTRA"
.proc cursor_keys                       ; in the menus the two cursor keys, too: with shift the other way. Y = the keys down in column 0. Keeps X, Y
        tya
        and #$84
        beq out
        lda #$bf
        jsr keys_down
        and #$10                        ; right shift
        sta tmp
        lda #$fd
        jsr keys_down
        and #$80                        ; left shift
        ora tmp
        cmp #1                          ; carry: one of them
        tya
        bmi down
        lda #8
        bcc put
        lda #4
        bcs put                         ; always
down:   lda #2
        bcc put
        lda #1
put:    ora input
        sta input
out:    rts
.endproc
.segment "CODE2"
.segment "LATE"
.proc space_key                         ; X = state
        txa
        beq :+
        cpx #S_SETTINGS
        bne out
:       lda #$7f
        jsr keys_down
        and #$10
        tay
        beq :+
        lda input                       ; (not the button here)
        and #15
        sta input
        lda space_down
        bne :+
        inc space_hit
:       sty space_down
out:    rts
.endproc
.segment "CODE"
random_64:                              ; 0 to 63
        jsr random
        and #$3f
        rts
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
