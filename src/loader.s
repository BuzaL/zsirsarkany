; ---------------------------------------------------------------------------
; The first program on the disk, kept short because the KERNAL loads it: the title, then the fast
; loader (fastload.s), which brings the language menu (globe.s) over this program.
; ---------------------------------------------------------------------------
.include "loader.inc"
SCREEN  = $c000                 ; above everything the files cover, so the picture stays
FONT    = $f000                 ; during the whole loading
COLOURS = $d800
SETNAM  = $ffbd
SETLFS  = $ffba
LOAD    = $ffd5
GETIN   = $ffe4
ENTRY   = $080d                 ; where every program of ours starts
p       = $fb
q       = $fd

.segment "LOADADDR"
        .word $0801
.segment "HEAD"                         ; the first block of the file. Blocks 2 to 5 are the drive's program (src/drive1541.s): a drive that has lost
                                        ; it reads it from there by itself (src/game/disk.s)
        .word next, 2026
        .byte $9e, "2061", 0            ; SYS 2061
next:   .word 0
        jmp start

start:  lda #0
        sta $d020
        sta $d021
        ldx #0
:       lda #0                          ; empty screen
        sta SCREEN,x
        sta SCREEN+$100,x
        sta SCREEN+$200,x
        sta SCREEN+$2e8,x
        lda font,x                      ; (256 bytes are copied: what follows it is never shown)
        sta FONT,x
        inx
        bne :-
        lda $dd00                       ; the VIC looks at $c000-$ffff
        and #$fc
        sta $dd00
        lda #$0c                        ; screen at $c000, characters at $f000
        sta $d018
        ldx #LEN_TITLE-1
:       lda t_title,x
        sta SCREEN + 10*40 + (40 - LEN_TITLE) / 2,x
        lda #5
        sta COLOURS + 10*40 + (40 - LEN_TITLE) / 2,x
        dex
        bpl :-
        jmp fast_start
        loader_texts
.segment "CODE"
font:   .incbin "loaderfont.bin"
        .include "fastload.s"
