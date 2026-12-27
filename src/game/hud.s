; ---------------------------------------------------------------------------
; The two score lines: 8 sprites in the upper border, 8 in the lower one, each three
; letters wide. Position 0-23 is the upper line, 24-47 the lower one.
;   upper:  grease of dragon 1, score, clock, grease of dragon 2
;   lower:  round, tempo, high score
; ---------------------------------------------------------------------------
HP_SCORE   = 6
HP_CLOCK   = 13
HP_ROUND   = 24 + 2
HP_TEMPO   = 24 + 11
HP_HIGH    = 24 + 18
HUD_DATA   = $4000 + SPR_HUD * 64

.segment "RODATA"
hud_lo: .repeat 48, i
        .byte <(HUD_DATA + (i / 3) * 64 + (i .mod 3))
        .endrepeat
hud_hi: .repeat 48, i
        .byte >(HUD_DATA + (i / 3) * 64 + (i .mod 3))
        .endrepeat
hud_colours: .byte COL_HUD,COL_HUD,COL_HUD,COL_HUD, 7,7,7,7
             .byte COL_HUD2,COL_HUD2,COL_HUD2,COL_HUD2,COL_HUD2, 15,15,15

.segment "CODE"
.proc hud_put                           ; character A at position X; keeps X and Y
        cmp hud_shown,x
        bne :+
        rts
:       sta hud_shown,x
        sty keep_y+1
        sta from+1
        lda hud_lo,x
        sta to+1
        lda hud_hi,x
        sta to+2
        lda #0                          ; from = CHARSET + 8 * character
        asl from+1
        rol
        asl from+1
        rol
        asl from+1
        rol
        adc #>CHARSET
        sta from+2
        stx keep_x+1
        ldy #0
        ldx #0
from:   lda $ffff,y
to:     sta $ffff,x
        inx
        inx
        inx
        iny
        cpy #8
        bne from
keep_x: ldx #0
keep_y: ldy #0
        rts
.endproc

; Empties all 16 sprites of the score lines, the grease bars too.
.proc hud_clear
        lda #0
        tax
:       .repeat 4, i
        sta HUD_DATA + i * 256,x
        .endrepeat
        inx
        bne :-
        ldx #47
:       sta hud_shown,x
        dex
        bpl :-
        rts
.endproc

.proc hud_text                          ; the text at q from position X on
        ldy #0
:       lda (q),y
        and #$7f
        jsr hud_put
        lda (q),y
        bmi done
        inx
        iny
        bne :-
done:   rts
.endproc

.proc hud_colour_reset
        ldx #15
:       lda hud_colours,x
        sta hud_colour,x
        dex
        bpl :-
        rts
.endproc

.proc hud_draw
        jsr hud_colour_reset
        ldx #t_topline
        jsr text_from
        ldx #0
        jsr hud_text
        ldx #t_lowline
        jsr text_from
        ldx #24
        jsr hud_text
        lda ship_colour
        sta hud_colour
        sta hud_colour+1
        lda first_slot
        beq :+
        lda ship_colour+1
        sta hud_colour+6
        sta hud_colour+7
:       lda round
        clc
        adc #1
        ldy #$ff
        sec
:       iny
        sbc #10
        bcs :-
        adc #CH_0 + 10
        ldx #HP_ROUND+1
        jsr hud_put
        tya
        clc
        adc #CH_0
        dex
        jsr hud_put
        jsr draw_high
        jsr draw_score
        jsr draw_hp
        jmp draw_tempo
.endproc

.macro two_digits value                 ; BCD, at X and X+1
        lda value
        lsr
        lsr
        lsr
        lsr
        clc
        adc #CH_0
        jsr hud_put
        inx
        lda value
        and #15
        clc
        adc #CH_0
        jsr hud_put
        inx
.endmacro
.proc draw_score
        ldx #HP_SCORE
        two_digits score+2
        two_digits score+1
        two_digits score
        rts
.endproc
.proc draw_high
        ldx #HP_HIGH
        two_digits high+2
        two_digits high+1
        two_digits high
        rts
.endproc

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
        inc score_new                   ; drawn once per frame
        rts
.endproc

.proc hud_update                        ; every frame
        lda score_new
        beq :+
        lda #0
        sta score_new
        jmp draw_score
:       rts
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

; The bars: one pixel per unit of grease, drawn straight into the sprites, over positions
; 0-4 for the first dragon and 19-23 for the second. Keeps X and Y.
.proc draw_hp
        txa
        pha
        tya
        pha
        ldx #0
        ldy hp
        jsr bar_
        lda first_slot
        beq done
        ldx #19
        ldy hp+1
        jsr bar_
done:   pla
        tay
        pla
        tax
        rts
bar_:   lda #5
        sta tmp+2
next:   lda hud_lo,x
        sta q
        lda hud_hi,x
        sta q+1
        tya                             ; filled pixels in these eight
        cmp #8
        bcc :+
        lda #8
:       sta tmp+1
        tya
        sec
        sbc tmp+1
        pha
        ldy tmp+1
        lda filled,y
        sta tmp
        lda #$ff                        ; frame above and below
        ldy #0
        sta (q),y
        ldy #21
        sta (q),y
        lda tmp
        ldy #3*2
:       sta (q),y
        iny
        iny
        iny
        cpy #3*6
        bne :-
        pla
        tay
        inx
        dec tmp+2
        bne next
        rts
filled: .byte $00, $80, $c0, $e0, $f0, $f8, $fc, $fe, $ff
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
        ldx #HP_CLOCK
        jsr hud_put
        lda clock+2
        clc
        adc #CH_0
        ldx #HP_CLOCK+2
        jsr hud_put
        lda clock+1
        clc
        adc #CH_0
        inx
        jsr hud_put
        rts
done:   rts
limit:  .byte 10, 10, 6, 10
.endproc

.proc draw_tempo
        ldx bar
        lda bar_tempo,x
        ldy #$ff
        sec
:       iny
        sbc #100
        bcs :-
        adc #100
        pha
        tya
        clc
        adc #CH_0
        ldx #HP_TEMPO
        jsr hud_put
        pla
        ldy #$ff
        sec
:       iny
        sbc #10
        bcs :-
        adc #CH_0 + 10
        ldx #HP_TEMPO+2
        jsr hud_put
        tya
        clc
        adc #CH_0
        dex
        jmp hud_put
.endproc
