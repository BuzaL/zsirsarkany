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
;   TOP                       where it ends while it is being unpacked (exclusive)
;   LONG_BITS, SHORT_BITS     width of the offset class number, by match type
;   offset_tables (macro)     tables offset_width, offset_lo, offset_hi, first
;                             the classes for matches of 3 or more bytes, then
;                             those for 2 bytes. In offset_width, bit 7 stands
;                             for the raw byte, the rest counts single bits.
;
; What happens after RUN:
;   1. The decruncher is copied to $0200 and the bottom of
;      the stack page ($0100), the packed data to the top of RAM so that it
;      ends just below the vectors at $FFFA (the language menu: below the picture
;      at $C000, because the fast loader stays above it).
;   2. The image is unpacked from IMAGE_START upwards. The write pointer never
;      overtakes the read pointer; pack.js checks this for every file.
;   3. Memory is banked back to normal ($01 = $37), interrupts stay disabled,
;      and ENTRY is called with JMP.
;
; Banking: everything runs with $01 = $34, i.e. 64 KB of plain RAM, because the
; packed data also lies under the I/O area. The I/O chips are used only at the
; start, to darken the screen.
;
; Memory touched besides the image: $57-$62 (BASIC's scratch area), $0100-$01AF,
; $0200-$02FF, and the RAM from $D000 up. The screen, $0300-$07FF and the stack
; contents left by SYS are not touched: a language and the saved settings lie there.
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

.include "decrunch.inc"
.segment "STUB"
        .assert __STUB_SIZE__ < 256 && __SUBS_SIZE__ < 256, lderror, "too long for the copy loops"
copy_literals = copy
unpack:
        ldy #0

        decrunch_main

; --- end of data ---
finish: lda #NORMAL
        sta BANK
        jmp ENTRY

nmi:    rti

; ---------------------------------------------------------------------------
; Subroutines and tables, in the unused lower part of the stack page.
; ---------------------------------------------------------------------------
.segment "SUBS"

        decrunch_subs

; --- next raw byte to A; keeps X and carry ---
getbyte:
        lda (src),y
        inc src
        bne :+
        inc src + 1
:       rts

        offset_tables                   ; made by pack.js for this file
