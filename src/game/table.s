; ---------------------------------------------------------------------------
; The five best: a name of six letters and a score each. It comes when a game has got a place in
; it (up and down change a letter, left and right move, fire goes on to the next letter), and by itself when
; nobody touches the menu. Kept on the disk by save.s.
; ---------------------------------------------------------------------------
TABLE_LINES = 5
NAME_LENGTH = 6
ENTRY       = NAME_LENGTH + 3
TABLE_SIZE  = TABLE_LINES * ENTRY
TABLE_ROW   = 9
CH_A        = CH_0 - 26
.assert score - last_name = NAME_LENGTH, error, "enter_score copies both at once"

.segment "POINTERS"                     ; (never cleared)
table:        .res TABLE_SIZE           ; the letters as characters, then the score, low byte first
high          = table + NAME_LENGTH     ; the one to beat
.segment "BSS"
table_place:  .res 1                    ; the line that gets a name, as an offset; bit 7: only to look at
table_at:     .res 1                    ; the letter it is at
.segment "EXTRA"
.proc find_place                        ; X = the place of "score" in the table, as an offset; TABLE_SIZE: none
        ldx #0
next:   lda table + NAME_LENGTH,x
        cmp score
        lda table + NAME_LENGTH + 1,x
        sbc score+1
        lda table + NAME_LENGTH + 2,x
        sbc score+2
        bcc found
        txa
        adc #ENTRY - 1                  ; carry is set
        tax
        cpx #TABLE_SIZE
        bne next
found:  rts
.endproc

.proc enter_score                       ; the score into the table, with the last name; X = as above
        jsr find_place
        cpx #TABLE_SIZE
        beq out
        stx table_place
        ldy #TABLE_SIZE - ENTRY - 1     ; the others move down
:       cpy table_place
        bcc put
        lda table,y
        sta table + ENTRY,y
        dey
        bpl :-
put:    ldy #0
:       lda last_name,y
        sta table,x
        inx
        iny
        cpy #ENTRY
        bne :-
        inc unsaved
        ldx table_place
out:    rts
.endproc

.proc table_open                        ; X = the line that gets a name, or $80
        stx table_place
        lda #S_TABLE
        sta state
        lda #1
        sta closed
        sta fade_picture                ; (it stays as long as the picture)
        lda #0
        sta table_at
        sta $d021
        jmp fill_screen
.endproc

.proc table_draw                        ; every frame
        lda #<top
        sta q
        lda #>top
        sta q+1
        lda #1
        ldx #TABLE_ROW - 4
        ldy #17
        jsr print_at
        lda table_place                 ; the letter that blinks
        clc
        adc table_at
        sta tmp+2
        ldx #TABLE_LINES-1
row_:   stx count
        txa
        asl
        adc #TABLE_ROW
        tax
        jsr set_row
        jsr other_pointers
        ldx count
        lda step_colour,x
        sta tmp+1
        ldy #10
        txa
        inc count
        clc
        adc #1
        jsr digit
        iny
        lda times_9,x
        tax
        lda #NAME_LENGTH
        sta tmp
name:   lda frame
        cpx tmp+2
        bne :+
        and #16
        beq :+
        lda #CH_BLOCK
        bne :++
:       lda table,x
:       jsr cell
        inx
        dec tmp
        bne name
        iny
        iny
        inx
        inx
        lda #3
        sta tmp
points: lda table,x
        pha
        lsr
        lsr
        lsr
        lsr
        jsr digit
        pla
        and #15
        jsr digit
        dex
        dec tmp
        bne points
        ldx count
        dex
        dex
        bpl row_
        rts
digit:  clc
        adc #CH_0
cell:   sta (p),y
        lda tmp+1
        sta (r),y
        iny
        rts
top:    .byte CH_A + 'T' - 'A', CH_A + 'O' - 'A', CH_A + 'P' - 'A', 0, CH_0 + TABLE_LINES + $80
times_9: .byte 0, 9, 18, 27, 36
.endproc

.proc table_frame
        jsr hide_all
        jsr table_draw
        lda table_place
        bpl edit
        jsr anybody
        bne :+
        jsr idle_long
        bcc out
:       jsr menu_open
out:    jmp frame_done
edit:   jsr menu_stick
        tay
        lda stick_time                  ; held: faster than in the menu
        cmp #REPEAT - REPEAT_GAP
        bne :+
        lda #REPEAT - 4
        sta stick_time
:       lda table_at
        tax
        clc
        adc table_place
        sta tmp
        tya
        ldy tmp                         ; the letter
        lsr
        bcs up
        lsr
        bcs down
        lsr
        bcs left
        bne on                          ; right
        lda pressed
        ora pressed+1
        and #16
        beq out
on:     inx
        cpx #NAME_LENGTH
        bcc at
        ldx table_place                 ; that was the last one: the next time the name is there already
        ldy #0
:       lda table,x
        sta last_name,y
        inx
        iny
        cpy #NAME_LENGTH
        bne :-
        jmp over_frame::leave
left:   dex
        bmi out
at:     stx table_at
        bpl out
up:     ldx table,y
        inx
        cpx #1
        bne :+
        ldx #CH_A
:       cpx #CH_0 + 10
        bne set
        ldx #0
        beq set
down:   ldx table,y
        dex
        bpl :+
        ldx #CH_0 + 9
:       cpx #CH_A - 1
        bne set
        ldx #0
set:    txa
        sta table,y
        jmp out
.endproc
