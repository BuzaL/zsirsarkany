; ---------------------------------------------------------------------------
; The opening picture (gfx/title/, prepared by tools/titlepic.js): a multicolour bitmap
; at $E000, in the RAM behind the KERNAL. In the program file it waits where the character sets will be later.
; ---------------------------------------------------------------------------
.segment "BITMAP"
picture_bitmap: .incbin "title-bitmap.bin"
.segment "PICCOL"
picture_colours: .incbin "title-colour.bin"
.segment "PICSCR"
picture_screen: .incbin "title-screen.bin"
PICTURE_SCREEN = $c400
.assert picture_screen = PICTURE_SCREEN, error, "PICTURE_SCREEN is wrong"

.segment "CODE"
.proc picture_start
        lda #<picture_bitmap            ; stored column by column, 25 cells of 8 bytes each
        sta p
        lda #>picture_bitmap
        sta p+1
        lda #0
        sta u
        lda #$e0
        sta u+1
        ldx #40
column: lda u
        sta q
        lda u+1
        sta q+1
        lda #25
        sta count
cell:   ldy #7
:       lda (p),y
        sta (q),y
        dey
        bpl :-
        lda p
        clc
        adc #8
        sta p
        bcc :+
        inc p+1
        clc
:       lda q                           ; one row down
        adc #<320
        sta q
        lda q+1
        adc #>320
        sta q+1
        dec count
        bne cell
        lda u
        clc
        adc #8
        sta u
        bcc :+
        inc u+1
:       dex
        bne column
        ldx #0
:       lda picture_colours,x
        sta COLOURS,x
        lda picture_colours+$100,x
        sta COLOURS+$100,x
        lda picture_colours+$200,x
        sta COLOURS+$200,x
        lda picture_colours+$2e8,x
        sta COLOURS+$2e8,x
        inx
        bne :-
        lda #0
        sta $d020
        sta $d021
        sta $d015
        lda #$d8                        ; multicolour
        sta $d016
        lda #((PICTURE_SCREEN & $3c00) >> 6) | 8
        sta $d018
        sta charset_bits
        lda $dd00                       ; the VIC looks at $C000-$FFFF
        and #$fc
        sta $dd00
        lda #1
        sta closed
        rts
.endproc
