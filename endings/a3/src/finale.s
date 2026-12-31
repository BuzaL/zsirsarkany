; ---------------------------------------------------------------------------
; The story of the big picture: he holds it back with full, trembling cheeks, and then it comes: one belch, with a cloud that has the
; word in it, and out of it all the stars, which stay in the sky. Then it asks "VÉGE?". (part of picture.s)
; Everything loud falls on a bar of the tune (88 frames); it fades when it begins its sixth.
; ---------------------------------------------------------------------------
S_FACE   = 0                    ; what a step of the story does: a number and an argument, then how long to wait
S_SFX    = 2
S_SHAKE  = 4                    ; for so many frames; + $80: he only trembles
S_STARS  = 6                    ; all of them fly out
S_GAS    = 8                    ; a new colour goes through the cloud
S_LETTER = 10
S_BEAT   = 12                   ; wait for the next bar (31), half (15), quarter of it (7)
S_ROAR   = 14                   ; so long his mouth goes on opening and closing
S_TUNE   = 16                   ; $ff: it fades
S_OVER   = 18
WORD_ROW = 17                   ; where the last question stands
LONGEST_END = 6                 ; letters of the last question: columns 28-39
BAR      = 31
HALF     = 15
QUARTER  = 7
TREMBLE  = $80
.macro do what, arg, frames
        .byte what, arg, frames
.endmacro
; just waiting
.macro rest frames
        .byte S_SHAKE, 0, frames
.endmacro
.segment "RODATA"
.macro blink
        do S_FACE, BLINK, 7
        do S_FACE, CALM, 7
.endmacro
tale:   do S_SFX, SFX_RUMBLE, 28
        do S_FACE, FULL, 0
        do S_SHAKE, TREMBLE + 100, 40
        do S_BEAT, BAR, 0
        do S_FACE, BELCH, 0
        do S_SHAKE, 118, 7
        do S_SFX, SFX_BELCH, 0
        do S_GAS, $d0, 4
        do S_STARS, 0, 34
        do S_ROAR, 76, 0                ; and it goes on for a while
        do S_GAS, $70, 9
        do S_GAS, $10, 9
        do S_GAS, $d0, 9
        do S_GAS, $70, 9
        do S_GAS, $10, 9
        do S_GAS, $d0, 9
        do S_FACE, CALM, 0              ; (over the full cheeks, but without a rest there)
        do S_GAS, $50, 7
        do S_GAS, $b0, 7
        do S_GAS, $00, 4
        do S_SFX, SFX_TWINKLE, 6
        blink
        do S_BEAT, HALF, 0
        .repeat LONGEST_END
        do S_LETTER, 0, 7
        .endrepeat
        blink
        blink
        do S_BEAT, BAR, 0
        do S_TUNE, $ff, 14
        blink
        rest 20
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
jumps:  .addr do_face, sfx, do_shake, do_stars, do_gas, do_letter, do_beat, do_roar, do_tune, do_over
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
do_tune: sei
        jsr tune
        cli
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
        ldy #WORD_ROW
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
big_shape:                              ; 32 bytes from q at w, row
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
        cmp #WORD_ROW                   ; (the cloud and the stars have their own)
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
star_colour: .res 1
.segment "RODATA"
word_colours: .byte $10, $10, $70, $70, $70, $a0, $80, $80

; ---- the stars -----------------------------------------------------------------------
; All of them leave his mouth at once (their curves: tools/assets.js). Two of them take a step in every picture (the last one: one of them); when each has done
; STAR_STEPS of them they are there, twice as big, and from time to time one twinkles.
.segment "PICTURECODE"
do_stars: ldx #BIG_STARS - 1
:       lda #START_X
        sta star_x,x
        lda #START_Y
        sta star_y,x
        lda star_vy0_lo,x
        sta star_vyf,x
        lda star_vy0_hi,x
        sta star_vy,x
        dex
        bpl :-
        lda #STAR_STEPS
        sta star_steps
        rts

.proc fly
        lda star_steps
        beq there
        ldx star_next
        jsr step_on
        inx
        lda star_steps                  ; (to arrive is more work: one at a time)
        cmp #1
        beq :+
        jsr step_on
        inx
:
        cpx #BIG_STARS
        bcc :+
        dec star_steps
        bne :++
        inc star_there
:       .byte $2c                       ; (skips the next instruction)
:       ldx #0
        stx star_next
none:   rts
there:  lda star_there                  ; every four pictures it is another one's turn to be white, or nobody's
        beq none
        lda time
        and #3
        bne none
        ldx star_next
        cpx #BIG_STARS
        bcs :+
        lda star_ink,x
        jsr colour_star
:       inx
        cpx #BIG_STARS + 6
        bcc :+
        ldx #0
:       stx star_next
        cpx #BIG_STARS
        bcs none
        lda #$10
        jmp colour_star
step_on: lda star_steps                 ; star X
        cmp #STAR_STEPS
        beq :+
        jsr flip_star                   ; from where it was
:       clc
        lda star_xf,x
        adc star_vx_lo,x
        sta star_xf,x
        lda star_x,x
        adc star_vx_hi,x
        sta star_x,x
        clc
        lda star_vyf,x
        adc #<FALL
        sta star_vyf,x
        bcc :+
        inc star_vy,x
:       clc
        lda star_yf,x
        adc star_vyf,x
        sta star_yf,x
        lda star_y,x
        adc star_vy,x
        sta star_y,x
        lda star_steps
        cmp #1
        bne flip_star                   ; to where it is
        stx bob                         ; it has arrived
        lda star_col,x
        sta w
        lda star_row,x
        sta row
        lda #<star_big
        sta q
        lda #>star_big
        sta q+1
        jsr big_letter::big_shape
        ldx bob
        lda star_ink,x
        jmp colour_star
flip_star:                              ; star X: flip its dots, 8 x 8; keeps X
        stx bob
        lda star_x,x
        and #7
        asl
        asl
        asl
        asl
        sta n
        lda star_x,x                    ; every eight dots it is the other way up
        and #8
        beq :+
        lda #$80
:       ora n
        sta n
        lda star_x,x
        lsr
        lsr
        lsr
        clc
        adc #8                          ; (64 dots)
        sta w
        lda star_y,x
        lsr
        lsr
        lsr
        tay
        lda star_y,x
        and #7
        pha
        tya
        tax
        jsr cell_address
        pla
        tay                             ; line in its row of characters
        lda p
        clc
        adc #8
        sta p1
        lda p+1
        adc #0
        sta p1+1
        ldx n
        lda #8
        sta n
line:   lda STARS_AT,x
        eor (p),y
        sta (p),y
        lda STARS_AT+8,x
        eor (p1),y
        sta (p1),y
        inx
        dec n
        beq done
        iny
        cpy #8
        bne line
        clc                             ; the next row lies 320 bytes further
        lda p
        adc #<320
        sta p
        lda p+1
        adc #>320
        sta p+1
        clc
        lda p1
        adc #<320
        sta p1
        lda p1+1
        adc #>320
        sta p1+1
        ldy #0
        beq line
done:   ldx bob
out:    rts
.endproc
.proc colour_star                       ; star X gets colour A: 2 x 2 characters; keeps X
        sta star_colour
        stx bob
        lda star_row,x
        sta row
        jsr half
        inc row
half:   ldx bob
        lda star_col,x
        ldy row
        clc
        adc row40_lo,y
        pha                             ; place in the page
        lda row40_hi,y
        adc #0
        sta q
        tya
        asl
        asl
        tay
        .repeat 4, s
        clc
        lda fli_matrix + s,y
        adc q
        sta put + 3*s + 2
        .endrepeat
        pla
        tax
        lda star_colour
        jsr put
        inx
        jsr put
        ldx bob
        rts
put:    .repeat 4
        sta $ff00,x
        .endrepeat
        rts
.endproc

; the small star, both ways up, at the eight places inside a character: 16 bytes each, two columns
.proc make_stars
        ldx #0
next:   txa                             ; row: from the way up (bit 7) and the line
        and #7
        sta n
        txa
        bpl :+
        lda n
        ora #8
        sta n
:       ldy n
        lda star_small,y
        sta q
        lda #0
        sta q+1
        txa
        lsr
        lsr
        lsr
        lsr
        and #7
        tay
        beq :++
:       lsr q
        ror q+1
        dey
        bne :-
:       lda q
        sta STARS_AT,x
        lda q+1
        sta STARS_AT+8,x
        inx
        txa
        and #8
        beq next
        txa                             ; over the second column
        clc
        adc #8
        tax
        bne next
        rts
.endproc
