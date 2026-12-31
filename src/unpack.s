; ---------------------------------------------------------------------------
; Self-extracting program: decruncher for whole programs packed by tools/pack.js. Made for speed: about 55 cycles for
; every byte it writes, half of what decrunch.inc needs (that one is short, and works inside a running program).
;
; Not a stand-alone source file. tools/pack.js writes a small wrapper that defines the symbols below, includes this file
; and puts the packed data into the segment PACKED:
;
;   ENTRY                     address to jump to when everything is unpacked
;   IMAGE_START               first address of the unpacked image
;   PACKED_SIZE               length of the packed data in bytes
;   TOP                       where packed data, decruncher and tail end while they work (exclusive)
;   INTRO                     1: the introduction may be there. TOP has to leave room for it
;   TAIL_SIZE, TAIL_AT        a part of the image that does not get smaller may lie as it is at the end of the file, where
;                             it can be a file of its own as well (tools/d64.js): its length or 0, its address in the image
;   EARLY, ASIDE              the first EARLY bytes of the tail go to their place at once, so that everything needs that much less room below TOP (the
;                             tune of the introduction is there). While the image passes that place (zeros, as pack.js sees to it that nobody
;                             reads anything else there later) they wait at ASIDE, between what is written and what is read. EARLY: whole pages, or 0
;   RAW_LONG, RAW_SHORT       the first offset class with a raw byte: matches of 3 or more bytes, of 2 bytes
;   offset_tables (macro)     offset_bits, minus_lo, minus_hi: 8 classes for 3 or more bytes, then 8 for 2 bytes
;   class_tables (macro)      the same as offset_width, offset_lo, offset_hi for src/decrunch.inc; not used here
;
; What happens after RUN:
;   1. The packed data and behind it the decruncher go to the top of RAM, so that they end just below the vectors at
;      $FFFA (the language menu: below the picture at $C000, because the fast loader stays above it).
;   2. The image is unpacked from IMAGE_START upwards. The write pointer never overtakes the read pointer; pack.js
;      checks this for every file.
;      Meanwhile the border shows the bytes that are read (14 cycles for 8 bits).
;   3. Memory is banked back to normal ($01 = $37), interrupts stay disabled, and ENTRY is called with JMP.
;
; Banking: everything runs with $01 = $34, i.e. 64 KB of plain RAM, because the packed data also lies under the I/O
; area. The I/O chips are used only at the start, to darken the screen.
;
; Memory touched besides the image: $57-$61 (BASIC's scratch area) and the RAM above the image. Everything from $0100 to
; $07FF is left alone: a language and the saved settings lie there.
;
; Packed stream (bits come from bytes fetched on demand, most significant first; raw bytes are interleaved with them):
;   after a match (and at the start)    after a literal run
;     0 gamma(n) n raw bytes  literals    0 gamma(n)   n bytes at last offset
;     1 gamma(n-1) offset     match       1 gamma(n-1) offset  match (2-256 bytes)
;   gamma(v): for each bit of v below the leading 1: "1" + bit, then "0". A value that overflows 16 bits is the end of
;             the data (here already one with more than 8 bits in a match).
;   offset:   class number (3 bits), then as many bits as the class says; if these are 8 or more, the low eight come as
;             a raw byte. Add the class base. 2-byte matches have their own set of classes.
; src/decrunch.inc reads the same stream (the offset classes as it wants them are in the segment SUBS).
; ---------------------------------------------------------------------------

BANK      = $01
BORDER    = $d020
CONTROL   = $d011               ; bit 4: picture on
VEC_NMI   = $fffa
ALL_RAM   = $34
NORMAL    = $37

.import __CODE_SIZE__, __PACKED_LOAD__, __TAIL_SIZE__  ; from ld65

.if INTRO
.include "introdef.inc"
.macro there_is_one                     ; the introduction (src/intro.s): Z = 1
.local no
        lda INTRO_MARK
        cmp #'Z'
        bne no
        lda INTRO_MARK + 1
        cmp #'I'
no:
.endmacro
.endif
.segment "ZP" : zeropage
bitbuf:  .res 1                 ; pending bits, then a 1 as end marker
dst:     .res 2                 ; page that is written to; the low byte is 0, because Y holds it
from:    .res 2                 ; copy source without Y
back:    .res 1                 ; high byte of the negative offset ("from" has the low one)
count:   .res 1                 ; 0: 256
pages:   .res 1                 ; so many times 256 bytes follow
save_x:  .res 1
base:    .res 2                 ; from the table

; ---------------------------------------------------------------------------
; Start-up code. Runs once, where it was loaded.
; ---------------------------------------------------------------------------
.segment "HEADER"
        .word $0801                     ; load address
        .word @next, 2026
        .byte $9e, "2061", 0            ; SYS 2061
@next:  .word 0

.if EARLY
MOVED = PACKED_SIZE + __CODE_SIZE__ + __TAIL_SIZE__ - EARLY
.else
MOVED = PACKED_SIZE + __CODE_SIZE__ + __TAIL_SIZE__
.endif
        .assert start = 2061, lderror, "SYS address is wrong"
start:  sei
        cld
.if INTRO
        lda #$35
        sta BANK
        there_is_one                    ; its page stays on the screen, and interrupts look after its reader
        bne @line
        jsr INTRO_UNPACK
        cli
        jmp @dark
.endif
@line:  bit CONTROL                     ; below the picture ...
        bpl @line
        lda #$0b                        ; ... dark, until the program switches it on: no
        sta CONTROL                     ; garbage to see, and the CPU gets every cycle
@dark:  ldy #0
        sty BORDER
        sty dst
        sty pages
        lda #>IMAGE_START
        sta dst + 1
        lda #$80                        ; no bits yet
        sta bitbuf
        lda #<nmi                       ; the KERNAL is banked out from here:
        sta VEC_NMI                     ; ignore the RESTORE key
        lda #>nmi
        sta VEC_NMI + 1

        ; Move everything up, four pages at a time, the last ones first, so the overlap is harmless. The first round may
        ; carry along up to 1023 bytes of what lies before, which land in RAM not yet in use.
        lda #ALL_RAM
        sta BANK
.if EARLY
; The end of the tail goes up first; then as much of the rest as has room behind the tail's first part; that one now can go where the rest has been; the
; rest; and it comes to its place
REST    = PACKED_SIZE + __CODE_SIZE__   ; in front of the tail
IN_FILE = __PACKED_LOAD__ + REST        ; the tail, with the two bytes of its address
UP      = TOP - __TAIL_SIZE__ + EARLY   ; where the rest will end
MOST_   = (UP - IN_FILE - EARLY - 2) / 256      ; pages
ROOM_   = (IN_FILE - TAIL_AT - EARLY) / 256     ; (it comes back from behind its place, and the two must not overlap)
HIGH_   = MOST_ - (MOST_ > ROOM_) * (MOST_ - ROOM_)
WAIT    = IN_FILE - HIGH_ * 256
        lda #<(__PACKED_LOAD__ + REST + __TAIL_SIZE__)
        ldx #>(__PACKED_LOAD__ + REST + __TAIL_SIZE__)
        jsr move_from
        lda #<TOP
        ldx #>TOP
        ldy #>(__TAIL_SIZE__ - EARLY + 255)
        jsr move_to
        lda #<IN_FILE
        ldx #>IN_FILE
        jsr move_from
        lda #<UP
        ldx #>UP
        ldy #<HIGH_
        jsr move_to
        ldy #0
:       .repeat >EARLY, i
        lda IN_FILE + 2 + i * 256,y
        sta WAIT + i * 256,y
        .endrepeat
        iny
        bne :-
        ldy #<(>(REST + 255) - HIGH_)
        jsr move_pages
        ldy #0
:       .repeat >EARLY, i
        lda WAIT + i * 256,y
        sta TAIL_AT + i * 256,y
        .endrepeat
        iny
        bne :-
        jmp moved_up
move_from: sta from                     ; from its end down
        stx from + 1
        rts
move_to: sta dst
        stx dst + 1
move_pages: sty count                   ; Y pages, from "from" down to "dst" down
@page:  dec from + 1
        dec dst + 1
        ldy #0
:       .repeat 4
        lda (from),y
        sta (dst),y
        iny
        .endrepeat
        bne :-
        dec count
        bne @page
        rts
moved_up: ldx #0
        stx dst
        lda #>IMAGE_START
        sta dst + 1
        .assert WAIT + EARLY <= TOP - MOVED - 255 && WAIT >= TAIL_AT + EARLY, lderror, "no room for the first part of the tail"
        .assert UP - HIGH_ * 256 >= IN_FILE + EARLY + 2, lderror, "the first part of the tail is written over"
.else
        ldx #>(MOVED + 1023) / 4
@move:  dey
        .repeat 4, i
        lda __PACKED_LOAD__ + MOVED - 256 * (i + 1),y
        sta TOP - 256 * (i + 1),y
        .endrepeat
        tya
        bne @move
        ldy #7 * 3                      ; the high bytes of the eight addresses
@down:  lda @move + 3,y
        sec
        sbc #4
        sta @move + 3,y
        dey
        dey
        dey
        bpl @down
        iny
        iny
        iny
        dex
        bne @move
.endif
        ldx #<(TOP - MOVED)
        ldy #<IMAGE_START
        jmp after_match
.if .not EARLY
        .assert TOP - __PACKED_LOAD__ - MOVED >= 1024, lderror, "packed data too long"
.endif
        .segment "SUBS"
        class_tables
        .segment "HEADER"
        .assert TOP - MOVED - 1023 > *, lderror, "packed data too long"

; ---------------------------------------------------------------------------
; Decruncher. X = low byte of the read pointer, Y = low byte of the write pointer.
; ---------------------------------------------------------------------------
READ = TOP - MOVED - <(TOP - MOVED)     ; its page is counted up in three places
.macro get_bit                          ; next bit to carry
        asl bitbuf
        bne *+5
        jsr refill
.endmacro
.macro gamma overflow                   ; number to A; if it has more than 8 bits, "overflow" is called
.local more, done
        lda #1
more:   get_bit
        bcc done
        get_bit
        rol a
        bcc more
        jsr overflow
done:
.endmacro
.macro class marker                     ; three bits, with a marker in front: number of the class to X, its table to "base"
        lda #marker
        .repeat 3
        get_bit
        rol a
        .endrepeat
        stx save_x
        tax
        lda minus_lo,x
        sta base
        lda minus_hi,x
        sta base + 1
.endmacro
.macro class_bits                       ; as many bits as the class says, to A. Carry = 1
.local more, done
        lda offset_bits,x
        ldx save_x
        asl a                           ; they come behind a marker
        bcs done
more:   get_bit
        rol a
        bcc more
done:
.endmacro

.segment "CODE"
; --- rarely needed, but it has to be near ---
read_page:
        jsr next_page
        bne write                       ; (always)
write_page:
.if EARLY
        jsr next_place
.else
        inc dst + 1
.endif
        bne next                        ; (always)
copy_page:
.if EARLY
        jsr next_place
.else
        inc dst + 1
.endif
        inc from + 1
        bne copied                      ; (always)
more_copies:
        dec pages
        jmp byte
more_literals:
        dec pages
        jmp literal

; --- literals ---
literals:
        gamma many
        sta count
literal: lda READ,x
        sta (dst),y
        inx
        beq read_page
write:  iny
        beq write_page
next:   dec count
        bne literal
        lda pages
        bne more_literals

; --- after them: last offset again or a new match ---
        get_bit
        bcs match
        gamma many
        sta count
        lda back
copy:   clc                             ; A = high byte of the negative offset
        adc dst + 1
        sta from + 1
        stx save_x
        ldx count
byte:   lda (from),y
        sta (dst),y
        iny
        beq copy_page
copied: dex
        bne byte
        lda pages
        bne more_copies
        ldx save_x

; --- after a match: literals or another match ---
after_match:
        get_bit
        bcc literals

; --- new match: length, offset class, offset ---
match:  gamma finish                    ; length - 1; overflow: end of data
        sta count
        lsr a
        bne :+
        jmp short
:       class 0
        cpx #RAW_LONG
        bcs raw
plain:  class_bits
        eor #$ff
        adc base
        sta from
        lda base + 1
        adc #0
offset: sta back
        inc count
        jmp copy
short:  class 1                         ; two bytes
        cpx #8 + RAW_SHORT
        bcc plain
raw:    class_bits
        eor #$ff
        sta high_bits + 1
raw_byte: lda READ,x
        inx
        bne :+
        jsr next_page
:       eor #$ff
        adc base                        ; (C = 1)
        sta from
high_bits: lda #0
        adc base + 1
        jmp offset

many:   inc pages                       ; a number with more than 8 bits
:       get_bit
        bcc :+
        get_bit
        rol a
        rol pages
        bcc :-                          ; (always)
:       cmp #0                          ; count = 0 is a page, too
        bne :+
        dec pages
:       rts

; --- fetch 8 bits, return the first in carry; keeps A and X ---
refill: sta save_x
bits:   lda READ,x                      ; carry is set here: the end marker goes in again at the right
        inx
        bne :+
        jsr next_page
:       rol a
        sta bitbuf
.if .not INTRO                          ; the border shows the data that go by: the machine is working. (With an introduction its page is
        inc BANK                        ; on the screen, and this code lies behind the I/O chips)
        .assert * < $d000 || * >= $e000, lderror, "this cannot switch the I/O chips on"
        sta BORDER
        dec BANK
.endif
        lda save_x
        rts
next_page:                              ; keeps A and carry; Z = 0
        inc literal + 2
        inc raw_byte + 2
        inc bits + 2
        rts

.if EARLY
next_place:                             ; the next page to write to; Z = 0. Y is 0, keeps X
        inc dst + 1
        lda dst + 1
@at:    cmp #>TAIL_AT
        beq @tail
        rts
@tail:  .repeat >EARLY, i               ; the image comes to the first part of the tail: aside with it. Then the image is behind the tail: back
        lda TAIL_AT + i * 256,y
        sta ASIDE + i * 256,y
        .endrepeat
        iny
        bne @tail
        ldy #6 * >EARLY - 3
:       lda @tail + 2,y
        eor #>ASIDE ^ >TAIL_AT
        sta @tail + 2,y
        dey
        dey
        dey
        bpl :-
        ldy #0
        lda @at + 1
        eor #>TAIL_AT ^ (>ASIDE - 1)
        sta @at + 1
        rts                             ; (not 0)
        .assert ((>TAIL_AT + >EARLY - 1) ^ (>ASIDE + >EARLY - 1)) = (>TAIL_AT ^ >ASIDE) && ((>TAIL_AT + 1) ^ (>ASIDE + 1)) = (>TAIL_AT ^ >ASIDE), error, "ASIDE: another page, please"
.endif
; --- end of data ---
finish: pla                             ; (called by "gamma")
        pla
.if TAIL_SIZE
        .assert <TAIL_SIZE, error, "the tail must not be whole pages"
        ldy #<TAIL_SIZE
        ldx #>(TAIL_SIZE - EARLY)
@tail:  dey
@get:   lda TOP - <TAIL_SIZE,y
@put:   sta TAIL_AT + (TAIL_SIZE & $ff00),y          ; (with EARLY the last pages of it only)
        tya
        bne @tail
        dec @get + 2
        dec @put + 2
        dex
        bpl @tail
.endif
.if INTRO
        there_is_one                    ; (this lies behind the I/O chips, INTRO_WAIT shows them for itself)
        bne :+
        jsr INTRO_WAIT                  ; until he is through
:
.endif
.if .not INTRO
        inc BANK
        lda #0
        sta BORDER
.endif
        ldx #exit_end - exit - 1        ; this lies where the ROMs come back
:       lda exit,x
        sta bitbuf,x
        dex
        bpl :-
        lda #NORMAL
        jmp bitbuf
exit:   sta BANK                        ; (runs in the zero page)
        jmp ENTRY
exit_end:
nmi:    rti

        offset_tables                   ; made by pack.js for this file
