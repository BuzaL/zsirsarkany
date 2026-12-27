; PSID v2 header (big-endian words)
.include "../config.inc"
.import music_init, music_play
.segment "HEADER"
        .byte "PSID"
        .dbyt 2, $7c, 0
        .dbyt sid_init, music_play
        .dbyt 1, 1              ; one song
        .dbyt 0, 1              ; speed: CIA timer
.macro field s
        .byte s
        .res 32 - .strlen(s), 0
.endmacro
        field "Zsirsarkany"
        field "Claude & a csaladi muhely"
        field "2026"
        .dbyt $0014             ; PAL, 6581
        .byte 0, 0
        .dbyt 0
        .word $1000             ; load address
.segment "MUSIC"
sid_init:
        lda #<CIA_HALF_FRAME
        sta $dc04
        lda #>CIA_HALF_FRAME
        sta $dc05
        lda #0
        jmp music_init
