; ---------------------------------------------------------------------------
; FAST START: the second program on the disk, one block. It leaves a mark in memory, loads the first program (loader.s) from the same drive and starts
; it. The language menu (globe.s) looks for the mark, erases it, and goes on at once with the language of the last time, without globe and flags.
;
; The second half of the block is for the drive: a 1541 that has lost our program while the game goes on (reset, or switched off and on) gets it back
; with this. The game (src/game/disk.s, "words") tells its DOS to read this block, which always lies on track 18, sector 2, and to jump into it.
; ---------------------------------------------------------------------------
.include "start.inc"
SETNAM  = $ffbd
SETLFS  = $ffba
LOAD    = $ffd5
DEVICE  = $ba
RUN_AT  = $033c                 ; the tape buffer: the program comes over this one
ENTRY   = $080d
.segment "LOADADDR"
        .word $0801
.segment "CODE"
begin:  .word next, 2026
        .byte $9e, "2061", 0            ; SYS 2061
next:   .word 0
        .assert * = ENTRY, error
        ldx #part_end - part - 1
:       lda part,x
        sta RUN_AT,x
        dex
        bpl :-
        ldx #MARK_LENGTH - 1
:       lda mark,x
        sta MARK_AT,x
        dex
        bpl :-
        jmp RUN_AT
mark:   start_mark
part:
.org RUN_AT
        lda #name_end - name
        ldx #<name
        ldy #>name
        jsr SETNAM
        lda #1                          ; to the address in the file
        tay
        ldx DEVICE
        cpx #8
        bcs :+
        ldx #8
:       jsr SETLFS
        lda #0
        jsr LOAD
        bcs :+                          ; not there: back to BASIC
        jmp ENTRY
:       lda #0                          ; (nobody else shall find it)
        sta MARK_AT
        rts
name:   .byte "ZSIRSARKANY"
name_end:
.reloc
part_end:
        .assert part_end - part <= 128, error, "the first loop"
; --- in the drive: block 2 to 5 of the first program on the disk (src/loader.s) are ours. The disk controller reads all four of them, by its job queue
; ($01-$04: the jobs, $08-$0f: track and sector for each; to $0400-$07ff). Then they go where they run, and that begins if all bytes are right
        .res START_BLOCK - 4 - (* - begin)
BUS     = $1800
PROGRAM = $0200                         ; src/drive1541.s
from    = $06
to      = $08
sum     = $0a
MOVER   = $01bb                         ; the controller needs these 69 bytes only while it reads
        .word START_MAGIC
drive_part:
.org $0300 + START_BLOCK + 2
        lda #$08                        ; busy
        sta BUS
        ldx #7
:       lda places,x
        sta $08,x
        dex
        bpl :-
        ldx #4
        lda #$80
:       sta $00,x
        dex
        bne :-
        cli
        ldx #4
:       lda $00,x
        bmi :-
        cmp #2                          ; (1: all right)
        bcs fail
        dex
        bne :-
        sei
        ldx #mover_end - mover - 1
:       lda mover,x
        sta MOVER,x
        dex
        bpl :-
        jmp MOVER
fail:   lda #0                          ; the DOS goes on. The game tries again later
        sta BUS
        rts
places: .byte "BLOCKS2-"                ; tools/zoneat.js writes them here
mover:                                  ; (it runs somewhere else)
        ldx #4
        stx from + 1
        lda #0
        sta from
        sta sum
        lda #<(PROGRAM - 2)
        sta to
        lda #>(PROGRAM - 2)
        sta to + 1
@block: ldy #2                          ; behind the link
@byte:  lda (from),y
        sta (to),y
        eor sum
        sta sum
        iny
        bne @byte
        inc from + 1
        inc to + 1
        dec to
        dec to
        dex
        bne @block
        cmp #0                          ; they all together: tools/zoneat.js knows
@check  = * - 1
        bne :+
        jmp PROGRAM
:       jmp ($fffc)
mover_end:
.reloc
        .assert mover_end - mover <= $0200 - MOVER, error, "the mover is too long"
