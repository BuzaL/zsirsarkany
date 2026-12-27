; ---------------------------------------------------------------------------
; The opening picture (gfx/title/): a multicolour bitmap at $E000, in the RAM behind
; the KERNAL. In the program file it waits where the character sets will be later.
; ---------------------------------------------------------------------------
.segment "BITMAP"
picture_bitmap: .incbin "../gfx/title/bitmap.bin"
.segment "PICCOL"
picture_colours: .incbin "../gfx/title/colour.bin"
.segment "PICSCR"
picture_screen: .incbin "../gfx/title/screen.bin"
PICTURE_SCREEN = $c400
.assert picture_screen = PICTURE_SCREEN, error, "PICTURE_SCREEN is wrong"

.segment "CODE"
.proc picture_start
        lda #<picture_bitmap
        sta q
        lda #>picture_bitmap
        sta q+1
        ldy #0
        sty p
        lda #$e0
        sta p+1
        ldx #31
page:   lda (q),y
        sta (p),y
        iny
        bne page
        inc q+1
        inc p+1
        dex
        bne page
:       lda (q),y                       ; the last page only as far as the picture goes
        sta (p),y
        iny
        cpy #64
        bne :-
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
