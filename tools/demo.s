; One version of the explosions for a listening .sid; tools/variants.py assembles it once per
; version, links each to its own address and puts a switch in front.
;   -D WHAT=3 a fight, 4 single explosions in silence (for measuring)
.include "config.inc"
.include "song.inc"
.import music_init, music_play, music_shot, music_boom, sfx_play
.import music_bar, music_scale, music_again, shot_mode, rate
.export demo_init, demo_play
.segment "HEADER"
.segment "MUSICVAR"
phase:  .res 1
wait:   .res 1
place:  .res 2
last:   .res 1
.segment "MUSIC"
demo_init:
        lda #SHOT_CLASSIC
        sta shot_mode
        lda #1                          ; the next round is the first half of the script
        sta phase
        jsr turn_over
        lda #0                          ; not set before the first music_play
        sta music_bar
.if WHAT = 3
        sta music_scale
        lda #BAR_ZIG
        jsr music_init
        lda #255                        ; the field again and again
        sta music_again
        rts
.else
        lda #BAR_SILENT
        jmp music_init
.endif

demo_play:
        lda wait
        beq playing                     ; the script is over: only music until the next round
        dec wait
        bne playing
        lda place
        sta ZP_PTR
        lda place+1
        sta ZP_PTR+1
        ldy #0
        lda (ZP_PTR),y
        sta last
        iny
        lda (ZP_PTR),y
        sta wait
        clc
        lda place
        adc #2
        sta place
        bcc :+
        inc place+1
:       lsr last                        ; bits: laser 1, laser 2, small, medium, big, blip
        bcc :+
        lda #0
        jsr music_shot
:       lsr last
        bcc :+
        lda #1
        jsr music_shot
:       lda last
        and #7
        beq :+
        jsr music_boom
:       lda last
        and #8
        beq playing
        lda #5
        jsr sfx_play
playing:
        lda music_bar
        pha
.if WHAT = 4
        lda #0                          ; the song stands still
        sta rate
        sta rate+1
.endif
        jsr music_play
        pla
        cmp music_bar                   ; the field begins again: the other half of the script
        bcc :+
        beq :+
        jmp turn_over
:       rts

turn_over:
        lda phase
        eor #1
        sta phase
        tax
        lda half_lo,x
        sta place
        lda half_hi,x
        sta place+1
        lda #FIRST
        sta wait
        rts
half_lo: .lobytes half0, half1
half_hi: .hibytes half0, half1
.include "script.inc"
