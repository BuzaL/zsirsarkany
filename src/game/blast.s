; ---------------------------------------------------------------------------
; The vacuum bomb: a ring of sparks shrinks, then grows until it is half a screen wide, and
; every rock in it breaks. The fireworks after a victory are the same rings, only smaller.
; The ring is made of characters over the still picture, which comes back behind it.
; ---------------------------------------------------------------------------
BLAST_MAX   = 10                ; radius in characters: 20 of them = 160 pixels across
BLAST_TURNS = 4                 ; frames for one step: every fourth row at a time (this is what trembles)
BLAST_SUCK  = 3                 ; steps of the shrinking ring before it

.segment "BSS"
bombs:        .res 2            ; how many each dragon carries
blast_step:   .res 1            ; 0 = none
blast_turn:   .res 1            ; which rows this frame
blast_size:   .res 1            ; radius at the end
blast_top:    .res 1            ; the lines a weapon's ring reaches: first ...
blast_lines:  .res 1            ; ... and how many
blast_column: .res 1
blast_row:    .res 1
blast_breaks: .res 1            ; 0 = only fireworks, 1 = the bomb, 2 = a weapon
blast_side:   .res 1            ; 0 = all around, 1 = a cone to the right, 2 = to the left
blast_turns:  .res 1            ; frames for one step
blast_from:   .res 1            ; rows it can touch at all
blast_to:     .res 1
blast_reach:  .res 1            ; rows from the middle that this step touches
blast_colour: .res 1            ; of the glow behind the white front
part_circle:  .res 4            ; the parts drawn in this step: where their circles are, $ff = none
part_char:    .res 4
part_ink:     .res 4
part_flip:    .res 4
.segment "ZEROPAGE": zeropage
ring_at:      .res 1            ; radius of the front
ring_dy:      .res 1            ; row, counted from the middle
ring_to:      .res 1            ; the columns of one piece, counted from the middle
ring_from:    .res 1
ring_char:    .res 1            ; 0 = the still picture comes back
ring_ink:     .res 1
ring_flip:    .res 1            ; exclusive or: the other picture of the same kind
ring_last:    .res 1
step:         .res 1            ; every how manieth rock
ring_base:    .res 1            ; where the circle is that breaks things
.segment "RODATA"
; half the width of a filled circle: radius -1 to BLAST_MAX, each for 0 to BLAST_MAX rows from
; the middle; $ff = not that high. (Integer roots, so that the assembler can do it.)
circle:
.repeat BLAST_MAX + 2, ra
.repeat BLAST_MAX + 1, dy
half_width .set $ff
.if ra > 0
.repeat BLAST_MAX + 1, cc
.if cc*cc + dy*dy <= (ra-1)*(ra-1) + (ra-1)*9/10
half_width .set cc
.endif
.endrepeat
.endif
        .byte half_width
.endrepeat
.endrepeat
circle_at:                              ; where a radius begins in it
.repeat BLAST_MAX + 1, ra
        .byte (ra + 1) * (BLAST_MAX + 1)
.endrepeat
; dense, thin, embers, nothing: one of the two pictures and what makes the other one of it
spark_chars:  .byte CH_SPARKS, CH_SPARKS + 2, CH_SPARKS + 4, 0
spark_flips:  .byte CH_SPARKS ^ (CH_SPARKS + 1), (CH_SPARKS + 2) ^ (CH_SPARKS + 3), (CH_SPARKS + 4) ^ (CH_SPARKS + 5), 0

; the cone of 45 degrees: where it begins in a row, counted from the middle; and for hits, a little wider
cone_from:    .byte 0, 2, 5, 7, 10, 12, 15, 17, 20, 22, 25
cone_hits:    .byte 0, 0, 2, 4, 7, 9, 12, 14, 17, 19, 22

.segment "CODE2"
.proc vacuum                            ; carry set: a bomb is going off; keeps X, Y
        lda blast_step
        cmp #1
        bcc :+
        lda blast_breaks                ; 1 = the bomb
        lsr
:       rts
.endproc

.proc bomb_fire                         ; X = player: a bomb goes off, if there is one; keeps X
        lda bombs,x
        beq nothing
        lda blast_step
        beq :+
        jsr vacuum                      ; not two at once
        bcs nothing
        lda #1                          ; the ring of a weapon is over in a moment
        sta bomb_wait,x
        rts
nothing:
        lda #0
        sta bomb_wait,x
        rts
:       sta bomb_wait,x
        sta blast_side
        lda #BLAST_TURNS
        sta blast_turns
        lda #0
        sta blast_from
        lda #25
        sta blast_to
        dec bombs,x
        jsr draw_bombs
        lda ship_xh,x                   ; the dragon's middle
        lsr
        lsr
        sta blast_column
        lda ship_y,x
        sec
        sbc #40
        lsr
        lsr
        lsr
        sta blast_row
        lda #1
        sta blast_breaks
        lda #3
        sta blast_colour
        lda #BLAST_MAX
        sta blast_size
        lda #BOOM_VACUUM
        ora booms
        sta booms
        lda #1
        sta blast_step
        lda #0
        sta blast_turn
no:     rts
.endproc

.proc background_waits                  ; carry set: the bomb needs the time, stars and pebbles go slowly
        jsr vacuum
        bcc :+
        lda blast_turn
        eor #2                          ; only 2 has time
        cmp #1
:       rts
.endproc

.proc blast_update                      ; every frame
        lda blast_step
        bne :+
        rts
:       lda blast_turn
        bne :+
        jsr blast_plan
:       lda blast_breaks                ; what is inside breaks, a part in every turn
        beq :+
        jsr blast_rocks
:       ldx blast_turn
        txa
        clc
        adc blast_from
        tax
row:    stx save_x
        txa
        sec
        sbc blast_row
        bcs :+
        eor #$ff
        adc #1
:       cmp blast_reach
        bcs next_row
        sta ring_dy
        jsr set_row
        jsr other_pointers
        ldx #3
part_:  ldy part_circle,x
        bmi next_part
        tya
        clc
        adc ring_dy
        tay
        lda circle,y
        bmi next_part                   ; it does not reach this row
        sta ring_to
        lda circle - BLAST_MAX - 1,y    ; from the edge of the next smaller one ($ff: the middle)
        clc
        adc #1
        sta ring_from
        lda blast_side
        beq :+
        ldy ring_dy                     ; only a cone of it
        lda cone_from,y
        cmp ring_from
        bcc :+
        sta ring_from
        lda ring_to
        cmp ring_from
        bcc next_part
:       lda part_flip,x
        sta ring_flip
        lda part_char,x
        sta ring_char
        lda part_ink,x
        sta ring_ink
        jsr ring_piece
next_part:
        dex
        bpl part_
next_row:
        lda save_x
        clc
        adc blast_turns
        tax
        cpx blast_to
        bcc row
        ldx blast_turn
        inx
        cpx blast_turns
        bcc :+
        ldx #0
        inc blast_step
:       stx blast_turn
        rts
.endproc

.proc ring_piece                        ; the columns ring_from to ring_to on both sides; keeps X
        lda blast_side
        cmp #2
        beq left
        lda blast_column                ; right
        clc
        adc ring_to
        cmp #40
        bcc :+
        lda #39
:       sta ring_last
        lda blast_column
        clc
        adc ring_from
        cmp #40
        bcs left
        jsr run
left:   lda blast_side
        cmp #1
        beq done
        lda blast_column
        sec
        sbc ring_from
        bcc done
        sta ring_last
        lda blast_column
        sec
        sbc ring_to
        bcs run
        lda #0
run:    tay                             ; columns A to ring_last
        lda ring_char
        beq still
:       sta (p),y
        eor ring_flip                   ; the two pictures in turns
        sta ring_char
        lda ring_ink
        sta (r),y
        lda ring_char
        cpy ring_last
        iny                             ; keeps the carry
        bcc :-
done:   rts
still:  lda (bk),y
        sta (p),y
        lda (bc),y
        sta (r),y
        cpy ring_last
        iny
        bcc still
        rts
.endproc

.proc blast_plan                        ; a new step: what is to be drawn?
        lda #BLAST_MAX + 1
        sta blast_reach
        lda #$ff
        ldx #3
:       sta part_circle,x
        dex
        bpl :-
        lda blast_step
        cmp #BLAST_SUCK + 1
        bcs grow
        lda #BLAST_SUCK                 ; --- the ring gets smaller: 5, 3, 1 ---
        sec
        sbc blast_step
        sec
        rol                             ; * 2 + 1
        sta ring_at
        tay
        lda circle_at,y
        sta part_circle
        lda circle_at + 2,y             ; and the last one goes
        sta part_circle+1
        lda spark_chars+1
        sta part_char
        lda spark_flips+1
        sta part_flip
        lda blast_colour
        sta part_ink
        lda #0
        sta part_char+1
        sta part_flip+1
        lda #$ff                        ; nothing breaks yet
        sta ring_base
        rts
grow:   sbc #BLAST_SUCK + 1             ; --- and bigger: front, glow, embers, nothing ---
        sta ring_at
        ldx #0
next:   lda ring_at
        stx tmp
        sec
        sbc tmp
        bcc done
        cmp blast_size
        beq :+
        bcs beyond
:       tay
        lda circle_at,y
        sta part_circle,x
beyond: lda spark_chars,x
        sta part_char,x
        lda spark_flips,x
        sta part_flip,x
        inx
        cpx #4
        bcc next
        lda ring_at                     ; the last embers go in this step
        sbc #3
        cmp blast_size
        bne done
        lda #$ff
        sta blast_step
done:   lda blast_side                  ; a wide ring has much to draw: the glow stays until it goes;
        bne :+                          ; the cone comes often
        lda ring_at
        cmp #BLAST_MAX - 3
        bcc :++
:
        lda #$ff
        sta part_circle+2
:       lda #1
        sta part_ink
        lda blast_colour
        sta part_ink+1
        tax
        lda dark,x
        sta part_ink+2
        ldy ring_at
        cpy blast_size
        bcc :+
        ldy blast_size
:       lda circle_at,y
        sta ring_base
        iny
        sty blast_reach
        lda blast_row                   ; the lines it reaches, to pass over the rest quickly: only
        sec                             ; weapons use this, the bomb is too large for it
        sbc blast_reach
        asl
        asl
        asl
        clc
        adc #57                         ; the line above the first one that a pebble can have
        sta blast_top
        tya
        asl
        asl
        asl
        asl
        sta blast_lines
        rts
.endproc

.proc blast_rocks                       ; everything within the ring breaks
        lda ring_base
        bpl :+
        rts
:       lda blast_breaks
        lsr
        bcs bomb
        lda blast_turn                  ; a weapon: a quarter of the rocks in every frame, and the pebbles
        beq :+
        jsr pebbles
:       lda #4
        sta step
        lda frame
        and #3
        clc                             ; (a pebble outside the ring has set it)
        adc #ROCKS-4
        tax
        bne each                        ; always
bomb:   lda #2
        sta step
        lda blast_turn
        cmp #2
        beq pebbles
        bcs done
        eor #ROCKS-1                    ; half of the rocks, then the other half
        tax
each:   ldy r_kind,x
        lda k_flags,y
        asl                             ; F_SHOT
        bpl next
        lda blast_breaks
        lsr
        bcs :+
        lda r_cy,x                      ; far above or below a weapon's ring
        adc #9                          ; (its lines are counted from 40, not from 50); carry is clear
        sec
        sbc blast_top
        cmp blast_lines
        bcs next
:       lda r_cy,x                      ; the row and column of its middle
        sec
        sbc #40
        bcs :+
        lda #0
:       lsr
        lsr
        lsr
        tay
        lda r_xh,x
        sec
        sbc #6
        bcs :+
        lda #0
:       lsr
        lsr
        jsr within
        bcs next
        txa
        pha
        jsr break_rock
        pla
        tax
next:   txa
        sec
        sbc step
        tax
        bpl each
        lda blast_breaks
        lsr
        bcc done
        lda booms                       ; no noise of their own: the bomb is louder than all of them
        and #BOOM_VACUUM
        sta booms
done:   rts
pebbles:
        ldx pebble_last                 ; pebbles are blown away
pebble: lda pb_on,x
        beq :+
        lda blast_breaks
        lsr
        bcs near
        lda pb_y,x                      ; far above or below a weapon's ring
        sec
        sbc blast_top
        cmp blast_lines
        bcs :+
near:   lda pb_y,x
        sec
        sbc #50
        lsr
        lsr
        lsr
        tay
        lda pb_at,x
        jsr within
        bcs :+
        jsr wipe_pebble
        lda #0
        sta pb_on,x
        lda #SCORE_PEBBLE
        sta tmp
        lda #0
        jsr add_score
:       dex
        bpl pebble
        rts
within: sta tmp                         ; column A, row Y: carry clear = inside; keeps X
        tya                             ; the row first: that settles most of them
        sec
        sbc blast_row
        bcs :+
        eor #$ff
        adc #1
:       cmp blast_reach
        bcs no
        sta tmp+1
        ldy #2                          ; the side on which it must not be
        lda tmp
        sec
        sbc blast_column
        bcs :+
        eor #$ff
        adc #1
        dey
:       sta tmp
        cpy blast_side
        bne :+
        cmp #2                          ; at the mouth itself is still in front of it
        bcs outside
        lda #0
        sta tmp
:       ldy tmp+1
        lda blast_side
        beq :+
        lda tmp
        cmp cone_hits,y
        bcc outside
        lda tmp
        beq :+
        dec tmp                         ; a rock is wider than its middle: the front touches it a column earlier
:       tya
        clc
        adc ring_base
        tay
        lda circle,y
        bmi outside
        cmp tmp
        bcc outside
        clc
no:     rts
outside: sec
        rts
break_rock:
        lda blast_breaks
        lsr
        bcs :+
        ldy r_kind,x                    ; a weapon's ring hits like a shot
        cpy #K_BIG
        bcs one_shot
        jsr unlink
one_shot:
        lda #W_CONE
        sta shot_weapon
        jmp rock_shot
:       ldy r_kind,x
        cpy #K_BIG
        bcs big
        jsr unlink
        ldy r_kind,x
        jsr add_kind_score
        jsr maybe_item
        bcc :+
        jmp explode
:       rts
big:    lda slot_pair,x
        tax
        jmp big_break
.endproc

; --- fireworks ------------------------------------------------------------------------
.proc fireworks                         ; in every frame of the victory: one ring after the other
        lda blast_step
        bne done
        jsr random
        and #31
        adc #4
        sta blast_column
        jsr random
        and #15
        adc #3
        sta blast_row
        jsr random
        and #3
        tay
        lda firework_inks,y
        sta blast_colour
        tya
        adc #3
        sta blast_size
        lda #0
        sta blast_breaks
        sta blast_turn
        sta blast_side
        lda #BLAST_TURNS
        sta blast_turns
        lda #0
        sta blast_from
        lda #25
        sta blast_to
        lda #BLAST_SUCK + 1             ; it only grows
        sta blast_step
        lda #1
        jsr boom
done:   rts
firework_inks: .byte 7, 10, 13, 3
.endproc
