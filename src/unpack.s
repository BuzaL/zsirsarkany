; ---------------------------------------------------------------------------
; Self-extracting program: decruncher for the format written by tools/pack.js
;
; Not a stand-alone source file. tools/pack.js writes a small wrapper that
; defines the symbols below, includes this file and appends the packed data
; to the segment PACKED:
;
;   ENTRY                     address to jump to when everything is unpacked
;   IMAGE_START               first address of the unpacked image
;   PACKED_SIZE               length of the packed data in bytes
;   LONG_BITS, SHORT_BITS     width of the offset class number, by match type
;   offset_tables (macro)     tables offset_width, offset_lo, offset_hi, first
;                             the classes for matches of 3 or more bytes, then
;                             those for 2 bytes. In offset_width, bit 7 stands
;                             for the raw byte, the rest counts single bits.
;
; What happens after RUN:
;   1. The decruncher is copied to the tape buffer ($0334) and the bottom of
;      the stack page ($0100), the packed data to the top of RAM so that it
;      ends just below the vectors at $FFFA.
;   2. The image is unpacked from IMAGE_START upwards. The write pointer never
;      overtakes the read pointer; pack.js checks this for every file.
;   3. Memory is banked back to normal ($01 = $37), interrupts stay disabled,
;      and ENTRY is called with JMP.
;
; Banking: everything runs with $01 = $34, i.e. 64 KB of plain RAM, because the
; packed data also lies under the I/O area. I/O is switched in ($35) only for
; the single store that flashes the border.
;
; Memory touched besides the image: $57-$62 (BASIC's scratch area), $0100-$01AF,
; $0334-$03FF, and the RAM from $D000 up. The screen, the KERNAL variables and
; its vectors, and the stack contents left by SYS are not touched.
;
; Packed stream (bits come from bytes fetched on demand, most significant first;
; raw bytes are interleaved with them):
;   after a match (and at the start)    after a literal run
;     0 gamma(n) n raw bytes  literals    0 gamma(n)   n bytes at last offset
;     1 gamma(n-1) offset     match       1 gamma(n-1) offset  match
;   gamma(v): for each bit of v below the leading 1: "1" + bit, then "0".
;             A value that overflows 16 bits marks the end of the data.
;   offset:   class number, then as many bits as the class says; if these are
;             8 or more, the low eight come as a raw byte. Add the class base.
;             2-byte matches have their own set of classes.
; ---------------------------------------------------------------------------

BANK      = $01
BORDER    = $d020
CONTROL   = $d011               ; bit 4: picture on
VEC_NMI   = $fffa
TOP       = VEC_NMI             ; the packed data ends here (exclusive)
ALL_RAM   = $34
NORMAL    = $37

; from ld65
.import __STUB_LOAD__, __STUB_RUN__, __STUB_SIZE__
.import __SUBS_LOAD__, __SUBS_RUN__, __SUBS_SIZE__, __PACKED_LOAD__

.segment "ZP" : zeropage
zp_start:
src:     .res 2                 ; read pointer, packed data
dst:     .res 2                 ; write pointer, image
bitbuf:  .res 1                 ; pending bits, then a 1 as end marker
zp_init_end:
from:    .res 2                 ; copy source
len:     .res 2                 ; result of gamma, length of the copy
offs:    .res 2                 ; distance of the last match
class:   .res 1                 ; offset class = index into the tables

; ---------------------------------------------------------------------------
; Start-up code. Runs once, where it was loaded.
; ---------------------------------------------------------------------------
.segment "HEADER"
        .word $0801                     ; load address
        .word @next, 2026
        .byte $9e, "2061", 0            ; SYS 2061
@next:  .word 0

        .assert start = 2061, lderror, "SYS address is wrong"
start:  sei
        cld
@line:  bit CONTROL                     ; below the picture ...
        bpl @line
        lda #$0b                        ; ... dark, until the program switches it on: no
        sta CONTROL                     ; garbage to see, and the CPU gets every cycle
        lda #0
        sta BORDER
        ldx #<__STUB_SIZE__             ; both parts of the decruncher to
@stub:  lda __STUB_LOAD__ - 1,x         ; their running places
        sta __STUB_RUN__ - 1,x
        dex
        bne @stub
        ldx #<__SUBS_SIZE__
@subs:  lda __SUBS_LOAD__ - 1,x
        sta __SUBS_RUN__ - 1,x
        dex
        bne @subs

        lda #<nmi                       ; the KERNAL is banked out from here:
        sta VEC_NMI                     ; ignore the RESTORE key
        lda #>nmi
        sta VEC_NMI + 1

        ; Move the packed data up, whole pages, last page first. Descending
        ; order makes the overlap harmless. The first page may carry along up
        ; to 255 bytes of this program, which land in RAM not yet in use.
        lda #ALL_RAM
        sta BANK
        ldx #>(PACKED_SIZE + 255)
        ldy #0
@move:  dey
@get:   lda __PACKED_LOAD__ + PACKED_SIZE - 256,y
@put:   sta TOP - 256,y
        tya
        bne @move
        dec @get + 2
        dec @put + 2
        dex
        bne @move

        ldx #zp_init_end - zp_start
@zp:    lda zp_values - 1,x
        sta zp_start - 1,x
        dex
        bne @zp
        jmp unpack

zp_values:
        .word TOP - PACKED_SIZE         ; src
        .word IMAGE_START               ; dst
        .byte $80                       ; bitbuf: empty

        .assert TOP - PACKED_SIZE - 255 > *, lderror, "packed data too long"

; ---------------------------------------------------------------------------
; Decruncher. Y is 0 except inside "copy".
; ---------------------------------------------------------------------------
.macro get_bit                          ; next bit to carry; keeps X
        asl bitbuf
        bne *+5                         ; skip the jsr (no label: it would end
        jsr refill                      ; the scope of the @labels around it)
.endmacro

.segment "STUB"
        .assert __STUB_SIZE__ < 256 && __SUBS_SIZE__ < 256, lderror, "too long for the copy loops"
unpack:
        ldy #0

; --- after a match: literals or another match ---
after_match:
        get_bit
        bcs new_match
        jsr gamma
        lda src                         ; literals are copied from the stream
        ldx src + 1
        jsr copy
        lda from                        ; "copy" has moved the pointer on
        sta src
        lda from + 1
        sta src + 1

; --- after literals: last offset again or a new match ---
        get_bit
        bcs new_match
        jsr gamma
        jmp copy_match

; --- new match: length, offset class, offset ---
new_match:
        jsr gamma                       ; length - 1
        bcs finish                      ; overflow: end of data
        ldx len                         ; the class number is shifted in from
        dex                             ; the right until the marker bit drops
        txa                             ; out on the left
        ora len + 1
        beq @short
        lda #1 << (8 - LONG_BITS)
        bne @class
@short: lda #(1 << (8 - SHORT_BITS)) | (1 << (LONG_BITS - SHORT_BITS))
@class: sta class
:       get_bit
        rol class
        bcc :-

        inc len
        bne :+
        inc len + 1
:
        lda #0
        sta offs
        sta offs + 1
        ldx class
        lda offset_width,x              ; bit 7: the low byte is a raw byte
        and #$7f
        beq @raw
        tax
:       get_bit
        rol offs
        dex
        bne :-
@raw:   ldx class
        lda offset_width,x
        bpl @base
        lda offs
        sta offs + 1
        jsr getbyte
        sta offs
@base:  clc
        lda offs
        adc offset_lo,x
        sta offs
        lda offs + 1
        adc offset_hi,x
        sta offs + 1

copy_match:
        sec                             ; from = dst - offs
        lda dst
        sbc offs
        pha
        lda dst + 1
        sbc offs + 1
        tax
        pla
        jsr copy
        jmp after_match

; --- end of data ---
finish: lda #NORMAL
        sta BANK
        jmp ENTRY

nmi:    rti

; ---------------------------------------------------------------------------
; Subroutines and tables, in the unused lower part of the stack page.
; ---------------------------------------------------------------------------
.segment "SUBS"

; --- copy len bytes from A/X (low/high) to dst; from and dst move along ---
copy:   sta from
        stx from + 1
        ldx len + 1
        beq @rest
@page:  lda (from),y
        sta (dst),y
        iny
        bne @page
        inc from + 1
        inc dst + 1
        dex
        bne @page
@rest:  ldx len
        beq @done
@byte:  lda (from),y
        sta (dst),y
        iny
        dex
        bne @byte
        tya
        clc
        adc from
        sta from
        bcc :+
        inc from + 1
:       tya
        ldy #0
        clc
        adc dst
        sta dst
        bcc @done
        inc dst + 1
@done:  rts

; --- number of 1 to 16 bits to len; carry set if it did not fit ---
gamma:  lda #1
        sta len
        sty len + 1
@bit:   get_bit
        bcc @done
        get_bit
        rol len
        rol len + 1
        bcc @bit
@done:  rts

; --- fetch 8 bits, return the first in carry; keeps X ---
refill: jsr getbyte                     ; carry is set here: the end marker
        rol a                           ; goes in again at the right
        sta bitbuf
        rts

; --- next raw byte to A; keeps X and carry ---
getbyte:
        lda (src),y
        inc src
        bne :+
        inc src + 1
:       rts

        offset_tables                   ; made by pack.js for this file
