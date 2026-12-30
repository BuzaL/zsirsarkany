; ---------------------------------------------------------------------------
; How fast the song of the third stage is: at its beginning, and with every bar. Its own file, because the .sid and the music
; program (src/music/tour.s) use it as well. It wants to know: stage, bar, setting_step.
; ---------------------------------------------------------------------------
.proc stage_scale                       ; the third stage is faster, how much depends on the setting of the rocks' speed. Z: another stage
        lda stage
        eor #2
        beq :+
        lda #0
        rts
:       ldy #2
        jsr setting_step
        tay
        lda music_bar                   ; from 190 beats a minute (normal) to 340, a little more with every bar: faster_bar
        lsr
        clc
        adc music_bar
        adc fast_scale,y
        sta music_scale
        rts
.endproc
fast_scale:   .byte 8, 20, 24, 56, 56           ; so it begins, in 128ths of its tempo as written; very easy, easy, normal, hard ...
.segment "LATE2"
.proc faster_bar                        ; the third stage: a new bar has begun
        lda stage
        cmp #2
        bne out
        tay
        jsr setting_step                ; normal and harder: every other bar twice as much
        lsr
        and bar
        cmp #1
        lda music_scale
        adc #1
        sta music_scale
out:    rts
.endproc
