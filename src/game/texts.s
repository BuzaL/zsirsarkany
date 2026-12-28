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
copy:   ldx #<texts                     ; (0, also the number of the first text)
        .assert <texts = 0, error, "the texts must begin with a page"
        stx p
        lda #>texts
        sta p+1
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
        jmp take_rest
.endproc

.segment "CODE"
.proc take_rest                         ; start-up code too: what comes behind the texts, up to the end of the page
        ldy #0
@next:  lda (q),y
        sta (p),y
        inc q
        bne @p
        inc q+1
@p:     inc p
        bne @next
        inc p+1
        lda p+1
        cmp #>(texts + TEXT_BYTES) + 1
        bne @next
        rts
.endproc

; The language's further letters, the last one first. The byte behind them says how many of their 8 rows are there (7: the
; top one is empty) and in its upper half how many more letters follow, which replace Latin ones (spare_letters). The number
; of the others is not known: what lies in front of them, parts of the texts, becomes characters that nobody uses.
LETTER_ROWS = texts + TEXT_BYTES - 1
.proc more_letters
        lda #<(LETTER_ROWS - 8)
        sta q
        lda #>(LETTER_ROWS - 8)
        sta q+1
        lda LETTER_ROWS
        and #15
        sta tmp
        ldx #0
next:   txa                             ; p = its character
        eor #$ff
        cpx #EXTRA_LETTERS
        bcc @char
        lda spare_letters - EXTRA_LETTERS,x
@char:  ldy #0
        sty p+1
        asl
        rol p+1
        asl
        rol p+1
        asl
        rol p+1
        sta p
        lda p+1
        adc #>CHARSET
        sta p+1
        ldy #7
@row:   lda (q),y
        sta (p),y
        dey
        bne @row
        lda tmp
        lsr                             ; carry: 7 rows
        lda #0
        bcs @top
        lda (q),y
@top:   sta (p),y
        lda q
        sec
        sbc tmp
        sta q
        bcs @less
        dec q+1
@less:  inx
        lda LETTER_ROWS
        lsr
        lsr
        lsr
        lsr
        clc
        adc #EXTRA_LETTERS
        sta tmp+1
        cpx tmp+1
        bcc next
        rts
.endproc

.proc text_from                         ; q = text number X; keeps X and Y
        lda text_lo,x
        sta q
        lda text_hi,x
        sta q+1
        rts
.endproc
