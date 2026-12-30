; ---------------------------------------------------------------------------
; The demo's mixer: how loud music and shot are and how they share the voice, to be set while everything plays (part of sounds.s).
; What the values do is nothing that the game could not have as other numbers in its tables:
;   music, chords   the sustain of the instruments: level * value / 15 (heard from the next note on)
;   shot            what is added to the sound's own loudness, or taken from it; the laser of now: its loudness in PREMIX
;   share           premix_mask: how many of four calls (40 ms) belong to the shot; 3 = all but the first two calls of a note, 4 = CLASSIC
;   duck, tuned, grid   see music/weapon-sounds.s
; ---------------------------------------------------------------------------
MIX_ROW  = 7                    ; the first line
MIX_LINES = 8
M_MUSIC = 0
M_CHORDS = 1
M_SHOT = 2
M_SHARE = 3
M_DUCK = 4
M_TUNED = 5
M_GRID = 6
M_OWN = 7
NO_CHANGE = 11                  ; the shot's loudness as it stands in the table
.segment "BSS"
mixer:      .res 7              ; music, chords, shot: 0 to 15; share: 0 to 4; duck, tuned, grid: 0, 1
own_level:        .res 12             ; for each line of weapons: how much louder, 8 = not
preset:     .res 1              ; the one that is on, or 3
last_share: .res 1
mix_line:   .res 1
sideways:   .res 1
sr_kept:    .res 33             ; the instruments' loudness as it was

.segment "CODEMORE"
.proc do_mix                            ; CLASSIC, and back
        lda #4
        ldx mixer + M_SHARE
        cpx #4
        bne :+
        lda last_share
:       sta mixer + M_SHARE
        jmp mix_changed
.endproc
.proc do_preset
        sta preset
        sta tmp
        asl                             ; * 7
        asl
        asl
        sec
        sbc tmp
        tax
        ldy #0
:       lda presets,x
        sta mixer,y
        inx
        iny
        cpy #7
        bne :-
        jmp mix_set
.endproc
presets:    .byte 15, 15, 5, 2, 0, 0, 0         ; as the game has it now (the shot six levels softer than in CLASSIC)
            .byte 12, 15, 15, 2, 0, 0, 0        ; louder shot
            .byte 12, 13, 15, 2, 1, 1, 1        ; climbs into the music
.proc do_reset                          ; everything but the marks
        ldx #11
        lda #8
:       sta own_level,x
        dex
        bpl :-
        lda #2
        jmp do_preset
.endproc
.proc do_set                            ; from the browser: number of the line * 32 + value
        pha
        lsr
        lsr
        lsr
        lsr
        lsr
        tax
        pla
        and #$1f
        jmp set_value
.endproc
.proc do_own                            ; 1 or 255 for this weapon
        ldx line
        clc
        adc own_level,x
        ldx #M_OWN
.endproc                                ; falls through
.proc set_value                         ; line X of the mixer = A, if that is possible
        cmp most,x                      ; (one more than the highest)
        bcs out
        cpx #M_OWN
        beq mine
        sta mixer,x
        jmp mix_changed
mine:   ldx line
        sta own_level,x
        jmp mix_drawn
out:    rts
.endproc
most:       .byte 16, 16, 16, 5, 2, 2, 2, 17
mix_changed:
        lda #3                          ; none of the three any more
        sta preset
mix_set:
        ldx mixer + M_SHARE
        cpx #4
        beq mix_drawn
        stx last_share
mix_drawn:
        php
        sei
        jsr apply_mix
        plp
        lda page
        cmp #1
        bne :+
        jmp draw_mixer
:       jmp draw_status

.proc apply_mix
        ldx #32
sustain:
        lda sr_kept,x
        lsr
        lsr
        lsr
        lsr
        beq silent                      ; (the silent bar)
        ldy mixer + M_MUSIC
        jsr times
        cpx #11
        bcc :+
        cpx #22
        bcs :+
        ldy mixer + M_CHORDS
        jsr times
:       cmp #1
        bcs :+
        lda #1
:       asl
        asl
        asl
        asl
silent: sta tmp
        lda sr_kept,x
        and #$0f
        ora tmp
        sta inst_sr,x
        dex
        bpl sustain
        inx
        stx ws_up
        stx ws_down
        ldx line
        lda own_level,x
        clc
        adc mixer + M_SHOT
        sec
        sbc #8 + NO_CHANGE              ; -19 to + 12
        bcc softer
        asl
        asl
        asl
        asl
        sta ws_up
        lda #$f0
        bne old                         ; always
softer: eor #$ff
        adc #1                          ; (carry is clear)
        cmp #16
        bcc :+
        lda #15
:       sta tmp
        asl
        asl
        asl
        asl
        sta ws_down
        lda #15                         ; the old laser in PREMIX: 15 is as loud as it can be
        sec
        sbc tmp
        asl
        asl
        asl
        asl
old:    sta ws_old
        lda mixer + M_DUCK
        sta ws_duck
        lda mixer + M_TUNED
        sta ws_tuned
        lda mixer + M_GRID
        sta ws_grid
        ldy #0
        ldx mixer + M_SHARE
        cpx #3
        bne :+
        iny
:       sty ws_first
        ldy #SHOT_PREMIX
        cpx #4
        bne :+
        ldy #SHOT_CLASSIC
        dex
:       sty shot_mode
        txa
        asl
        asl
        tax
        ldy #0
:       lda masks,x
        sta premix_mask,y
        inx
        iny
        cpy #4
        bne :-
        rts
times:  sta tmp                         ; A * Y / 15, rounded; keeps X
        lda #7
        cpy #0
        beq :++
        clc
:       adc tmp                         ; (never more than 232)
        dey
        bne :-
:       ldy #255
        sec
:       iny
        sbc #15
        bcs :-
        tya
        rts
.endproc
masks:      .byte 1,0,0,0, 1,0,1,0, 1,1,1,0, 1,1,1,0

.proc do_side                           ; the other cursor key: a value of the mixer; elsewhere like the first one
        ldy page
        cpy #1
        bne :+
        sty sideways
:       jmp do_cursor
.endproc
.proc mix_cursor                        ; A = 1 or 255
        ldx sideways
        bne value
        clc
        adc mix_line
        bpl :+
        lda #MIX_LINES - 1
:       cmp #MIX_LINES
        bcc :+
        lda #0
:       sta mix_line
        jmp draw_mixer
value:  ldx #0
        stx sideways
        ldx mix_line
        cpx #M_OWN
        bne :+
        jmp do_own
:       clc
        adc mixer,x
        jmp set_value
.endproc

; --- its page, and its numbers on the page of marks --------------------------------------------------------------
.proc number                            ; A = 0 to 99 to (q),y, two places
        ldx #0
:       cmp #10
        bcc :+
        sbc #10
        inx
        bne :-
:       pha
        txa
        beq :+
        clc
        adc #CH_0
:       sta (q),y
        iny
        pla
        clc
        adc #CH_0
        sta (q),y
        rts
.endproc
.proc signed                            ; A - 8 with its sign to (q), in yellow
        ldy #0
        sec
        sbc #8
        bcs plus
        eor #$ff
        adc #1                          ; (carry is clear)
        ldx #CH_MINUS
        bne :+
plus:   ldx #CH_PLUS
:       pha
        txa
        sta (q),y
        lda #7
        sta (r),y
        iny
        sta (r),y
        pla
        clc
        adc #CH_0
        sta (q),y
        rts
.endproc
.proc draw_mixer
        ldx #MIX_LINES - 1
next:   stx count
        txa
        clc
        adc #MIX_ROW
        tax
        lda #1
        jsr place
        ldx count
        ldy #0
        tya
        cpx mix_line
        bne :+
        lda #CH_ARROW
:       sta (q),y
        lda #7
        sta (r),y
        txa
        clc
        adc #MIX_ROW
        tax
        lda #18
        jsr place
        ldx count
        cpx #M_SHARE
        bcs words
        lda mixer,x                     ; a row of fifteen lamps, and the number
        sta tmp
        ldy #14
:       lda #CH_LAMP
        sta (q),y
        lda #11
        cpy tmp
        bcs :+
        lda lamps,x
:       sta (r),y
        dey
        bpl :--
        ldy #17
        lda #1
        sta (r),y
        dey
        sta (r),y
        lda tmp
        jsr number
        jmp drawn
words:  bne :+
        lda mixer,x
        clc
        adc #t_share0
        bne say                         ; always
:       cpx #M_OWN
        beq own_one
        lda mixer,x
        clc
        adc #t_off
say:    ldy #13
        sty ink
        ldy #18
        sty width
        jsr print
        jmp drawn
own_one:
        ldx line
        lda own_level,x
        jsr signed
        ldx line                        ; and whose it is
        lda weapon_ink,x
        sta ink
        lda #15
        sta width
        ldx #MIX_ROW + M_OWN
        lda #22
        jsr place
        ldx line
        lda weapon_at,x
        clc
        adc #t_weapon0
        jsr print
drawn:  ldx count
        dex
        bmi :+
        jmp next
:       ldx #1                          ; how the chosen one is made
how:    stx count
        lda #15
        sta ink
        lda #39
        sta width
        txa
        clc
        adc #17
        tax
        lda #1
        jsr place
        lda mix_line
        asl
        adc count
        adc #t_how0
        jsr print
        ldx count
        dex
        bpl how
        ldx #2                          ; which preset
which:  stx count
        ldy #12
        cpx preset
        bne :+
        ldy #7
:       sty ink
        lda #0
        sta width
        lda preset_at,x
        ldx #21
        jsr place
        lda count
        clc
        adc #t_preset0
        jsr print
        ldx count
        dex
        bpl which
        rts
.endproc
lamps:      .byte 14, 13, 7
.proc own_mark                          ; the page of marks: what is added to the weapon of line "count"
        ldx count
        lda own_level,x
        cmp #8
        beq out
        pha
        txa
        clc
        adc #MARK_ROW
        tax
        lda #37
        jsr place
        pla
        jmp signed
out:    rts
.endproc
.proc all_marks                         ; and the values for all of them
        ldx #2
:       stx count
        ldy value_at,x
        sty tmp+1
        lda #1
        ldx #21
        jsr place
        ldy tmp+1
        lda #1
        sta (r),y
        iny
        sta (r),y
        dey
        ldx count
        lda mixer,x
        jsr number
        ldx count
        dex
        bpl :-
        lda #13
        sta ink
        lda #0
        sta width
        ldx #22
        lda #1
        jsr place
        lda mixer + M_SHARE
        clc
        adc #t_share0
        jsr print
        ldx #2
next:   stx count
        lda mixer + M_DUCK,x
        beq :+
        ldy count
        lda flag_at,y
        ldx #22
        jsr place
        lda count
        clc
        adc #t_line4
        jsr print
:       ldx count
        dex
        bpl next
        rts
.endproc
value_at:   .byte 7, 21, 32
flag_at:    .byte 14, 24, 33
