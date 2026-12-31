; ---------------------------------------------------------------------------
; The dragons. One player has a flame sprite too; with two players there are only
; enough sprites for two bodies, and the second head sits in the bands' first slot.
; ---------------------------------------------------------------------------
M_FLY    = 0                    ; under control
M_EATEN  = 1                    ; falling into the hole
M_CRASH  = 2
M_HIDDEN = 3
M_DEMO   = 4                    ; hovering on the title screen
M_ESCAPE = 5                    ; flies away
M_WIN    = 6                    ; survived: turns to us and dances, then flies away
M_SAD    = 7                    ; the round is lost: looks at us, flaps slowly, a tear runs down
WIN_X    = 40                   ; where it does that
TURN_STEP = TURN_FRAMES / 3
HOLE_MIDDLE = 141               ; ship_y at the height of the hole

.segment "CODE"
.proc ships_reset                       ; both dragons to their starting places
        lda #0                          ; ship_xl ... flicked lie one behind the other
        ldx #flicked + 1 - ship_xl
        .assert flicked + 1 - ship_xl = 29, error, "ships_reset: the order in vars.s"
:       sta ship_xl,x
        dex
        bpl :-
        ldx #1
next:   lda #SHIP_MIN_X
        sta ship_xh,x
        lda #0
        sta shield,x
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
:       rts
.endproc

; v += (wanted - v) / 4, both 16 bits signed.  tmp = wanted, X = 0-1: x speeds, 2-3: y speeds
.proc chase
        sec
        lda tmp
        sbc speed_lo,x
        sta tmp+2
        beq same                        ; most of the time it has the speed it wants
        lda tmp+1
        sbc speed_hi,x
more:   cmp #$80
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
same:   lda tmp+1
        sbc speed_hi,x
        bne more
        rts
.endproc

; the speed that two bits of the joystick ask for: 0, minus (1), plus (2), both: minus, as always
.assert <SHIP_SPEED_X = <SHIP_SPEED_Y, error, "want_lo is for both"
want_lo: .lobytes 0, -SHIP_SPEED_X, SHIP_SPEED_X, -SHIP_SPEED_X
want_x:  .hibytes 0, -SHIP_SPEED_X, SHIP_SPEED_X, -SHIP_SPEED_X
want_y:  .hibytes 0, -SHIP_SPEED_Y, SHIP_SPEED_Y, -SHIP_SPEED_Y

.proc ships_update
        lda #0
        .repeat 4, i
        sta so_y+i
        sta so_msb+i
        .endrepeat
        sta copied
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
done:   lda so_msb+2                    ; ninth bits of the x places, 0 or 1
        asl
        ora so_msb+1
        asl
        ora so_msb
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
        cmp #M_ESCAPE
        bne :+
        jsr fly_away
        jmp ship_draw
:       cmp #M_WIN
        bne :+
        jsr win_dance
        jmp ship_draw
:       cmp #M_SAD
        bne :+
        jsr at_table                    ; (the question moves it by itself)
        bne :++
        jsr to_place
        jmp ship_draw
:       cmp #M_EATEN
        bne :+
        jsr fall_in
:       jmp ship_draw
flying_one:
        jsr turn_round
        lda stage                       ; (there it has to be quick to all sides)
        cmp #VORTEX
        beq :+
        lda part
        cmp #HOLE_PART
        bcc :+
        lda stage                       ; the hole that flies has gone: there is none any more
        cmp #3
        bne near_hole
        lda hole_wait
        bne near_hole
:       lda input,x                     ; left 4, right 8
        lsr
        lsr
        and #3
        tay
        lda want_lo,y
        sta tmp
        lda want_x,y
        sta tmp+1
        jmp speed_set
near_hole:                              ; only the way it looks it is strong enough
        jsr hole_speed
speed_set:
        jsr chase
        lda input,x                     ; up 1, down 2
        and #3
        tay
        lda want_lo,y
        sta tmp
        lda want_y,y
        sta tmp+1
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
        ldy weapon,x
        cpy #W_CHARGE
        bne trigger
        and #16                         ; held: it charges; let go: it shoots
        beq let_go
        ldy charge,x
        cpy #CHARGE_FULL
        bcs :+
        inc charge,x
        .if ::SOUND_CHARGING
        tya
        ora beam_pause,x
        ora hot,x
        bne :+
        txa                             ; it begins, and that is heard
        tay
        lda #SOUND_CHARGING
        jsr shot_sound
        ldx player
        bpl :+                          ; always
        .else
        bcc :+                          ; always
        .endif
let_go: lda charge,x
        beq :+
        lda #16
trigger:
        and #16
        beq :+
        lda beam_pause,x
        ora turning,x
        ora hot,x
        bne :+
        jsr vacuum                      ; nothing flies through it
        bcs :+
        txa
        tay
        jsr weapon_fire
        ldx player
        lda #0
        sta charge,x
:       jsr check_hole
        jmp ship_draw
.endproc

; Turning round: the key for it, or a quick push forwards and one back with the stick, and fire. Fire may be held
; all the time or follow a moment later.
.proc turn_round                        ; keeps X
        lda turning,x
        beq :+
        dec turning,x
        rts
:       lda flick_time,x
        beq :+
        dec flick_time,x
:       lda flicked,x
        beq :+
        dec flicked,x
:       lda pressed,x
        and #12
        beq no_flick
        sta tmp
        lda input,x                     ; straight to the side, not at an angle
        and #15
        cmp tmp
        bne no_flick
        ldy flick_time,x                ; how long ago was the last push to the side?
        beq first
        cmp flick_way,x
        beq first                       ; the same side again
        ldy face,x                      ; first forwards, then back: 4 when it looks to the right, else 8
        cmp back_way,y
        bne first
        ldy #TURN_FIRE
        sty flicked,x
first:  sta flick_way,x
        lda #TURN_WINDOW
        sta flick_time,x
no_flick:
        lda turn_hit,x                  ; the key does it at once
        bne :+
        lda flicked,x
        beq no
        lda input,x
        and #16
        beq no
:       lda #0
        sta flicked,x
        ldy fall_way                        ; near the hole only away from it: turning back by
        beq :+                          ; accident would be the end
        dey
        tya
        cmp face,x
        bne no
:       lda #0
        sta flick_time,x
        lda face,x
        eor #1
        sta face,x
        lda #TURN_FRAMES
        sta turning,x
no:     rts
back_way: .byte 4, 8
.endproc

.proc hole_speed                        ; tmp = wanted x speed of dragon X near the hole
        lda #0
        sta tmp
        sta tmp+1
        lda input,x
        and #12
        beq done
        lsr
        lsr
        lsr                             ; carry = left
        lda #0
        rol
        eor face,x                      ; 0 = the way it looks
        tay
        lda ahead_lo,y
        sta tmp
        lda ahead_hi,y
        sta tmp+1
        lda input,x
        and #4
        beq done
        sec                             ; to the left
        lda #0
        sbc tmp
        sta tmp
        lda #0
        sbc tmp+1
        sta tmp+1
done:   rts
ahead_lo: .byte <SPEED_HOLE_AHEAD, <SPEED_HOLE_BACK
ahead_hi: .byte >SPEED_HOLE_AHEAD, >SPEED_HOLE_BACK
.endproc

.proc fly_away                          ; to the left and out; keeps X
        lda #1
        sta face,x
        lda ship_xh,x
        sec
        sbc #2
        cmp #<-12                       ; until its nose has gone as well
        bcs :+
        cmp #200
        bcs out
:       sta ship_xh,x
        rts
out:    lda #M_HIDDEN
        sta ship_mode,x
        rts
.endproc

.proc pull                              ; the hole's pull, one table entry per bar; keeps X
        lda stage
        cmp #VORTEX
        bne :+
        jmp vortex_pull
:       cmp #3
        bne :+
        lda hole_wait
        beq no_hole                     ; before it comes, and when it has gone: there is none on the right
        jmp pull_around
:       lda bar
        sec
        sbc #HOLE_BAR
        bcs :+
no_hole: jmp planet_pull
:       cmp #SWALLOW_BAR - HOLE_BAR
        bcs no
        tay
        lda hole_pull,y
        ldy stage                       ; in the first round one can hold out without turning round
        bne :+
        cmp #FIRST_PULL
        bcc :+
        lda #FIRST_PULL
:       asl                             ; carry: a whole step
        bcc :+
        inc ship_xh,x
        clc
:       adc ship_xl,x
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
        lda hole_high
        sec
home_y: sbc ship_y,x                    ; (also to_place)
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

.proc to_place                          ; gently to where dragon X stands when a round is over; keeps X
        ldy #WIN_X
        lda first_slot
        beq :+
        jsr at_table                    ; two: one above the other, then on both sides of the table
        bne :+
        ldy tally_x,x
:       tya
        sec
        sbc ship_xh,x
        jsr fall_in::eighth
        adc ship_xh,x
        sta ship_xh,x
        lda first_slot
        beq :+
        jsr at_table
        beq :+
        txa
        eor #1
        tay
        lda ship_mode,y
        cmp #M_WIN
        bne :+
        lda win_y,x
        bne :++
:       lda #TALLY_Y
:       sec
        bcs fall_in::home_y             ; always
win_y:  .byte 90, 170
.endproc
.segment "CODE3"
.proc at_table                          ; Z: the table of the round is on the screen
        lda state
        cmp #S_CALM
        bne :+
        lda scene
        cmp #SCENE_TALLY
:       rts
.endproc
.segment "CODE"
.proc win_dance                         ; keeps X
        jsr to_place
        lda ship_time,x                 ; looks to us and from side to side
        cmp #24
        bcc :+
        lda frame
        lsr
        lsr
        lsr
        and #7
        tay
        lda dance,y
        sta turning,x
:       rts
dance:  .byte 10, 10, 10, 5, 10, 10, 10, 15     ; steps of a turn: 10 = from the front
.endproc
.assert TURN_FRAMES = 15, error, "the dance is made of the three pictures of a turn"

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
        cmp #230                        ; it is left of the screen: a line has 504 pixels, not 512
        bcc :+
        sbc #4
:       plp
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
        lda shield,x                    ; the shield shimmers
        beq :+
        lda frame
        lsr
        bcc :+
        dec shield,x
:       lda shield,x
        beq plain
        cmp #30                         ; and warns before it ends
        bcs :+
        and #4
        beq plain
:       lda frame                       ; slowly: no flicker
        lsr
        lsr
        lsr
        lsr
        and #1
        sty tmp
        tay
        lda shield_colour,y
        ldy tmp
        jmp paint
plain:  lda hot,x
        bne burns
        lda heat,x
        cmp #HEAT_WARN
        bcs warm
        lda charge,x                    ; ready for the big shot: it shines
        cmp #CHARGE_FULL
        bcc own
        lda frame
        and #4
        beq own
        lda #1
        bne paint
burns:  lda frame                       ; too hot to shoot: it flashes
        asl
        jmp :+
warm:   lda frame                       ; nearly: it pulses slowly
:       and #8
        beq own
        lda #10
        cmp ship_colour,x
        bne paint
        lda #7
        bne paint
own:    lda ship_colour,x
paint:  sta so_col,y
        sta so_col+1,y
        jsr choose_pictures
        lda tmp
        jsr show_picture                ; left half
        iny
        lda tmp+1
        jsr show_picture                ; right half
        dey
        lda safe,x                      ; blink after a hit
        and #4
        bne done
        lda ship_mode,x
        cmp #M_DEMO                     ; and M_ESCAPE, M_WIN
        bcc :+
        lda frame                       ; title screen: float
        lsr
        lsr
        lsr
        and #31
        tax
        lda wobble,x
        ldx player
        bne :++                         ; X = 1: always taken, X = 0 falls through with the same value
        beq :++
:       lda #0
:       clc
        adc ship_y,x
        jsr both_halves
        lda first_slot
        ora turning,x
        bne done
        lda ship_mode,x
        cmp #M_SAD                      ; it does not feel like fire
        beq done
        lda so_y,y                      ; the flame: out of the end of this dragon, wherever that is
        ldy shape_here
        clc
        adc flame_down,y
        sta so_y
        lda face,x
        asl
        sta tmp+1
        lda frame
        lsr
        and #1
        ora tmp+1
        clc
        adc #SPR_FLAME
        sta so_ptr
        lda frame
        lsr
        and #3
        tay
        lda flame_colour,y
        sta so_col
        lda face,x
        beq :+
        lda #3
:       clc
        adc shape_here
        tay
        lda flame_x,y
        ldy #0
        jmp place_sprite
done:   rts
flame_colour: .byte 7, 8, 10, 7
shield_colour: .byte 3, 14
; for the three shapes (shapes.s): how far behind the tail its sprite begins, in 2-pixel units, to the right, then to the left; lines further down
flame_x: .byte <-10, <-9, <-10, 12 + 10, 12 + 9, 12 + 10
flame_down: .byte 1, 1, 4
.endproc

; tmp, tmp+1 = pictures of the left and right half of dragon X; keeps X and Y
.proc choose_pictures
        lda ship_mode,x
        cmp #M_SAD
        bne :+
        lda frame                       ; its three steps, there and back
        lsr
        lsr
        lsr
        lsr
        and #3
        cmp #3
        bne @step
        lda #1
@step:  clc
        adc #DR_SAD
        sta tmp
        ora #MIRRORED
        sta tmp+1
        rts
:       lda turning,x
        beq straight
        sty tmp+2
        ldy #2 * 2                      ; three steps, the other way round when turning right
:       sec
        sbc #TURN_STEP
        beq :+
        bcc :+
        dey
        dey
        bne :-
:       lda face,x
        bne :+
        tya
        eor #4
        and #4
        cpy #2
        bne mid
        lda #2
mid:    tay
:       lda turn_half,y
        sta tmp
        lda turn_half+1,y
        sta tmp+1
        ldy tmp+2
        rts
straight:
        stx tmp+2                       ; the two do not flap in step
        txa
        asl
        adc flap_step
        and #3
        tax
        lda wing,x
        ldx tmp+2
        sta tmp
        lda beam_pause,x
        cmp #5 
        lda #DR_HEAD
        adc #0                          ; + 1: open mouth
        sta tmp+1
        lda face,x
        beq :+
        lda tmp                         ; looks left: the head is the left half
        ora #MIRRORED
        pha
        lda tmp+1
        ora #MIRRORED
        sta tmp
        pla
        sta tmp+1
:       rts
turn_half: .byte DR_HALF_L, DR_HALF_R, DR_FRONT, DR_FRONT | MIRRORED, DR_HALF_R | MIRRORED, DR_HALF_L | MIRRORED
wing:   .byte DR_TAIL0, DR_TAIL1, DR_TAIL2, DR_TAIL1
.endproc

; Picture A into sprite Y. Every half of every dragon has two sprites: one on screen, and
; one to copy the next picture into. Keeps X and Y.
.proc show_picture
        sty pic_y
        sta tmp+3
        stx tmp+2
        tya                             ; which half: player * 2 + (right half)
        clc
        adc first_slot
        tax
        dex                             ; alone: sprites 1, 2 -> 0, 1; together: 0-3
        lda tmp+3
        cmp live_id,x
        bne :+
near:   jmp there
:
        lda copied                      ; one picture per frame: the others wait for the next one or two,
        beq :+                          ; that is not visible, but four at once cost too much time
        ldy live_id,x
        iny                             ; (nothing in it yet?)
        bne near
:       inc copied
        lda live_shown,x
        eor #1
        sta live_shown,x
        ldy live_old,x                  ; is it still in the other one? (Most of the time: the mouth, half of the wing beats)
        lda live_id,x
        sta live_old,x
        lda tmp+3
        sta live_id,x
        cpy tmp+3
        beq there
        txa
        pha
        jsr target
        jsr behind                      ; interrupts look after themselves
        lda tmp+3
        jsr copy_dragon
        jsr front_again
        pla
        tax
there:  ldy pic_y
        txa
        asl
        ora live_shown,x
        clc
        adc #SPR_LIVE
        sta so_ptr,y
        ldx tmp+2
        rts
target: txa                             ; X + 256 * Y = address of sprite SPR_LIVE + 2 * X + shown
        asl
        ora live_shown,x
        clc
        adc #SPR_LIVE
        pha
        ror
        ror
        ror
        and #$c0
        tax
        pla
        lsr
        lsr
        ora #$40                        ; the VIC's bank begins at $4000
        tay
        rts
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

.proc eaten                             ; one sprite, spinning and shrinking
        lda ship_time,x
        cmp #64
        bcc :+
gone:   lda #M_HIDDEN
        sta ship_mode,x
        rts
:       jsr first_sprite
        lda ship_colour,x
        sta so_col,y
        lda ship_time,x
        lsr                             ; 64 frames, 10 pictures
        lsr
        cmp #SWALLOW_FRAMES
        bcc :+
        lda #SWALLOW_FRAMES-1
:       clc
        adc #DR_SWALLOW
        jsr show_picture
        lda ship_time,x
        cmp #32                         ; the second half of the way is the first one backwards, on the other side
        bcc :+
        eor #63
:       tax
        lda orbit_x,x
        bcc :+
        eor #$ff
        adc #0                          ; carry is set: minus as much
:       cmp #$80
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

.proc crash                             ; both halves blow up
        lda ship_time,x
        lsr
        lsr
        lsr
        cmp #EXPLOSION_FRAMES
        bcs eaten::gone
        adc #SPR_EXPLOSION              ; carry is clear
        pha
        jsr first_sprite
        pla
        sta so_ptr,y
        sta so_ptr+1,y
        lda #7
        sta so_col,y
        lda ship_colour,x
        sta so_col+1,y
        lda ship_y,x
.endproc                                ; falls through
.proc both_halves                       ; sprites Y and Y + 1 side by side at line A
        sta so_y,y
        sta so_y+1,y
        lda #0
        jsr place_sprite
        iny
        lda #12
        jmp place_sprite
.endproc

; --- events -------------------------------------------------------------------------
.proc ship_hit                          ; A = damage, player = who; keeps X
        ldy player
        pha
        lda safe,y
        ora shield,y
        beq :+
        pla                             ; nothing happens
        rts
:       pla
        sta tmp
        lda #SAFE_FRAMES
        sta safe,y
        lda #SFX_HURT
        sta sound
        lda #2
        sta border
        lda hp,y
        sec
        sbc tmp
        beq dead
        bcs alive
dead:   lda #0
        sta hp,y
        lda #M_CRASH
        jmp ship_end
alive:  sta hp,y
        rts
.endproc

.proc take_item                         ; X = slot, player = who; keeps X
        ldy r_kind,x
        jsr add_kind_score
        lda #SFX_GREASE
        cpy #K_SHIELD
        bcc :+
        lda #SFX_SHIELD
:       sta sound
        lda #K_FREE
        sta r_kind,x
        cpy #K_SHIELD
        bcs :+
        inc lap_grease
        bne heal
        inc lap_grease+1
        bne heal                        ; always
:
        beq protect
        ldy player                      ; a vacuum bomb
        lda bombs,y
        cmp #BOMBS_MAX
        bcs :+
        adc #1
        sta bombs,y
        txa
        pha
        ldx player
        jsr draw_bombs
        pla
        tax
:       lda #HP_BACK
        bne bring_back                  ; always
protect:
        ldy player
        lda #SHIELD_TIME
        sta shield,y
        lda #HP_BACK
bring_back:                             ; whatever is taken brings the other dragon back, with A of its grease. Y = the other one, if there are two
        sta tmp+1
        lda players
        cmp #2
        bne show
        lda player
        eor #1
        tay
        lda ship_mode,y
        cmp #M_HIDDEN
        bne show
        lda #M_FLY
        sta ship_mode,y
        sta speed_lo,y
        sta speed_hi,y
        lda tmp+1
        sta hp,y
        inc flying
        lda #SHIP_MIN_X
        sta ship_xh,y
        lda #SAFE_FRAMES
        sta safe,y
show:   rts
heal:   lda m_heal
        ldy player
        adc hp,y                        ; carry is clear
        sta tmp
        cmp #HP_MAX
        bcc :+
        lda #HP_MAX
:       sta hp,y
        lda #HP_MAX
        jsr bring_back
        lda players
        cmp #2
        bne show
        lda ship_mode,y                 ; what one of them has no room for is for the other one
        bne show
        lda tmp
        sec
        sbc #HP_MAX
        bcc show
        clc
        adc hp,y
        cmp #HP_MAX
        bcc :+
        lda #HP_MAX
:       sta hp,y
        rts
.endproc

.proc check_hole                        ; X = player: too close, or the last bar: swallowed
        lda stage
        cmp #VORTEX
        bne @other
        jsr vortex_eats
        bcc eat
        rts
@other: cmp #3
        bne :+
        jsr around_hole
        bcc eat
        rts
:       lda hole_shown
        bmi no
        ldy hole_shown
        lda ship_xh,x
        clc
        adc #24                         ; the nose
        adc hole_reach,y
        cmp hole_x
        bcc no
        lda ship_y,x                    ; only near its height
        sbc #HOLE_MIDDLE - 26           ; carry is set
        cmp #52
        bcc eat
no:     rts
eat:
        txa
        tay
        lda #M_EATEN
.endproc                                ; falls through
.proc ship_end                          ; A = new mode of dragon Y; keeps X
        sta ship_mode,y
        cmp #M_WIN
        beq :+
        lda tally + FALLS,y
        adc #1                          ; carry is clear
        sta tally + FALLS,y
        inc lap_falls
:
        lda #0
        sta ship_time,y
        dec flying
        bne :+                          ; the other one flies on
        lda saved_count
        bne victory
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
victory:
        inc won
        txa
        pha
        lda #MUSIC_WIN
        sei
        jsr music_part
        lda #BAR_WIN
        sta music_bar
        cli
        lda #SCENE_TALLY                ; the hole stands still and fades at once
        jsr calm_start
        pla
        tax
        rts
.endproc
hole_reach: .byte 2, 4, 7, 9            ; black radius of the four sizes, 2-pixel units
