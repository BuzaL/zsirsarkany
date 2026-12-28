; ---------------------------------------------------------------------------
; The two score lines: 8 sprites in the upper border, 8 in the lower one, each three
; letters wide. Position 0-23 is the upper line, 24-47 the lower one.
;   upper:  score, grease, clock; with two dragons one bar above the other
;   lower:  round, tempo, high score
; ---------------------------------------------------------------------------
HP_SCORE   = 0
HP_CLOCK   = 20
TEXT_LINE  = 6                  ; letters begin on this line of an upper sprite
.assert HP_BAR + BAR_CELLS <= 18, error, "the bar runs into the clock"
HP_ROUND   = 24 + 2
HP_TEMPO   = 24 + 11
HP_HIGH    = 24 + 18
HUD_DATA   = $4000 + SPR_HUD * 64

.segment "RODATA"
hud_lo: .repeat 48, i
        .byte <(HUD_DATA + (i / 3) * 64 + (i .mod 3) + (i < 24) * TEXT_LINE * 3)
        .endrepeat
hud_hi: .repeat 48, i
        .byte >(HUD_DATA + (i / 3) * 64 + (i .mod 3) + (i < 24) * TEXT_LINE * 3)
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
        jsr letter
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

topline: .repeat 6
        .byte CH_0                      ; the score
        .endrepeat
        .res 14
        .byte CH_0, CH_COLON, CH_0, CH_0 | $80      ; and the time
.proc hud_draw
        jsr hud_colour_reset
        lda #<topline
        sta q
        lda #>topline
        sta q+1
        ldx #0
        jsr hud_text
        ldx #t_lowline
        jsr text_from
        ldx #24
        jsr hud_text
        lda ship_colour
        .repeat ::BAR_SPRITES, i
        sta hud_colour + BAR_SPRITE + i
        .endrepeat
        ldx #$ff
        lda first_slot
        beq :+
        ldx ship_colour+1
:       stx split_colour
       lda round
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
        jsr draw_bars
        ldx first_slot
:       jsr draw_bombs
        dex
        bpl :-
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
.proc add_score                         ; A = high, tmp = low byte, BCD, a multiple of 10; keeps X and Y
        sta tmp+1                       ; times m_factor / 10: its tens times the points, its ones times a tenth of them
        sty keep+1
        sei                             ; interrupts do not expect decimal mode
        sed
        lda m_factor
        lsr
        lsr
        lsr
        lsr
        jsr times
        ldy #4
:       lsr tmp+1
        ror tmp
        dey
        bne :-
        lda m_factor
        and #15
        jsr times
        cld
        cli
        inc score_new                   ; drawn once per frame
keep:   ldy #0
        rts
times:  tay
        beq done
again:  clc
        lda score
        adc tmp
        sta score
        lda score+1
        adc tmp+1
        sta score+1
        lda score+2
        adc #0
        sta score+2
        dey
        bne again
done:   rts
.endproc

.proc hud_update                        ; every frame
        lda score_new
        beq :+
        lda #0
        sta score_new
        jsr draw_score
:       lda frame                       ; a bar runs after its dragon's grease, 25 units a second
        and #1
        cmp first_slot                  ; there may be only one
        beq :+
        bcs done
:       tax
        jsr run
        txa                             ; and the heat below it
        ora #2
        tax
run:    lda hp_shown,x
        cmp hp,x
        beq done
        bcc more
        dec hp_shown,x
        lda hp_shown,x
        bcs :+                          ; always
more:   inc hp_shown,x
:       lsr
        lsr
        tay
        txa
        pha
        jsr bar_cell
        pla
        tax
done:   rts
.endproc

.proc check_high                        ; carry set: a new high score
        lda score
        cmp high
        lda score+1
        sbc high+1
        lda score+2
        sbc high+2
        bcc :+
        ldx #2
        stx unsaved
copy:   lda score,x
        sta high,x
        dex
        bpl copy
        sec
:       rts
.endproc

; The bars, drawn straight into the sprites.
.segment "RODATA"
;                    grease: alone, two: first, second   heat: the same
bar_first:      .byte 3 * 3,   0 * 3, 12 * 3                            ; upper line of the frame, as a byte in the sprite
bar_last:       .byte 16 * 3,  6 * 3, 18 * 3                            ; lower line
bar_fill:       .byte 5 * 3,   2 * 3, 14 * 3,    18 * 3,  8 * 3, 20 * 3 ; first line of the grease
bar_lines:      .byte 10,      3,     3,         2,       1,     1      ; and how many
filled:         .byte $00, $c0, $f0, $fc, $ff
.segment "CODE"
.proc draw_bars                         ; all of them, as they are now
        ldx first_slot
next:   lda hp,x
        sta hp_shown,x
        ldy #BAR_CELLS-1
:       jsr bar_cell
        lda bar_first,x                 ; bar_cell leaves the kind of bar in X
        jsr line
        lda bar_last,x
        jsr line
        lda player                      ; the heat
        ora #2
        tax
        lda hp,x
        sta hp_shown,x
        ldy column
        jsr bar_cell
        lda player
        and #1
        tax
        ldy column
        dey
        bpl :-
        dex
        bpl next
        rts
line:   tay
        lda #$ff
        sta (q),y
        rts
.endproc

.proc bar_cell                          ; Y = cell 0-9 of dragon X's bar; q = its sprite column
        sty column
        stx player
        tya
        asl
        asl
        sta tmp
        sec
        lda hp_shown,x
        sbc tmp                         ; units in this cell: 0-4
        bcs :+
        lda #0
:       cmp #5
        bcc :+
        lda #4
:       pha
        lda hud_lo + HP_BAR,y
        sec
        sbc #TEXT_LINE * 3
        sta q
        lda hud_hi + HP_BAR,y
        sbc #0
        sta q+1
        pla
        tay
        lda filled,y
        sta tmp
        txa                             ; which line of the tables?
        ldy first_slot
        bne :+
        lsr                             ; 0, 2 -> 0, 3
        beq :++
        lda #3
        bne :++
:       cmp #2                          ; 0, 1, 2, 3 -> 1, 2, 4, 5
        adc #1
:       tax
        lda bar_lines,x
        sta tmp+1
        ldy bar_fill,x
:       lda tmp
        sta (q),y
        iny
        iny
        iny
        dec tmp+1
        bne :-
        rts
.endproc

; The bombs of dragon X: one at each end of its bar, in the same colour. Keeps X.
.segment "RODATA"
bomb_line:      .byte 6 * 3,   0 * 3, 12 * 3    ; alone, two: first, second
bomb_place:     .byte HP_BAR + BAR_CELLS, HP_BAR - 1
.assert HP_BAR + BAR_CELLS < (BAR_SPRITE + BAR_SPRITES) * 3 && HP_BAR - 1 >= BAR_SPRITE * 3, error, "the bombs need sprites of the bar"
.segment "CODE"
.proc draw_bombs
        stx keep_x+1
        lda bombs,x
        sta tmp
        lda first_slot
        beq :+
        inx
        txa
:       tax
        lda bomb_line,x
        sta tmp+1
        ldx #1
next:   ldy bomb_place,x
        lda hud_lo,y
        sec
        sbc #TEXT_LINE * 3
        clc
        adc tmp+1
        sta q
        lda hud_hi,y
        sta q+1
        lda #0                          ; is there a bomb for this place?
        cpx tmp
        bcs :+
        lda #$ff
:       sta tmp+2
        stx tmp+3
        ldx #7
line:   ldy times3,x
        lda CHARSET + CH_BOMB*8,x
        and tmp+2
        sta (q),y
        dex
        bpl line
        ldx tmp+3
        dex
        bpl next
keep_x: ldx #0
        rts
times3: .byte 0, 3, 6, 9, 12, 15, 18, 21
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
