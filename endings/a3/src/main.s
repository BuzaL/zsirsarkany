; ---------------------------------------------------------------------------
; Ending A3, "Gargantua eaten": the film after the first lap (docs/BEFEJEZES.md), also a program of its own (make end-a3)
; ---------------------------------------------------------------------------
.include "a3.inc"
.include "film.inc"
.import music_init, loop_to, loop_end, make_letters, patch_player
.import card_ticks, sound_init, picture, stage, play_stage, card, card_wait, card_off, tune, leave
.exportzp fire, frames
.segment "ZEROPAGE": zeropage
fire:   .res 1                          ; <> 0: go on
frames: .res 1                          ; counted by the interrupts
held:   .res 1
age:    .res 1                          ; frames without the button since the beginning, up to 50
.segment "STASH"
stash:  .res $400
.segment "LOADADDR"
        .word $0801
.segment "EXEHDR"
        .word next, 2026
        .byte $9e, "2061", 0            ; SYS 2061
next:   .word 0
.segment "LOWCODE"
start:  sei
        ldx #FILM_STACK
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
:       sta SHADOW,x
        sta SHADOW + $100,x
        inx
        bne :-
:       .repeat 4, i                    ; the game's bundle: the cards need its place (page 2 and 3 stay)
        lda $0400 + i*$100,x
        sta stash + i*$100,x
        .endrepeat
        inx
        bne :-
        lda #<nothing                   ; RESTORE does nothing
        sta $fffa
        lda #>nothing
        sta $fffb
        jsr make_letters
        jsr patch_player
        jsr sound_init
        lda #MUSIC_STAGE1               ; the song with the hole in it, round and round
        jsr tune
        lda #BAR_HOLE
        jsr music_init
        lda #BAR_HOLE
        sta loop_to
        lda #BAR_SWALLOW
        sta loop_end
        ldx #T_CARD1                    ; GARGANTUA MEGEBÉDELVE
        ldy #T_CARD2
        jsr card
        jsr stage
        lda #150
        jsr card_wait
        jsr card_off
        cli                             ; (the tune goes on while the stage is being unpacked)
        lda fire
        bne over
        jsr play_stage
        lda #$ff
        jsr quiet
        lda fire
        bne over
        lda #105
        sta card_ticks
        ldx #T_CARD3                    ; KICSIVEL KÉSŐBB...
        ldy #T_CARD4
        jsr card
        jsr picture
over:   sei                             ; back into the game: everything as it was
        lda #0
        sta $d01a
        sta $d015
        sta $d418
        lda #$0b
        sta $d011
        jsr patch_player
        ldx #0
:       .repeat 4, i
        lda stash + i*$100,x
        sta $0400 + i*$100,x
        .endrepeat
        inx
        bne :-
        lda fire
        beq :+
        lda #1
        sta film_skip
:
leave_film: jmp FILM_OVER               ; (tools/film.js --alone: jmp alone)
.export leave_film, alone
alone:  lda #$37                        ; the program of its own: a reset
        sta $01
        jmp $fce2
quiet:  sei
        jsr tune
        rts
nothing: rti

; Called by the interrupts once a frame: joystick 2, joystick 1, the space bar or RUN/STOP
.export look_at_fire
.proc look_at_fire
        lda #$7f
        sta $dc00
        lda $dc01                       ; space: bit 4 of row 7, just where fire of joystick 1 is
        bpl down                        ; RUN/STOP
        and $dc00
        and #$10
        eor #$10
        beq up
down:
        ldx age                         ; not at once: it is still down from the page before
        cpx #50
        bcc out
        ldx held
        bne out
        sta fire
out:    sta held
        rts
up:     sta held
        lda age
        cmp #50
        bcs :+
        inc age
:       rts
.endproc
