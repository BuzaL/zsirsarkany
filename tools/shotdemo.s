; A .sid for listening to one laser sound: tools/render_shots.py assembles it with
; -D MODE=0..2. Plays from bar FIRST_BAR and fires in the pattern below.
.include "config.inc"
.import music_init, music_play, music_shot, shot_mode, part_bar
.segment "HEADER"
        .byte "PSID"
        .dbyt 2, $7c, 0
        .dbyt init, play
        .dbyt 1, 1
        .dbyt 0, 1
.macro field s
        .byte s
        .res 32 - .strlen(s), 0
.endmacro
        field "Zsirsarkany laser test"
        field "BLZ & Claude"
        field "2026 BLZ & Claude"
        .dbyt $0014
        .byte 0, 0
        .dbyt 0
        .word $1000
.segment "MUSICVAR"
wait:   .res 1
where:  .res 1
.segment "MUSIC"
init:   lda #<CIA_HALF_FRAME
        sta $dc04
        lda #>CIA_HALF_FRAME
        sta $dc05
        lda #200                        ; two seconds of music first
        sta wait
        lda #0
        sta where
        lda #MODE
        sta shot_mode
        lda part_bar+1                  ; the fast part
        jmp music_init
play:   dec wait
        bne :++
        ldx where
        lda pattern,x
        bne :+
        tax
        lda pattern
:       sta wait
        inx
        stx where
        jsr music_shot
:       jmp music_play
; calls (10 ms) from each shot to the next; 0 = start over
pattern: .byte 26,26,26,26,26,26,26,26,26,26,26,26, 200
         .byte 97,71,113,58, 200
         .byte 26,26,26,26,26,26,26,26,26,26,26,26,26,26,26,26,26,26,26,26,26,26, 180, 0
