; ---------------------------------------------------------------------------
; At the start: the letters twice as big, the texts, and the player's way to the SID.
; ---------------------------------------------------------------------------
.include "a3.inc"
.export make_letters, patch_player, text_lo, text_hi, text_len
.segment "ZEROPAGE": zeropage
from:   .res 2                          ; the letter, 8 bytes
to:     .res 2                          ; its four characters
row:    .res 1
here:   .res 1                          ; its row, the one above, the one below
above:  .res 1
below:  .res 1
right:  .res 1                          ; the neighbours to the right and to the left of every dot
left:   .res 1
corner: .res 1                          ; 1: this dot's corners may take the neighbours' colour
one:    .res 1
two:    .res 1
blank:  .res 1
.segment "BSS"
text_lo:  .res T_COUNT
text_hi:  .res T_COUNT
text_len: .res T_COUNT
.segment "WORDS"
words:  .res 256
.segment "SOUNDCODE"
; The text block (docs/BEFEJEZES.md): how many letters, their pictures, the texts. 255 = blank: one more letter, an empty one.
.proc make_letters
        lda #0
        tax
:       .repeat 8, i
        sta GLYPHS + i*$100,x
        .endrepeat
        inx
        bne :-
        lda #<(TEXT_AT + 1)
        sta from
        lda #>(TEXT_AT + 1)
        sta from+1
        lda #<(GLYPHS + 8)
        sta to
        lda #>(GLYPHS + 8)
        sta to+1
        ldx TEXT_AT
        inx
        stx blank
letter: dex
        beq texts
        txa
        pha
        jsr double
        clc
        lda from
        adc #8
        sta from
        bcc :+
        inc from+1
        clc
:       lda to
        adc #32
        sta to
        bcc :+
        inc to+1
:       pla
        tax
        bne letter                      ; always
texts:  stx one                         ; the text
        stx two                         ; the next place in "words"
text:   ldx one
        lda two
        sta text_lo,x
        lda #>words
        sta text_hi,x
        lda #$ff
        sta text_len,x
copy:   ldy #0
        lda (from),y
        inc from
        bne :+
        inc from+1
:       cmp #255
        bne :+
        lda blank
:       ldy two
        sta words,y
        inc two
        inc text_len,x
        cmp #0
        bne copy
        inc one
        lda one
        cmp #T_COUNT
        bne text
        rts
        .assert <words = 0, lderror, "words must begin a page"
.endproc

; A dot becomes four. Where two neighbours that meet at a corner are alike, and the other two are not like them, the corner
; takes their colour: so slanting lines get smooth edges.
.proc double
        ldy #7
next:   sty row
        lda (from),y
        sta here
        lsr
        sta left
        lda here
        asl
        sta right
        lda #0
        cpy #7
        beq :+
        iny
        lda (from),y
        dey
:       sta below
        lda #0
        cpy #0
        beq :+
        dey
        lda (from),y
:       sta above
        eor below
        sta corner
        lda left
        eor right
        and corner
        sta corner
        ldx above                       ; the upper two
        jsr corners
        lda row
        asl
        cmp #8
        bcc :+
        adc #7                          ; (carry is set)
:       pha
        tay
        jsr put
        ldx below
        jsr corners
        pla
        tay
        iny
        jsr put
        ldy row
        dey
        bpl next
        rts
corners:                                ; X = the row above or below; one, two = the left and the right halves of the dots
        txa
        eor here
        and corner
        sta one                         ; what would change
        sta two
        txa
        eor left
        eor #$ff
        and one
        eor here
        sta one
        txa
        eor right
        eor #$ff
        and two
        eor here
        sta two
        rts
put:    ldx #4                          ; left, right, left, right ...: a byte into the left character, one into the right one
        jsr four
        sta (to),y
        tya
        clc
        adc #8
        tay
        ldx #4
        jsr four
        sta (to),y
        rts
four:   asl one
        rol
        asl two
        rol
        dex
        bne four
        rts
.endproc

; The game's own player writes into the chip. The picture leaves no time for that, so it is made to write to SHADOW (sound.s): only
; the upper bytes of the addresses are different. The second time it is as before.
.proc patch_player
        ldx #SID_PLACES - 1
:       lda sid_lo,x
        sta from
        lda sid_hi,x
        sta from+1
        ldy #0
        lda (from),y
        eor #>SID ^ >SHADOW
        sta (from),y
        dex
        bpl :-
        rts
.endproc
.assert <SHADOW = 0 && <SID = 0, error, "only the upper bytes may differ"
.include "a3/sidplaces.inc"
