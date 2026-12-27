; One version of a tune or of the explosions for a listening .sid; tools/variants.py assembles it once per
; version, links each to its own address and puts a switch in front.
;   -D WHAT=0 victory, 1 menu, 2 lead-in and asteroid field, 3 a fight, 4 single explosions in silence (for measuring)
.include "config.inc"
.include "song.inc"
.import music_init, music_play, music_shot, music_part, music_boom, sfx_play
.import music_bar, music_loop_end, music_loop_to, shot_mode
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
.if WHAT < 3
        lda #.lobyte(WHAT = 0) * MUSIC_WIN + .lobyte(WHAT = 1) * MUSIC_MENU + .lobyte(WHAT = 2) * MUSIC_SLOW
        jmp music_part
demo_play = music_play
.else
        lda #1                          ; the next round is the first half of the script
        sta phase
        jsr turn_over
        lda #0                          ; not set before the first music_play
        sta music_bar
.if WHAT = 3
        lda #MUSIC_FAST
        jmp music_part
.else
        lda #BAR_SILENT
        jsr music_init
        lda #BAR_SILENT
        sta music_loop_to
        lda #BAR_SILENT + 1
        sta music_loop_end
        rts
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
        jsr music_play
        pla
        cmp music_bar                   ; the part begins again: the other half of the script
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
.endif
