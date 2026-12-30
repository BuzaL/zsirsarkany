; ---------------------------------------------------------------------------
; The texts of one language, see "texts" in tools/gfx.js. The game uses their numbers (t_...).
; ---------------------------------------------------------------------------
LANGUAGE = $0375                ; where the loader leaves the first letters of a language
        .assert SAVED + SAVE_SIZE <= LANGUAGE, error, "the saved settings lie in front of it"
.segment "POINTERS"             ; filled once at the start, never cleared
text_lo: .res TEXT_COUNT
text_hi: .res TEXT_COUNT
.segment "TITLES"
name_text: .res 24              ; what the game's name means, for the opening picture
best_text: .res 24              ; what stands over the table (directly behind it)
.segment "TEXTS"                ; the same
texts:   .res TEXT_BYTES

; The language always comes from outside: with the disk's loader, the tape's picture, the cartridge. Here is only its mark, where
; the sprites are that are drawn while the game runs. The cartridge's version unpacks it behind that, where nothing is but start-up code.

.import __BOOT3_LOAD__, __BOOT3_SIZE__
UNPACKED = __BOOT3_LOAD__ + __BOOT3_SIZE__
.assert UNPACKED + TEXT_BYTES <= $8000, lderror, "no room to unpack a language"
.segment "SPRITES"
.assert * = $4000 + SPR_LIVE * 64, error, "the reserve must lie on the live sprites"
reserve: .incbin "reserve.bin", 0, 4
.assert * <= $8000, error, "the reserve is too long"

.segment "BOOT3"
.proc no_titles
        lda #$80                        ; (without a file: nothing but one blank)
        sta name_text
        sta best_text
        rts
.endproc
.ifdef CART
.proc unpack_language                   ; start-up code: the letters into their places, the texts over the reserve
        lda #<(LANGUAGE + 4)
        sta lz_src
        lda #>(LANGUAGE + 4)
        sta lz_src+1
        ldx #<(CHARSET + CH_SLOT*8)
        lda #>(CHARSET + CH_SLOT*8)
        jsr one
        ldx #<UNPACKED
        lda #>UNPACKED
        jsr one
        ldx #<name_text
        lda #>name_text
one:    stx lz_dst
        sta lz_dst+1
:       jsr lz_token
        bcc :-
        rts
.endproc
.endif
; The loader (src/langload.s; on tape the introduction, src/intro.s) has unpacked everything already: the texts lie in their place, the rest wherever there was room.
LEFT_MARK   = $0300                     ; the mark, behind it the last 16 bytes of the letters
LEFT_FRONT  = LANGUAGE                  ; the first 136
LEFT_TITLES = $01b0
.ifndef CART
.segment "BOOT3"
.proc take_ready                        ; zero flag: there was no such language
        ldx #3
:       lda LEFT_MARK,x
        cmp reserve,x
        bne no
        dex
        bpl :-
        ldx #135
:       lda LEFT_FRONT,x
        sta CHARSET + CH_SLOT*8,x
        dex
        cpx #$ff
        bne :-
        ldx #LETTER_SLOTS*8 - 136 - 1
:       lda LEFT_MARK + 4,x
        sta CHARSET + CH_SLOT*8 + 136,x
        dex
        bpl :-
        ldx #47
:       lda LEFT_TITLES,x
        sta name_text,x
        dex
        bpl :-
        rts
no:     lda #0
        rts
.endproc
.endif
.segment "BOOT2"
.proc take_texts                        ; start-up code
        lda #0                          ; (table.s)
        sta naming
        sta lost
        sta shows
        jsr no_titles
.ifndef CART
        jsr take_ready
        beq :+
        lda #<texts                     ; only the table is missing
        sta q
        lda #>texts
        sta q+1
        jmp copy
:       tax                             ; (0)
        lda #$80                        ; started alone, for a test: every text is one blank
@all:   sta texts,x
        sta texts + $100,x
        sta texts + $200,x
        sta texts + TEXT_BYTES - $100,x
        inx
        bne @all
        lda #7
        sta LETTER_ROWS
        ldx #<texts
        stx q
        lda #>texts
        sta q+1
        jmp copy
.else
        ldx #3
:       lda LANGUAGE,x
        cmp reserve,x
        bne own
        dex
        bpl :-
        jsr unpack_language
own:    lda #<UNPACKED
        sta q
        lda #>UNPACKED
        sta q+1
.endif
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

.segment "BOOT3"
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
.segment "CODE"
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
check:  lda LETTER_ROWS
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

.segment "CODE2"
.proc latin_letters                     ; the page with the names needs the Latin ones: they lie behind those that replace them
        jsr more_letters
        ldx #EXTRA_LETTERS
        jmp more_letters::check
.endproc
.segment "CODE"

.proc text_from                         ; q = text number X; keeps X and Y
        lda text_lo,x
        sta q
        lda text_hi,x
        sta q+1
        rts
.endproc
