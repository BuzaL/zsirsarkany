; build/player.sid: the player and its data at fixed addresses, for the measurements (tools/verify*.py, tools/variants.py). The files to
; listen to are made from sidheader.s.
; PSID v2 header (big-endian words)
.include "../config.inc"
; Songs: 1, 2 the first two stages; 3, 4, 5 the third one 50, 75, 100 % faster (always the same speed, unlike in the game);
; 6 the vortex; 7 the sad tune; 8 victory; 9 menu
.include "song.inc"
.import music_init, music_play, music_part, music_scale, music_again
.segment "HEADER"
        .byte "PSID"
        .dbyt 2, $7c, 0
        .dbyt sid_init, sid_play
        .dbyt 9, 1              ; 9 songs
        .dbyt 0, $1ff           ; speed: CIA timer for all of them
.macro field s
        .byte s
        .res 32 - .strlen(s), 0
.endmacro
        field "Zsirsarkany"
        field "BLZ & Claude"
        field "2026 BLZ & Claude"
        .dbyt $0014             ; PAL, 6581
        .byte 0, 0
        .dbyt 0
        .word $1000             ; load address
.segment "MUSIC"
sid_init:                               ; A = song number from 0
        ldx #<CIA_HALF_FRAME
        stx $dc04
        ldx #>CIA_HALF_FRAME
        stx $dc05
        pha
        tax
        lda songs,x
        jsr music_part
        pla
        tax
        lda scales,x
        sta music_scale
        lda agains,x
        sta music_again
        rts
.ifdef DELAY                    ; only in the copy for recording, see tools/variants.py
sid_play:
wait:   lda #DELAY
        beq go
        dec wait+1
        rts
go:     jmp music_play
.else
sid_play = music_play
.endif
songs:  .byte MUSIC_STAGE1, MUSIC_STAGE2, MUSIC_STAGE3, MUSIC_STAGE3, MUSIC_STAGE3, MUSIC_VORTEX, MUSIC_SAD, MUSIC_WIN, MUSIC_MENU
scales: .byte 0, 0, 64, 96, 128, 0, 0, 0, 0
agains: .byte 0, 0, 1, 1, 2, 0, 0, 0, 0
