; ---------------------------------------------------------------------------
; The end: one silent bar, then a blue home computer types the result
; ---------------------------------------------------------------------------
.segment "RODATA"
TYPE_FRAMES = 2                 ; frames per letter
OV_INK  = 14
OV_BACK = 6
; text, row, column, colour, start (frames since the blue screen; $ffff = when the song asks)
.macro line text, row, column, colour, start
        .word text
        .byte row, column, colour
        .word start
.endmacro
LINE = 7
over_lines:
head_line:
        line t_over,   2, (40 - LEN_OVER) / 2, OV_INK, 0
        line t_yours,  6, 2, OV_INK, 40
        line digits,   6, 2 + LEN_YOURS, 1, 40
        line t_holes,  8, 2, OV_INK, 90
; these three hold a number, and are left out if it is 0
saved_line:
        line t_saved,   10, 2, 13, 140
eaten_line:
        line t_eaten,   11 + 1, 2, OV_INK, 170
crash_line:
        line t_crashed, 14, 2, OV_INK, 200
        line t_done,   16, 2, OV_INK, 260
again_line:
        line t_again,  18, 2, 1, $ffff
        line t_start,  20, 2, OV_INK, $ffff
OVER_LINES = (* - over_lines) / LINE

.segment "CODE"
.proc quiet_start                       ; black, one white line like a dying tube
        lda #S_QUIET
        sta state
        lda #0
        sta ship_time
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
        jsr pebbles_clear
        jsr ships_update
        jmp rocks_update
.endproc

.proc quiet_frame
        jsr hide_all
        inc ship_time
        lda ship_time                   ; the line gets shorter from both ends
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
:       lda music_bar
        cmp #OVER_BAR
        bne :+
        jsr over_start
:       jmp frame_done
.endproc

.proc over_start
        lda #S_OVER
        sta state
        jsr check_high
        lda #OV_BACK
        sta $d021
        lda #OV_INK
        sta border
        jsr fill_screen
        lda #OVER_BAR                   ; the gloating tune goes on
        sta music_loop_to
        lda #0
        sta line_no
        sta line_pos
        sta over_time
        sta over_time+1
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
        lda #255
        sta digits,y
        rts
.endproc

.proc over_frame
        lda #OV_INK
        sta border
        jsr hide_all
        inc over_time
        bne :+
        inc over_time+1
:       lda over_time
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
        and #16
        beq out
        lda saved_count
        beq fresh
        inc round                       ; survived: on to a harder round
        ldx #1
:       lda grease,x
        cmp #MAX_GREASE
        bcs :+
        inc grease,x
:       dex
        bpl :--
        bmi again
fresh:  lda #0
        sta round
        sta grease
        sta grease+1
        jsr new_score
again:  jsr play_start
out:    jmp frame_done
.endproc

.proc type                              ; one more letter
        lda line_no
        cmp #OVER_LINES
        bcc :+
wait:   jmp blink
:       asl                             ; * 7
        asl
        asl
        sec
        sbc line_no
        tax
        lda over_lines+6,x
        cmp #$ff
        bne :+
        lda music_bar                   ; the song's last beat asks the question
        cmp #OVER_BAR + 5
        bne wait
        lda music_tick
        cmp #16
        bcc wait
        bcs go
:       lda over_time
        cmp over_lines+5,x
        lda over_time+1
        sbc over_lines+6,x
        bcc wait
go:     lda over_lines,x
        sta q
        lda over_lines+1,x
        sta q+1
        cpx #head_line - over_lines     ; a better headline for survivors
        bne :+
        lda saved_count
        beq :+
        lda #<t_survived
        sta q
        lda #>t_survived
        sta q+1
:       lda #1
        cpx #saved_line - over_lines
        bne :+
        lda saved_count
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
        lda (q),y
        cmp #255
        beq next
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
        lda over_lines+4,x
        sta (r),y
        inc line_pos
        rts
next:   ldy tmp                         ; take the cursor away
        lda #0
        sta (p),y
        sta line_pos
        inc line_no
        cpx #again_line - over_lines    ; the second part of this line comes at once
        rts
blink:  lda line_no
        beq none
        cmp #OVER_LINES
        bcs none
        asl
        asl
        asl
        sec
        sbc line_no
        tax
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

.proc place                             ; p, r = row of line X; tmp = column; Y = position in the text
        lda over_lines+2,x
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
        adc over_lines+3,x
        sta tmp
        rts
.endproc
