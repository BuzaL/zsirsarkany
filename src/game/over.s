; ---------------------------------------------------------------------------
; The end: one silent bar, then a blue home computer types the result
; ---------------------------------------------------------------------------
.segment "RODATA"
TYPE_FRAMES = 2                 ; frames per letter
OV_INK  = 14
OV_BACK = 6
; text, row, column, colour, start (frames since the blue screen)
.macro line text, row, column, colour, start
        .byte text, row, column, colour
        .word start
.endmacro
LINE = 6
SCORE = $ff                     ; instead of a text: the score
over_lines:
head_line:
        line t_over,   2, 0, OV_INK, 0
        line t_yours,  6, 2, OV_INK, 40
digits_line:
        line SCORE,    6, 2, 1, 40     ; its column is set in over_start
high_line:
        line t_newhigh, 6, 0, 7, 70     ; left out if it is none; column see over_start
        line t_holes,  8, 2, OV_INK, 90
; these three hold a number, and are left out if it is 0
saved_line:
        line t_saved,   10, 2, 13, 140
eaten_line:
        line t_eaten,   11 + 1, 2, OV_INK, 170
crash_line:
        line t_crashed, 14, 2, OV_INK, 200
        line t_done,   16, 2, OV_INK, 260
        line t_again,  18, 2, 1, ASK_AT
        line t_yes,    PICK_ROW,     PICK_COLUMN + 2, OV_INK, ASK_AT
        line t_mainmenu, PICK_ROW + 2, PICK_COLUMN + 2, OV_INK, ASK_AT
OVER_LINES = (* - over_lines) / LINE
; The choice after the question. Up and down move the mark, fire takes it.
ASK_AT      = 412               ; with the last bar of the tune
PICK_ROW    = 20                ; yes; the main menu is two rows below
PICK_COLUMN = 2
pick_text: .byte t_yes, t_mainmenu

.segment "CODE"
.proc quiet_start                       ; black, one white line like a dying tube
        lda #S_QUIET
        sta state
        lda #1
        sta closed
        lda #0
        sta over_time
        jsr hide_all
        lda #1
        jmp fill_screen
.endproc

.proc hide_all                          ; no sprites in the hidden half
        lda #M_HIDDEN
        sta ship_mode
        sta ship_mode+1
        jsr rocks_clear
        jsr beams_clear
        jsr hole_reset
        lda #0
        sta first_slot
        sta blast_step
        jsr pebbles_clear
        jsr ships_update
        jmp rocks_update
.endproc

.proc quiet_frame
        jsr hide_all
        inc over_time
        lda over_time                   ; the line gets shorter from both ends
        cmp #20
        bcs :+
        tax
        dex
        lda #0
        sta SCREEN + 12*40,x
        pha
        txa
        eor #$ff
        sec
        adc #39
        tay
        pla
        sta SCREEN + 12*40,y
        inx
        cpx #1
        bne :+
        ldx #38
        lda #CH_LINE
@w:     sta SCREEN + 12*40,x
        dex
        bne @w
:       ldx won                         ; victory: soon, its tune is already playing
        beq :+
        lda over_time
        cmp #24
        bcs show
        bcc not_yet
:       lda music_bar
        cmp #OVER_BAR
        bne not_yet
show:   jsr over_start
not_yet:
        jmp frame_done
.endproc

.proc over_start
        lda #S_OVER
        sta state
.ifdef BACKGROUND
        lda #FILE_LOGO                  ; the hole is not needed any more, the menu may be next
        sta disk_want
.endif
        jsr more_letters
        jsr find_place
        ldy #0
        txa                             ; the first place?
        bne :+
        iny
:       sty new_high
        lda #OV_BACK
        sta $d021
        lda #OV_INK
        sta border
        jsr fill_screen
        lda won                         ; the victory tune goes round by itself
        bne :+
        lda #OVER_BAR                   ; the gloating tune goes on
        sta music_loop_to
:        ldx #0                          ; survivors go on unless they say no, all others to the menu
        lda saved_count
        bne :+
        inx
:       stx over_pick
        ldx #t_yours                    ; the number follows its text
        jsr text_from
        ldy #$ff
:       iny
        lda (q),y
        bpl :-
        iny
        iny
        iny
        sty digits_line+2
        tya                             ; and the new high score follows the number
        clc
        adc #8
        sta high_line+2
        lda #0
        sta line_no
        sta line_pos
        sta over_time
        sta over_time+1
        sta over_fast
        ldx #2                          ; the score as text
        ldy #0
:       lda score,x
        lsr
        lsr
        lsr
        lsr
        clc
        adc #CH_0
        sta digits,y
        iny
        lda score,x
        and #15
        clc
        adc #CH_0
        sta digits,y
        iny
        dex
        bpl :-
        lda digits-1,y                  ; the last one ends it
        ora #$80
        sta digits-1,y
        rts
.endproc

.proc over_frame
        lda #OV_INK
        sta border
        jsr hide_all
        inc over_time
        bne :+
        inc over_time+1
:       lda stop_key
        beq :+
        jmp to_menu
:       lda over_fast                   ; fire has been pressed: everything at once
        beq normal
        lda #8
        sta count
:       jsr type
        dec count
        bne :-
        beq :+
normal: lda over_time
        and #TYPE_FRAMES-1
        bne :+
        jsr type
:       lda over_time+1
        bne ask
        lda over_time
        cmp #60                         ; no accidental restart
        bcc out
ask:    lda pressed
        ora pressed+1
        lsr
        bcs other
        lsr
        bcc :+
other:  lda line_no                     ; the mark can move when it is there
        cmp #OVER_LINES
        bcc out
        lda over_pick
        eor #1
        sta over_pick
        jsr draw_pick
:       lda pressed
        ora pressed+1
        and #16
        beq out
        lda line_no                     ; the first press only completes the page, so nobody
        cmp #OVER_LINES                 ; chooses something that is not there yet
        bcs :+
        lda #1
        sta over_fast
        bne out
:       lda over_pick
        bne ends
        lda saved_count                 ; who has survived and goes on goes on collecting
        bne leave
ends:   jsr enter_score
        cpx #TABLE_SIZE
        beq leave
        jsr table_open                  ; which comes back to "leave"
        jmp frame_done
leave:  jsr save_game
        lda over_pick
        beq :+
        jmp to_menu
:       lda saved_count
        beq fresh
        inc round                       ; survived: on to a harder round
        bne again
fresh:  jsr same_round                  ; lost: once more, not from the first round
        jmp frame_done
again:  jsr play_start
out:    jmp frame_done
.endproc

.proc type                              ; one more letter
        lda line_no
        cmp #OVER_LINES
        bcc :+
wait:   jmp blink
:       jsr times_line
        lda over_fast
        bne go
        lda over_time
        cmp over_lines+4,x
        lda over_time+1
        sbc over_lines+5,x
        bcc wait
go:     jsr line_text
        cpx #head_line - over_lines     ; a better headline for survivors
        bne :+
        lda saved_count
        beq :+
        stx save_x
        ldx #t_survived
        jsr text_from
        ldx save_x
:       lda #1
        cpx #saved_line - over_lines
        bne :+
        lda saved_count
:       cpx #high_line - over_lines
        bne :+
        lda new_high
:       cpx #eaten_line - over_lines
        bne :+
        lda eaten_count
:       cpx #crash_line - over_lines
        bne :+
        lda crash_count
:       sta tmp+1
        cmp #0
        bne :+
        inc line_no                     ; nobody: leave the line out
        rts
:       jsr place
        tya                             ; past the last letter?
        beq :+
        dey
        lda (q),y
        iny
        asl
        bcs next
:       lda (q),y
        jsr letter
        cmp #CH_0 + 1
        bne :+
        cpx #saved_line - over_lines
        beq number
        cpx #eaten_line - over_lines
        beq number
        cpx #crash_line - over_lines
        bne :+
number: lda tmp+1
        clc
        adc #CH_0
:
        ldy tmp
        sta (p),y
        lda over_lines+3,x
        sta (r),y
        inc line_pos
        rts
next:   ldy tmp                         ; take the cursor away
        lda #0
        sta (p),y
        sta line_pos
        inc line_no
        lda line_no
        cmp #OVER_LINES
        bne :+
        jmp draw_pick
:       rts
blink:  lda line_no
        beq none
        cmp #OVER_LINES
        bcs none
        jsr times_line
        jsr place
        ldy tmp
        lda over_time
        and #16
        beq :+
        lda #CH_BLOCK
:       sta (p),y
        lda #OV_INK
        sta (r),y
none:   rts
.endproc

.proc draw_pick                         ; a star and white letters for the line that is chosen
        ldx #1
next:   stx count
        lda pick_text,x
        tax
        jsr text_from
        ldx count
        lda #OV_INK
        cpx over_pick
        bne :+
        lda #1
:       sta column                      ; the colour, borrowed
        txa
        asl
        adc #PICK_ROW
        tax
        ldy #PICK_COLUMN + 2
        lda column
        jsr print_at
        ldx count                       ; p and r point to the text's first letter now
        lda #0
        cpx over_pick
        bne :+
        lda #CH_MARK
:       sta tmp
        lda p
        sec
        sbc #2
        sta p
        bcs :+
        dec p+1
:       ldy #0
        lda tmp
        sta (p),y
        lda p
        sta r
        lda p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta r+1
        lda #1
        sta (r),y
        ldx count
        dex
        bpl next
        rts
.endproc

.proc times_line                        ; X = 6 * A
        sta tmp
        asl
        adc tmp
        asl
        tax
        rts
.endproc

.proc line_text                         ; q = the text of line X; keeps X
        stx save_x
        lda over_lines,x
        cmp #SCORE
        beq :+
        tax
        jsr text_from
        ldx save_x
        rts
:       lda #<digits
        sta q
        lda #>digits
        sta q+1
        rts
.endproc

.proc place                             ; p, r = row of line X; tmp = column; Y = position in the text
        lda over_lines+1,x
        stx save_x
        tax
        jsr set_row
        lda p
        sta r
        lda p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta r+1
        ldx save_x
        ldy line_pos
        tya
        clc
        adc over_lines+2,x
        sta tmp
        rts
.endproc
