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
        line t_over,   2, (40 - LEN_OVER) / 2, OV_INK, 0
        line t_yours,  6, 2, OV_INK, 40
        line digits,   6, 2 + LEN_YOURS, 1, 40
        line t_holes,  8, 2, OV_INK, 90
eaten_line:
        line t_eaten,  10, 2, OV_INK, 140
        line t_done,   13, 2, OV_INK, 260
again_line:
        line t_again,  15, 2, 1, $ffff
        line t_start,  17, 2, OV_INK, $ffff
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
        jsr rocks_clear
        jsr beams_clear
        jsr hole_reset
        jsr ship_draw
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
:       jmp show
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
        and #16
        beq out
        lda crashed
        bne fresh
        inc round                       ; the hole spits you out into a harder round
        inc grease
        lda grease
        cmp #MAX_GREASE+1
        bcc again
        dec grease
        bne again
fresh:  lda #0
        sta round
        sta grease
        jsr new_score
again:  jsr play_start
out:    jmp show
.endproc

.proc type                              ; one more letter
        lda line_no
        cmp #OVER_LINES
        bcs blink
        asl                             ; * 7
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
        bne blink
        lda music_tick
        cmp #16
        bcc blink
        bcs go
:       lda over_time
        cmp over_lines+5,x
        lda over_time+1
        sbc over_lines+6,x
        bcc blink
go:     lda over_lines,x
        sta q
        lda over_lines+1,x
        sta q+1
        cpx #eaten_line - over_lines
        bne :+
        lda crashed
        beq :+
        lda #<t_crashed
        sta q
        lda #>t_crashed
        sta q+1
:       jsr place
        lda (q),y
        cmp #255
        beq next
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
