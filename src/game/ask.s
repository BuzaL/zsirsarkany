; ---------------------------------------------------------------------------
; Go on? Nine seconds to answer; who says nothing says no. The dragon itself shows the answer that is chosen: it flies there,
; and in front of "no" it is sad. In the first second the button does not count: it may still have been meant for a rock.
; ---------------------------------------------------------------------------
ASK_ROW    = 5                  ; the question
DIGIT_ROW  = 8                  ; the seconds, 3 x 3 characters
DIGIT_COL  = 18
PICK_ROW   = 17                 ; the answers
YES_COL    = 11
NO_COL     = 27
PICK_Y     = 182                ; the dragon at their height
BIG_DIGIT  = DYN                ; its nine characters

.segment "CODE3"
.proc ask_open
        jsr rocks_clear
        print t_continue, ASK_ROW, 0, 1
        print t_yes, PICK_ROW, YES_COL, 13
        print t_no, PICK_ROW, NO_COL, 10
        lda #0
        sta pick
        sta safe
        sta face
        lda #PICK_Y
        sta ship_y
        lda #<-24
        sta ship_xh
        lda #M_SAD
        sta ship_mode
        lda #9
        sta ask_digit
.endproc                                ; falls through
.proc draw_digit                        ; three times as large as a letter, and a tick
        lda #SFX_TICK
        sta sound
        lda #0
        sta p+1
        lda ask_digit                   ; q = its eight rows
        clc
        adc #CH_0
        asl
        rol p+1
        asl
        rol p+1
        asl
        rol p+1
        sta q
        lda p+1
        clc
        adc #>CHARSET
        sta q+1
        ldx #0                          ; X = line in the new picture, 0-23
line:   txa
        jsr third
        lda (q),y
        sta tmp
        lda #8                          ; 24 dots from 8: each three times
        sta count
bit_:   asl tmp
        php
        .repeat 3, i
        plp
        php
        rol tmp+3
        rol tmp+2
        rol tmp+1
        .endrepeat
        plp
        dec count
        bne bit_
        lda tmp+1
        sta CHARSET + BIG_DIGIT*8,x
        lda tmp+2
        sta CHARSET + BIG_DIGIT*8 + 24,x
        lda tmp+3
        sta CHARSET + BIG_DIGIT*8 + 48,x
        inx
        cpx #24
        bne line
        ldy ask_digit                   ; from green to red
        lda digit_ink,y
        sta tmp+2
        lda #0
        sta count
row:    lda count
        clc
        adc #DIGIT_ROW
        tax
        jsr row_pointers
        lda count
        adc #BIG_DIGIT                  ; (carry is clear)
        ldy #DIGIT_COL
cell:   sta (p),y
        sta (bk),y
        pha
        lda tmp+2
        sta (r),y
        sta (bc),y
        pla
        adc #3
        iny
        cpy #DIGIT_COL + 3
        bcc cell
        inc count
        lda count
        cmp #3
        bne row
        rts
third:  ldy #$ff                        ; Y = A / 3
        sec
:       iny
        sbc #3
        bcs :-
        rts
.endproc
.segment "RODATA"
digit_ink:  .byte 9, 2, 2, 10, 8, 8, 7, 7, 13, 13
pick_place: .byte 12 + (NO_COL - 7) * 4, 12 + (YES_COL - 7) * 4

.segment "CODE3"
.proc ask_frame
        lda calm_time                   ; seconds
        cmp #50
        bcc :+
        lda #0
        sta calm_time
        dec ask_digit
        bmi no
        jsr draw_digit
:       lda #$f7                        ; --- the letters Y and N ---
        ldy #$02
        jsr letter_down
        bne yes
        lda #$ef
        ldy #$80
        jsr letter_down
        bne no
        lda pressed                     ; --- the stick ---
        ora pressed+1
        and #15
        beq fire
        and #12
        beq other                       ; up or down: the other one
        lsr
        lsr
        and #1                          ; left: yes
        bpl set                         ; always
other:  lda pick
        eor #1
set:    cmp pick
        beq fire
        sta pick
        ldx #SFX_THUD
        stx sound
fire:   lda ask_digit
        cmp #9
        bcs move
        lda fired
        beq move
        lda pick
        beq no
yes:    jmp go_on
no:     lda #SCENE_TALLY
        jmp calm_start
move:   ldx pick                        ; --- the dragon on its way ---
        lda pick_place,x
        sec
        sbc ship_xh
        beq there
        ldy #0                          ; it looks where it flies
        bcs :+
        iny
:       sty face
        jsr fall_in::eighth
        adc ship_xh
        sta ship_xh
        lda #M_DEMO
        bne :+
there:  sta face                        ; (A is 0)
        lda #M_DEMO
        cpx #0
        bne :+
        lda #M_SAD
:       sta ship_mode
        lda #0
        sta turning
        rts
letter_down:                            ; column A, row bits Y: Z flag clear if that key is down
        sty tmp
        jsr keys_down
        tay
        lda #$ff
        jsr keys_down
        cmp #0                          ; a joystick in that port looks like many keys
        beq :+
        ldy #0
:       tya
        and tmp
        rts
.endproc
