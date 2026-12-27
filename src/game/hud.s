; ---------------------------------------------------------------------------
; Score, grease, clock, tempo
; ---------------------------------------------------------------------------
.segment "CODE"
.proc hud_draw
        print t_score, 0, 0, COL_HUD
        lda first_slot
        bne :+
        print t_grease, 0, 14, 13
:
        print t_clock, 0, 30, 7
        print t_tempo, 24, 0, 14
        print t_round, 24, 16, 14
        print t_high, 24, 28, 15
        lda round
        clc
        adc #1
        ldx #$ff
        sec
:       inx
        sbc #10
        bcs :-
        adc #CH_0 + 10
        sta SCREEN + 24*40 + 21
        cpx #0
        beq :+
        txa
        clc
        adc #CH_0
        sta SCREEN + 24*40 + 20
:       lda #14
        sta COLOURS + 24*40 + 20
        sta COLOURS + 24*40 + 21
        ldx #2
:       sta COLOURS + 24*40 + 6,x
        dex
        bpl :-
        jsr draw_high
        jsr draw_score
        jsr draw_grease
        jmp draw_tempo
.endproc

.macro two_digits value, place          ; BCD
        lda value
        tay
        lsr
        lsr
        lsr
        lsr
        clc
        adc #CH_0
        sta place
        tya
        and #15
        adc #CH_0
        sta place+1
.endmacro
draw_score:
        two_digits score+2, SCREEN + 5
        two_digits score+1, SCREEN + 7
        two_digits score, SCREEN + 9
        rts
draw_high:
        two_digits high+2, SCREEN + 24*40 + 34
        two_digits high+1, SCREEN + 24*40 + 36
        two_digits high, SCREEN + 24*40 + 38
        rts

.proc add_kind_score                    ; Y = kind; keeps X and Y
        lda k_score_lo,y
        sta tmp
        lda k_score_hi,y
.endproc
.proc add_score                         ; A = high, tmp = low byte, BCD; keeps X and Y
        sta tmp+1
        sei                             ; interrupts do not expect decimal mode
        sed
        clc
        lda score
        adc tmp
        sta score
        lda score+1
        adc tmp+1
        sta score+1
        lda score+2
        adc #0
        sta score+2
        cld
        cli
        tya
        pha
        jsr draw_score
        pla
        tay
        rts
.endproc

.proc check_high
        lda score
        cmp high
        lda score+1
        sbc high+1
        lda score+2
        sbc high+2
        bcc :+
        ldx #2
copy:   lda score,x
        sta high,x
        dex
        bpl copy
:       rts
.endproc

.proc draw_grease                       ; everybody's drops, in the dragon's colour; keeps X and Y
        txa
        pha
        tya
        pha
        ldx players
        dex
player_:
        ldy drops_place,x               ; alone behind the word, together side by side
        lda first_slot
        bne :+
        ldy #19
:       sty tmp+1
        lda #0
        sta tmp
next:   ldy tmp
        lda grease,x
        bpl :+
        lda #0                          ; -1 = out of the game
:       sta tmp+2
        cpy tmp+2
        lda #CH_DROP
        bcc full
        lda #CH_DRY
        cpy #START_GREASE
        bcc full
        lda #0
full:   cpy tmp+2
        ldy tmp+1
        sta SCREEN,y
        lda ship_colour,x
        bcc :+
        lda #11
:       sta COLOURS,y
        inc tmp+1
        inc tmp
        lda tmp
        cmp #MAX_GREASE
        bne next
        dex
        bpl player_
        pla
        tay
        pla
        tax
        rts
drops_place: .byte 14, 21
.endproc

.proc clock_reset
        ldx #3
        lda #0
        sta clock_frac
:       sta clock,x
        dex
        bpl :-
        rts
.endproc

.proc clock_update                      ; the dragon's own time, slower near the hole
        ldx part
        lda lv_clock,x
        bne :+
        lda bar
        sec
        sbc #HOLE_BAR
        bcc done
        cmp #SWALLOW_BAR - HOLE_BAR
        bcs done
        tax
        lda hole_clock,x
:       clc
        adc clock_frac
        sta clock_frac
        bcc done
        ldx #0
carry:  inc clock,x
        lda clock,x
        cmp limit,x
        bcc show
        lda #0
        sta clock,x
        inx
        cpx #4
        bne carry
show:   lda clock+3
        clc
        adc #CH_0
        sta SCREEN + 34
        lda clock+2
        adc #CH_0
        sta SCREEN + 36
        lda clock+1
        adc #CH_0
        sta SCREEN + 37
        lda clock
        adc #CH_0
        sta SCREEN + 39
done:   rts
limit:  .byte 10, 10, 6, 10
.endproc

.proc draw_tempo
        ldx bar
        lda bar_tempo,x
        ldx #$ff
        sec
:       inx
        sbc #100
        bcs :-
        adc #100
        pha
        txa
        clc
        adc #CH_0
        sta SCREEN + 24*40 + 6
        pla
        ldx #$ff
        sec
:       inx
        sbc #10
        bcs :-
        adc #CH_0 + 10
        sta SCREEN + 24*40 + 8
        txa
        clc
        adc #CH_0
        sta SCREEN + 24*40 + 7
        rts
.endproc
