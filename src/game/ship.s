; ---------------------------------------------------------------------------
; The dragon
; ---------------------------------------------------------------------------
M_FLY    = 0                    ; under control
M_EATEN  = 1                    ; falling into the hole
M_CRASH  = 2
M_HIDDEN = 3
M_DEMO   = 4                    ; hovering on the title screen
HOLE_MIDDLE = 141              ; ship_y at the height of the hole
FLAME_BACK = 10                 ; the flame starts this far behind (2-pixel units)

.segment "CODE"
.proc ship_reset
        lda #0
        sta ship_xl
        sta ship_vx
        sta ship_vx+1
        sta ship_vy
        sta ship_vy+1
        sta ship_yl
        sta ship_mode
        sta ship_time
        lda #SHIP_MIN_X
        sta ship_xh
        lda #130
        sta ship_y
        lda #SAFE_FRAMES
        sta safe
        lda #0
        sta flap
        sta flap_step
        rts
.endproc

; v += (wanted - v) / 4, both 16 bits signed.  tmp = wanted, X = ship_vx or ship_vy
.proc chase
        sec
        lda tmp
        sbc 0,x
        sta tmp+2
        lda tmp+1
        sbc 1,x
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
        sta 0,x
        lda tmp+1
        sta 1,x
        rts
:       clc
        lda 0,x
        adc tmp+2
        sta 0,x
        lda 1,x
        adc tmp+3
        sta 1,x
        rts
.endproc

.macro wanted speed, minus, plus        ; from two joystick bits
        lda #0
        sta tmp
        sta tmp+1
        lda input
        and #plus
        beq :+
        lda #<(speed)
        sta tmp
        lda #>(speed)
        sta tmp+1
:       lda input
        and #minus
        beq :+
        lda #<(-(speed))
        sta tmp
        lda #>(-(speed))
        sta tmp+1
:
.endmacro

.proc ship_update
        inc ship_time
        lda safe
        beq :+
        dec safe
:       lda ship_mode
        beq flying
        jmp not_flying
flying:
        wanted SHIP_SPEED_X, 4, 8
        ldx #ship_vx
        jsr chase
        wanted SHIP_SPEED_Y, 1, 2
        ldx #ship_vy
        jsr chase
        clc
        lda ship_xl
        adc ship_vx
        sta ship_xl
        lda ship_xh
        adc ship_vx+1
        sta ship_xh
        jsr pull
        lda ship_xh
        cmp #SHIP_MIN_X
        bcs :+
        lda #SHIP_MIN_X
:       cmp #SHIP_MAX_X
        bcc :+
        lda #SHIP_MAX_X
:       sta ship_xh
        clc
        lda ship_yl
        adc ship_vy
        sta ship_yl
        lda ship_y
        adc ship_vy+1
        cmp #SHIP_MIN_Y
        bcs :+
        lda #SHIP_MIN_Y
:       cmp #SHIP_MAX_Y
        bcc :+
        lda #SHIP_MAX_Y
:       sta ship_y
        lda input
        and #16
        beq :+
        lda beam_pause
        bne :+
        jsr fire_beam
:       jsr check_hole
        jmp ship_draw
not_flying:
        cmp #M_EATEN
        bne ship_draw
        jsr fall_in
        jmp ship_draw
.endproc

.proc pull                              ; the hole's pull, one table entry per bar
        lda bar
        sec
        sbc #HOLE_BAR
        bcc no
        cmp #SWALLOW_BAR - HOLE_BAR
        bcs no
        tax
        lda hole_pull,x
        clc
        adc ship_xl
        sta ship_xl
        bcc no
        inc ship_xh
no:     rts
.endproc

.proc fall_in                           ; an eighth of the way home every frame
        lda hole_x
        sec
        sbc #12
        sbc ship_xh
        jsr eighth
        adc ship_xh
        sta ship_xh
        lda #HOLE_MIDDLE
        sec
        sbc ship_y
        jsr eighth
        adc ship_y
        sta ship_y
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

; --- three sprites: flame, tail, head -----------------------------------------------
.proc ship_draw
        lda #0
        sta so_y
        sta so_y+1
        sta so_y+2
        sta ship_msb
        ldx ship_mode
        cpx #M_HIDDEN
        bne :+
        rts
:       cpx #M_EATEN
        bne :+
        jmp eaten
:       cpx #M_CRASH
        bne :+
        jmp crash
:       inc flap                        ; wing beat
        lda flap
        cmp #FLAP_FRAMES
        bcc :+
        lda #0
        sta flap
        inc flap_step
:       lda flap_step
        and #3
        tax
        lda wing,x
        sta so_ptr+1
        lda #SPR_SHIP_HEAD
        ldx beam_pause
        cpx #BEAM_PAUSE - 9
        bcc :+
        lda #SPR_SHIP_HEAD + 1
:       sta so_ptr+2
        lda frame
        lsr
        and #3
        tax
        clc
        adc #SPR_FLAME
        sta so_ptr
        lda flame_colour,x
        sta so_col
        lda #COL_TAIL
        sta so_col+1
        lda #COL_HEAD
        sta so_col+2
        lda safe                        ; blink after a hit
        and #4
        bne :+
        lda ship_y
        ldx ship_mode
        cpx #M_DEMO
        bne place
        lda frame
        lsr
        lsr
        lsr
        and #31
        tax
        lda wobble+32,x
        clc
        adc ship_y
place:  sta so_y
        sta so_y+1
        sta so_y+2
:       ldx #2                          ; flame, tail, head from left to right
next:   lda ship_xl
        asl
        lda ship_xh
        php
        clc
        adc offset,x
        plp
        rol
        sta so_x,x
        rol ship_msb
        dex
        bpl next
        rts
offset: .byte <-FLAME_BACK, 0, 12
wing:   .byte SPR_SHIP_TAIL, SPR_SHIP_TAIL+1, SPR_SHIP_TAIL+2, SPR_SHIP_TAIL+1
flame_colour: .byte 7, 8, 10, 7
.endproc

.proc crash                             ; both halves blow up
        lda ship_time
        lsr
        lsr
        lsr
        cmp #EXPLOSION_FRAMES
        bcc :+
        lda #M_HIDDEN
        sta ship_mode
        rts
:       clc
        adc #SPR_EXPLOSION
        sta so_ptr+1
        sta so_ptr+2
        lda #7
        sta so_col+1
        lda #8
        sta so_col+2
        lda ship_y
        sta so_y+1
        sta so_y+2
        ldx #2
        bne ship_draw::next
.endproc

.proc eaten                             ; one sprite, spinning and shrinking
        lda ship_time
        cmp #64
        bcc :+
        lda #M_HIDDEN
        sta ship_mode
        rts
:       tax
        lsr                             ; 64 frames, 12 pictures
        lsr
        cmp #12
        bcc :+
        lda #11
:       clc
        adc #SPR_SWALLOW
        sta so_ptr+1
        lda #COL_HEAD
        sta so_col+1
        lda orbit_y,x
        clc
        adc ship_y
        sta so_y+1
        lda orbit_x,x
        cmp #$80
        ror
        clc
        adc ship_xh
        clc
        adc #6
        asl
        sta so_x+1
        lda #0
        rol
        asl
        sta ship_msb
        rts
.endproc

; --- events -------------------------------------------------------------------------
.proc ship_hit                          ; keeps X
        lda #SAFE_FRAMES
        sta safe
        lda #4
        sta sound
        lda #2
        sta border
        dec grease
        php
        jsr draw_grease
        plp
        bpl :+
        lda #1
        sta crashed
        lda #M_CRASH
        jmp ship_end
:       rts
.endproc

.proc take_grease                       ; X = slot, keeps X
        ldy r_kind,x
        jsr add_kind_score
        lda #K_FREE
        sta r_kind,x
        lda #5
        sta sound
        lda grease
        cmp #MAX_GREASE
        bcs :+
        inc grease
        jsr draw_grease
:       rts
.endproc

.proc check_hole                        ; too close, or the last bar: swallowed
        lda hole_shown
        bmi no
        lda bar
        cmp #SWALLOW_BAR
        bcs eat
        ldy hole_shown
        lda ship_xh
        clc
        adc #24                         ; the nose
        adc hole_reach,y
        cmp hole_x
        bcc no
        lda ship_y                      ; only near its height
        sec
        sbc #HOLE_MIDDLE - 26
        cmp #52
        bcc eat
no:     rts
eat:    lda #M_EATEN
.endproc                                ; falls through
.proc ship_end                          ; A = new mode; keeps X
        sta ship_mode
        lda #0
        sta ship_time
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
