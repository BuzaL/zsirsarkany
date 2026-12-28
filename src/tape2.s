; ---------------------------------------------------------------------------
; The second program on the tape, loaded by the first one (src/tape.s): puts the opening picture on the screen, with the name of
; the game in the language of this tape below it, leaves the language where the game looks for it, and loads the game.
; ---------------------------------------------------------------------------
.include "tape.inc"
LONG_BITS  = 3                  ; the packer's settings, see src/unpack.s
SHORT_BITS = 3
.include "title.inc"
.include "decrunch.inc"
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
        ldx #0                          ; the language file: its first two bytes are its address
:       lda language+2,x
        sta language_at,x
        lda language+$102,x
        sta language_at+$100,x
        lda language+$202,x
        sta language_at+$200,x
        lda language+$302,x
        sta language_at+$300,x
        inx
        bne :-
:       lda language+$402,x
        sta language_at+$400,x
        inx
        cpx #<($0800 - language_at)
        bne :-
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
language: .incbin "tape-lang.prg"
        .res 256, 0                     ; (it is copied in whole pages)
language_at = $0375
