; PSID v2 header (big-endian words)
.include "../config.inc"
; Songs: 1 the whole piece, 2-5 its four parts looped, 6 victory, 7 menu
.import music_init, music_play, music_part
.segment "HEADER"
        .byte "PSID"
        .dbyt 2, $7c, 0
        .dbyt sid_init, music_play
        .dbyt 7, 1              ; 7 songs
        .dbyt 0, $1f            ; speed: CIA timer for all of them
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
        tax
        bne :+
        jmp music_init                  ; from bar 0
:       dex
        txa
        jmp music_part
