; ---------------------------------------------------------------------------
; Unpacks pictures made of characters, one token at a time, so that it can be done while the
; game runs. The format is described in tools/lz.js.
; ---------------------------------------------------------------------------
.segment "ZEROPAGE": zeropage
lz_src:       .res 2
lz_dst:       .res 2
lz_from:      .res 2
.segment "CODE"
end_of_part:
        sec
        rts
.proc lz_token                          ; carry set: the end of a part, else A = bytes written
        ldy #0
        lda (lz_src),y
        inc lz_src
        bne :+
        inc lz_src+1
:       tax
        beq end_of_part
        cmp #$40
        bcs copies
        lda lz_src                      ; plain bytes
        sta lz_from
        lda lz_src+1
        sta lz_from+1
        txa
        adc lz_src                      ; carry is clear
        sta lz_src
        bcc run
        inc lz_src+1
        bcs run
copies: and #$3f
        cpx #$80
        bcc same
        pha
        lda (lz_src),y                  ; how far
        inc lz_src
        bne :+
        inc lz_src+1
:       cpx #$c0
        bcs shifted
        sta lz_from                     ; a little back
        lda lz_dst
        sbc lz_from                     ; carry is clear: one byte further, corrected below
        tax
        lda lz_dst+1
        sbc #0
        inx
        bne :+
        adc #0                          ; carry is set, except below $100
:       stx lz_from
        sta lz_from+1
        pla
        clc
        adc #3
        bcc go                          ; always
shifted:
        tax                             ; the part before, a little beside
        bpl :+
        dec lz_dst+1                    ; (for the sign)
:       clc
        adc lz_dst
        sta lz_from
        lda lz_dst+1
        adc #<(-8)
        sta lz_from+1
        txa
        bpl :+
        inc lz_dst+1
:       pla
        clc
        adc #2
        bcc go                          ; always
same:   adc #1
        ldx lz_dst
        stx lz_from
        pha
        lda lz_dst+1
        sec
        sbc #8
        sta lz_from+1
        pla
go:     tax
run:    txa
        pha
:       lda (lz_from),y
        sta (lz_dst),y
        iny
        dex
        bne :-
        pla
        tax
        clc
        adc lz_dst
        sta lz_dst
        bcc :+
        inc lz_dst+1
:       txa
        clc
        rts
.endproc
