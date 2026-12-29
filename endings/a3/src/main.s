; ---------------------------------------------------------------------------
; Ending A3, "Gargantua eaten": a program of its own (make end-a3)
; ---------------------------------------------------------------------------
.include "a3.inc"
.import card_ticks, sound_init, picture, stage, play_stage, card, card_wait, card_off, tune, leave
.exportzp fire, frames
.segment "ZEROPAGE": zeropage
fire:   .res 1                          ; <> 0: go on
frames: .res 1                          ; counted by the interrupts
held:   .res 1
.segment "LOADADDR"
        .word $0801
.segment "EXEHDR"
        .word next, 2026
        .byte $9e, "2061", 0            ; SYS 2061
next:   .word 0
.segment "LOWCODE"
start:  sei
        ldx #$ff
        txs
        cld
        lda #ROM_OFF
        sta $01
        lda #$7f
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        lda #0
        sta $d01a
        sta $d015
        sta $d020
        sta $d021
        sta $d011
        sta $dc03
        lda #$ff
        sta $dc02
        ldx #2                          ; the zero page and the variables: 0
        lda #0
:       sta $00,x
        inx
        bne :-
:       sta $0200,x
        sta $0300,x
        inx
        bne :-
        lda #<nothing                   ; RESTORE does nothing
        sta $fffa
        lda #>nothing
        sta $fffb
        jsr sound_init
again:  lda #MUSIC_HOLE
        jsr tune
        ldx #T_CARD1                    ; GARGANTUA MEGEBÉDELVE
        ldy #T_CARD2
        jsr card
        jsr stage
        lda #0
        sta fire
        lda #150
        jsr card_wait
        jsr card_off
        lda #0
        sta fire
        jsr play_stage
        lda #$ff
        jsr quiet
        lda #105
        sta card_ticks
        ldx #T_CARD3                    ; KICSIVEL KÉSŐBB...
        ldy #T_CARD4
        jsr card
        lda #0
        sta fire
        jsr picture
        lda #0
        sta fire
        sei
        jmp again
quiet:  sei
        jsr tune
        rts
nothing: rti

; Called by the interrupts once a frame: joystick 2, joystick 1 or the space bar
.export look_at_fire
.proc look_at_fire
        lda #$7f
        sta $dc00
        lda $dc01                       ; space: bit 4 of row 7, just where fire of joystick 1 is
        and $dc00
        and #$10
        eor #$10
        beq up
        ldx held
        bne out
        sta held
        sta fire
out:    rts
up:     sta held
        rts
.endproc
