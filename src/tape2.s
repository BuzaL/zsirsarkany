; ---------------------------------------------------------------------------
; The second program on the tape, loaded by the first one (src/tape.s): puts the opening picture on the screen, with the name of the game in the
; language of this tape below it, or, with more than one, which key chooses which language, and loads the first part of the game. As long as
; that takes the loading routine calls "keys" for every byte. That part ends where the introduction lies in this program (TAPE_KEEP): now "stage"
; starts it with the language that has been chosen. Its pages stand there while the other parts are loaded, a new one after each part;
; when all is there one can turn them. tools/tap.js cuts the game into these parts.
; ---------------------------------------------------------------------------
.include "tape.inc"
LONG_BITS  = 3                  ; the packer's settings, see src/unpack.s
SHORT_BITS = 3
.include "title.inc"
.include "tape-lang.inc"
.include "decrunch.inc"
.include "introdef.inc"
TAPE = 1
.include "langfile.inc"
last    = $ac                   ; (as in src/tape.s)
TWO     = $4000                 ; both kinds of colours, for a moment
.segment "ZP": zeropage
src:    .res 2
dst:    .res 2
bitbuf: .res 1
from:   .res 2
len:    .res 2
offs:   .res 2
class:  .res 1
.segment "LOADADDR"
        .word $0801
.segment "CODE"
        .word next, 2026
        .byte $9e, "2061", 0            ; SYS 2061
next:   .word 0
        ldx #47
:       lda tables0,x
        sta offset_width,x
        dex
        bpl :-
        lda #<(picture + PICTURE_PART0)
        ldy #>(picture + PICTURE_PART0)
        ldx #>BITMAP
        jsr unpack
        ldx #47
:       lda tables1,x
        sta offset_width,x
        dex
        bpl :-
        lda #<(picture + PICTURE_PART1)
        ldy #>(picture + PICTURE_PART1)
        ldx #>TWO
        jsr unpack
        ldx #0
        stx $d020
:       .repeat 4, i
        lda TWO + i*250,x
        sta SCREEN + i*250,x
        lda TWO + $400 + i*250,x
        sta COLOURS + i*250,x
        .endrepeat
        inx
        cpx #250
        bne :-
        stx p
        ldx #0
:       lda routine,x
        sta KEYS,x
        inx
        bne :-
        lda #<stage
        sta LEAVE+1
        lda #>stage
        sta LEAVE+2
.if TAPE_LANGS > 1
        lda #$20                        ; jsr keys
        sta HOOK
        lda #<keys
        sta HOOK+1
        lda #>keys
        sta HOOK+2
.endif
        ldx #23                         ; its name: 8 rows of three letters for each sprite
:       .repeat 8, i
        lda name + i*24,x
        sta SPRITES + i*64,x
        .endrepeat
        dex
        bpl :-
        ldx #0                          ; from now on the picture instead of nothing
        stx $ffff                       ; what the VIC shows in the opened border
:       lda LINES,x
        and #$3f
        sta LINES,x
        inx
        bne :-
        lda #$d8                        ; multicolour
        sta $d016
        jmp LOADER

.proc unpack                            ; from A, Y = low, high byte to page X
        sta src
        sty src+1
        stx dst+1
        lda #0
        sta dst
        lda #$80
        sta bitbuf
        ldy #0
        decrunch_main
finish: rts
        decrunch_subs
copy_literals = copy
getbyte: lda (src),y
        sta $d020                       ; the machine is working
        inc src
        bne :+
        inc src + 1
:       rts
.endproc
p = src
tables0: picture_tables0
tables1: picture_tables1
offset_width: .res 16
offset_lo:    .res 16
offset_hi:    .res 16
name:   .incbin "tape-name.bin"
picture: .incbin "title.bin"
routine: .org KEYS
; Must be quick: the next pulse comes 224 cycles after the last one. Y = 0 and X have to stay
keys:   lda start_                      ; (with the first byte of a page the bar grows: no time for anything else)
        beq none
        and #8
        bne scan
        lda start_                      ; one of the eight sprites: white or grey
        and #7
        tay
        lda owner,y
        eor chosen
        beq :+
        lda #12 ^ 1
:       eor #1
        sta $d027,y
        ldy #0
none:   rts
scan:   lda #$7f                        ; 1 and 2
        sta $dc00
        lda $dc01
        lsr
        bcc first_
        and #4
        beq second_
.if TAPE_LANGS > 2
        lda #$fd                        ; 3 and 4
        sta $dc00
        lda $dc01
        lsr
        bcc third_
.if TAPE_LANGS > 3
        and #4
        beq fourth_
.endif
.endif
        rts
fourth_: iny
third_: iny
second_: iny
first_: sty chosen
        ldy #0
        rts
more:   bit last                        ; another part of the game is there
        bmi @all
        inc page
        ldx page
        cpx #4
        bcs @again
        jsr INTRO_DRAW
@again: jmp LOADER
@all:   jmp ENTRY                       ; the game unpacks itself below the introduction (src/unpack.s)
page:   .byte 0
chosen: .byte 0
owner:  .repeat 8, i
        .byte i / TAPE_SPRITES
        .endrepeat
start_  = $a7                   ; (as in src/tape.s)
        .reloc
        .res 256 - (* - routine), 0
.segment "KEEP"
; ---- what the first part of the game does not cover ----
introduction: .incbin "intro-tape.prg", 2
stage:  ldx chosen                      ; its language to where the introduction looks for it
        lda starts_lo,x
        sta from_+1
        lda starts_hi,x
        sta from_+2
        ldy #LANG_BLOCKS                ; (a page more or less)
        ldx #0
from_:  lda $ffff,x
to_:    sta LANG_AT,x
        inx
        bne from_
        inc from_+2
        inc to_+2
        dey
        bne from_
        lda #$2c                        ; "bit" again: no more keys
        sta HOOK
        ldx #7                          ; the bar stays, what stood above it goes
        stx tmp
@next:  lda tmp
        asl
        asl
        asl
        asl
        asl
        asl
        tax
        lda #0
        ldy #24
:       sta SPRITES,x                   ; (four sprites to a page)
        sta SPRITES + $100,x
        inx
        dey
        bne :-
        dec tmp
        bpl @next
        ldx chosen
        lda numbers,x
        jsr introduction
        ldx #7
:       txa
        ora #<(SPRITES / 64)
        sta INTRO_SCREEN + $3f8,x
        dex
        bpl :-
        lda #$ff
        sta $d015
        inx                             ; characters now
:       lda LINES,x
        and #$1f
        sta LINES,x
        inx
        bne :-
        lda #<more
        sta LEAVE+1
        lda #>more
        sta LEAVE+2
        jmp LOADER
tmp:    .byte 0
numbers: .byte TAPE_NUMBERS
starts_lo: .lobytes TAPE_STARTS
starts_hi: .hibytes TAPE_STARTS
languages: .incbin "tape-lang.bin"
        .assert * <= LANG_RAW, error, "too many languages for the tape"
        .assert introduction = TAPE_KEEP, error, "cfg/intro-tape.cfg"
