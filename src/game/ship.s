; ---------------------------------------------------------------------------
; The dragons. One player has a flame sprite too; with two players there are only
; enough sprites for two bodies, and the second head sits in the bands' first slot.
; ---------------------------------------------------------------------------
M_FLY    = 0                    ; under control
M_EATEN  = 1                    ; falling into the hole
M_CRASH  = 2
M_HIDDEN = 3
M_DEMO   = 4                    ; hovering on the title screen
HOLE_MIDDLE = 141               ; ship_y at the height of the hole
FLAME_BACK = 10                 ; the flame starts this far behind (2-pixel units)

.segment "CODE"
.proc ships_reset                       ; both dragons to their starting places
        ldx #1
next:   lda #0
        sta ship_xl,x
        sta ship_yl,x
        sta speed_lo,x
        sta speed_lo+2,x
        sta speed_hi,x
        sta speed_hi+2,x
        sta ship_mode,x
        sta ship_time,x
        lda #SHIP_MIN_X
        sta ship_xh,x
        lda #SAFE_FRAMES
        sta safe,x
        ldy set_colour,x
        lda dragon_colours,y
        sta ship_colour,x
        dex
        bpl next
        lda #130                        ; alone in the middle, or one above the other
        ldy set_players
        beq :+
        lda #160
        sta ship_y+1
        lda #96
:       sta ship_y
        sty first_slot
        iny
        sty players
        sty flying
        dey
        bne :+
        lda #M_HIDDEN                   ; nobody there
        sta ship_mode+1
:       lda #$fe                        ; the flame is the only sprite with fine pixels
        ora first_slot
        sta $d01c
        rts
.endproc

; v += (wanted - v) / 4, both 16 bits signed.  tmp = wanted, X = 0-1: x speeds, 2-3: y speeds
.proc chase
        sec
        lda tmp
        sbc speed_lo,x
        sta tmp+2
        lda tmp+1
        sbc speed_hi,x
        cmp #$80
        ror
        ror tmp+2
        cmp #$80
        ror
        ror tmp+2
        sta tmp+3
        ora tmp+2
        bne :+
        lda tmp                         ; close enough
        sta speed_lo,x
        lda tmp+1
        sta speed_hi,x
        rts
:       clc
        lda speed_lo,x
        adc tmp+2
        sta speed_lo,x
        lda speed_hi,x
        adc tmp+3
        sta speed_hi,x
        rts
.endproc

.macro wanted speed, minus, plus        ; from two joystick bits of player X
        lda #0
        sta tmp
        sta tmp+1
        lda input,x
        and #plus
        beq :+
        lda #<(speed)
        sta tmp
        lda #>(speed)
        sta tmp+1
:       lda input,x
        and #minus
        beq :+
        lda #<(-(speed))
        sta tmp
        lda #>(-(speed))
        sta tmp+1
:
.endmacro

.proc ships_update
        lda #0
        ldx #3
:       sta so_y,x
        sta so_msb,x
        dex
        bpl :-
        inc flap                        ; wing beat
        lda flap
        cmp #FLAP_FRAMES
        bcc :+
        lda #0
        sta flap
        inc flap_step
:       ldx players
next:   dex
        bmi done
        stx player
        jsr one_ship
        ldx player
        bpl next
done:   ldx #3                          ; ninth bits of the x places
        lda #0
        sta ship_msb
:       lda so_msb,x
        lsr
        rol ship_msb
        dex
        bpl :-
        lda ship_msb
        and #7
        sta ship_msb
        rts
.endproc

.proc one_ship                          ; X = player
        inc ship_time,x
        lda safe,x
        beq :+
        dec safe,x
:       lda ship_mode,x
        beq flying_one
        cmp #M_EATEN
        bne :+
        jsr fall_in
:       jmp ship_draw
flying_one:
        wanted SHIP_SPEED_X, 4, 8
        jsr chase
        wanted SHIP_SPEED_Y, 1, 2
        inx
        inx
        jsr chase
        ldx player
        clc
        lda ship_xl,x
        adc speed_lo,x
        sta ship_xl,x
        lda ship_xh,x
        adc speed_hi,x
        sta ship_xh,x
        jsr pull
        lda ship_xh,x
        cmp #SHIP_MIN_X
        bcs :+
        lda #SHIP_MIN_X
:       cmp #SHIP_MAX_X
        bcc :+
        lda #SHIP_MAX_X
:       sta ship_xh,x
        clc
        lda ship_yl,x
        adc speed_lo+2,x
        sta ship_yl,x
        lda ship_y,x
        adc speed_hi+2,x
        cmp #SHIP_MIN_Y
        bcs :+
        lda #SHIP_MIN_Y
:       cmp #SHIP_MAX_Y
        bcc :+
        lda #SHIP_MAX_Y
:       sta ship_y,x
        lda input,x
        and #16
        beq :+
        lda beam_pause,x
        bne :+
        txa
        tay
        jsr fire_beam
        ldx player
:       jsr check_hole
        jmp ship_draw
.endproc

.proc pull                              ; the hole's pull, one table entry per bar; keeps X
        lda bar
        sec
        sbc #HOLE_BAR
        bcc no
        cmp #SWALLOW_BAR - HOLE_BAR
        bcs no
        tay
        lda hole_pull,y
        clc
        adc ship_xl,x
        sta ship_xl,x
        bcc no
        inc ship_xh,x
no:     rts
.endproc

.proc fall_in                           ; an eighth of the way home every frame; keeps X
        lda hole_x
        sec
        sbc #12
        sbc ship_xh,x
        jsr eighth
        adc ship_xh,x
        sta ship_xh,x
        lda #HOLE_MIDDLE
        sec
        sbc ship_y,x
        jsr eighth
        adc ship_y,x
        sta ship_y,x
        rts
eighth: beq :++                         ; signed A / 8, but at least one step
        bmi :+
        lsr
        lsr
        lsr
        clc
        bne :++
        lda #1
        rts
:       sec
        ror
        sec
        ror
        sec
        ror
:       clc
        rts
.endproc

; --- sprites ------------------------------------------------------------------------
; X = player, Y = sprite (0-3), A = distance from the dragon's x in 2-pixel units
.proc place_sprite
        sta tmp
        lda ship_xl,x
        asl                             ; carry = the odd pixel
        lda ship_xh,x
        php
        clc
        adc tmp
        plp
        rol
        sta so_x,y
        lda #0
        rol
        sta so_msb,y
        rts
.endproc

.proc ship_draw                         ; X = player
        lda ship_mode,x
        cmp #M_HIDDEN
        bne :+
        rts
:       cmp #M_EATEN
        bne :+
        jmp eaten
:       cmp #M_CRASH
        bne :+
        jmp crash
:       jsr first_sprite
        lda ship_colour,x
        sta so_col,y
        sta so_col+1,y
        txa                             ; the two do not flap in step
        asl
        adc flap_step
        and #3
        tax
        lda wing,x
        sta so_ptr,y
        ldx player
        lda beam_pause,x
        cmp #BEAM_PAUSE - 9
        lda #SPR_SHIP_HEAD
        adc #0                          ; + 1: open mouth
        sta so_ptr+1,y
        lda safe,x                      ; blink after a hit
        and #4
        bne done
        lda ship_mode,x
        beq :+
        lda frame                       ; title screen: float
        lsr
        lsr
        lsr
        and #31
        tax
        lda wobble+32,x
        ldx player
:       clc
        adc ship_y,x
        sta so_y,y
        sta so_y+1,y
        lda #0
        jsr place_sprite
        iny
        lda #12
        jsr place_sprite
        lda first_slot
        bne done
        lda so_y,y                      ; the flame
        sta so_y
        lda frame
        lsr
        and #3
        tay
        clc
        adc #SPR_FLAME
        sta so_ptr
        lda flame_colour,y
        sta so_col
        ldy #0
        lda #<-FLAME_BACK
        jmp place_sprite
done:   rts
wing:   .byte SPR_SHIP_TAIL, SPR_SHIP_TAIL+1, SPR_SHIP_TAIL+2, SPR_SHIP_TAIL+1
flame_colour: .byte 7, 8, 10, 7
.endproc

.proc first_sprite                      ; Y = tail sprite of player X
        ldy #1                          ; alone: 1, together: 0 and 2
        lda first_slot
        beq :+
        txa
        asl
        tay
:       rts
.endproc

.proc crash                             ; both halves blow up
        lda ship_time,x
        lsr
        lsr
        lsr
        cmp #EXPLOSION_FRAMES
        bcc :+
        lda #M_HIDDEN
        sta ship_mode,x
        rts
:       jsr first_sprite
        pha
        lda ship_time,x
        lsr
        lsr
        lsr
        clc
        adc #SPR_EXPLOSION
        sta so_ptr,y
        sta so_ptr+1,y
        pla
        lda #7
        sta so_col,y
        lda ship_colour,x
        sta so_col+1,y
        lda ship_y,x
        sta so_y,y
        sta so_y+1,y
        lda #0
        jsr place_sprite
        iny
        lda #12
        jmp place_sprite
.endproc

.proc eaten                             ; one sprite, spinning and shrinking
        lda ship_time,x
        cmp #64
        bcc :+
        lda #M_HIDDEN
        sta ship_mode,x
        rts
:       jsr first_sprite
        lda ship_colour,x
        sta so_col,y
        lda ship_time,x
        lsr                             ; 64 frames, 12 pictures
        lsr
        cmp #12
        bcc :+
        lda #11
:       clc
        adc #SPR_SWALLOW
        sta so_ptr,y
        lda ship_time,x
        tax
        lda orbit_x,x
        cmp #$80
        ror
        clc
        adc #6
        pha
        lda orbit_y,x
        ldx player
        clc
        adc ship_y,x
        sta so_y,y
        pla
        jmp place_sprite
.endproc

; --- events -------------------------------------------------------------------------
.proc ship_hit                          ; player = who; keeps X
        ldy player
        lda #SAFE_FRAMES
        sta safe,y
        lda #4
        sta sound
        lda #2
        sta border
        lda grease,y
        sec
        sbc #1
        sta grease,y
        php
        jsr draw_grease
        plp
        bpl :+
        ldy player
        inc crash_count
        lda #M_CRASH
        jmp ship_end
:       rts
.endproc

.proc take_grease                       ; X = slot, player = who; keeps X
        ldy r_kind,x
        jsr add_kind_score
        lda #K_FREE
        sta r_kind,x
        lda #5
        sta sound
        ldy player
        lda grease,y
        cmp #MAX_GREASE
        bcs :+
        adc #1
        sta grease,y
:       lda players
        cmp #2
        bne show
        tya                             ; grease brings the other dragon back
        eor #1
        tay
        lda ship_mode,y
        cmp #M_HIDDEN
        bne show
        lda #M_FLY
        sta ship_mode,y
        sta grease,y
        sta speed_lo,y
        sta speed_hi,y
        inc flying
        lda #SHIP_MIN_X
        sta ship_xh,y
        lda #SAFE_FRAMES
        sta safe,y
show:   jmp draw_grease
.endproc

.proc check_hole                        ; X = player: too close, or the last bar: swallowed
        lda hole_shown
        bmi no
        lda bar
        cmp #SWALLOW_BAR
        bcs eat
        ldy hole_shown
        lda ship_xh,x
        clc
        adc #24                         ; the nose
        adc hole_reach,y
        cmp hole_x
        bcc no
        lda ship_y,x                    ; only near its height
        sec
        sbc #HOLE_MIDDLE - 26
        cmp #52
        bcc eat
no:     rts
eat:    inc eaten_count
        txa
        tay
        lda #M_EATEN
.endproc                                ; falls through
.proc ship_end                          ; A = new mode of dragon Y; keeps X
        sta ship_mode,y
        lda #0
        sta ship_time,y
        dec flying
        bne :+                          ; the other one flies on
        lda bar
        cmp #SWALLOW_BAR
        beq :+
        txa
        pha
        lda #SWALLOW_BAR                ; the song jumps to the falling bar
        sei
        jsr music_init
        cli
        pla
        tax
:       rts
.endproc
hole_reach: .byte 2, 4, 7, 9            ; black radius of the four sizes, 2-pixel units
