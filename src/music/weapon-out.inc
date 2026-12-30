; What is heard of a weapon's sound in this call, the last part of ws_play in weapon-sounds-game.s, but in the player.
; A piece with this slope is the laser that every weapon had before (version 0 of a sound): its pitches come from "zap" in
; instruments.s, and the second dragon's are half as high
.proc ws_out                    ; what is heard of a sound now; carry set
        .if ::WS_OLD
        lda ws_piece+3
        cmp #$08
        bne new
        lda #15
        sec
        sbc ws_left
        tay                             ; 1, 2 ...: the first byte there is the waveform
        lda zap,y
        bit ws_low
        bpl :+
        lsr
:       sta ws_ph
new:
        .endif
        lda ws_wave
        and #8
        beq :+
        lda #(::WS_LEVEL >= 8) * $11         ; soft ones strike as short as the chip can
        sta SID+7+5
        lda ws_wave
        and #$f6                        ; gate off, and on again
        sta SID+7+4
        ora #1
        sta ws_wave
:       clc
        lda ws_left
        and ws_mask
        beq :+
        lda ws_alt
:       adc ws_ph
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
        lda ws_wave
        sta SID+7+4
        sec
.endproc
