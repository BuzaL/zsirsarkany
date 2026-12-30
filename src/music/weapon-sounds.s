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
; ---------------------------------------------------------------------------
.export weapon_shot, ws_left
MIXED_LESS  = $60               ; PREMIX: so much softer than CLASSIC, as with the laser ($f0 and $90) ...
MIXED_LEAST = $40               ; ... but never softer than the arpeggio, which is heard through the same envelope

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
        ldy premix_mask-1,x
        inx
        cpx #<PREMIX_LEN+1
        bcc :+
        ldx #1
:       stx shot_mix
        tya
        bne ours
        jsr ws_move                     ; it goes on unheard
        clc
        rts
ours:   jsr ws_move
        bcc out                         ; it is over
        ldx ws_wave
        beq later
        lda ws_loud
        ldx shot_mix
        beq :+
        sbc #MIXED_LESS                 ; (carry is set)
        bcc least
        cmp #MIXED_LEAST
        bcs :+
least:  lda #MIXED_LEAST
:       ora #1
        sta SID+7+6
        ldx ws_wave
        lsr ws_strike
        bcc :+
        lda #$11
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
        bcs :+
        inc ws_left
        sec
        rts
:       lda ws_at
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
        beq over
        tax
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
        beq :+
        jsr lower
        sta ws_ph
        lda #0
        sta ws_pl
:       iny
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
        beq :+
        jsr lower
:       sta ws_alt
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
        sta tmp
        lsr
        lsr
        eor #$ff
        sec
        adc tmp
:       rts
.endproc
