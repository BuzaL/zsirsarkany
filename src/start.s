; ---------------------------------------------------------------------------
; FAST START: the second program on the disk, one block. It leaves a mark in memory, loads the first program (loader.s) from the same drive and starts
; it. The language menu (globe.s) looks for the mark, erases it, and goes on at once with the language of the last time, without globe and flags.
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
        .word next, 2026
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
