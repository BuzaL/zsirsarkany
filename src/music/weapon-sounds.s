; ---------------------------------------------------------------------------
; A sound of its own for every weapon: one small engine and a table, eight bytes for each piece of a sound, one to three pieces
; for most of them. It takes the voice the laser takes now (the arpeggio's), in both ways: CLASSIC all of it until
; the sound is over, PREMIX in turns with the arpeggio (premix_mask). Only there with -D WEAPON_SOUNDS; the hooks are in player.s.
;
;   weapon_shot  A = low, Y = high byte of the sound's address, X = dragon 0 or 1. Just before music_play, like music_shot.
;                The second dragon's sounds are a fourth lower. The dragon's cry and the good news are more important than a shot.
;
; A piece:
;   0  waveform, with bit 0 set (gate); + 8: strike the envelope again; + 4 ring, + 2 sync with the melody's voice; 0 = the end
;   1  how many calls (10 ms)
;   2  pitch, high byte; 0 = go on from where it is
;   3  what is added to the pitch with every call, signed, 1/16 of the unit of byte 2; its two digits have changed places
;   4  added to byte 2 ...
;   5  ... in those calls whose number has one of these bits set, counted from the end: 1 every other call, 2 two and two, 4, 8
;   6  pulse width: low digit (8 = square), high digit: what is added with every call, 1/16 of that
;   7  loudness: high digit; low digit: one level softer after so many calls, 0 = it stays
; (Loudness can only go down within a piece, or go up with a strike: the chip knows nothing else.)
;
; How shot and music get along. With -D WS_LIVE these are variables that a program may change while it plays (the demo), otherwise constants:
;   WS_LEVEL    1-15 how loud the sounds are: sustain = (loudness + 4, but not more than 15) * WS_LEVEL / 15, rounded up; below 8 the strike is as
;                    short as the chip can. (WS_LIVE: ws_map holds the 16 results)
;   WS_FIRST    1    PREMIX: the arpeggio is only heard for the first two calls of its notes, instead of premix_mask
;   WS_DUCK     1    while a sound lasts the bass goes back: a quarter of the cutoff, and half its loudness until its next note
;   WS_TUNED    1    what is no noise begins on the note that the arpeggio plays, in the octave that is nearest to the table's pitch;
;                    alt becomes a fifth, the second dragon plays an octave lower
;   WS_GRID     1    a sound begins with the next step of the notes (32nd), not at once
; ---------------------------------------------------------------------------
.export weapon_shot, ws_left
.ifdef WS_LIVE
.export ws_map, ws_most, ws_ad, ws_on, ws_drum, ws_first, ws_duck, ws_tuned, ws_grid, ws_old, ws_wave
.endif

.segment "MUSICVAR"
ws_left:    .res 1              ; calls left of this piece, 0 = no sound
ws_at:      .res 2              ; the next piece
ws_low:     .res 1              ; <> 0: the second dragon
ws_wave:    .res 1
ws_strike:  .res 1
ws_pl:      .res 1
ws_ph:      .res 1
ws_dl:      .res 1
ws_dh:      .res 1
ws_alt:     .res 1
ws_mask:    .res 1
ws_pwl:     .res 1
ws_pwh:     .res 1
ws_sweep:   .res 1
ws_loud:    .res 1
ws_fade:    .res 1
ws_wait:    .res 1
ws_go:      .res 1              ; a step of the notes has gone by
ws_note:    .res 1              ; calls that still belong to a new note of the arpeggio
.ifdef WS_LIVE
ws_map:     .res 16             ; loudness -> sustain
ws_most:    .res 1              ; the highest sustain that is held for the arpeggio
ws_ad:      .res 1              ; attack and decay of a strike
ws_on:      .res 3              ; for each voice of the music: $ff, or 0 = silent
ws_drum:    .res 1              ; the least sustain of the song's drums
ws_first:   .res 1
ws_duck:    .res 1
ws_tuned:   .res 1
ws_grid:    .res 1
ws_old:     .res 1              ; the same for the laser of now: its loudness in PREMIX
.endif

.macro setting op, variable, constant
        .ifdef WS_LIVE
        op variable
        .else
        op #constant
        .endif
.endmacro
.segment "WEAPONSOUND"             ; (behind the notes, which must begin at their place)
.proc weapon_shot
        sta ws_at
        lda prog+1                      ; as in music_shot
        cmp #P_HURT+1
        beq out
        cmp #P_GREASE+1
        beq out
        cmp #P_SHIELD+1
        beq out
        sty ws_at+1
        stx ws_low
        ldx #0
        stx prog+1
        stx ws_wave                     ; (not begun yet)
        stx ws_go
        inx
        stx ws_left                     ; the first piece begins with the next call
        lda shot_mode
        beq :+
        lda #1
:       sta shot_mix
out:    rts
.endproc

.proc ws_play                           ; carry clear: the arpeggio's turn
        ldx shot_mix
        beq ours
        ldy gate+1
        beq ours                        ; (no note to mix with)
        .if ::WS_FIRST
        .ifdef WS_LIVE
        ldy ws_first
        beq :+
        .endif
        ldy ws_note
        beq ours
        dec ws_note
        bpl arps                        ; always
        .ifdef WS_LIVE
:
        .endif
        .endif
        .if .defined(WS_LIVE) .or (!::WS_FIRST)
        ldy premix_mask-1,x
        inx
        cpx #<PREMIX_LEN+1
        bcc :+
        ldx #1
:       stx shot_mix
        tya
        bne ours
        .endif
arps:   jsr ws_move                     ; it goes on unheard
        clc
        rts
ours:   jsr ws_move
        bcc out                         ; it is over
        ldx ws_wave
        beq later
        .ifdef WS_LIVE
        lda #3
        sta PART2
        .endif
        lda ws_loud
        .if .defined(WS_LIVE) .or (::WS_LEVEL < 15)
        lsr
        lsr
        lsr
        lsr
        tax
        lda ws_map,x
        .else
        clc
        adc #$40
        bcc :+
        lda #$f0
:
        .endif
        ldx shot_mix
        beq :+
        ldy ins+1                       ; never softer than the arpeggio, which is heard through the same envelope
        .ifdef WS_LIVE
        ldx inst_sr,y                   ; (but that no louder than the shot's level)
        cpx ws_most
        bcc *+5
        ldx ws_most
        stx tmp
        cmp tmp
        bcs :+
        txa
        .else
        cmp inst_sr,y
        bcs :+
        lda inst_sr,y
        .endif
:       ora #1
        sta SID+7+6
        ldx ws_wave
        lsr ws_strike
        bcc :+
        .ifdef WS_LIVE
        lda ws_ad
        .else
        lda #(::WS_LEVEL >= 8) * $11
        .endif
        sta SID+7+5
        dex                             ; gate off, and on again
        stx SID+7+4
        inx
:       lda ws_left
        and ws_mask
        beq :+
        lda ws_alt
:       clc
        adc ws_ph
        .if ::WS_TUNED
        bcc :+
        lda #$ff
:
        .endif
        sta SID+7+1
        lda ws_pl
        sta SID+7
        lda ws_pwl
        sta SID+7+2
        lda ws_pwh
        sta SID+7+3
        stx SID+7+4
        sec
        rts
later:  clc
out:    rts
.endproc

.if (.not .defined(WS_LIVE)) .and (WS_LEVEL < 15)
ws_map: .repeat 16, i
        .if i < 11
        .byte ((i + 4) * WS_LEVEL + 14) / 15 * $10
        .else
        .byte WS_LEVEL * $10
        .endif
        .endrepeat
.endif
.proc ws_move                           ; one call further; carry clear: it is over, or nobody asks
        dec ws_left
        beq piece
        clc
        lda ws_pl
        adc ws_dl
        sta ws_pl
        lda ws_ph
        adc ws_dh
        sta ws_ph
        clc
        lda ws_pwl
        adc ws_sweep
        sta ws_pwl
        bcc :+
        inc ws_pwh
:       lda ws_fade
        beq :+
        dec ws_wait
        bne :+
        sta ws_wait
        lda ws_loud
        beq :+
        sbc #$10 - 1                    ; (carry is clear, or set by the pulse width: no harm)
        and #$f0
        sta ws_loud
:       sec
        rts
piece:  lda acc+1                       ; not in the same call as a step of the notes, that would take too long. (They never come in two
        cmp rate+1                      ; calls one after the other. After an overflow the sum is less than what was added)
        .if ::WS_GRID
        bcs :+
        inc ws_go
        bne later                       ; always
:
        .ifdef WS_LIVE
        lda ws_grid
        beq load
        .endif
        lda ws_wave                     ; only the first piece waits for that step
        ora ws_go
        bne load
        lda rate+1
        beq load                        ; (the music stands still)
        .else
        bcs load
        .endif
later:  inc ws_left
        sec
        rts
load:
        .if ::WS_DUCK
        lda ws_wave                     ; the bass goes back
        bne loud
        .ifdef WS_LIVE
        lda ws_duck
        beq loud
        .endif
        lda fx_pos                      ; (not an explosion)
        ora fx_pos+1
        bne loud
        ldy ins+2
        lda inst_sr,y
        and #$7f
        sta SID+14+6
loud:
        .endif
        lda ws_at
        sta ZP_PTR
        clc
        adc #8
        sta ws_at
        lda ws_at+1
        sta ZP_PTR+1
        adc #0
        sta ws_at+1
        ldy #0
        lda (ZP_PTR),y
        bne :+
        jmp over
:       tax
        and #8
        beq :+
        lda #1
        sta ws_strike
        txa
        and #$f7
        tax
:       stx ws_wave
        iny
        lda (ZP_PTR),y
        sta ws_left
        iny
        lda (ZP_PTR),y
        beq pitched
        .if ::WS_TUNED
        .ifdef WS_LIVE
        ldx ws_tuned
        beq as_it_is
        .endif
        ldx ws_wave
        bmi as_it_is                    ; noise
        ldx cur_hi+1
        beq as_it_is                    ; (nothing has been played yet)
        jsr on_the_note
        jmp pitched
as_it_is:
        .endif
        jsr lower
        sta ws_ph
        lda #0
        sta ws_pl
pitched:
        iny
        lda (ZP_PTR),y
        tax
        and #$f0
        sta ws_dl
        txa
        and #$0f
        cmp #8
        bcc :+
        ora #$f0
:       sta ws_dh
        iny
        lda (ZP_PTR),y
        beq alt
        .if ::WS_TUNED
        .ifdef WS_LIVE
        ldx ws_tuned
        beq :+
        .endif
        ldx ws_wave
        bmi :+
        lda ws_ph
        lsr
        bpl alt                         ; always
:
        .endif
        jsr lower
alt:    sta ws_alt
        iny
        lda (ZP_PTR),y
        sta ws_mask
        iny
        lda (ZP_PTR),y
        tax
        and #$0f
        sta ws_pwh
        txa
        and #$f0
        sta ws_sweep
        lda #0
        sta ws_pwl
        iny
        lda (ZP_PTR),y
        tax
        and #$f0
        sta ws_loud
        txa
        and #$0f
        sta ws_fade
        sta ws_wait
        sec
        rts
over:   sta shot_mix                    ; the arpeggio gets its envelope back
        ldy ins+1
        lda inst_ad,y
        sta SID+7+5
        lda inst_sr,y
        sta SID+7+6
        clc
        rts
lower:  ldx ws_low                      ; a fourth lower for the second dragon
        beq :+
three_quarters:
        sta tmp
        lsr
        lsr
        eor #$ff
        sec
        adc tmp
:       rts
        .if ::WS_TUNED
on_the_note:                            ; ws_pl, ws_ph = the arpeggio's pitch, so many octaves away that it is at least 3/4 of A and less than 3/2
        ldx ws_low
        beq :+
        lsr                             ; the second dragon: an octave lower
:       jsr three_quarters
        sta tmp
        lda cur_lo+1
        sta ws_pl
        lda cur_hi+1
:       cmp tmp
        bcs down
        asl ws_pl
        rol
        bpl :-
        sta ws_ph
        rts
down:   sta ws_ph
        lsr
        cmp tmp
        bcc :+
        lsr ws_ph
        ror ws_pl
        lda ws_ph
        bne down                        ; always
:       rts
        .endif
.endproc
