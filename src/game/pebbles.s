; ---------------------------------------------------------------------------
; Pebbles: small stones made of characters, so they need no sprites. They move by
; 2 pixels across and 4 pixels up or down; each place has its own picture, which
; also makes them turn. Half of them move in every frame.
; ---------------------------------------------------------------------------
PB_TOP    = 2                   ; rows 1-23, in steps of 4 pixels
PB_BOTTOM = 46
PB_RIGHT  = 155

.segment "CODE"
.proc pebbles_clear
        ldx #NUM_PEBBLES-1
        lda #0
:       sta pb_on,x
        dex
        bpl :-
        lda #1
        sta until_pebble
        rts
.endproc

.proc pebbles_spawn                     ; once per 32nd note
        ldx part
        lda lv_pebbles,x
        beq done
        dec until_pebble
        bne done
        sta until_pebble
        ldx #NUM_PEBBLES-1
:       lda pb_on,x
        beq free
        dex
        bpl :-
done:   rts
free:   inc pb_on,x
:       jsr random
        and #63
        cmp #PB_BOTTOM - PB_TOP
        bcs :-
        adc #PB_TOP
        sta pb_y,x
        jsr random                      ; one in four is fast
        and #3
        cmp #1
        lda #<-1
        bcs :+
        lda #<-2
:       ldy #PB_RIGHT
        ldy part
        cpy #HOLE_PART
        ldy #PB_RIGHT
        bcc :+
        eor #$ff                        ; towards the hole, from the left
        adc #0                          ; carry is set
        ldy #0
:       sta pb_dx,x
        tya
        sta pb_x,x
        jsr random                      ; up, down, or straight on
        and #3
        tay
        lda drift,y
        sta pb_dy,x
        jsr random
        and #15
        adc #6
        sta pb_wait,x
        jsr random
        and #3
        tay
        lda pebble_colours,y
        sta pb_col,x
        jmp place_pebble
drift:  .byte 0, 1, <-1, 1
pebble_colours: .byte 15, 12, 8, 10
.endproc

.macro draw_cell cell, distance         ; only over empty space, stars and other pebbles
        ldy #distance
        lda (p),y
        cmp #CH_PEBBLE_END
        bcs :+
        lda pebble_cells + cell,x
        sta (p),y
:
.endmacro

.proc pebbles_update
        lda $d011                       ; no time left? Then the pebbles stand still for once
        bmi :+
        lda $d012
        cmp #FRAME_LINE
        bcs :+
        cmp #PEBBLE_LINE
        bcc :+
        inc pebble_waits
        rts
:
        lda bm_on
        ora bm_on+1
        ora bm_on+2
        ora bm_on+3
        sta any_beam
        lda pebble_turn
        eor #1
        sta pebble_turn
        clc
        adc #NUM_PEBBLES-2
        tax
next:   lda pb_on,x
        bne :+
skip:   dex
        dex
        bpl next
        rts
:       stx save_x
        lda pb_lo,x
        sta p
        lda pb_hi,x
        sta p+1
        lda pb_x,x
        sta tmp
        clc
        adc pb_dx,x
        cmp #PB_RIGHT+1
        bcc :+
        jmp gone
:        sta pb_x,x
        dec pb_wait,x
        beq turn
        eor tmp                         ; still between the same two characters?
        and #$fc
        beq draw
        bne new_cell
turn:   jsr step_down
new_cell:
        jsr wipe_pebble
        jsr place_pebble
        bcc draw
        jmp off
draw:   lda pb_y,x
        lsr                             ; carry = lower half: four characters, else two
        lda pb_x,x
        and #7
        bcs low
        asl
        asl
        tax
        draw_cell 0, 0
        draw_cell 1, 1
        jmp drawn
low:    ora #8
        asl
        asl
        tax
        draw_cell 0, 0
        draw_cell 1, 1
        draw_cell 2, 40
        draw_cell 3, 41
drawn:  ldx save_x
        jsr pebble_hits
        ldx save_x
        lda pb_on,x
        beq off
        jmp skip
gone:   jsr wipe_pebble
off:    lda #0
        sta pb_on,x
        jmp skip
.endproc

.proc step_down                         ; or up; turns round at the edges. Keeps X
        lda pb_x,x                      ; not a random number, but nobody will notice
        and #7
        adc #5
        sta pb_wait,x
        lda pb_y,x
        clc
        adc pb_dy,x
        cmp #PB_TOP
        bcc turn
        cmp #PB_BOTTOM
        bcs turn
        sta pb_y,x
        rts
turn:   lda #0
        sec
        sbc pb_dy,x
        sta pb_dy,x
        rts
.endproc

; Find the characters of pebble X and colour them; carry set if the hole is there.
.proc place_pebble
        lda pb_y,x
        lsr
        tay
        lda pb_x,x
        lsr
        lsr
        clc
        adc row_lo,y
        sta pb_lo,x
        sta p
        sta r
        lda row_hi,y
        adc #0
        sta pb_hi,x
        sta p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta r+1
        lda row_layer,y
        tay
        lda layer_colour,y
        sta pb_sky,x
        ldy #0
        lda (p),y
        cmp #DYN
        bcs done
        iny
        lda (p),y
        cmp #DYN
        bcs done
        lda pb_y,x
        lsr
        lda pb_col,x
        sta (r),y
        dey
        sta (r),y
        bcc done
        ldy #40
        sta (r),y
        iny
        sta (r),y
        clc
done:   rts
.endproc

.macro wipe_cell distance
        ldy #distance
        lda (p),y
        cmp #CH_PEBBLE
        bcc :+
        cmp #CH_PEBBLE_END
        bcs :+
        lda #0
        sta (p),y
        lda pb_sky,x
        sta (r),y
:
.endmacro
.proc wipe_pebble                       ; at p; keeps X
        lda p
        sta r
        lda p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta r+1
        wipe_cell 0
        wipe_cell 1
        wipe_cell 40
        wipe_cell 41
        rts
.endproc

.proc pebble_hits                       ; X = save_x = pebble
        lda any_beam
        beq no_beam
        ldy #NUM_BEAMS-1
beam:   lda bm_on,y
        beq miss
        lda bm_row,y                    ; heights in steps of 4 pixels
        asl
        sbc pb_y,x                      ; carry is clear: one less
        cmp #<-2                        ; beam 1 above ... 1 below
        bcs :+
        cmp #1
        bcs miss
:       lda pb_x,x
        lsr
        lsr
        cmp bm_tail,y
        bcc miss
        cmp bm_end,y
        bcs miss
        lda #0
        sta pb_on,x
        lda #SCORE_PEBBLE
        sta tmp
        lda #0
        jmp add_score
miss:   dey
        bpl beam
no_beam:
        lda pb_x,x                      ; in the units of the sprites
        clc
        adc #12
        sta tmp
        lda pb_y,x
        asl
        asl
        clc
        adc #50
        sta tmp+1
        ldy players
ship:   dey
        bmi done
        lda ship_mode,y
        bne ship
        lda ship_y,y
        clc
        adc #14
        cmp tmp+1
        bcc ship
        sbc #14
        cmp tmp+1
        bcs ship
        lda ship_xh,y
        adc #22                         ; carry is clear
        cmp tmp
        bcc ship
        sbc #20
        cmp tmp
        bcs ship
        lda #0
        sta pb_on,x
        sty player
        lda safe,y
        bne done
        lda round
        cmp #PEBBLE_HURTS - 1
        bcc :+
        jmp ship_hit
:       lda #<-PEBBLE_PUSH              ; it only pushes
        sta speed_lo,y
        lda pb_dx,x
        asl
        lda #>-PEBBLE_PUSH
        bcs :+
        lda #>PEBBLE_PUSH
:       sta speed_hi,y
        lda #5
        sta sound
done:   rts
.endproc
