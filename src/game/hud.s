; ---------------------------------------------------------------------------
; The two score lines: 8 sprites in the upper border, 8 in the lower one, each three
; letters wide. Position 0-23 is the upper line, 24-47 the lower one.
;   upper:  score, grease, clock; with two dragons one bar above the other
;   lower:  round, level, tempo, high score
; ---------------------------------------------------------------------------
HP_SCORE   = 0
HP_CLOCK   = 20
TEXT_LINE  = 6                  ; letters begin on this line of an upper sprite
.assert HP_BAR + BAR_CELLS <= 18, error, "the bar runs into the clock"
HP_ROUND   = 24 + 2
HP_LEVEL   = 24 + 6
HP_TEMPO   = 24 + 8
HP_LABEL   = 24 + 15            ; of the high score, the only word in the language of the game
HP_HIGH    = 24 + 18
HUD_DATA   = $4000 + SPR_HUD * 64

.segment "RODATA"
hud_lo: .repeat 24, i                   ; where a letter of the upper line begins; in the lower line it is 512 bytes further
        .byte <(HUD_DATA + (i / 3) * 64 + (i .mod 3) + TEXT_LINE * 3)
        .endrepeat                      ; and TEXT_LINE lines higher. The first 12 lie in one page, the next in the other
.assert <HUD_DATA = 0, error, "the score lines must begin with a page"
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
        ldy #>HUD_DATA
        txa
        cmp #24
        bcc :+
        ldy #>HUD_DATA + 2
        sbc #24
:       cmp #12
        bcc :+
        iny
:       sty to+2
        tay
        lda hud_lo,y
        cpx #24
        bcc :+
        sbc #TEXT_LINE * 3
:       sta to+1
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

.proc hud_draw
        jsr hud_colour_reset
        jsr behind
        lda #<topline
        sta q
        lda #>topline
        sta q+1
        ldx #0
        jsr hud_text
        jsr front_again
        ldx #t_lowline
        jsr text_from
        ldx #HP_LABEL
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
        ldx stage
        inx
        txa
        ldx #HP_LEVEL
        jsr one_digit
        lda lap
        jsr tens
        ldx #HP_ROUND
        cpy #0
        beq :+
        pha
        tya
        adc #CH_0 - 1                   ; (carry is set)
        jsr hud_put
        inx
        pla
:       jsr hud_put
        jsr draw_high
        jsr draw_score
        jsr draw_bars
        ldx first_slot
:       jsr draw_bombs
        dex
        bpl :-
        jmp draw_tempo
.endproc

.proc tens                              ; number A + 1: Y = its tens, A = the character of the last digit
        clc
        adc #1
of:     ldy #$ff
        sec
:       iny
        sbc #10
        bcs :-
        adc #CH_0 + 10
        rts
.endproc
.proc draw_score
        ldx #HP_SCORE
        lda score+2
        jsr two_digits
        lda score+1
        jsr two_digits
        lda score
        jmp two_digits
.endproc
.proc draw_high
        ldx #HP_HIGH
        lda high+2
        jsr two_digits
        lda high+1
        jsr two_digits
        lda high
.endproc                                ; falls through
.proc two_digits                        ; A = two decimal digits, at X and X+1
        pha
        lsr
        lsr
        lsr
        lsr
        jsr one_digit
        pla
        and #15
.endproc                                ; falls through
.proc one_digit                         ; A = 0-9, at X; then X+1
        clc
        adc #CH_0
        jsr hud_put
        inx
        rts
.endproc

.proc pebble_score                      ; the points of a pebble; keeps X and Y
        lda #SCORE_PEBBLE
        sta tmp
        lda #0
        beq add_score
.endproc
.proc add_kind_score                    ; Y = kind; keeps X and Y
        lda k_score_lo,y
        sta tmp
        lda k_score_hi,y
.endproc
.proc add_score                         ; A = high, tmp = low byte, BCD, a multiple of 10; keeps X and Y
        sta tmp+1                       ; times m_factor / 10: its tens times the points, its ones times a tenth of them
        sty keep+1
        sed                             ; (no sei: it took up to some lines, and an interrupt that came too late for the next one stopped all of them until
                                        ; the next frame. "special" in irq.s begins with cld)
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


; The bars, drawn straight into the sprites.
.segment "RODATA"
;                    grease: alone, two: first, second   heat: the same
bar_first:      .byte 3 * 3,   0 * 3, 12 * 3                            ; upper line of the frame, as a byte in the sprite
bar_last:       .byte 16 * 3,  6 * 3, 18 * 3                            ; lower line
bar_fill:       .byte 5 * 3,   2 * 3, 14 * 3,    18 * 3,  8 * 3, 20 * 3 ; first line of the grease
.assert bend_hi - bar_lines = 1 && BEND_NEAR = 6 && BEND / 14 / 256 = 2, error, "bar_lines (beam.s): 10, 3, 3, 2, 1, 1"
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
        cpy #12 - HP_BAR
        lda #>HUD_DATA
        adc #0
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
        cpy #12
        lda #>HUD_DATA
        adc #0
        sta q+1
        lda #0                          ; is there a bomb for this place?
        cpx tmp
        bcs :+
        lda #$ff
:       sta tmp+2
        stx tmp+3
        ldy #7 * 3
        ldx #7
line:
        lda CHARSET + CH_BOMB*8,x
        and tmp+2
        sta (q),y
        dey
        dey
        dey
        dex
        bpl line
        ldx tmp+3
        dex
        bpl next
keep_x: ldx #0
        rts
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
        lda #NORMAL_CLOCK
        cpx #HOLE_PART
        bcc :+
        cpx #KIND_VORTEX
        beq :+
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
        ldx #HP_CLOCK
        jsr one_digit
        inx                             ; (the colon)
        lda clock+2
        jsr one_digit
        lda clock+1
        jmp one_digit
done:   rts
limit:  .byte 10, 10, 6, 10
.endproc

.proc tempo_now                         ; A = tempo of the song as it is written, without music_scale: music_speed * 2.9375 / 256; carry: + 256
        ldx music_speed                 ; three times the low byte ...
        lda #0
        cpx #$55
        adc #0
        cpx #$ab
        adc music_speed+1               ; ... and three times the high one, less a sixteenth of it
        adc music_speed+1               ; (carry is clear)
        sta tmp
        lda music_speed+1
        lsr
        lsr
        lsr
        lsr
        eor #$ff
        sec
        adc music_speed+1
        clc
        adc tmp
        rts
.endproc
.proc draw_tempo                        ; as it is heard
        jsr tempo_now
        sta tmp
        ldy #0
        jsr hundreds
        ldx music_scale                 ; and as many 128ths of it on top
        stx tmp+1
:       asl tmp+1
        bcc :+
        clc
        adc tmp
        jsr hundreds
:       lsr tmp
        ldx tmp+1
        bne :--
        pha
        tya
        ldx #HP_TEMPO
        jsr one_digit
        pla
        jsr tens::of
        ldx #HP_TEMPO+2
        jsr hud_put
        tya
        clc
        adc #CH_0
        dex
        jmp hud_put
hundreds:                               ; takes them away from A (+ 256 with carry) and counts them in Y
        bcs :++
:       cmp #100
        bcc :++
:       sbc #100
        iny
        bne :--
:       rts
.endproc

.segment "BEHIND2"
topline: .repeat 6
        .byte CH_0                      ; the score
        .endrepeat
        .res 14
        .byte CH_0, CH_COLON, CH_0, CH_0            ; and the time. hud_draw goes on with the lower line
midline: .byte CH_R, CH_DOT, CH_0, 0, CH_L, CH_DOT, CH_0, 0, CH_0, CH_0, CH_0, CH_B, CH_P, CH_M, $80

.ifdef TAPE                             ; (room)
.segment "CODE3"
.else
.segment "CODE2"
.endif
.proc print_round                       ; over the name of the stage: the word and its number, 1 to 3, in the middle. The text has two blanks for
                                        ; the number, at its end or, from right to left, at its beginning (tools/letters.js)
        ldx #t_round
        jsr text_from
        ldy #$ff
:       iny
        lda (q),y
        bpl :-
        tya                             ; its length - 1: (39 - Y) / 2 columns are free on the left
        lsr
        eor #$ff
        sec
        adc #19
        tay
        lda #13
        ldx #7
        jsr print_at
        lda (p),y                       ; (Y = its last letter, all the pointers are still there)
        beq :+
        ldy #0                          ; from right to left
:
        lda lap
        clc
        adc #CH_0 + 1
        .assert LAPS < 10, error, "one digit"
        jmp put_yellow
.endproc
.segment "CODE"
put_yellow:
        sta (p),y
        sta (bk),y
        lda #13
        sta (r),y
        sta (bc),y
        rts
