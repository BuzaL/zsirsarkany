; ---------------------------------------------------------------------------
; The texts of one language, see "texts" in tools/gfx.js. The game uses their numbers (t_...).
; ---------------------------------------------------------------------------
LANGUAGE = $0400                ; where the loader leaves a language file; the texts stay there, four bytes further down
LETTERS  = $0334                ; and in front of them: the bitmaps of its accented letters
        .assert LETTERS + LETTER_SLOTS*8 <= SAVED, error, "the saved settings lie behind the letters"
.segment "POINTERS"             ; filled once at the start, never cleared
text_lo: .res TEXT_COUNT
text_hi: .res TEXT_COUNT
.segment "TEXTS"                ; the same
texts:   .res TEXT_BYTES
.assert texts <= LANGUAGE + 4, error, "take_texts copies upwards"

; Without a language file (started alone, for example from tape) this one is used. It lies
; where the sprites are that are drawn while the game runs, so it costs no memory later.
.segment "SPRITES"
.assert * = $4000 + SPR_LIVE * 64, error, "the reserve must lie on the live sprites"
reserve: .incbin "reserve.bin"
.assert * <= $8000, error, "the reserve is too long"

.segment "BOOTCODE"
.proc take_letters                      ; start-up code: the accented letters of this language; Z is set
        ldx #LETTER_SLOTS*8
:       lda LETTERS-1,x
        sta CHARSET + CH_SLOT*8 - 1,x
        dex
        bne :-
        rts
.endproc
.segment "BOOT2"
.proc take_texts                        ; start-up code
        lda #<(LANGUAGE + 4)
        sta q
        lda #>(LANGUAGE + 4)
        sta q+1
        ldx #3
:       lda LANGUAGE,x
        cmp reserve,x
        bne own
        dex
        bpl :-
        jsr take_letters
        beq copy                        ; always
own:    lda #<(reserve + 4)
        sta q
        lda #>(reserve + 4)
        sta q+1
copy:   lda #<texts
        sta p
        lda #>texts
        sta p+1
        ldx #0
text:   lda p                           ; here it begins
        sta text_lo,x
        lda p+1
        sta text_hi,x
        ldy #$ff
:       iny
        lda (q),y
        sta (p),y
        bpl :-                          ; bit 7: the last letter
        tya                             ; carry must be set: one more than Y
        sec
        adc p
        sta p
        bcc :+
        inc p+1
:       tya
        sec
        adc q
        sta q
        bcc :+
        inc q+1
:       inx
        cpx #TEXT_COUNT
        bne text
        rts
.endproc

.segment "CODE"
.proc text_from                         ; q = text number X; keeps X and Y
        lda text_lo,x
        sta q
        lda text_hi,x
        sta q+1
        rts
.endproc
