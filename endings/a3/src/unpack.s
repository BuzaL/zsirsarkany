; ---------------------------------------------------------------------------
; Unpacks a piece (P_... in assets.inc) to its place. While it works, the pictures go on: whenever an interrupt has set bit 7
; of "due", the routine in "meanwhile" is called.
; ---------------------------------------------------------------------------
.include "a3.inc"
.export iris_path, iris_rows, iris_dots
.export unpack, no_work, clear
.exportzp due, meanwhile
.export slim_tail, slim_head, slim_turn, hole_row20_lo, hole_row20_hi, hole_map, face_lists_lo, face_lists_hi, star_small, star_big, star_col, star_row, star_ink, star_vx_lo, star_vx_hi, star_vy0_lo, star_vy0_hi
LONG_BITS  = 3
SHORT_BITS = 3
.include "decrunch.inc"
.segment "ZEROPAGE": zeropage
src:    .res 2
dst:    .res 2
bitbuf: .res 1
from:   .res 2
len:    .res 2
offs:   .res 2
class:  .res 1
due:    .res 1
meanwhile: .res 2
.segment "BSS"
offset_width: .res 48
offset_lo = offset_width + 16
offset_hi = offset_width + 32
.segment "SOUNDCODE"
.proc clear                             ; X pages from page A: 0
        sta dst+1
        lda #0
        sta dst
        tay
:       sta (dst),y
        iny
        bne :-
        inc dst+1
        dex
        bne :-
        rts
.endproc
.proc unpack                            ; A = piece
        tax
        lda piece_src_lo,x
        sta src
        lda piece_src_hi,x
        sta src+1
        lda piece_dst_lo,x
        sta dst
        lda piece_dst_hi,x
        sta dst+1
        ldy #47                         ; 48 bytes of classes for all, and others for P_KNOWN
:       lda piece_classes,y
        cpx #P_KNOWN
        bne :+
        lda piece_classes+48,y
:       sta offset_width,y
        dey
        bpl :--
        lda #ALL_RAM
        sta $01
        lda #$80
        sta bitbuf
        ldy #0
        decrunch_main
finish: lda #ROM_OFF
        sta $01
no_work: rts
        decrunch_subs
copy_literals = copy
getbyte: lda (src),y
        inc src
        bne :+
        inc src + 1
:       bit due
        bmi other
        rts
other:  php
        pha
        txa
        pha
        tya
        pha
        lda #ROM_OFF
        sta $01
        lsr due
        jsr go
        lda #ALL_RAM
        sta $01
        pla
        tay
        pla
        tax
        pla
        plp
        rts
go:     jmp (meanwhile)
.endproc
no_work = unpack::no_work
.segment "RODATA"
.include "a3/data.inc"
