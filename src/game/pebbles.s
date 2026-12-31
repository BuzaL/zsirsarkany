; ---------------------------------------------------------------------------
; Pebbles: small stones made of characters, so they need no sprites. Each stays in its
; row and moves by two pixels. There are two kinds, a splinter and a wedge, and they turn, each its own
; way: stone_row draws their characters anew all the time, two rows in a frame.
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
        lda #40
        sta pebble_end
        ldx #NUM_PEBBLES-1
        lda first_slot
        beq :+
        ldx #PEBBLES_TWO-1
:       stx pebble_last
        rts
.endproc

.proc pebbles_spawn                     ; once per 32nd note
        ldx stage                       ; none there
        cpx #VORTEX
        beq done
        ldx part
        lda lv_pebbles,x
        beq away                        ; near the hole: no new ones, and those that are there leave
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
away:   jmp pebbles_leave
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
        lda row_colour,y
        sta pb_sky,x
        jsr random
        and #$1f                        ; half a pixel to one and a half per frame
        adc #$10
        sta tmp
        lda tempo_push                  ; and faster with the song
        lsr
        lsr
        clc
        adc tmp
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
        lda #2
        ror                             ; 1, and bit 7: to the right, towards the hole
        sta pb_on,x
        asl                             ; carry again
        lda #39
        bcc :+
        lda #0
:       sta pb_at,x
        lda #$ff
        adc #0                          ; 0 to the right, $ff to the left
        sta pb_frac,x
        rts
pebble_colours: .byte 15, 12, 8, 10
.endproc

.proc pebbles_move
left_cell:
        jsr wipe_pebble
        dec pb_at,x
        bpl draw
        bmi off
right_cell:
        jsr wipe_pebble
        inc pb_at,x
        lda pb_at,x
        cmp pebble_end
        bcc draw
off:    lda #0
        sta pb_on,x
        beq next                        ; always
hidden: and pb_on,x                     ; the hole (characters from DYN = $80 on) swallows it
        bpl hits
        bmi gone
        .assert DYN = $80, error, "DYN"
start:  ldx pebble_last
next:   lda pb_on,x
        beq skip
        sta u                           ; there is one
        asl                             ; carry: to the right
        lda pb_frac,x
        sta tmp
        bcs right
        sbc pb_v,x                      ; (both ways a 256th of a character more, because of the carry)
        sta pb_frac,x
        bcc left_cell
        bcs moved
right:  adc pb_v,x
        sta pb_frac,x
        bcs right_cell
moved:  eor tmp                         ; still on the same two pixels?
        and #$c0
        beq hits
        jsr pebble_row
draw:   ldy pb_at,x
        lda (p),y                       ; only over empty space, stars and other pebbles
        cmp #CH_PEBBLE_END
        bcs hidden
        stx tmp                         ; every other pebble is of the second kind
        lda pb_frac,x                   ; its place in the character, 0 to 3
        and #$c0
        asl
        rol
        rol
        lsr tmp
        rol
        adc #CH_PEBBLE + 4              ; carry is clear
        sta tmp
        sta (p),y
        lda pb_col,x
        sta (r),y
        cpy #39
        beq hits
        iny
        lda (p),y
        cmp #CH_PEBBLE_END
        bcs hits
        lda tmp                         ; the third and the fourth place reach into the next character: that
        sbc #7                          ; picture lies eight before (carry is clear)
        cmp #CH_PEBBLE
        bcs :+
        lda #0
:       sta (p),y
        lda pb_col,x
        sta (r),y
hits:   txa                             ; every fourth frame is enough for that
        eor frame
        and #3
        bne skip
        jsr pebble_hits
        bcc skip
gone:   jsr drop_pebble
skip:   dex
        bpl next
        lsr u                           ; nobody sees them turn when there are none
        bcc done
        jsr stone_row                   ; two lines of the stones
; One line of the characters of a kind. There are six, sixteen bytes apart, see gfx.js. (7 frames for a turn: a splinter
; by 45 degrees, a wedge by 90: it has nearly three equal corners, so the eye sees that as less and the other way round)
stone_row:                              ; changes A, X, Y, tmp
        dec stone_step+1                ; two kinds of eight lines, four turns
stone_step:
        lda #0                          ; (counts)
        and #63
        cmp #32                         ; the last two turns are the first two upside down, the other way round
        bcc :+
        eor #%110111
:       tax
        lda stones,x
        bmi stone_row                   ; the first and the last line are always empty
        sta tmp
        lda stone_step+1
        and #15
        tay                             ; Y = which line of which kind
        lda #0                          ; the stone comes in from the left, two pixels in each step:
        clc                             ; what reaches into the next character from the third place and from
:       tax                             ; the fourth, then the four places
        tya
        adc #16
        tay
        txa
        lsr tmp
        ror
        lsr tmp
        ror
        .repeat 4, i
        sta CHARSET + i * $800 + CH_PEBBLE * 8 - 16,y
        .endrepeat
        cpy #6 * 16
        bcc :-
done:   rts
stones:                                 ; for each turn a long splinter, then a wedge
        .byte %10000000, %00000000, %00111000, %00111110, %00011111, %00000110, %00000000, %10000000
        .byte %10000000, %00000100, %00001100, %00011110, %00111110, %00001111, %00000011, %10000000
        .byte %10000000, %00011000, %00011100, %00011100, %00001110, %00001110, %00000110, %10000000
        .byte %10000000, %00001000, %00001100, %00011110, %00011111, %00111100, %00110000, %10000000
.endproc
pebbles_update := pebbles_move::start    ; (:= so that test/bench finds it among the labels)

.ifdef TAPE
.segment "EXTRA"
.else
.segment "LATE"
.endif
.proc pebbles_leave                     ; faster and faster, up to a character in each frame: the last ones are gone in about two seconds
        ldx pebble_last
:       lda pb_v,x
        adc #16                         ; (carry set or not does not matter)
        bcs :+
        sta pb_v,x
:       dex
        bpl :--
        rts
.endproc
.proc drop_pebble                       ; pebble X is gone; keeps X, leaves its row in p and r
        jsr wipe_pebble
        lda #0
        sta pb_on,x
        rts
.endproc
.segment "CODE"
.segment "CODE2"                        ; (there is room)
.proc pebble_row                        ; the row of pebble X in p and r
        lda pb_lo,x
        sta p
        sta r
        lda pb_hi,x
        sta p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta r+1
        rts
.endproc
.segment "CODE"
.proc wipe_pebble                       ; keeps X, leaves its row in p and r
        jsr pebble_row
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
        bcc hit
no:     dex
        bpl next
        bmi done
hit:    jsr drop_pebble
        jsr tally_dust
        lda tmp
        pha
        lda tmp+1
        pha
        jsr pebble_score
        pla
        sta tmp+1
        pla
        sta tmp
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

.proc pebble_broken                     ; for pebble_hits: a beam of the second or of the first dragon
second: lda #1
        .byte $2c                       ; skips the next instruction
first:  lda #0
        sta shooter
        jsr tally_dust
        jsr pebble_score
        sec
        rts
.endproc

.proc pebble_hits                       ; carry set: pebble X is gone; keeps X
        lda pb_y,x
        sta tmp
        ldy pb_at,x
        lda bm_on
        ora bm_on+1
        ora bm_on+2
        ora bm_on+3
        beq no_beam
        .repeat ::NUM_BEAMS, i
        lda bm_path + i*40,y
        beq :+
        clc
        adc bm_under + i                ; near enough: every pebble that would bump into the dragon
        sec                             ; behind the beam
        sbc tmp
        cmp bm_wide + i
        .if i / 2
        bcc pebble_broken::second
        .else
        bcc pebble_broken::first
        .endif
:
        .endrepeat
no_beam:
        tya                             ; its x in 2-pixel units (less 2)
        asl
        asl
        adc #12
        sta tmp+1
        ldy players
ship:   dey
        bmi none
        lda ship_mode,y
        bne ship
        lda tmp                         ; 1 to 14 lines below its top
        clc
        sbc ship_y,y
        cmp #14
        bcs ship
        lda tmp+1                       ; 3 to 22 units to the right of its left edge (carry is clear)
        sbc ship_xh,y
        cmp #20
        bcs ship
        sty player
        ldy #0
        jsr tally_met
        ldy player
        lda round
        cmp #PEBBLE_HURTS - 1
        bcc push
        lda m_damage                    ; where rocks do no harm they do not either
        beq :+
        lda #DAMAGE_PEBBLE
:       jsr ship_hit
        sec
        rts
push:   lda pb_on,x                     ; it only pushes
        asl                             ; carry: to the right
        lda #<PEBBLE_PUSH
        .assert <PEBBLE_PUSH = 0, error, "PEBBLE_PUSH"
        sta speed_lo,y
        lda #>PEBBLE_PUSH
        bcs :+
        lda #>(-PEBBLE_PUSH)
:       sta speed_hi,y
        lda #SFX_THUD
        sta sound
        sec
        rts
none:   clc
        rts
.endproc
