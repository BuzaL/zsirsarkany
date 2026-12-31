; ---------------------------------------------------------------------------
; The fifth round. The camera whirls around the black hole: the hole wanders over the whole picture, up and down as well,
; and small rocks come in from all four sides and fall into it. No big rocks, no pebbles, no planets. Everything gets
; faster and faster together with the music, for about a minute; who still flies at the end has survived.
; ---------------------------------------------------------------------------
VORTEX      = 4                 ; the stage
VX_SIZE     = 1                 ; which of the four holes: the larger ones leave no room for the dragons, and take too long to draw
VX_W        = HOLE1_W
VX_H        = HOLE1_H
VX_MOVES    = 8
VX_ALL_BARS = 40                ; the round, counted as in which_bar
.assert BAR_VORTEX_END = VX_ALL_BARS * 3 / 2, error, "the tune of the vortex has another length"
VX_BARS     = 13                ; bars for each of the three moves
VX_PHASE    = 3                 ; how far a move gets with each step of the hole
VX_REACH_X  = 10                ; the hole swallows a dragon whose middle is so near (2-pixel units)
VX_REACH_Y  = 15                ; (lines)
VX_GRAVITY  = 14                ; on a rock, to the side: 2 pixels / 256, every fourth frame
VX_FALL     = 7                 ; and up or down: 1/64 pixel. It loses a 16th of its speed at the same time: no more than 16 times this
VX_FASTEST  = 112               ; up or down: 1/64 pixel per frame
VX_ROCKS    = 7                 ; never more of them at once, with two dragons
VX_ROCKS_2  = 5
VX_PAUSE    = 8                 ; between two rocks, and as many 32nd notes more as m_step says
VX_FLASH    = 9                 ; frames of the flash in which a rock appears at the upper or lower edge

.macro vx_segment name
.ifdef TAPE
.segment name
.else
.segment "VORTEXB"
.endif
.endmacro
.macro vx_segment_a name                ; in front of the hole's picture
.ifdef TAPE
.segment name
.else
.segment "VORTEXA"
.endif
.endmacro
.macro vx_segment_r name                ; what stays in memory: then VORT is a block shorter on the disk, and GAME is not longer
.ifdef TAPE
.segment name
.else
.segment "LATE"
.endif
.endmacro
.ifndef TAPE
.segment "HOLEHEAD"                     ; HOLE begins with the place on the disk where ZONE begins (zone.s), VORTEX with that of FILM: the
next_file:    .res 2, 0                 ; loader does not know them. tools/zoneat.js writes track and sector into the image
              rts                       ; zone_frame_ and zone_map_ (zone.s): the first frame in which this comes over the zone's program puts
              .res 2, 0                 ; these there, and just then somebody may be on his way to them
              jmp draw_map
.segment "VORTEXA"
              .res 2, 0
.assert __PACKED_RUN__ = next_file, lderror, "track and sector must come first"
.assert hole1_packed = __VORTEXA_RUN__ + VORTEXA_SIZE && hole2_packed = __VORTEXB_RUN__, lderror, "VORTEXA and VORTEXB (cfg/game.cfg) must lie around the picture of the second hole"
.import __VORTEXA_RUN__, __VORTEXB_RUN__
VORTEXA_SIZE = $0183
.endif
.segment "TITLES"                       ; (there is some room; not cleared at the start)
vx_col:       .res 1            ; the hole's first column and row
vx_row:       .res 1
vx_phase:     .res 1
vx_moves:     .res 3            ; the three moves of this round
vx_beat:      .res 1            ; frames for its next step
vx_level:     .res 1            ; 0-15: how far the round is
vx_draw:      .res 1            ; quarters still to be drawn at its new place
vx_dx:        .res 1            ; its last step: 1, 0, $ff
vx_dy:        .res 1
vx_drift_x:   .res 2            ; how fast the picture moves under the camera: 2 pixels / 256, to the right
vx_drift_y:   .res 2            ; 1 pixel / 256, down

        vx_segment "BEHIND"
; The way of the hole: a sine for the columns, another one for the rows. Each move: speed and start of both; speed 0 = middle
vx_kx:        .byte 1, 0,  1,  1,  1,  1, 1, 1
vx_px:        .byte 0, 0,  0,  0,  8,  8, 0, 0
vx_ky:        .byte 0, 2,  1,  1,  1,  1, 2, 4
vx_py:        .byte 0, 0,  0, 16,  0, 16, 0, 0
;             to and fro, up and down, both diagonals, both circles, an eight, a zigzag
vx_columns:   .repeat 32, i             ; 16 + 16 * sine, without a sine in the assembler: a parabola is near enough
              .if i < 16
              .byte 16 + (16 * i * (16 - i) + 32) / 64
              .else
              .byte 16 - (16 * (i - 16) * (32 - i) + 32) / 64
              .endif
              .endrepeat
vx_rows:      .repeat 32, i
              .if i < 16
              .byte 8 + (8 * i * (16 - i) + 32) / 64
              .else
              .byte 8 - (8 * (i - 16) * (32 - i) + 32) / 64
              .endif
              .endrepeat
        vx_segment "LEVEL"
vx_beats:     .byte 8, 8, 8, 7, 7, 7, 7, 6, 6, 6, 6, 5, 5, 5, 5, 5      ; frames for a step, by vx_level
vx_step_x:    .byte $ff, $cc, $ab, $92, $80     ; 4 units for a step of 4, 5, 6, 7, 8 frames
vx_step_yl:   .byte <512, <410, <341, <293, <256
vx_step_yh:   .byte >512, >410, >341, >293, >256
vx_pull:      .byte $94, $80, $6c, $5a, $4c, $40, $36, $2e, $28, $22, $1e, $1a  ; on a dragon, by distance / 16

        vx_segment_a "EXTRA"
.proc vortex_start                      ; the round begins: instead of a planet
        lda #0
        sta vx_phase
        sta vx_level
        sta vx_draw
        jsr vx_still
        lda #16                         ; the middle
        sta vx_col
        lda #8
        sta vx_row
        jsr vx_place
        jsr random                      ; three different ones: 5 and 3 steps further
        and #VX_MOVES - 1
        sta vx_moves
        clc
        adc #3
        and #VX_MOVES - 1
        sta vx_moves+1
        jsr random
        and #2
        clc
        adc vx_moves+1
        adc #1
        and #VX_MOVES - 1
        sta vx_moves+2
        lda #PLANET_GONE
        sta planet_at
        rts                             ; (the hole itself comes when the name of the round has gone: new_bar)
.endproc

; On the disk nearly all of this is a file of its own, VORTEX: its program and the one size of the hole that it needs, in the place where HOLE is
; in the other rounds (tools/vortex.js puts it together). It is wished for when the round before is won, or when a game
; begins here (not in the menu: there the show of the high scores and the opening picture take turns). If the disk is not ready with it, the round waits: the dragon flies in front of a bar, as between a film and the game
; (src/film/kernel.s), and the music goes on. When nothing comes, a disk blinks on the screen until it is there again; then the round begins by itself.
; The other rounds do the same if HOLE is not there and the disk is missing, at their beginning or when the hole is due (hole_due). RUN/STOP: the menu.
.segment "EXTRA"
.ifndef TAPE
WAIT_ROW  = 13
WAIT_Y    = 143                 ; the dragon at its height
WAIT_LEFT = SHIP_MIN_X / 4 - 2  ; the bar begins in column 2, where the dragon's tail is
.proc hole_wanted                       ; called by play_on; if the hole is not there it does not return
        ldx disk_have
        cpx disk_want
        beq out
        lda stage                       ; there is time until it is due, but not if there is no disk, or in the middle of a round
        eor #VORTEX
        bne :+
        sta disk_end                    ; (all of this file, whatever has been wanted before)
        beq wait
:       lda back_part
        and disk_alive
        ora disk_missing
        beq out
wait:   pla
        pla
        jsr hide_all
        lda #WAIT_Y
        sta ship_y
        lda #M_DEMO
        sta ship_mode
        lda #S_LOAD
        sta state
out:    rts
.endproc
.proc load_frame
        lda stop_key
        bne menu
        lda disk_have
        cmp disk_want
        beq go
        lda disk_alive
        bne :+
        lda disk_missing                ; a drive that cannot run our program, or none at all
        beq menu
        lda frame                       ; every five seconds: is it there now?
        bne :+
        lda disk_want
        jsr disk_fetch
:       jsr disk_sign
        lda disk_missing                ; the disk answers: the first stages have time until the hole is due
        ora back_part
        bne :+
        lda stage
        cmp #VORTEX
        bne go
:       lda frame                       ; a block takes half a second, and the dragon two pixels every other frame
        and #1
        bne still
        lda disk_file
        cmp disk_want
        bne still
        lda disk_to+1                   ; from $DF on 8 pages to come: eight steps each; HOLE has 19: four each
        sec
        sbc #>(__PACKED_RUN__ - 2)
        ldx stage
        cpx #VORTEX
        bcc :+
        asl
:       asl
        asl
        adc #SHIP_MIN_X - 1
        cmp ship_xh
        bcc still
        inc ship_xh
        lda ship_xh
        lsr
        lsr
        tay
        lsr
        lsr
        tax
        lda #CH_BEAM + 4
        sta SCREEN + WAIT_ROW*40 - WAIT_LEFT,y
        lda bar_ink - 1,x
        sta COLOURS + WAIT_ROW*40 - WAIT_LEFT,y
still:  jmp update_others
go:     jmp play_on
menu:   jmp to_menu
.endproc
.segment "CODE"
.proc hole_due                          ; a new bar: the hole should be there now, but there is no disk. Wait, then this part of the song from its beginning
        lda bar
        cmp #HOLE_BAR
        bcc out
        lda disk_missing
        beq out
        lda hole_shown
        bpl out
        lda disk_have
        cmp #FILE_HOLE
        beq out
        cmp #FILE_VORTEX
        beq out
        cmp #FILE_ZONE                  ; (the last hole is still there)
        beq out
        pla
        pla
        lda #1
        sta back_part
        jsr menu_music
        jmp play_on
out:    rts
.endproc
; a disk, made of whole characters, blinks as long as it is missing
SIGN_ROW = 4
SIGN_W   = 9
SIGN_H   = 8
.proc disk_sign
        lda #SIGN_H - 1
        sta tmp
row_:   lda tmp
        clc
        adc #SIGN_ROW
        jsr row_a
        lda tmp
        asl
        tax
        lda sign,x                      ; nine bits: the sleeve
        sta tmp+1
        lda sign+1,x
        sta tmp+2
        ldy #(40 - SIGN_W) / 2
cell:   lda #0
        asl tmp+2
        rol tmp+1
        bcc put
        lda disk_missing
        beq put
        lda frame
        and #$20
        beq put
        lda #CH_BLOCK
put:    sta (p),y
        lda tmp                         ; the label on top
        cmp #3
        lda #12
        bcs :+
        cpy #(40 - SIGN_W) / 2 + 1
        bcc :+
        cpy #(40 - SIGN_W) / 2 + 7
        bcs :+
        lda #1
:       sta (r),y
        iny
        cpy #(40 - SIGN_W) / 2 + SIGN_W
        bne cell
        dec tmp
        bpl row_
        rts
.endproc
sign:   .byte %11111111, %10000000
        .byte %11111111, %00000000              ; (the notch)
        .byte %11111111, %10000000
        .byte %11111111, %10000000
        .byte %11110111, %10000000              ; the hole in the middle
        .byte %11111111, %10000000
        .byte %11110111, %10000000              ; where the head reads
        .byte %11110111, %10000000
.segment "RODATA"
bar_ink:      .byte 9, 2, 8, 10, 7, 7
.endif

        vx_segment_a "CODE2"
.proc vx_still                          ; the camera stands still
        lda #0
        sta vx_drift_x
        sta vx_drift_x+1
        sta vx_drift_y
        sta vx_drift_y+1
        rts
.endproc

        vx_segment_a "EXTRA"
.proc vx_place                          ; where the hole is, for everything that asks
        lda vx_col
        clc
        adc #VX_W / 2
        sta hole_mid
        lda vx_col
        asl
        asl
        clc
        adc #12 + VX_W * 2
        sta hole_x
        lda vx_row
        asl
        asl
        asl
        clc
        adc #VX_H * 4
        jmp hole_height
.endproc
.segment "CODE"
.proc hole_height                       ; A = line of its middle, counted from the top of the picture
        sta hole_y
        clc
        adc #HOLE_MIDDLE - HOLE_Y
        sta hole_high
        lda hole_y
        lsr
        lsr
        lsr
        sta hole_line
        rts
.endproc

        vx_segment_a "EXTRA"
.proc vortex_moves                      ; every frame: the way of the hole
        lda hole_shown
        bmi :+
        lda vx_draw                     ; not before the last step is on the screen
        bne :+
        ldx vx_beat
        jsr step_due                    ; (stages.s)
        bcs :++
:       rts
:
        lda bar                         ; how far is it? 40 bars -> 0-15
        cmp #VX_ALL_BARS
        bcs @end
        sta tmp
        asl
        adc tmp
        lsr
        lsr
        lsr
        .byte $2c                       ; skips the next instruction
@end:   lda #15
        sta vx_level
        tax
        lda vx_beats,x
        sta vx_beat
        lda vx_phase
        clc
        adc #VX_PHASE
        sta vx_phase
        lda bar                         ; which of the three moves?
        ldy #0
        cmp #VX_BARS
        bcc :+
        iny
        cmp #2 * VX_BARS
        bcc :+
        iny
:       ldx vx_moves,y
        jsr behind
        lda vx_kx,x                     ; where should it be now?
        ldy vx_px,x
        jsr along_sine
        lda vx_columns,y
        ldy vx_col
        jsr one_step
        php
        tay
        sec
        sbc vx_col
        sta vx_dx
        sty vx_col
        lda vx_ky,x
        ldy vx_py,x
        jsr along_sine
        lda vx_rows,y
        ldy vx_row
        jsr one_step
        php
        tay
        sec
        sbc vx_row
        sta vx_dy
        sty vx_row
        jsr front_again
        jsr vx_still                    ; everything else drifts with it
        lda vx_beat
        sec
        sbc #4
        tay
        plp
        beq sideways                    ; Z: no step; carry: down
        bcc :+
        lda vx_step_yl,y
        sta vx_drift_y
        lda vx_step_yh,y
        sta vx_drift_y+1
        bne sideways
:       lda #0
        sbc vx_step_yl,y                ; (one less does not matter)
        sta vx_drift_y
        lda #0
        sbc vx_step_yh,y
        sta vx_drift_y+1
sideways:
        plp
        beq placed
        lda vx_step_x,y
        bcs :+
        eor #$ff
        dec vx_drift_x+1                ; (to the left: $ffxx)
:       sta vx_drift_x
placed: jsr vx_place
        lda #4
        sta vx_draw
out:    rts
along_sine:                             ; A = speed, Y = start -> Y = place in the table; keeps X
        sty tmp
        tay
        beq middle
        lda vx_phase
        lsr
        lsr
        lsr
        sta tmp+1
        lda tmp
:       clc
        adc tmp+1
        dey
        bne :-
        and #31
        tay
        rts
middle: ldy #0
        rts
one_step:                               ; Y towards A by one; A = the new one. Z set: it is there already, carry: it grows
        sta tmp
        cpy tmp
        beq @there
        bcc @more
        dey
        tya
        ldy #1                          ; Z clear
        clc
        rts
@more:  iny
        tya
        ldy #1
        sec
        rts
@there: tya
        ldy #0
        rts
.endproc

        vx_segment "CODE2"
.proc vortex_draw                       ; when there is time: a quarter of the hole at its new place
        lda vx_draw
        beq :+
        lda ready
        bne :++
:       rts
:
again:  dec vx_draw                     ; 3, 2: upper and lower half in the still picture, from which shots take what was behind
        lda vx_draw                     ; them, 1, 0: on the screen
        cmp #2
        bcc :+
        inc hidden                      ; (all pointers lead to the still picture)
:       lsr
        ldx #0
        ldy #0
        bcs :+
        ldy #VX_H / 2 * VX_W
        ldx #VX_H / 2
:       tya                             ; its characters
        clc
        adc h_map_lo + VX_SIZE
        sta q
        sta u
        lda h_map_hi + VX_SIZE
        adc #0
        sta q+1
        adc #8                          ; the colours: in the next character set
        sta u+1
        txa
        clc
        adc vx_row
        tax
        ldy vx_dy                       ; the row it has left
        beq rows
        bmi from_below
        cpx vx_row
        bne rows
        dex
        jsr empty_row
        inx
        bne rows                        ; always
from_below:
        cpx vx_row
        beq rows
        txa
        pha
        clc
        adc #VX_H / 2
        tax
        jsr empty_row
        pla
        tax
rows:   lda #VX_H / 2
        sta count
row:    jsr at_column
        ldy vx_dx                       ; the column it has left
        beq cells
        bpl :+
        ldy #VX_W
        jsr empty_cell
        jmp cells
:       ldy #0                          ; (one character to the left)
        dec p
        dec r
        lda p
        cmp #$ff
        bne :+
        dec p+1
        dec r+1
:       jsr empty_cell
        inc p
        inc r
        bne cells
        inc p+1
        inc r+1
cells:  ldy #VX_W - 1
        .repeat ::VX_W, i
        lda (q),y
        sta (p),y
        lda (u),y
        sta (r),y
        .if i < ::VX_W - 1
        dey
        .endif
        .endrepeat
        lda q
        clc
        adc #VX_W
        sta q
        sta u
        bcc :+
        inc q+1
        inc u+1
:       inx
        dec count
        beq :+
        jmp row
:       lda #0
        sta hidden
        lda vx_draw                     ; both halves on the screen in the same frame, or it would look torn
        cmp #1
        bne :+
        jmp again
:       rts
at_column:                              ; p, r = column vx_col of row X, tmp = the colour of its stars; keeps X
        lda row_colour,x
        sta tmp
        lda row_lo,x
        clc
        adc vx_col
        sta p
        sta r
        lda row_hi,x
        adc #0
        ldy hidden
        bne :+
        sta p+1
        adc #>(COLOURS - SCREEN)
        sta r+1
        rts
:       adc #>(STILL - SCREEN)
        sta p+1
        adc #>(STILL_COLOURS - STILL)
        sta r+1
        rts
empty_cell:
        lda #0
        sta (p),y
        lda tmp
        sta (r),y
        rts
empty_row:
        jsr at_column
        ldy #VX_W - 1
:       jsr empty_cell
        dey
        bpl :-
        rts
.endproc
; --- rocks --------------------------------------------------------------------------------
; They live in the places of the bands like all others and pass from band to band like those that fly at an angle (rocks.s,
; "cross"), only faster: here they are moved up and down, rocks_update moves them sideways. In this round
;   r_amp = speed downwards (1/64 pixel, signed), r_wob = its fraction, r_wobv = 0, r_dir = never 0
        vx_segment "LATE"
.proc vortex_rocks                      ; every frame, in front of rocks_update
        ldx #ROCKS-1
next:   lda r_kind,x
        beq skip
        cmp #K_BIG
        bcc fly
        cmp #K_GREASE                   ; what can be picked up falls like a rock, except the one that a dragon is pulling
        bcc skip
        cpx magnet
        bne fly
skip:   dex
        bpl next
        rts
fly:    lda r_dir,x                     ; a new one (the rest of a medium rock, for instance)
        bne :+
        sta r_amp,x
        sta r_wob,x
        lda r_cy,x
        sta r_y,x
        lda #1
        sta r_dir,x
:       lda #0
        sta r_wobv,x
        lda r_base,x                    ; the flash is over: a rock
        cmp #SPR_EXPLOSION
        bne :+
        lda r_frame,x
        beq :+
        ldy r_kind,x
        jsr set_pictures
        lda #0
        sta r_frame,x
        lda #$60
        sta r_spinv,x
:       txa                             ; a quarter of them in every frame falls towards the hole
        eor frame
        and #3
        bne :+
        lda r_kind,x                    ; what can be picked up only half as much: there has to be a chance to get it
        cmp #K_GREASE
        lda frame
        and #4
        beq @falls
        bcs :+
@falls: jsr vortex_falls
        lda r_kind,x
        beq skip
:       lda r_xl,x                      ; the camera
        clc
        adc vx_drift_x
        sta r_xl,x
        lda r_xh,x
        adc vx_drift_x+1
        sta r_xh,x
        lda r_amp,x                     ; its own speed * 4 and the camera's: tmp+1 = whole lines
        ldy #0
        cmp #$80
        bcc :+
        dey
:       sty tmp+1
        asl
        rol tmp+1
        asl
        rol tmp+1
        clc
        adc vx_drift_y
        sta tmp
        lda tmp+1
        adc vx_drift_y+1
        sta tmp+1
        lda r_wob,x
        clc
        adc tmp
        sta r_wob,x
        lda tmp+1
        adc #0
        bne :+
        jmp moved
:       bmi upwards
        ldy #1
        bne :+
upwards:
        eor #$ff
        clc
        adc #1
        ldy #$ff
:       sta count
        lda r_link,x                    ; in two bands it can only go on the way it has begun
        bne :+
        tya
        sta r_dir,x
:       lda r_y,x                       ; --- the fast way: it stays between the borders ---
        sec
        sbc slot_top,x
        ldy r_dir,x
        bmi @up
        clc
        adc count
        ldy r_link,x
        bne :+
        cmp #LEAVE_AT
        bcc @fast
        bcs @slow
:       cmp #BAND_H + FIRST_Y
        bcc @fast
        bcs @slow
@up:    sec
        sbc count
        ldy r_link,x
        bne :+
        cmp #FIRST_Y + 1
        bcs @fast
        bcc @slow
:       clc                             ; (signed)
        adc #64
        cmp #64 + LEAVE_AT - BAND_H + 1
        bcc @slow
        sbc #64
@fast:  clc
        adc slot_top,x
        sta r_y,x
        sta r_cy,x
        jmp moved
@slow:  lda r_dir,x                     ; --- line by line ---
        sta tmp+2
        lda r_wob,x                     ; (cross wants to count itself)
        pha
line:   jsr cross::step_now
        lda r_kind,x                    ; the next band has taken over?
        beq over
        lda r_dir,x
        cmp tmp+2
        bne bounced
        dec count
        bne line
bounced:
        pla
        sta r_wob,x
        lda r_dir,x
        cmp tmp+2
        beq moved
        jsr vx_swap                     ; the place in the next band was taken
moved:  lda pending
        bmi :+
        stx save_x
        jsr join_band                   ; it reaches into the next band
        ldx save_x
:
        lda r_link,x
        beq done
        jsr other_band                  ; both copies alike: what changes here
        lda r_xl,x
        sta r_xl,y
        lda r_xh,x
        sta r_xh,y
        lda r_vl,x
        sta r_vl,y
        lda r_vh,x
        sta r_vh,y
        lda r_y,x
        sta r_y,y
        sta r_cy,y
        lda r_amp,x
        sta r_amp,y
done:   jmp skip
over:   lda tmp+2                       ; X = where it lives now
        jsr other_band::with
        pla
        sta r_wob,y
        jmp skip
.endproc

        vx_segment "LATE2"
.proc vx_swap                           ; rock X has bounced: is there another place where the next band is free, too?
        lda tmp+2
        sta r_dir,x
        ldy #SLOTS
        asl
        bcc :+
        ldy #<-SLOTS
:       sty tmp                         ; to the next band
        txa
        clc
        adc tmp
        cmp #ROCKS
        bcs edge                        ; there is none
        txa                             ; the first place of its band
        ldy #0
:       cmp #SLOTS
        bcc :+
        sbc #SLOTS
        iny
        bne :-
:       lda band_slot,y
        clc
        adc first_slot
        tay
try:    lda r_kind,y
        bne no
        tya
        pha
        clc
        adc tmp
        tay
        lda r_kind,y
        beq found
        pla
        tay
no:     iny
        tya                             ; the end of the band?
        sec
:       sbc #SLOTS
        beq turn
        bcs :-
        bcc try
found:  pla
        tay
        jsr copy_rock
        lda r_kind,x
        sta r_kind,y
        lda #0
        sta r_kind,x
        sta r_link,y
        tya
        tax
        rts
edge:
turn:   lda #0                          ; it turns round
        sec
        sbc r_amp,x
        sta r_amp,x
        rts
.endproc

        vx_segment "HOLECODE"                        ; comes and goes with the pictures of the hole: only for rounds in which it is there
.proc vortex_falls                      ; rock X is pulled; keeps X
        jsr vx_damp
        lda hole_x
        sec
        sbc #6
        sbc r_xh,x
        bcs right
        eor #$ff                        ; the hole is on its left
        adc #1
        sta tmp
        lda #VX_GRAVITY
        jsr faster
        jmp level
right:  sta tmp
        lda r_vl,x                      ; (carry is set)
        sbc #VX_GRAVITY
        sta r_vl,x
        bcs level
        dec r_vh,x
level:  lda hole_high                   ; (a dragon's height: ten lines above the middle, as with a rock)
        sec
        sbc r_cy,x
        bcs below
        eor #$ff
        adc #1
        sta tmp+1
        lda r_amp,x                     ; (carry is clear)
        sbc #VX_FALL - 1
        cmp #<-VX_FASTEST
        bcs set
        cmp #$80
        bcc set
        bcs near
below:  sta tmp+1
        lda r_amp,x
        clc
        adc #VX_FALL
        cmp #VX_FASTEST
        bcc set
        cmp #$80
        bcc near
set:    sta r_amp,x
near:   lda tmp                         ; swallowed?
        cmp #8
        bcs out
        lda tmp+1
        cmp #15
        bcs out
        lda hole_shown
        bmi out
        jsr unlink
        lda #K_FREE
        sta r_kind,x
out:    rts
.endproc

        vx_segment "LATE"
.proc vortex_spawn                      ; once per 32nd note: a new rock from any side
        dec until_rock
        beq :+
out:    rts
:       lda #VX_PAUSE                   ; the more the mode wants and the further it is, the more there are
        clc
        adc m_step
        sta tmp
        lda vx_level
        lsr
        eor #$ff
        sec
        adc tmp
        cmp #3
        bcs :+
        lda #3
:       sta tmp                         ; half as many again: that much faster than the game is its tune
        lsr
        clc
        adc tmp
        sta until_rock
        lda hole_shown                  ; the hole first
        bmi out
        ldy #VX_ROCKS                   ; not more than the computer can move in time
        lda first_slot
        beq :+
        ldy #VX_ROCKS_2
:       ldx #ROCKS-1
@count: lda r_kind,x
        beq :+
        cmp #K_BIG
        bcs :+
        dey
        beq out
:       dex
        bpl @count
        jsr random
        ldy #K_SMALL
        and #7
        bne :+
        ldy #K_MED1
:       sty new_kind
        jsr random
        lsr
        bcs above_below                 ; --- from the left or the right, in any band: the farther the hole is, the more often ---
:       jsr random
        and #7
        cmp #BANDS
        bcs :-
        tay
        jsr free_slot
        bcs none
        jsr random
        and #127
        adc #26
        cmp hole_x
        lda #X_RIGHT
        bcs :+
        lda #0
:       pha
        jsr set_kind
        pla
        jmp aim
above_below:
        jsr random                      ; --- at the upper or lower edge, in the same way ---
        lsr
        adc #70
        cmp hole_high
        ldy #0
        bcc :+
        ldy #BANDS-1
:       jsr free_slot
        bcs none
        jsr set_kind
        lda #SPR_EXPLOSION              ; it appears in a flash
        sta r_base,x
        sta r_ptr,x
        lda #1
        sta r_step,x
        lda #2
        sta r_span,x
        lda #256 / VX_FLASH
        sta r_spinv,x
        cpx #ROCKS - SLOTS
        bcc :+
        lda r_y,x                       ; as low as it can
        adc #7                          ; carry is set
        sta r_y,x
        sta r_cy,x
:       jsr random
        and #127
        adc #22
        bne aim                         ; always
none:   rts
aim:    sta r_xh,x                      ; --- towards the hole: the distance / 128, 1.5 / 128 ... per frame ---
        lda vx_level
        lsr
        lsr
        clc
        adc #3
        adc hard_lap
        sta count                       ; halves
        lda #0
        sta r_xl,x
        sta r_wob,x
        sta r_wobv,x
        sta tmp+1
        lda r_xh,x                      ; r_v = so much to the left: where it is - where the hole is
        clc
        adc #6
        sec
        sbc hole_x
        sta tmp
        lda #0
        sbc #0
        sta tmp+1
        lda #0
        sta r_vl,x
        sta r_vh,x
:       lda r_vl,x
        clc
        adc tmp
        sta r_vl,x
        lda r_vh,x
        adc tmp+1
        sta r_vh,x
        dec count
        bne :-
        lda hole_high                   ; the same up or down, in 1/64 pixels: about half of the distance
        sec
        sbc r_cy,x
        ror
        eor #$80                        ; (signed half)
        sta r_amp,x
        lda #1
        sta r_dir,x
        rts
.endproc

.segment "LEVEL"                        ; (some room there)
.proc vx_mercy                          ; the pull A by the setting "red zone", as in stage 4: half of it from "easy" on, five eighths with "normal",
        ldy m_front                     ; three quarters with "hard". With all of it nobody gets away again who has gone near the hole for some grease. Changes Y
        cpy #48
        bcc out
        lsr
        cpy #80
        bcs out
        sta tmp+2                       ; a half
        lsr                             ; and a quarter
        cpy #64
        bcc :+
        lsr                             ; or an eighth
:       adc tmp+2                       ; (the bit that has gone rounds it)
out:    rts
.endproc
        vx_segment "LATE"
.proc vortex_pull                       ; dragon X; keeps X
        lda hole_shown
        bpl :+
        rts
:
        jsr hole_up                 ; how far? The larger one of both distances, in 2-pixel units
        php
        lsr
        sta tmp
        jsr hole_side
        php
        sta tmp+1
        cmp tmp
        bcs :+
        lda tmp
:       lsr
        lsr
        lsr
        lsr
        tay
        lda vx_level                    ; stronger and stronger
        asl
        asl
        adc vx_level                    ; * 5 (carry is clear)
        adc vx_pull,y
        bcc :+
        lda #$ff
:       jsr vx_mercy
        sta tmp+2
        ldy tmp+1
        plp
        bcs left
        cpy #2                          ; (there)
        bcc sideways
        lda ship_xl,x
        clc
        adc tmp+2
        sta ship_xl,x
        bcc sideways
        inc ship_xh,x
        bcs sideways
left:   cpy #2
        bcc sideways
        lda ship_xl,x
        sbc tmp+2
        sta ship_xl,x
        bcs sideways
        dec ship_xh,x
sideways:
        ldy #2                          ; twice as many lines
:       plp
        php
        lda tmp
        beq level
        bcs up
        lda ship_yl,x
        adc tmp+2
        sta ship_yl,x
        bcc level
        inc ship_y,x
        bcs level
up:     lda ship_yl,x
        sbc tmp+2
        sta ship_yl,x
        bcs level
        dec ship_y,x
level:  dey
        bne :-
        plp
out:    rts
.endproc

        vx_segment "CODE2"
.proc vortex_far                        ; A = how far dragon X is from the hole: the larger one of both distances, 2-pixel units
        jsr hole_up
        lsr
        sta tmp
        jsr hole_side
        cmp tmp
        bcs :+
        lda tmp
:       rts
.endproc
        vx_segment "CODE2"
.proc vortex_eats                       ; is dragon X in the hole? Carry set: no. Keeps X
        lda hole_shown
        bmi no
        jsr hole_side
        cmp #VX_REACH_X
        bcs no
        jsr hole_up
        cmp #VX_REACH_Y
        rts
no:     sec
        rts
.endproc

.ifdef TAPE                             ; (room)
.segment "LATE2"
.else
.segment "LATE"
.endif
.proc magnet_range                      ; in the vortex the hole is stronger: a dragon has to come nearer to things
        ldx #MAGNET_X
        ldy #MAGNET_Y
        lda stage
        cmp #VORTEX
        bne :+
        ldx #MAGNET_X * 3 / 4
        ldy #MAGNET_Y * 3 / 4
:       stx attract::reach_x
        sty attract::reach_y
        rts
.endproc
        vx_segment "HOLECODE"
.proc vx_damp                           ; rock X loses a 16th of its speed: without that most of them fly past the hole or
        lda r_vl,x                      ; round it, and seem to be fixed to it, since the camera moves both. Keeps X
        sta tmp
        lda r_vh,x
        ldy #4
:       cmp #$80
        ror
        ror tmp
        dey
        bne :-
        sta tmp+1
        lda r_vl,x
        sec
        sbc tmp
        sta r_vl,x
        lda r_vh,x
        sbc tmp+1
        sta r_vh,x
        lda r_amp,x
        ldy #4
:       cmp #$80
        ror
        dey
        bne :-
        sta tmp
        lda r_amp,x
        sec
        sbc tmp
        sta r_amp,x
        rts
.endproc
