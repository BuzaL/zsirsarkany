; ---------------------------------------------------------------------------
; The story of the big picture: he looks about, his stomach rumbles, he burps three times (the stars that fly out stay in the
; sky), and then it asks "VÉGE?". (part of picture.s)
; ---------------------------------------------------------------------------
S_FACE   = 0                    ; what a step of the story does: a number and an argument, then how long to wait
S_SFX    = 2
S_SHAKE  = 4
S_STAR   = 6
S_WORD   = 8                    ; text at its place, once more: away
S_LETTER = 10
S_LOOP   = 12
S_OVER   = 14
LONGEST_END = 6                 ; letters of the last question: columns 28-39
.macro do what, arg, frames
        .byte what, arg, frames
.endmacro
.segment "RODATA"
.macro blink
        do S_FACE, 1, 7
        do S_FACE, 0, 9
.endmacro
.macro a_burp first
        do S_FACE, 1, 16                ; eyes shut: something is coming
        do S_SHAKE, 6, 0
        do S_FACE, 2, 5
        do S_SFX, SFX_BURP, 0
        do S_SHAKE, 64, 7
        .repeat 6, k
        do S_WORD, k, 1
        .endrepeat
        do S_STAR, first, 14
        do S_STAR, first+1, 50
        .repeat 6, k
        do S_WORD, k, 1
        .endrepeat
        do S_FACE, 0, 40
        blink
.endmacro
tale:   do S_SHAKE, 0, 60
        blink
        blink
        do S_SHAKE, 0, 50
        do S_SFX, SFX_RUMBLE, 0
        do S_SHAKE, 30, 50
        blink
        do S_SHAKE, 0, 20
        a_burp 0
        do S_SHAKE, 0, 60
        a_burp 2
        do S_SHAKE, 0, 40
        do S_SFX, SFX_HICCUP, 0
        do S_SHAKE, 3, 50
        a_burp 4
        do S_SHAKE, 0, 50
        .repeat LONGEST_END
        do S_LETTER, 0, 9
        .endrepeat
tail:   do S_SHAKE, 0, 110
        blink
        do S_SHAKE, 0, 90
        blink
        blink
        do S_LOOP, 0, 0

.segment "PICTURECODE"
.proc tell
        lda fire                        ; the end, as soon as somebody wants it
        beq :+
        inc over
:       lda wait
        beq go
        dec wait
        rts
        lda #0
        sta busy
go:     ldy #2
        lda (step),y
        sta wait
        dey
        lda (step),y
        pha
        dey
        lda (step),y
        cmp #S_WORD
        bne :+
        sta busy                        ; (the next one follows in the next frame)
:       tay
        clc
        lda step
        adc #3
        sta step
        bcc :+
        inc step+1
:
        lda jumps+1,y
        sta q+1
        lda jumps,y
        sta q
        pla
        jsr :+
        lda wait
        beq go
        rts
:       jmp (q)
.endproc
jumps:  .addr do_face, sfx, do_shake, do_star, do_word, do_letter, do_loop, do_over
do_face:  sta face_want
        rts
do_shake: cmp shake
        bcc :+
        sta shake
:       rts
do_loop: lda #<tail
        sta step
        lda #>tail
        sta step+1
        inc rounds
        lda rounds
        cmp #4
        bcc :+
do_over: inc over
:       rts

; ---- words ---------------------------------------------------------------------------
do_word: ldy #T_BURP                    ; a letter of BÖFFF!
        jsr letter_of
        beq no_letter
        asl
        adc #27
        ldy #1
        jmp big_letter
letter_of:                              ; X = letter A of text Y, zero flag: it has not that many; keeps A
        cmp text_len,y
        bcs :+
        pha
        ldx text_lo,y
        stx q
        ldx text_hi,y
        stx q+1
        tay
        lda (q),y
        tax
        pla
        ldy #1                          ; (zero flag clear)
        rts
:       ldy #0
no_letter: rts
do_letter: lda letter
        inc letter
        ldy #T_END
        jsr letter_of
        beq no_letter
        sta q
        lda #33                         ; so the word ends at the right edge; five letters begin at column 28
        sec
        sbc text_len + T_END
        clc
        adc q
        adc q
        ldy #17
        jsr big_letter
        lda #SFX_TICK
        jmp sfx
.import text_len

.proc big_letter                        ; X = letter, A = column, Y = row: flips its 16 x 16 dots and colours them line by line
        sta w
        sty row
        dex                             ; glyphs + 8 + letter * 32
        txa
        sta q
        lda #0
        ldy #5
:       asl q
        rol
        dey
        bne :-
        sta q+1
        clc
        lda q
        adc #<(GLYPHS + 8)
        sta q
        lda q+1
        adc #>(GLYPHS + 8)
        sta q+1
        jsr half
        inc row
half:   ldx row
        jsr cell_address
        ldy #15
:       lda (p),y
        eor (q),y
        sta (p),y
        dey
        bpl :-
        clc
        lda q
        adc #16
        sta q
        bcc :+
        inc q+1
:       lda row                         ; colours: from white through yellow to orange
        asl
        asl
        tax
        .repeat 4, s
        lda row
        lsr                             ; odd rows are the upper ones (both words begin there)
        lda #0
        bcs :+
        lda #4
:       ora #s
        tay
        lda word_colours,y
        pha
        lda fli_matrix+s,x
        clc
        adc c40+1
        sta p+1
        lda c40
        clc
        adc w
        sta p
        bcc :+
        inc p+1
:       ldy #0
        pla
        sta (p),y
        iny
        sta (p),y
        .endrepeat
        rts
.endproc
.proc cell_address                      ; column w, row X -> p in the bitmap, c40 = row * 40
        lda row40_lo,x
        sta c40
        lda row40_hi,x
        sta c40+1
        clc
        lda c40
        adc w
        sta p
        lda c40+1
        adc #0
        asl p
        rol
        asl p
        rol
        asl p
        rol
        clc
        adc #>FLI_BITMAP
        sta p+1
        rts
.endproc
FLI_BITMAP = $6000
.segment "BSS"
c40:    .res 2
.segment "RODATA"
word_colours: .byte $10, $10, $70, $70, $70, $a0, $80, $80

; ---- the stars -----------------------------------------------------------------------
FLIGHT   = 46
MOUTH_X  = 206
MOUTH_Y  = 34
.macro star gx, gy, colour              ; where it stays
        .byte <((gx-MOUTH_X)*256/FLIGHT), >((gx-MOUTH_X)*256/FLIGHT)
        .byte <(((gy-MOUTH_Y)*256 - 5*FLIGHT*FLIGHT)/FLIGHT), >(((gy-MOUTH_Y)*256 - 5*FLIGHT*FLIGHT)/FLIGHT)
        .byte colour*16, 0, 0, 0
.endmacro
goals:  star 288, 52, 7
        star 232, 72, 1
        star 262, 84, 13
        star 222, 104, 10
        star 290, 104, 14
        star 258, 116, 3
.segment "PICTURECODE"
do_star: ldx #0                         ; A = which one
        ldy bob_time
        beq :+
        inx
:       sta bob_no,x
        lda #FLIGHT
        sta bob_time,x
        lda #MOUTH_X
        sta bob_x,x
        lda #MOUTH_Y
        sta bob_y,x
        lda #0
        sta bob_xh,x
        sta bob_xf,x
        sta bob_yf,x
        lda bob_no,x
        asl
        asl
        asl
        tay
        lda goals+2,y
        sta bob_vyf,x
        lda goals+3,y
        sta bob_vy,x
        txa
        pha
        jsr flip_star
        pla
        tax
        rts

.proc fly                               ; the two stars in the air take turns, each goes two steps then
        ldx landed                      ; one has just found its place
        beq :+
        dex
        stx bob
        lda #0
        sta landed
        jmp colour_star
:       lda time
        and #1
        tax
        stx bob
        lda bob_time,x
        bne :+
        rts
:       jsr flip_star
        jsr move
        jsr move
        jsr flip_star
        ldx bob
        lda bob_time,x
        bne out
        lda #SFX_TWINKLE                ; it has found its place
        inc bob
        ldx bob
        stx landed
        jmp sfx
move:   ldx bob
        lda bob_no,x
        asl
        asl
        asl
        tay
        clc
        lda bob_xf,x
        adc goals,y
        sta bob_xf,x
        lda bob_x,x
        adc goals+1,y
        sta bob_x,x
        bcc :+
        inc bob_xh,x
:       clc
        lda bob_vyf,x                   ; it falls a little
        adc #10
        sta bob_vyf,x
        bcc :+
        inc bob_vy,x
:       clc
        lda bob_yf,x
        adc bob_vyf,x
        sta bob_yf,x
        lda bob_y,x
        adc bob_vy,x
        sta bob_y,x
        dec bob_time,x
out:    rts
.endproc

.proc flip_star                         ; star "bob"/X: flip its dots
        lda bob_x,x
        and #7                          ; * 48: this shift of the picture
        sta w
        lda bob_time,x
        and #8                          ; it turns
        ora w
        tay
        lda star_lo,y
        sta q
        lda star_hi,y
        sta q+1
        lda bob_x,x                     ; column
        sta w
        lda bob_xh,x
        lsr
        ror w
        lsr w
        lsr w
        lda bob_y,x
        and #7
        sta n
        lda bob_y,x
        lsr
        lsr
        lsr
        tax
        jsr cell_address
        lda p
        ora n
        sta p                           ; three columns, 8 bytes from each other
        clc
        adc #8
        sta p1
        lda p+1
        adc #0
        sta p1+1
        clc
        lda p
        adc #16
        sta p2
        lda p+1
        adc #0
        sta p2+1
        lda q
        sta b0+1
        clc
        adc #16
        sta b1+1
        lda q+1
        sta b0+2
        adc #0
        sta b1+2
        clc
        lda q
        adc #32
        sta b2+1
        lda q+1
        adc #0
        sta b2+2
        ldy #0
        lda #8                          ; up to the end of this row of characters
        sec
        sbc n
part:   sta row
b0:
line:   lda $ffff,y
        eor (p),y
        sta (p),y
b1:     lda $ffff,y
        eor (p1),y
        sta (p1),y
b2:     lda $ffff,y
        eor (p2),y
        sta (p2),y
        iny
        cpy row
        bne line
        cpy #16
        beq done
        clc                             ; the next row lies 320 bytes further
        lda p
        adc #<312
        sta p
        lda p+1
        adc #>312
        sta p+1
        clc
        lda p1
        adc #<312
        sta p1
        lda p1+1
        adc #>312
        sta p1+1
        clc
        lda p2
        adc #<312
        sta p2
        lda p2+1
        adc #>312
        sta p2+1
        lda row
        clc
        adc #8
        cmp #16
        bcc part
        lda #16
        bne part
done:   rts
.endproc
.proc colour_star                       ; star "bob" has landed: its own colour
        ldx bob
        lda bob_no,x
        asl
        asl
        asl
        tay
        lda goals+4,y
        sta n
        lda bob_x,x
        sta w
        lda bob_xh,x
        lsr
        ror w
        lsr w
        lsr w
        lda bob_y,x
        lsr
        lsr
        lsr
        sta row
        lda #3
        sta c40+1
rows:   ldx row
        lda row40_lo,x
        clc
        adc w
        sta q
        lda row40_hi,x
        adc #0
        sta q+1
        txa
        asl
        asl
        tax
        .repeat 4, s
        lda q
        sta p
        lda fli_matrix+s,x
        clc
        adc q+1
        sta p+1
        lda n
        ldy #2
:       sta (p),y
        dey
        bpl :-
        .endrepeat
        inc row
        dec c40+1
        bne rows
        rts
.endproc
.segment "RODATA"
STARS_AT = $fb00
star_lo: .repeat 16, i
        .byte <(STARS_AT + i*48)
        .endrepeat
star_hi: .repeat 16, i
        .byte >(STARS_AT + i*48)
        .endrepeat
