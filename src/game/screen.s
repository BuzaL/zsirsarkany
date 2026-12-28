; ---------------------------------------------------------------------------
; Characters on the screen: texts, clearing, pictures
; ---------------------------------------------------------------------------
.segment "RODATA"
row_lo:  .repeat 25, i
         .byte <(SCREEN + i*40)
         .endrepeat
row_hi:  .repeat 25, i
         .byte >(SCREEN + i*40)
         .endrepeat
row_chi: .repeat 25, i          ; the same in the colour memory
         .byte >(COLOURS + i*40)
         .endrepeat
; every row of the playfield has one star layer: 0 far, 1 middle, 2 near
; (one digit a row: stars.s picks them out while the program is assembled)
.define ROW_LAYERS "1010201002101020010201010"
row_layer: .repeat .strlen(ROW_LAYERS), i
         .byte .strat(ROW_LAYERS, i) - '0'
         .endrepeat
layer_colour: .byte 11, 12, 1

.segment "CODE"
; print text (number) at row, column, colour
.macro print text, row, column, colour
        ldx #text
        jsr text_from
        lda #colour
        ldx #row
        ldy #column
        jsr print_at
.endmacro
.proc print_at                          ; A = colour, X = row, Y = column, q = text
        sta colour+1
        jsr set_row
        tya
        clc
        adc p
        sta p
        bcc :+
        inc p+1
:       lda p
        sta r
        jsr other_pointers
        ldy #0
        lda (q),y
        cmp #CENTRED                    ; a centred line: how many blanks come first
        bne next
        iny
        lda (q),y
        tax
        lda q                           ; q + 2 - X, so that the first letter is at Y = X
        clc
        adc #2
        sta q
        bcc @no
        inc q+1
@no:    stx @x+1
        sec
@x:     sbc #0
        sta q
        bcs @blank
        dec q+1
@blank: lda #0
        tay
:       sta (p),y
        sta (bk),y
        iny
        dex
        bne :-
next:   lda (q),y
        jsr letter
        sta (p),y
        sta (bk),y
colour: lda #0
        sta (r),y
        sta (bc),y
        lda (q),y                       ; bit 7: that was the last letter
        bmi done
        iny
        bne next
done:   rts
.endproc

; A language with many letters keeps some of them where the pictures of a round are later: 1 ... in a text
.proc letter                            ; the letter of a text (bit 7: the last one) -> its character
        and #$7f
        beq :+
        cmp #CENTRED
        bcs :+
        adc #FIRST_EXTRA - 1            ; (carry is clear)
:       rts
.endproc

.proc set_row                           ; p = first character of row X
        lda row_lo,x
        sta p
        lda row_hi,x
        sta p+1
        rts
.endproc

; blank all rows and give every row the colour of its stars
.proc clear_field
        ldx #24
row:    jsr clear_row
        dex
        bpl row
        rts
.endproc
.proc other_pointers                    ; from p: r = colours, bk and bc = the still picture. Keeps X, Y
        lda p
        sta r
        sta bk
        sta bc
        lda p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta r+1
        lda p+1
        clc
        adc #>(STILL - SCREEN)
        sta bk+1
        adc #>(STILL_COLOURS - STILL)
        sta bc+1
        lda hidden                      ; draw where nobody sees it?
        bne :+
        rts
:       lda bk+1
        sta p+1
        lda bc+1
        sta r+1
        rts
.endproc

.proc clear_row                         ; X = row
        jsr set_row
        jsr other_pointers
        ldy row_layer,x
        lda layer_colour,y
        sta tmp
        ldy #39
:       lda #0
        sta (p),y
        sta (bk),y
        lda tmp
        sta (r),y
        sta (bc),y
        dey
        bpl :-
        rts
.endproc

.proc fill_screen                       ; everything blank, A = colour
        pha                             ; characters first: nothing old in the new colour
        ldx #0
        txa
:       sta SCREEN,x
        sta SCREEN+$100,x
        sta SCREEN+$200,x
        sta SCREEN+$2e8,x
        inx
        bne :-
        pla
:       sta COLOURS,x
        sta COLOURS+$100,x
        sta COLOURS+$200,x
        sta COLOURS+$2e8,x
        inx
        bne :-
        rts
.endproc

; Draw a map of characters. q = characters, u = colours, X = row, Y = column,
; tmp = width, tmp+1 = height; what is right of the screen is cut off
.proc draw_map
        sty tmp+2
        lda #40
        sec
        sbc tmp+2
        cmp tmp
        bcc :+
        lda tmp
:       sta tmp+3                       ; visible width
        stx save_x
row:    ldx save_x
        jsr set_row
        lda p
        clc
        adc tmp+2
        sta p
        bcc :+
        inc p+1
:       jsr other_pointers
        ldy tmp+3
        dey
:       lda (q),y
        sta (p),y
        sta (bk),y
        lda (u),y
        sta (r),y
        sta (bc),y
        dey
        bpl :-
        lda q
        clc
        adc tmp
        sta q
        bcc :+
        inc q+1
        clc
:       lda u
        adc tmp
        sta u
        bcc :+
        inc u+1
:       inc save_x
        dec tmp+1
        bne row
        rts
.endproc
