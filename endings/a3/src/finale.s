; ---------------------------------------------------------------------------
; The story of the big picture: his stomach rumbles, he holds it back with full cheeks, and then it comes: three belches, each bigger
; than the one before, with a cloud that has the word in it, and stars that stay in the sky. Then it asks "VÉGE?". (part of picture.s)
; The tune is two bars and then twelve more; everything loud falls on a bar, and the film ends when they are over (88 frames a bar).
; ---------------------------------------------------------------------------
S_FACE   = 0                    ; what a step of the story does: a number and an argument, then how long to wait
S_SFX    = 2
S_SHAKE  = 4                    ; for so many frames; + $80: he only trembles
S_STAR   = 6
S_GAS    = 8                    ; a new colour goes through the cloud
S_LETTER = 10
S_BEAT   = 12                   ; wait for the next bar (31), half (15), quarter of it (7)
S_ROAR   = 14                   ; so long his mouth goes on opening and closing
S_OVER   = 16
LONGEST_END = 6                 ; letters of the last question: columns 28-39
BAR      = 31
HALF     = 15
QUARTER  = 7
TREMBLE  = $80
.macro do what, arg, frames
        .byte what, arg, frames
.endmacro
.macro rest frames
        .byte S_SHAKE, 0, frames
.endmacro
.segment "RODATA"
.macro blink
        do S_FACE, BLINK, 7
        do S_FACE, CALM, 7
.endmacro
.macro hold frames              ; full cheeks, trembling
        do S_FACE, FULL, 0
        do S_SHAKE, TREMBLE + frames, 0
.endmacro
.macro a_belch how, frames
        do S_FACE, BELCH, 0
        do S_SHAKE, frames + 17, 7
        do S_SFX, how, 0
        do S_GAS, $d0, 10
        do S_ROAR, frames, 0
.endmacro
.macro gone                     ; the cloud
        do S_FACE, FULL, 0
        do S_GAS, $50, 9
        do S_GAS, $b0, 9
        do S_GAS, $00, 0
        do S_FACE, CALM, 10
.endmacro
tale:   do S_SFX, SFX_RUMBLE, 0
        hold 50
        do S_BEAT, BAR, 0
        a_belch SFX_BURP, 40            ; the first one
        do S_STAR, 0, 9
        do S_GAS, $70, 20
        gone
        blink
        rest 16                         ; (it must come well before or after a beat)
        do S_BEAT, HALF, 0
        do S_SFX, SFX_HICCUP, 0
        hold 50
        do S_BEAT, BAR, 0
        a_belch SFX_BURP, 56            ; the second one
        do S_STAR, 1, 9
        do S_GAS, $70, 9
        do S_STAR, 2, 5
        do S_GAS, $d0, 20
        gone
        do S_FACE, BLINK, 24            ; is that all?
        do S_FACE, CALM, 24
        do S_BEAT, HALF, 0
        do S_SFX, SFX_RUMBLE, 0
        hold 70
        do S_BEAT, BAR, 9
        do S_FACE, CALM, 9              ; not yet... not yet...
        do S_FACE, FULL, 9
        do S_FACE, CALM, 7
        hold 50
        do S_BEAT, BAR, 0
        a_belch SFX_BELCH, 104          ; and the big one
        do S_STAR, 3, 9
        do S_GAS, $70, 9
        do S_STAR, 4, 0
        do S_GAS, $10, 9
        do S_GAS, $d0, 9
        do S_STAR, 5, 0
        do S_GAS, $70, 9
        do S_GAS, $10, 10
        gone
        do S_BEAT, BAR, 0
        .repeat LONGEST_END
        do S_LETTER, 0, 10
        .endrepeat
        do S_BEAT, BAR, 20
        blink
        blink
        do S_BEAT, BAR, 4
        do S_SFX, SFX_HICCUP, 0         ; one more? No, that one he swallows
        hold 70
        do S_BEAT, BAR, 0
        do S_SFX, SFX_GULP, 0
        do S_FACE, CALM, 44
        blink
        do S_BEAT, BAR, 30
        blink
        do S_BEAT, BAR, 0
        do S_OVER, 0, 0

.segment "PICTURECODE"
.proc tell
        lda fire                        ; the end, as soon as somebody wants it
        beq :+
        inc over
:       lda wait
        beq go
        dec wait
        bne out
go:     ldy #2
        lda (step),y
        sta wait
        dey
        lda (step),y
        pha
        dey
        lda (step),y
        tay
        clc
        lda step
        adc #3
        sta step
        bcc :+
        inc step+1
:       lda jumps+1,y
        sta q+1
        lda jumps,y
        sta q
        pla
        jsr :+
        lda wait
        beq go
out:    rts
:       jmp (q)
.endproc
jumps:  .addr do_face, sfx, do_shake, do_star, do_gas, do_letter, do_beat, do_roar, do_over
do_face:  sta face_want
        rts
do_shake: ldx #7
        asl
        bcc :+
        ldx #1
:       lsr
        beq :+                          ; (0: just waiting)
        sta shake
        stx shake_by
:       rts
do_roar: sta roar
        rts
do_beat: sta q
        lda music_tick                  ; (8 frames early: so long his mouth takes to open)
        clc
        adc #3
        and q
        beq :+
again:  sec                             ; not yet: the same step once more
        lda step
        sbc #3
        sta step
        bcs do_over + 3
        dec step+1
        bcc do_over + 3
do_over: inc over
        lda #1
        sta wait
        rts
:       sta time                        ; (what takes turns begins anew, so it is the same every time)
        rts

; ---- the cloud -----------------------------------------------------------------------
do_gas: ldx gas_front                   ; the colour before must be through
        cpx #GAS_END
        bcc again
        sta gas_ink
        lda #0
        sta gas_front
        rts
.proc gas_step                          ; its front goes on by a character: one for each row, furthest where his mouth is
        lda #GAS_H - 1
        sta row
next:   ldy row
        lda gas_front
        sec
        sbc gas_bend,y
        bcc skip                        ; not there yet
        cmp #GAS_W
        bcs skip                        ; through
        adc #GAS_COL
        adc row40_lo + GAS_ROW,y
        tax                             ; X = place in the page
        lda row40_hi + GAS_ROW,y
        adc #0
        sta q
        tya
        asl
        asl
        tay
        .repeat 4, s
        lda fli_matrix + 4*GAS_ROW + s,y
        adc q
        sta put + 3*s + 2
        .endrepeat
        lda gas_ink
put:    .repeat 4
        sta $ff00,x
        .endrepeat
skip:   dec row
        bpl next
        inc gas_front
        rts
.endproc
.segment "RODATA"
gas_bend: .byte 4, 2, 1, 0, 1, 3
        .assert * - gas_bend = GAS_H, error, "a number for every row"

; ---- words ---------------------------------------------------------------------------
.segment "PICTURECODE"
gas_word: lda #5                        ; BÖFFF! stands in the cloud from the beginning, cut out of it
:       pha
        ldy #T_BURP
        jsr letter_of
        beq :+
        asl
        adc #GAS_COL + 8                ; in the middle of it, six letters from its third column on
        sec
        sbc text_len + T_BURP
        ldy #GAS_ROW + 2
        jsr big_letter
:       pla
        sec
        sbc #1
        bpl :--
        rts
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
        clc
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
        cmp #GAS_ROW + GAS_H            ; (the cloud has its own)
        bcc no_letter
        asl
        asl
        tax
        .repeat 4, s
        lda row
        lsr                             ; odd rows are the upper ones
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
goals:  star 288, 66, 7                 ; (below the cloud, above the last question)
        star 232, 72, 1
        star 262, 88, 13
        star 224, 102, 10
        star 290, 104, 14
        star 258, 112, 3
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
        inc bob                         ; it has found its place
        ldx bob
        stx landed
        lda roar
        bne out
        lda #SFX_TWINKLE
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
; two turns of the star at the eight places inside a character: 48 bytes each, three columns of 16
.segment "PICTURECODE"
.proc make_stars
        lda #0
        sta w                           ; which one
next:   ldx w
        lda star_lo,x
        sta p
        lda star_hi,x
        sta p+1
        ldy #0
line:   tya                             ; byte 2 * Y, and 32 further for the second turn
        asl
        sta n
        lda w
        and #8
        asl
        asl
        ora n
        tax
        lda star_shapes,x
        sta q
        lda star_shapes+1,x
        sta q+1
        lda w
        and #7
        tax
        lda #0
        beq :++
:       lsr q
        ror q+1
        ror
:       dex
        bpl :--
        sty n
        pha
        lda q
        sta (p),y
        tya
        ora #16
        tay
        lda q+1
        sta (p),y
        tya
        adc #16
        tay
        pla
        sta (p),y
        ldy n
        iny
        cpy #16
        bne line
        inc w
        lda w
        cmp #16
        bne next
        rts
.endproc
.segment "RODATA"
star_lo: .repeat 16, i
        .byte <(STARS_AT + i*48)
        .endrepeat
star_hi: .repeat 16, i
        .byte >(STARS_AT + i*48)
        .endrepeat
