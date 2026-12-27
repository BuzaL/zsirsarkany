; ---------------------------------------------------------------------------
; The heart of the decruncher, used twice: in the self-extracting program (unpack.s) and in
; the game for the opening picture (game/picture.s). The format is described in unpack.s.
; Who includes it provides the zero page variables, the label "finish", the subroutine
; "getbyte" (next packed byte to A; keeps X and carry), "copy_literals" (the same as "copy", from
; the packed data) and the offset tables. Start with Y = 0.
; ---------------------------------------------------------------------------
.macro get_bit                          ; next bit to carry; keeps X
        asl bitbuf
        bne *+5                         ; skip the jsr (no label: it would end
        jsr refill                      ; the scope of the @labels around it)
.endmacro

.macro decrunch_main
; --- after a match: literals or another match ---
after_match:
        get_bit
        bcs new_match
        jsr gamma
        lda src                         ; literals are copied from the stream
        ldx src + 1
        jsr copy_literals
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
.endmacro

.macro decrunch_subs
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
.endmacro
