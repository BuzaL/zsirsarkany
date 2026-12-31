; ---------------------------------------------------------------------------
; Rocks: 6 bands x 5 slots. A big rock is four sprites and borrows the first four
; slots of two neighbouring bands (both bands hold the same values, so the
; interrupt between them changes nothing).
; ---------------------------------------------------------------------------
X_RIGHT  = 172                  ; just behind the right border (2-pixel units)
X_GONE   = 200                  ; anything from here to 255 has left the screen

.segment "RODATA"
slot_top:  .repeat ROCKS, i     ; first line of the slot's band
           .byte BAND_TOP + (i / SLOTS) * BAND_H
           .endrepeat
band_slot: .repeat BANDS, i
           .byte i * SLOTS
           .endrepeat
pair_slot: .byte 0, 2 * SLOTS, 4 * SLOTS

.segment "CODE"
.proc slot_pair                         ; Y = the pair of bands of slot X
        ldy #0
        cpx #2 * SLOTS
        bcc :+
        iny
        cpx #4 * SLOTS
        bcc :+
        iny
:       rts
.endproc
.segment "EXTRA"
.proc every_fourth                      ; X = the last rock whose turn it is in this frame: X, X - 4, ...
        lda frame
        and #3
        clc
        adc #ROCKS-4
        tax
        rts
.endproc
.segment "CODE"
.proc rocks_clear
        ldx #ROCKS-1
        lda #K_FREE
:       sta r_kind,x
        dex
        bpl :-
        ldx #2
:       sta big_flash,x
        dex
        bpl :-
        lda #$ff
        sta big_wanted
        sta pending
        sta magnet
        rts
.endproc

; --- move everything and write the hidden half of the sprite buffers --------------
; This runs for every rock in every frame, so it is written out for the five places of a
; band and for the two halves of the buffers: X = first slot of the band, nothing else to
; count. Floating and turning is done in every second frame of a rock: places 0, 2, 4 while
; one half is being written, 1 and 3 with the other. (By place in the band: a big rock's
; copies must stay in step.)
.macro rock place, half, animate
        .local empty, gone, turn, played, done, angle, spin, step
        lda r_kind + place,x
        beq empty
        sec
        lda r_xl + place,x
        sbc r_vl + place,x
        sta r_xl + place,x
        tay
        lda r_xh + place,x
        sbc r_vh + place,x
        cmp #X_GONE
        bcs gone
        sta r_xh + place,x
        cpy #$80                        ; 2-pixel units and a fraction -> pixels
        rol
        sta b_x + half + place,x
        ror msb
        lda r_col + place,x
        sta b_col + half + place,x
        .if animate
        lda r_dir + place,x
        bne angle
        lda r_wob + place,x             ; float up and down
        clc
        adc r_wobv + place,x
        sta r_wob + place,x
        lsr
        lsr
        lsr
        ora r_amp + place,x
        tay
        lda wobble,y
        clc
        adc r_y + place,x
        sta r_cy + place,x
        sta b_y + half + place,x
spin:   lda r_spin + place,x            ; turn (carry is clear)
        adc r_spinv + place,x
        sta r_spin + place,x
        bcs turn
        .else
        lda r_cy + place,x
        sta b_y + half + place,x
        .endif
        lda r_ptr + place,x
        sta b_ptr + half + place,x
        jmp done
gone:   lda #K_FREE
        sta r_kind + place,x
empty:  sta b_y + half + place,x        ; line 0 is never visible
        lsr msb
        .if animate
        jmp done
angle:  lda r_wob + place,x             ; on its way through the bands: does it take a step? (as in "cross")
        clc
        adc r_wobv + place,x
        bcs step
        sta r_wob + place,x
        lda r_cy + place,x
        sta b_y + half + place,x
        bcc spin                        ; always
step:   sta r_wob + place,x
        .if place > 0
        stx save_x
        txa
        adc #place - 1                  ; carry is set
        tax
        jsr cross_step
        ldx save_x
        .else
        jsr cross_step
        .endif
        bcs played
        sta b_y + half + place,x
        bcc spin                        ; always
played: asl msb                         ; take its bit out again
        jmp gone
turn:   lda r_frame + place,x
        clc
        adc r_step + place,x
        cmp r_span + place,x
        bcc :+
        sbc r_span + place,x
        ldy r_kind + place,x
        cpy #K_BOOM                     ; an explosion plays once
        beq played
        clc
:       sta r_frame + place,x
        adc r_base + place,x
        sta r_ptr + place,x
        sta b_ptr + half + place,x
        .endif
done:
.endmacro

.macro to_bands where                   ; the first place of every band, in the half X
        .repeat ::BANDS, i
        sta where + i * SLOTS,x
        .endrepeat
.endmacro

.macro all_rocks half, out
        .local next_band, alone, others
        ldx #0
next_band:
        lda first_slot
        beq alone
        jmp others                      ; two players: the first place is taken
alone:  rock 0, half, (half = 0)
others: rock 1, half, (half <> 0)
        rock 2, half, (half = 0)
        rock 3, half, (half <> 0)
        rock 4, half, (half = 0)
        lda msb
        and rock_bits
        ora other_bits
        sta b_msb + half,x
        txa
        clc
        adc #SLOTS
        tax
        cpx #ROCKS
        bcs out
        jmp next_band
.endmacro

.segment "NEAR"
rock_bits:    .res 1            ; which bits of msb are for rocks
other_bits:   .res 1            ; the dragons' bits
.segment "BSS"
.segment "CODE"

.proc rocks_update
        lda #$f8                        ; bits 3-7 are ours, 0-2 the dragon's
        ldy ship_msb
        ldx first_slot
        beq :+
        lda so_msb+3
        lsr
        tya
        bcc set
        ora #8
set:    tay
        lda #$f0
:       sta rock_bits
        sty other_bits
        lda back
        beq :+
        jmp second
:       all_rocks 0, all_done
all_done:
        jmp stop_glowing
second: all_rocks 32, stop_glowing

stop_glowing:
        lda first_slot
        beq :+
        ldx back
        lda so_y+3                      ; the second dragon's head in every band
        to_bands b_y
        lda so_x+3
        to_bands b_x
        lda so_ptr+3
        to_bands b_ptr
        lda so_col+3
        to_bands b_col
:       jsr join_band
        ldx #2                          ; big rocks stop glowing
flash:  lda big_flash,x
        beq :+
        dec big_flash,x
        bne :+
        lda big_col,x
        jsr paint_big
:       dex
        bpl flash
        rts
.endproc

; --- rocks flying at an angle -------------------------------------------------------
; While such a rock is between two bands both bands hold it, in the same slot and with
; the same values (like the quarters of a big one), so the change is not visible.
; (r_dir must be the 18th field after r_xl)
.assert r_dir - r_xl = 17 * ROCKS, error, "join_band copies the wrong fields"
LEAVE_AT = FIRST_Y + 8          ; lowest place inside a band
.proc cross                             ; one step of rock X; keeps X
        lda r_wob,x
        clc
        adc r_wobv,x                    ; here: vertical speed
        sta r_wob,x
        bcs :+
        rts
:
step_now:
        lda r_dir,x
        bmi up
        lda r_y,x                       ; --- down ---
        sec
        sbc slot_top,x
        ldy r_link,x
        bne down_linked
        cmp #LEAVE_AT
        bcc step
        cpx #ROCKS - SLOTS
        bcs turn                        ; the last band
        lda r_kind+SLOTS,x
        bne turn                        ; taken: bounce
        beq ask
down_linked:
        cmp #BAND_H + FIRST_Y
        bcc step
        lda r_kind,x
        cmp #K_COPY
        beq step
        sta r_kind+SLOTS,x              ; the lower band takes over
        lda #0
        sta r_link+SLOTS,x
        sta r_kind,x
        sec
        rts
up:     lda r_y,x                       ; --- up ---
        sec
        sbc slot_top,x
        ldy r_link,x
        bne up_linked
        cmp #FIRST_Y + 1
        bcs step
        cpx #SLOTS
        bcc turn
        lda r_kind-SLOTS,x
        bne turn
ask:    lda pending                     ; the copy is made when all rocks have moved
        bpl :+
        stx pending
:       lda r_cy,x
        clc
        rts
up_linked:
        cmp #<(LEAVE_AT - BAND_H + 1)
        bcs step
        cmp #$80                        ; still positive: has not crossed the line yet
        bcc step
        lda r_kind,x
        cmp #K_COPY
        beq step
        sta r_kind-SLOTS,x
        lda #0
        sta r_link-SLOTS,x
        sta r_kind,x
        sec
        rts
turn:   tya
        sec
        sbc r_dir,x
        sta r_dir,x
step:   lda r_y,x
        clc
        adc r_dir,x
        sta r_y,x
        sta r_cy,x
        clc
        rts
.endproc
cross_step = cross::step_now            ; -> A = its height, carry set: the other band has taken over, this place is free

.proc join_band                         ; make the copy that "cross" has asked for
        ldx pending
        bpl :+
no:     rts
:
        lda #$ff
        sta pending
        lda r_kind,x
        beq no
        jsr other_band
        lda r_kind,y
        bne no
        jsr copy_rock
        lda #1
        sta r_link,x
        sta r_link,y
        lda #K_COPY
        sta r_kind,y
        rts
.endproc

.proc other_band                        ; Y = the slot of rock X in the other one of its two bands. Keeps X
        lda r_dir,x
with:   asl
        txa
        bcs :+
        adc #SLOTS
        bcc :++                         ; always
:       sbc #SLOTS
:       tay
        rts
.endproc
.proc copy_rock                         ; X to Y: all the fields of a rock from r_xl to r_dir. Keeps X and Y
        txa
        pha
        tya
        pha
:       .repeat 3, i                    ; six times three of them (not often, so it may take 5 raster lines)
        lda r_xl + i*6*ROCKS,x
        sta r_xl + i*6*ROCKS,y
        .endrepeat
        tya
        clc
        adc #ROCKS
        tay
        txa
        adc #ROCKS                      ; (carry is clear)
        tax
        cpx #6*ROCKS
        bcc :-
        pla
        tay
        pla
        tax
        rts
.endproc

.if GREASE_SHINE = 2
; --- a glint runs over the drops: all of them show the same sprite, so its picture changes. What makes a dot white makes it yellow again ---
.ifdef CART
.segment "BEHIND2"                      ; (jsr behind first)
.else
.segment "CODE2"
.endif
GLINT_STEPS = 5
GREASE_DOTS = CHARSET + SPR_GREASE * 64
.proc glint                             ; every frame of a round
        lda frame                       ; five steps of four frames, then a pause: 1.3 seconds in all
        and #63
        lsr
        lsr
        cmp #GLINT_STEPS
        bcc :+
        lda #GLINT_STEPS                ; (none)
:       cmp glint_now
        beq out
        pha
        ldx glint_now
        jsr turn_dots
        pla
        sta glint_now
        tax
turn_dots:
        cpx #GLINT_STEPS
        bcs out
        ldy glint_at,x
next:   lda glint_dots,y
        beq out
        pha
        and #3
        tax
        lda dot_bit,x
        sta tmp
        pla
        lsr
        lsr
        tax
        lda GREASE_DOTS,x
        eor tmp
        sta GREASE_DOTS,x
        iny
        bne next                        ; always
out:    rts
glint_now: .byte GLINT_STEPS
dot_bit:  .byte $40, $10, $04, $01
.endproc
.if !(.defined(CART) || .defined(TAPE))
.segment "CODE"
.endif
.include "glint.inc"
.segment "CODE"
.endif

; --- things to pick up fly to a dragon that is near ---------------------------------
; One at a time: "magnet" is its slot. It moves up and down like the rocks flying at an angle,
; so it may be in two bands at once; both copies are kept alike here.
.proc attract                           ; every frame
.if ::GREASE_SHINE = 2
.ifdef CART
        jsr behind
        jsr glint
        jsr front_again
.else
        jsr glint
.endif
.elseif ::GREASE_SHINE = 1
        jsr every_fourth                ; the drops pulse: white for four frames, twice in 32
pulse:  lda r_kind,x
        cmp #K_GREASE
        bne :++
        lda frame
        and #$14
        cmp #$14
        lda #7
        bcc :+
        lda #1
:       sta r_col,x
:       dex
        dex
        dex
        dex
        bpl pulse
.endif
        ldx magnet                      ; the one that is being pulled comes first
        bmi :+
        lda r_kind,x
        cmp #K_GREASE
        bcs go
        lda #$ff
        sta magnet
:       lda count                       ; look for one, a quarter of the slots in every frame
        beq none                        ; (rocks_gravity has seen none among them)
        jsr every_fourth
look:   lda r_kind,x
        cmp #K_GREASE
        bcs go
more:   dex
        dex
        dex
        dex
        bpl look
none:   rts
go:     ldy players
near:   dey
        bpl alive
        jmp let_go
alive:
        lda ship_mode,y
        bne near
        lda ship_y,y                    ; how far? tmp = lines, tmp+1 = to the side
        clc
        adc #4
        sec
        sbc r_cy,x
        sta tmp
        jsr positive
        cmp #MAGNET_Y
reach_y = * - 1                         ; (see magnet_range)
        bcs near
        sta tmp+2
        lda ship_xh,y
        adc #6
        sec
        sbc r_xh,x
        sta tmp+1
        jsr positive
        cmp #MAGNET_X
reach_x = * - 1
        bcs near
        stx magnet
        sty player
        sta tmp+3
        cmp #4                          ; --- sideways ---
        lda #0
        tay
        bcc speed                       ; (r_v is the speed to the left)
        ldy tmp+1
        bmi left
        lda #<(-MAGNET_SPEED)
        ldy #>(-MAGNET_SPEED)
        bne speed
left:   lda #<MAGNET_SPEED
        ldy #>MAGNET_SPEED
speed:  sta r_vl,x
        tya
        sta r_vh,x
        lda r_link,x                    ; --- up and down ---
        pha
        lda tmp+2
        cmp #3
        bcc level
        ldy #1
        lda tmp
        bpl :+
        ldy #$ff
:       pla
        pha
        beq free
        tya                             ; in two bands it can only go on the way it has begun
        cmp r_dir,x
        bne waits
free:   lda r_dir,x
        bne :+
        sta r_amp,x                     ; it does not float any more
        lda r_cy,x
        sta r_y,x
:       tya
        sta r_dir,x
        sta tmp+2
        lda #$ff
        sta r_wobv,x
        sta r_wob,x
        jsr cross
        jsr cross
        lda r_dir,x
        cmp tmp+2
        beq level                       ; it has turned round: there is no free sprite in the next band, and above or below a dragon that stands
waits:  lda tmp+3                       ; still it could wait for one for seconds. When it is there sideways it is taken from here
        cmp #4
        bcs level
        pla
        jsr unlink
        jmp take_item
level:  lda #0                          ; nobody else moves it up or down
        sta r_wobv,x
        pla
        beq done
        jsr other_band                  ; the other copy: the same
        jsr copy_rock
        lda r_kind,x                    ; has the other band taken over?
        bne done
        sty magnet
done:   rts
let_go: cpx magnet                      ; out of reach
        beq :+
        jmp more                        ; a new one: maybe another one is nearer
:       lda #$ff                        ; the last one: it drifts on
        sta magnet
        lda #$50
        sta r_vl,x
        lda #0
        sta r_vh,x
        lda r_link,x
        bne two
        sta r_dir,x
        sta r_wob,x
        rts
two:    pha
        bne level                       ; always
.endproc

; Rock X has been hit while two bands held it: keep the better one of the two. X = the slot kept
.proc unlink
        lda r_link,x
        beq done
        lda r_y,x
        sec
        sbc slot_top,x
        bmi upper                       ; it reaches into the band above
        cmp #LEAVE_AT + 1
        bcc here
        txa                             ; more in the band below
        clc
        adc #SLOTS
        jmp other
upper:  cmp #<-12
        bcs here
        txa
        sec
        sbc #SLOTS
other:  tay
        lda r_kind,x
        sta r_kind,y
        lda #K_FREE
        sta r_kind,x
        sta r_link,x
        tya
        tax
        bpl clean
here:   jsr other_band                  ; free the copy
        lda #K_FREE
        sta r_kind,y
        sta r_link,y
clean:  lda #0
        sta r_link,x
        sta r_dir,x
        lda slot_top,x                  ; back between the limits of the band
        clc
        adc #FIRST_Y
        cmp r_y,x
        bcs :+
        adc #8                          ; carry is clear
        cmp r_y,x
        bcc :+
        lda r_y,x
:       jmp set_height
done:   rts
.endproc

.proc paint_big                         ; A = colour, X = pair; keeps X
        sta tmp
        lda pair_slot,x
        clc
        adc first_slot
        tay
        jsr four
        iny                             ; and once more
four:   lda #4
        sta count
:       lda r_kind,y
        cmp #K_BIG
        bcc skip
        cmp #K_COPY+1
        bcs skip
        lda tmp
        sta r_col,y
skip:   iny
        dec count
        bne :-
        rts
.endproc

; Near the hole everything falls to the right, faster and faster.
.proc rocks_gravity
        jsr every_fourth                ; a quarter of them in every frame
        lda #0
        sta count                       ; (for "attract", which looks at the same ones: how many things to pick up)
        ldy stage
next:   lda r_kind,x
        beq skip
        cmp #K_BIG                      ; the big ones are too heavy
        bcc :+
        cmp #K_GREASE
        bcc skip
        inc count
:       lda r_dir,x                     ; and copies must stay in step
        bne skip
        cpy #3
        beq around
        lda r_vl,x
        sec
        sbc #GRAVITY
        sta r_vl,x
        bcs :+
        dec r_vh,x
:       lda r_xh,x                      ; swallowed at the middle of the hole
        cmp hole_x
        bcc skip
        ldy hole_shown                  ; only in the bands it covers
        txa
        cmp hole_slot_a,y
        bcc :+
        cmp hole_slot_b,y
        bcs :+
eaten_: lda #K_FREE
        sta r_kind,x
:       ldy stage
skip:   dex
        dex
        dex
        dex
        bpl next
        rts
around: lda r_xh,x                      ; the hole that flies: from both sides
        cmp hole_x
        bcs right_of
        lda r_vl,x
        sec
        sbc #GRAVITY
        sta r_vl,x
        bcs :+
        dec r_vh,x
:       lda hole_x
        sec
        sbc r_xh,x
        jmp near_it
right_of:
        lda #GRAVITY
        jsr faster
        lda r_xh,x
        sec
        sbc hole_x
near_it:
        cmp #10
        bcs skip
        lda hole_wait
        beq skip
        cpx #5                          ; the bands it covers
        bcc skip
        cpx #25
        bcs skip
        bcc eaten_
.endproc

hole_slot_a: .byte 10, 10, 5, 5
hole_slot_b: .byte 20, 20, 25, 25

; --- new rocks ---------------------------------------------------------------------
.proc rocks_spawn                       ; once per 32nd note
        ldx part
        ldy stage                       ; waves instead of single rocks?
        cpy #VORTEX
        bne :+
        lda state
        beq :+
        jmp vortex_spawn
:       cpy #2
        bne :+
        lda bar
        cmp #WAVE_BAR
        bcc :+
        lda fall_way
        bne :+
        lda state                       ; (not behind the menu)
        beq :+
        jmp wave_spawn
:       lda lv_step,x
        beq done
        dec until_rock
        beq :+
done:   rts
:
        clc
        adc m_step
        ldy round                       ; later stages are denser
        cpy #DENSEST_STAGE
        bcc @dense
        ldy #DENSEST_STAGE - 1
@dense: sty tmp
        sec
        sbc tmp
        bcc :++
        ldy stage
        dey
        bne :+
        sbc #SPREAD_STEP                ; carry is set
        bcc :++
:       cmp #3
        bcs :++
:       lda #3
:       sta until_rock
        jsr random
        cmp lv_big,x
        bcs normal
        lda big_wanted
        bpl normal
        jsr random                      ; ask for a pair of bands to empty itself
        and #3
        cmp #3
        beq normal
        sta big_wanted
normal: jsr random
        cmp lv_small,x
        lda #K_SMALL
        bcc kind
        jsr random
        and #1
        adc #K_MED1-1                   ; carry is set
        cmp #K_MED2+1
        bcc kind
        lda #K_MED1
kind:   sta new_kind
        jsr random
        cmp lv_aim,x
        bcs any
        jsr some_height                 ; the band of one of the dragons
        sbc #BAND_TOP - 8
        ldy #$ff
        sec
:       iny
        sbc #BAND_H
        bcs :-
        cpy #BANDS
        bcc set
any:    jsr random
        and #7
        cmp #BANDS
        bcs any
        cmp band                        ; not twice in the same band
        beq any
        tay
set:    sty band
        jsr free_slot
        bcs :+
        jsr make_rock
        jmp maybe_cross
:       rts
.endproc

; Some small rocks fly at an angle.
.proc maybe_cross                       ; X = slot
        lda r_kind,x
        cmp #K_SMALL
        bne no
        lda m_cross
        ldy stage
        dey
        bne :+
        clc
        adc #SPREAD_CROSS
        bcc :+
        lda #$ff
:       sta tmp
        jsr random
        cmp tmp
        bcs no
        jsr random
        and #$7f
        adc m_steep                     ; (carry is clear)
        ldy #1
        bit rnd
        bpl set_angle
        ldy #$ff
        bne set_angle
no:     rts
.endproc
.proc set_angle                         ; rock X: A = vertical speed (128 = 1 pixel in 4 frames), Y = 1 down, $ff up
        sta r_wobv,x
        tya
        sta r_dir,x
        lda #0
        sta r_wob,x
        sta r_amp,x
        lda slot_top,x
        clc
        adc #FIRST_Y + 4
.endproc                                ; falls through
.proc set_height                        ; A = the height of rock X
        sta r_y,x
        sta r_cy,x
        rts
.endproc

; Hard mode: every 1-3 seconds a rock that aims at a dragon.
some_height:                            ; A = height of one of the dragons, carry set
        lda frame
        and first_slot
        tay
        lda ship_y,y
        sec
        rts
.proc hunters                           ; once per 32nd note
        lda m_hunter
        beq no
        lda part
        cmp #S_VOID
        bcs no
        dec hunter_in
        bpl no
        jsr random
        and #47
        adc m_hunter
        sta hunter_in
        lda #K_SMALL
        sta new_kind
        ldy #5                          ; start in any band with room, not in the dragon's
        sty band
try:    ldy band
        jsr free_slot
        bcc found
        dec band
        bpl try
no:     rts
found:  jsr make_rock
        lda #0                          ; 2 pixels per frame
        sta r_vl,x
        lda #1
        sta r_vh,x
        lda fall_way
        lsr
        bcc :+
        lda #$ff
        sta r_vh,x
:       lda #10                         ; it looks angry
        sta r_col,x
        jsr some_height                 ; which dragon?
        sbc r_y,x
        ldy #1
        bcs :+
        eor #$ff
        adc #1
        ldy #$ff
:       cmp #64                         ; about 65 double frames to the dragon: speed = distance * 4
        bcc :+
        lda #63
:       asl
        asl
        jmp set_angle
.endproc
S_VOID = 6                      ; the silent part of the song

; X = a free slot of band Y; carry set if there is none
.proc free_slot
        tya
        lsr
        cmp big_wanted
        beq last_only                   ; the first four are kept for a big rock
        ldx band_slot,y
        inx
        inx
        inx
        inx
        lda #SLOTS
        sec
        sbc first_slot
        tay
:       lda r_kind,x
        beq found
        dex
        dey
        bne :-
none:   sec
        rts
last_only:
        lda first_slot
        bne none
        lda band_slot,y
        clc
        adc #4
        tax
        lda r_kind,x
        bne none
found:  clc
        rts
.endproc

; new_kind in slot X at the edge of the screen
.proc make_rock
        jsr set_kind
        lda #X_RIGHT
        sta r_xh,x
        jsr random
        sta r_xl,x
        jsr random_speed
        jsr with_song
        lda fall_way
        lsr
        bcc :+
        lda #0                          ; from behind, slowly at first
        sta r_xh,x
        sbc r_vl,x                      ; carry is set
        sta r_vl,x
        lda #0
        sbc r_vh,x
        sta r_vh,x
:       rts
.endproc

.proc with_song                         ; rock X as much faster as the third round's song is (music_scale / 128); keeps X
        lda music_scale
        beq out
        lda r_vl,x                      ; tmp = its speed, tmp+2 = halves and quarters of it
        sta tmp
        sta tmp+2
        lda r_vh,x
        sta tmp+1
        sta tmp+3
        lda music_scale
part_:  asl                             ; 128, 64, 32: all of it, a half, a quarter
        beq last
        pha
        bcc :+
        jsr more
:       lsr tmp+3
        ror tmp+2
        pla
        jmp part_
last:   bcc out
more:   lda r_vl,x
        clc
        adc tmp+2
        sta r_vl,x
        lda r_vh,x
        adc tmp+3
        sta r_vh,x
out:    rts
.endproc

.proc random_speed
        ldy part
        jsr random
        and lv_speed_rand,y
        and m_speed
        clc
        adc m_extra
        clc
        adc lv_speed_lo,y
        sta r_vl,x
        lda #0
        adc #0
        sta r_vh,x
        jsr random                      ; a few are much faster
        cmp m_fast
        bcs :+
        lda #$c0
        jsr faster
:       lda #0                          ; more to and fro
        ldy stage
        dey
        bne :+
        jsr random_64
:       jsr faster
        lda tempo_push                  ; as much faster as the song
        jsr faster
        lda round                       ; + 1/8 pixel per round
        cmp #9
        bcc :+
        lda #8
:       asl
        asl
        asl
        asl
.endproc                                ; falls through
.proc faster                            ; rock X flies to the left faster by A; keeps X, Y
        clc
plus:                                   ; (here with the carry as it is)
        adc r_vl,x
        sta r_vl,x
        bcc :+
        inc r_vh,x
:       rts
.endproc

; The pictures of a rock of kind Y in slot X
.proc set_pictures
        lda k_base,y
        sta r_base,x
        sta r_ptr,x
        lda k_span,y
        sta r_span,x
        rts
.endproc
.proc still                             ; slot X: nothing of it floats, turns or flies at an angle. A = 0 then, keeps X, Y
        lda #0
        sta r_amp,x
        sta r_wob,x
        sta r_wobv,x
        sta r_frame,x
        sta r_spin,x
        sta r_dir,x
        sta r_link,x
        rts
.endproc

.segment "LATE"
.proc burst_pictures                    ; slot X shows an explosion
        lda #SPR_EXPLOSION
        sta r_base,x
        sta r_ptr,x
        lda #EXPLOSION_FRAMES
        sta r_span,x
        lda #1
        sta r_step,x
        rts
.endproc
.segment "CODE"

; Everything but place and speed for new_kind in slot X
.proc set_kind
        ldy new_kind
        tya
        sta r_kind,x
        jsr set_pictures
        jsr still
        lda k_wobble,y
        sta r_amp,x
        lda slot_top,x
        clc
        adc #FIRST_Y
        jsr set_height
        jsr random
        sta r_wob,x
        jsr random
        and #6
        clc
        adc #2
        sta r_wobv,x
        jsr random
        and #$7f
        adc #$40
        sta r_spinv,x
        lda #1                          ; which way it turns
        sta r_step,x
        jsr random
        bpl :+
        lda r_span,x
        sec
        sbc #1
        beq :+
        sta r_step,x
:       jsr rock_colour
        ldy new_kind
        cpy #K_GREASE
        bcc :+
        lda #7
        cpy #K_SHIELD
        bcc :+
        lda #3
        cpy #K_BOMB
        bcc :+
        lda #10
:       sta r_col,x
        rts
.endproc

.proc rock_colour                       ; A = one of the eight colours of this part of the song; keeps X
        jsr random
        and #7
        clc
        adc rock_tint
        tay
        lda rock_colours,y
        rts
.endproc

; A big rock enters as soon as its eight slots are free.
.proc big_spawn
        ldy big_wanted
        bpl :+
no:     rts
:       lda fall_way
        beq :+
        jmp cancel
:        lda pair_slot,y
        clc
        adc first_slot
        tax
        ldy #4
:       lda r_kind,x
        ora r_kind+SLOTS,x
        bne no
        inx
        dey
        bne :-
        ldy big_wanted
        lda #BIG_HP
        sta big_hp,y
        sty tmp
        jsr rock_colour
        ldy tmp
        sta big_col,y
        sta tmp+3
        dex                             ; the first of the four again
        dex
        dex
        dex
        jsr random
        and #15                         ; it keeps this height
        clc
        adc slot_top,x
        adc #FIRST_Y
        sta tmp                         ; upper quarters
        jsr random_64
        adc #$70
        clc
        adc tempo_push
        bcs :+
        adc music_scale
        bcc :++
:       lda #$ff
:       sta tmp+1                       ; speed: slow
        jsr random
        cmp m_fast
        bcs :+
        lda #$f0                        ; or not
        sta tmp+1
:       jsr random
        and #$3f
        adc #$30
        sta tmp+2                       ; turning speed
        jsr random
        sta band                        ; which way (borrowed variable)
        lda #0
        sta count
part4:  jsr quarter
        txa
        pha
        clc
        adc #SLOTS
        tax
        jsr quarter
        lda count                       ; the band that does not own the quarter
        cmp #2                          ; upper ones belong to the first band
        pla
        tay
        lda #K_COPY
        bcs :+
        sta r_kind+0,x
        bcc :++
:       sta r_kind,y
:       tya
        tax
        inx
        inc count
        lda count
        cmp #4
        bne part4
cancel: lda #$ff
        sta big_wanted
        rts

quarter:                                ; count = 0-3, X = slot
        lda count
        clc
        adc #K_BIG
        sta r_kind,x
        lda count
        adc #SPR_BIG
        sta r_base,x
        sta r_ptr,x
        lda #BIG_FRAMES * 4
        sta r_span,x
        lda #4
        bit band
        bpl :+
        lda #BIG_FRAMES * 4 - 4
:       sta r_step,x
        jsr still
        sta r_xl,x
        sta r_vh,x
        lda tmp+1
        sta r_vl,x
        lda tmp+2
        sta r_spinv,x
        lda tmp+3
        sta r_col,x
        ldy count
        lda quarter_x,y
        sta r_xh,x
        lda tmp
        clc
        adc quarter_y,y
        jmp set_height
quarter_x: .byte X_RIGHT, X_RIGHT+12, X_RIGHT, X_RIGHT+12
quarter_y: .byte 0, 0, 21, 21
.endproc

; --- hits ---------------------------------------------------------------------------
; Who touches whom: rocks against dragons and beams, half of the rocks in every frame.
; A rock stays near its band, so a band without a dragon or a beam is skipped as a whole.
REACH_UP   = 19                 ; hit boxes of a band's rocks: from here above its first line
REACH_DOWN = 52                 ; to here below it, not included (rocks changing bands reach furthest)
.segment "ZEROPAGE": zeropage
ship_r:       .res 2            ; left < ship_r, right >= ship_l, top < ship_b, bottom >= ship_t
ship_bands:   .res 1            ; bands with dragons: bit 7 = the lowest band
beam_bands:   .res 1            ; bands with beams
here:         .res 1            ; bit 0 = dragons, bit 1 = beams in this band
first:        .res 1            ; first slot of the band
parity:       .res 1

.macro between_bits n
        .local low, high, all
        low .set 6
        high .set 0
        all .set 0
        .repeat 6, b
        .if n & (1 << b)
        .if low = 6
        low .set b
        .endif
        high .set b
        .endif
        .endrepeat
        .repeat 6, b
        .if b >= low .and b <= high
        all .set all | (4 << b)
        .endif
        .endrepeat
        .byte all
.endmacro
.segment "RODATA"
between:      .repeat 64, i           ; fills the gaps between the bits, two places to the left
              between_bits i
              .endrepeat
.segment "BSS"
touched:      .res (SHIP_MAX_Y - SHIP_MIN_Y) / 2 + 1  ; dragon's height / 2 -> bands its hit box touches
.assert SHIP_MIN_Y & 1 = 0, error, "SHIP_MIN_Y must be even"

.segment "BOOT3"                        ; (only at the start: star_table goes on with it)
.macro height value                     ; as an index, kept within the table
        .if (value) < SHIP_MIN_Y
        .byte 0
        .elseif (value) > SHIP_MAX_Y + 1
        .byte (SHIP_MAX_Y - SHIP_MIN_Y) / 2 + 1
        .else
        .byte ((value) - SHIP_MIN_Y) / 2
        .endif
.endmacro
reach_from: .repeat BANDS, b
        height BAND_TOP + b * BAND_H - REACH_UP - 16
        .endrepeat
reach_to: .repeat BANDS, b
        height BAND_TOP + b * BAND_H + REACH_DOWN - 5 + 1
        .endrepeat
reach_bit: .repeat BANDS, b
        .byte $80 >> (BANDS - 1 - b)
        .endrepeat
; Fills "touched" at the start: every band is within reach of one stretch of heights. (The hit box is 5 to 16 lines below.)
.proc make_touched
        ldy #BANDS-1
band_:  ldx reach_from,y
:       lda touched,x
        ora reach_bit,y
        sta touched,x
        inx
        txa
        cmp reach_to,y
        bne :-
        dey
        bpl band_
        rts
.endproc

.segment "CODE"
.proc rocks_hits
        ldx #0
        stx ship_bands
        stx beam_bands
        stx far+1                       ; what is right of both dragons or left of both (most of the rocks) touches none
        dex
        stx near+1
        ldx #1
box:    lda ship_mode,x
        bne nobody
        lda ship_xh,x
        clc
        adc #4
        sta ship_l,x
        cmp near+1
        bcs :+
        sta near+1
:       clc
        adc #19
        sta ship_r,x
        cmp far+1
        bcc :+
        sta far+1
:       lda ship_y,x
        tay
        clc
        adc #6
        sta ship_t,x
        adc #11
        sta ship_b,x
        tya
        lsr
        tay
        lda touched - SHIP_MIN_Y / 2,y
        ora ship_bands
        sta ship_bands
        bne :+                          ; always
nobody: lda #0                          ; every rock is right of it
        sta ship_r,x
:       dex
        bpl box
        lda #8
        sta beside+1
        ldx #NUM_BEAMS-1
each_beam:
        lda bm_on,x
        beq no_beam_here
        lda bm_yh,x                     ; the mouth is 39 lines below the dragon's top in these units
        clc
        adc #39
        cmp #SHIP_MIN_Y
        bcs :+
        lda #SHIP_MIN_Y
:       cmp #SHIP_MAX_Y
        bcc :+
        lda #SHIP_MAX_Y
:       lsr
        tay
        lda touched - SHIP_MIN_Y / 2,y
        sta tmp
        lda bm_y0,x                     ; a bent beam: also where it began, and all between
        lsr
        tay
        lda touched - SHIP_MIN_Y / 2,y
        ora tmp
        sta tmp
        lda bm_weapon,x
        cmp #W_GUN
        bne whole
        lda frame                       ; its rows have gaps of two columns, always the same ones, and would
        and #2                          ; fly through rocks: test the columns left and right of the middle
        asl                             ; in turn, 4 or 12
        asl
        ora #4
        sta beside+1
        bne add_bands                   ; always
whole:  cmp #W_WAVE                     ; the wave goes further up and down
        bne add_bands
        lda bm_y0,x
        sbc #WAVE_HIGH                  ; carry is set
        cmp #SHIP_MIN_Y                 ; at the upper edge: not in front of the table
        bcs :+
        lda #SHIP_MIN_Y
:       lsr
        tay
        lda touched - SHIP_MIN_Y / 2,y
        ora touched - SHIP_MIN_Y / 2 + WAVE_HIGH,y
        ora tmp
        sta tmp
add_bands:
        lda tmp
        lsr
        lsr
        tay
        lda between,y
        ora beam_bands
        sta beam_bands
no_beam_here:
        dex
        bpl each_beam
        lda frame
        eor #1
        sta parity
        lda #ROCKS - SLOTS
in_band:
        sta first
        lda #0
        asl beam_bands
        rol
        asl ship_bands
        rol
        beq next_band
        sta here
        lda first                       ; the last slot of the band whose turn it is
        eor parity
        lsr
        lda first
        adc #SLOTS - 2
        tax
next:   ldy r_kind,x
        lda k_flags,y
        bne solid
skip:   dex
        dex
        bmi done
        cpx first
        bcs next
next_band:
        lda first
        sec
        sbc #SLOTS
        bcs in_band
done:   rts

solid:  asl                             ; F_SHOT
        bpl no_beam
        lda here
        and #2
        bne shootable
no_beam:
        lda r_xh,x
        clc
        adc k_left,y
far:    cmp #255                        ; (written above, as the one below; 255 never is: then test/table.py knows it as changed)
        bcs skip
        adc k_width,y                   ; (carry is clear)
near:   cmp #0
        bcc skip
        lda here
        lsr
        bcc skip
        lda r_xh,x
        clc
        adc k_left,y
        cmp ship_r+1
        bcs one
        ldy #1
        jsr touches
        lda tmp+3
        bne met                         ; one dragon at a time
        ldy r_kind,x
        lda r_xh,x
        clc
        adc k_left,y
one:    cmp ship_r
        bcs met
        ldy #0
        jsr touches
met:    jmp skip

; --- beams: only for rocks in a band with one ---
shootable:
        lda r_xh,x                      ; the column of its middle
        clc
        adc k_left,y
        sec
beside: sbc #8                          ; (4 or 12 while a row of the gun is in the air)
        bcc no_beam
        lsr
        lsr
        cmp #40
        bcs no_beam
        sta column
        lda r_cy,x                      ; tmp = top, tmp+1 = bottom
        adc k_top,y
        sta tmp
        adc k_height,y
        sta tmp+1
        ldy column
        .repeat ::NUM_BEAMS, i          ; is a beam as high as the rock there?
        lda bm_path + i*40,y
        beq :+
        clc
        adc #50
        cmp tmp+1
        bcs :+
        adc #4
        cmp tmp
        bcc :+
        lda #i
        bcs shot                        ; always
:
        .endrepeat
        ldy r_kind,x
        jmp no_beam
shot:   sta shot_beam
        tay
        lda bm_weapon,y
        sta shot_weapon
        txa
        pha
        ldy r_kind,x
        cpy #K_BIG
        bcs :+
        jsr unlink
:       lda shot_beam                   ; two for each dragon
        lsr
        sta shooter
        jsr rock_shot
        pla
        tax
        jmp skip

; Rock X against dragon Y. A = the rock's left edge, already left of the dragon's right one.
; tmp+3 = 1 if they met.
touches:
        sty player
        ldy r_kind,x
        clc
        adc k_width,y
        ldy player
        cmp ship_l,y
        bcc no
        ldy r_kind,x
        lda r_cy,x
        clc
        adc k_top,y
        sta tmp+3
        adc k_height,y
        ldy player
        cmp ship_t,y
        bcc no
        lda tmp+3
        cmp ship_b,y
        bcs no
        lda ship_mode,y                 ; it may have crashed a moment ago
        bne no
        ldy r_kind,x
        lda k_flags,y
        lsr
        bcs take
        ldy player                      ; (it blinks: nothing happens)
        lda safe,y
        bne no
        ldy r_kind,x
        lda k_damage,y
        tay
        lda m_damage,y
        jsr ship_hit
        ldy r_kind,x
        jsr tally_met
        ldy r_kind,x                    ; small ones break on the dragon
        cpy #K_BIG
        bcs :+
        txa
        pha
        jsr unlink
        lda #1
        jsr boom
        jsr explode
taken:  pla
        tax
:       lda #1
        sta tmp+3
        rts
take:   txa
        pha
        jsr unlink
        jsr take_item
        jmp taken
no:     lda #0
        sta tmp+3
        rts
.endproc

.proc boom                              ; A = 1, 2, 4: a small, medium, big rock breaks
        ora booms
        sta booms
        rts
.endproc

.proc rock_shot                         ; X = slot, keeps X; shot_weapon says by what
        jsr special_hit
        bcc :+
        rts
:
        ldy r_kind,x
        cpy #K_BIG
        bcs big
        jsr add_kind_score
        jsr tally_shot
        lda #1                          ; small and medium ones sound different
        cpy #K_SMALL
        beq :+
        asl
:       jsr boom
        jsr maybe_item
        bcs :+
        rts
:       ldy r_kind,x
        cpy #K_SMALL
        beq :+
        lda shot_weapon                 ; the laser leaves nothing behind
        cmp #W_LASER
        beq :+
        jsr random
        cmp #SPLIT_CHANCE
        bcc :++
:       jmp explode
:
        lda #K_SMALL                    ; the rest flies on, a little faster
        sta new_kind
        jsr set_kind                    ; (leaves the speed alone)
        lda #$30
        jmp faster
big:    jsr slot_pair
        lda big_flash,y                 ; one beam counts once
        beq :+
        rts
:       lda #14
        sta big_flash,y
        txa
        pha
        tya
        tax
        dec big_hp,x
        beq :+
        lda shot_weapon                 ; the laser counts twice
        cmp #W_LASER
        bne @once
        dec big_hp,x
        beq :+
@once:  lda #1
        jsr paint_big
        lda #SFX_CLANK
        sta sound
        bne back_x                      ; always
:       jsr big_break
back_x: pla
        tax
        rts
.endproc

; Does the rock in slot X hold something? Carry clear: it has turned into it.
.proc maybe_item
        ldy #ROCKS-1                    ; is there a drop on the screen already?
:       lda r_kind,y
        cmp #K_GREASE
        beq chance
        dey
        bpl :-
        lda hp                          ; none: whoever is nearly out gets one for sure
        beq :+
        cmp m_low
        bcc drop
        beq drop
:       lda players
        lsr
        bcs chance
        lda hp+1
        beq drop                        ; it brings the other dragon back
        cmp m_low
        bcc drop
        beq drop
chance: jsr random
        cmp m_drop
        bcc drop
        jsr random
        cmp m_shield
        lda #K_SHIELD
        bcc make
        jsr random
        cmp m_bomb
        bcs none
        ldy players                     ; a bomb: only for a dragon that is well and has room for it
:       dey
        bmi none                        ; (carry is set)
        lda bombs,y
        cmp #BOMBS_MAX
        bcs :-
        lda #BOMB_HP
        cmp hp,y
        bcs :-
        lda #K_BOMB
        bne make
drop:   lda #K_GREASE
make:   sta new_kind
        jsr set_kind
        lda #$50                        ; it drifts away slowly
        sta r_vl,x
        lda #0
        sta r_vh,x
        clc
none:   rts
.endproc

.proc explode                           ; slot X turns into an explosion, keeps X
        lda r_cy,x                      ; it must end before the band does
        ldy r_kind,x
        cpy #K_BIG
        bcs :+
        sta r_y,x
        lda slot_top,x
        adc #FIRST_Y + 3                ; carry is clear
        cmp r_y,x
        bcc :+
        lda r_y,x
:       jsr set_height
        lda #K_BOOM
        sta r_kind,x
        jsr burst_pictures
        jsr still
        lda #$88
        sta r_spinv,x
        lda #7
        sta r_col,x
        rts
.endproc

.proc big_break                         ; X = pair
        lda #0
        sta big_flash,x
        ldy #K_BIG
        jsr tally_shot
        lda #<SCORE_BIG
        sta tmp
        lda #>SCORE_BIG
        jsr add_score
        lda #4
        jsr boom
        lda pair_slot,x
        clc
        adc first_slot
        sta q
        lda #2
        sta q+1
half:   ldx q
        lda #4
        sta count
:       lda r_kind,x
        beq :+
        jsr explode
:       inx
        dec count
        bne :--
        lda q
        clc
        adc #SLOTS
        sta q
        dec q+1
        bne half
        sec                             ; two pieces fly on, one in each band
        sbc #2 * SLOTS
        tax
        jsr piece
        txa
        clc
        adc #SLOTS
        tax
piece:  lda r_kind,x
        beq left                        ; that corner has already left
        jsr maybe_item                  ; big ones hold grease as well, two chances
        bcc left
        jsr random
        and #1
        clc
        adc #K_MED1
        sta new_kind
        jsr set_kind
        lda r_xh,x
        clc
        adc #6
        cmp #X_GONE
        bcs :+
        sta r_xh,x
:       jsr random
        and #$3f
        jmp faster::plus
left:   rts
.endproc
