; A film for tests: the text, the game's music, the border counts the seconds. It writes over as much as it may.
.include "film.inc"
.include "film-game.inc"
.include "song.inc"
.import music_play, music_part
.segment "LOADADDR"
        .word $0801
.segment "EXEHDR"
        .word next, 2026
        .byte $9e, "2061", 0
next:   .word 0
        jmp start                       ; $080d
.segment "CODE"
start:  sei
        ldx #FILM_STACK
        txs
        lda #$35
        sta $01
        lda $dd00
        ora #3
        sta $dd00
        lda #$1b                        ; screen $0400 is not ours: $3c00
        sta $d011
        lda #$f5
        sta $d018
        lda #8
        sta $d016
        ldx #0
:       lda #32
        sta $3c00,x
        sta $3d00,x
        sta $3e00,x
        sta $3f00,x
        lda #1
        sta $d800,x
        lda film_text,x
        sta $3c28,x
        lda FILM_INFO,x                 ; (and what lies behind it)
        inx
        bne :-
        ldx #13
:       lda FILM_INFO,x
        sta info,x
        dex
        bpl :-
        lda #MUSIC_WIN
        jsr music_part
        lda #0
        sta frames
        sta frames+1
loop:   lda $d012
        cmp #100
        bne loop
        jsr music_play
:       lda $d012
        cmp #250
        bne :-
        jsr music_play
        inc frames
        bne :+
        inc frames+1
:       lda frames
        lsr
        lsr
        lsr
        lsr
        sta $d020
        lda #$7f
        sta $dc00
        lda $dc01
        and $dc00
        and #$10
        bne up
        lda armed
        beq loop
        lda #1
        sta film_skip
        bne over
up:     lda frames+1
        ora #0
        bne :+
        lda frames
        cmp #50
        bcc loop
:       lda #1
        sta armed
        lda frames+1
        cmp #>LENGTH
        bcc loop
over:   ldx #0                          ; as much as a film may destroy
:       txa
        sta $02,x
        cpx #$f0
        inx
        bcc :-
        jmp FILM_OVER
LENGTH = 1024
frames: .res 2
armed:  .byte 0
info:   .res 14
film_text: .res 768
.segment "JUNK"
        .incbin "film-junk.bin"
