; ---------------------------------------------------------------------------
; Pebbles: small stones made of characters, so they need no sprites. Each stays in its
; row and moves by single pixels; every pixel has its own picture, which turns them too.
; ---------------------------------------------------------------------------
.segment "CODE"
.proc pebbles_clear
        ldx #NUM_PEBBLES-1
        lda #0
:       sta pb_on,x
        dex
        bpl :-
        lda #1
        sta until_pebble
        ldx #NUM_PEBBLES-1
        lda first_slot
        beq :+
        ldx #PEBBLES_TWO-1
:       stx pebble_last
        rts
.endproc

.proc pebbles_spawn                     ; once per 32nd note
        ldx part
        lda lv_pebbles,x
        beq done
        dec until_pebble
        bne done
        clc
        adc m_pebbles
        sta until_pebble
        ldx pebble_last
:       lda pb_on,x
        beq free
        dex
        bpl :-
done:   rts
free:   jsr random
        and #31
        cmp #25
        bcs free
        tay
        lda row_lo,y
        sta pb_lo,x
        lda row_hi,y
        sta pb_hi,x
        tya
        asl
        asl
        asl
        adc #50                         ; height in sprite lines
        sta pb_y,x
        lda row_layer,y
        tay
        lda layer_colour,y
        sta pb_sky,x
        jsr random
        and #$1f                        ; half a pixel to one and a half per frame
        adc #$10
        sta pb_v,x
        lda tempo_push                  ; and faster with the song
        lsr
        lsr
        clc
        adc pb_v,x
        sta pb_v,x
        jsr random
        cmp m_fast                      ; a few are much faster
        bcs :+
        lda #$50
        sta pb_v,x
:       jsr random
        and #3
        tay
        lda pebble_colours,y
        sta pb_col,x
        lda fall_way
        lsr
        lda #0
        ror                             ; bit 7: to the right, towards the hole
        ora #1
        sta pb_on,x
        lda #0
        ldy pb_on,x
        bmi :+
        lda #39
:       sta pb_at,x
        lda #0
        ldy pb_on,x
        bmi :+
        lda #$ff
:       sta pb_frac,x
        rts
pebble_colours: .byte 15, 12, 8, 10
.endproc

; Pictures by the fraction of the place, for the stars as well
.proc pebble_tables
        ldx #0
:       txa
        lsr
        lsr
        lsr
        lsr
        lsr
        tay
        lda pebble_left,y
        sta left_pictures,x
        lda pebble_right,y
        sta right_pictures,x
        tya
        eor #7
        clc
        adc #CH_STAR
        sta star_char,x
        inx
        bne :-
        rts
.endproc

.proc pebbles_update
        ldx pebble_last
next:   lda pb_on,x
        beq skip
        bmi right
        lda pb_frac,x
        sta tmp
        sec
        sbc pb_v,x
        sta pb_frac,x
        bcc left_cell
        bcs moved
right:  lda pb_frac,x
        sta tmp
        clc
        adc pb_v,x
        sta pb_frac,x
        bcs right_cell
moved:  eor tmp                         ; still on the same pixel?
        and #$e0
        beq hits
        lda pb_lo,x
        sta p
        lda pb_hi,x
        sta p+1
draw:   ldy pb_at,x
        lda (p),y                       ; only over empty space, stars and other pebbles
        cmp #CH_PEBBLE_END
        bcs hidden
        stx save_x
        lda pb_frac,x
        tax
        lda left_pictures,x
        sta (p),y
        cpy #39
        beq :+
        iny
        lda (p),y
        cmp #CH_PEBBLE_END
        bcs :+
        lda right_pictures,x
        sta (p),y
:       ldx save_x
hits:   txa                             ; every fourth frame is enough for that
        eor frame
        and #3
        bne skip
        jsr pebble_hits
        bcc skip
gone:   jsr wipe_pebble
        lda #0
        sta pb_on,x
skip:   dex
        bmi :+
        jmp next
:       rts
hidden: cmp #DYN                        ; the hole swallows it
        bcc hits
        lda pb_on,x
        bpl hits
        bmi gone

left_cell:
        jsr wipe_pebble
        dec pb_at,x
        bpl colour
        lda #0
        sta pb_on,x
        beq skip
right_cell:
        jsr wipe_pebble
        inc pb_at,x
        lda pb_at,x
        cmp #40
        bcc colour
        lda #0
        sta pb_on,x
        beq skip
colour: lda p
        sta r
        lda p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta r+1
        ldy pb_at,x
        lda (p),y
        cmp #CH_PEBBLE_END              ; do not dye anything else
        bcs :+
        lda pb_col,x
        sta (r),y
:       cpy #39
        beq :+
        iny
        lda (p),y
        cmp #CH_PEBBLE_END
        bcs :+
        lda pb_col,x
        sta (r),y
:       jmp draw
.endproc

.proc wipe_pebble                       ; keeps X, leaves its row in p
        lda pb_lo,x
        sta p
        sta r
        lda pb_hi,x
        sta p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta r+1
        ldy pb_at,x
        jsr cell
        iny
        cpy #40
        bcs done
cell:   lda (p),y
        cmp #CH_PEBBLE
        bcc done
        cmp #CH_PEBBLE_END
        bcs done
        lda #0
        sta (p),y
        lda pb_sky,x
        sta (r),y
done:   rts
.endproc

; A beam reaches a cell with a pebble in it: p = its row (Y may reach into the next one). Keeps X, Y, p, r.
.proc pebble_shot
        stx keep_x+1
        sty keep_y+1
        lda p
        sta keep_p+1
        lda p+1
        sta keep_q+1
        cpy #40
        bcc :+
        tya                             ; the row below
        sbc #40
        tay
        lda p
        clc
        adc #40
        sta p
        bcc :+
        inc p+1
:       sty tmp+3
        ldx pebble_last
next:   lda pb_on,x
        beq no
        lda pb_lo,x
        cmp p
        bne no
        lda pb_hi,x
        cmp p+1
        bne no
        lda tmp+3                       ; it covers this column or this one and the one before
        sec
        sbc pb_at,x
        cmp #2
        bcs no
        jsr wipe_pebble
        lda #0
        sta pb_on,x
        lda tmp
        pha
        lda tmp+1
        pha
        lda #SCORE_PEBBLE
        sta tmp
        lda #0
        jsr add_score
        pla
        sta tmp+1
        pla
        sta tmp
        jmp done
no:     dex
        bpl next
done:
keep_q: lda #0
        sta p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta r+1
keep_p: lda #0
        sta p
        sta r
keep_x: ldx #0
keep_y: ldy #0
        rts
.endproc

.proc pebble_hits                       ; carry set: pebble X is gone; keeps X
        lda pb_y,x
        sta tmp
        lda bm_on
        ora bm_on+1
        ora bm_on+2
        ora bm_on+3
        beq no_beams
        ldy pb_at,x
        .repeat ::NUM_BEAMS, i
        lda bm_path + i*40,y
        beq :+
        clc
        adc bm_under + i                ; near enough: every pebble that would bump into the dragon
        sec                             ; behind the beam
        sbc tmp
        cmp bm_wide + i
        bcc shot
:
        .endrepeat
        jmp no_beam
shot:   lda #SCORE_PEBBLE
        sta tmp
        lda #0
        jsr add_score
        sec
        rts
no_beams:
        ldy pb_at,x
no_beam:
        tya                             ; its x in 2-pixel units
        asl
        asl
        adc #14
        sta tmp+1
        ldy players
ship:   dey
        bmi none
        lda ship_mode,y
        bne ship
        lda ship_y,y
        clc
        adc #14
        cmp tmp
        bcc ship
        sbc #14
        cmp tmp
        bcs ship
        lda ship_xh,y
        adc #22                         ; carry is clear
        cmp tmp+1
        bcc ship
        sbc #20
        cmp tmp+1
        bcs ship
        sty player
        lda round
        cmp #PEBBLE_HURTS - 1
        bcc push
        lda m_damage                    ; where rocks do no harm they do not either
        beq :+
        lda #DAMAGE_PEBBLE
:       jsr ship_hit
        sec
        rts
push:   lda #<PEBBLE_PUSH               ; it only pushes
        sta speed_lo,y
        lda #>PEBBLE_PUSH
        sta speed_hi,y
        lda pb_on,x
        bmi :+
        lda #0
        sbc speed_lo,y                  ; carry is clear, one less does not matter
        sta speed_lo,y
        lda #0
        sbc speed_hi,y
        sta speed_hi,y
:       lda #SFX_THUD
        sta sound
        sec
        rts
none:   clc
        rts
.endproc
