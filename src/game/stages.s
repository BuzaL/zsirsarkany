; ---------------------------------------------------------------------------
; What is special about a round. Every round plays the same song; "stage" says what is different:
;   0  the first round: the hole comes, but no red front; who still flies at the end has survived
;   1  rocks fly more to and fro and come closer together
;   2  until the hole comes, rocks fly in waves: fast rows of them in some of the lanes
;   3  the hole itself flies through the picture, from right to left: pass it above or below, and turn
;      round again behind it. No red front.
;   4  the camera whirls around the hole, rocks come from all sides: see vortex.s
; After the last round it begins again with the first; "lap" counts that.
; ---------------------------------------------------------------------------
STAGES      = 5
LAPS        = 3                 ; after so many the game is won. Each of them can be chosen on the page of settings
WAVE_BAR    = 4                 ; first bar with waves
EARLY_BARS  = 2                 ; stage 3: rocks begin to fall that long before the hole can be seen
HOLE_PACE   = 15                ; stage 3: frames for one column of the hole's way (with 13 it took 15 or 16, because it was held up)
HOLE_PULL   = <320              ; stage 3: the higher, the stronger it pulls: this - 3 * m_front
HOLE_LARGE  = $60               ; hole_pull from the bar on with which the hole has its last size
HOLE_TOP    = 2                 ; stage 3: empty rows above the picture of the largest hole
HOLE_FULL   = 9                 ; so many of its 14 rows have something in them
HOLE_ROWS   = 3                 ; so many of them are drawn in one frame, in the still picture
HOLE_READY  = HOLE_FULL / HOLE_ROWS                             ; frames for all of them
HOLE_FIRST  = 12 - HOLE3_H/2 + HOLE_TOP                         ; their first row on the screen
HOLE_BEAM   = HOLE_FIRST*8 + 51 - 60                             ; from this line on there is not enough time to draw them before the beam comes
HOLE_CELLS  = CHARSET + $800 + (DYN + HOLE3_CHARS)*8 + HOLE_TOP*HOLE3_W ; and in the map (MAPS in hole.s)
.assert HOLE3_W = 14 && HOLE3_H = 14 && HOLE_FULL = 3 * HOLE_ROWS, error, "another hole: look at hole_moves"

.segment "ZEROPAGE": zeropage
stage:        .res 1
fall_way:     .res 1            ; where rocks fall to: 0 = nowhere (they fly left), 1 = right, 2 = left
.segment "NEAR"
wave_flip:    .res 1            ; bit 7: upside down
wave_speed:   .res 2
wave_colour:  .res 1
wave_kind:    .res 1
.segment "BSS"

.segment "RODATA"
; Lanes of one row of rocks after the other: bit 0 = the top lane; ME = the lane of a dragon; 0 = none. END ends a wave.
ME   = $40
END  = $80
waves:
wave_a:       .byte ME, ME, ME, ME, END                         ; at you
wave_b:       .byte 1, 2, 4, 8, 16, 32, END                     ; stairs
wave_c:       .byte %110111, 0, %111101, 0, %101111, END        ; walls with a gap
wave_d:       .byte %100001, %110011, %110011, %100001, END     ; a tunnel
wave_e:       .byte %010101, 0, %101010, 0, %010101, END        ; a comb
wave_f:       .byte %010010, %010010, %010010, %010010, END     ; two trains
wave_g:       .byte %001100, %010010, %100001, END              ; an arrow
wave_h:       .byte ME, %001100, ME, %001100, ME, END           ; at you and through the middle
wave_starts:  .byte wave_a-waves, wave_b-waves, wave_c-waves, wave_d-waves, wave_e-waves, wave_f-waves, wave_g-waves, wave_h-waves

.segment "CODE2"
.proc stage_start                       ; a round begins
        lda round
        ldy #0
:       cmp #STAGES
        bcc :+
        sbc #STAGES
        iny
        bne :-                          ; always
:       sta stage
        sty lap
        sta set_stage                   ; the menu will offer what was reached
        cpy #LAPS
        bcc :+
        ldy #LAPS - 1
:       sty set_lap
        lda #0
        sta fall_way
        sta hole_wait
        sta hole_rows
        lda #wave_a - waves + 4         ; an END: so the first wave is chosen at random
        sta wave_at
        rts
.endproc

.proc stage_music                       ; its song from the beginning
        lda stage
        sei
        jsr music_part
        jsr stage_scale
        beq :+
        lda #1                          ; so that it does not end too soon, the field is played twice
        sta music_again
:       cli
        rts
.endproc
.include "faster.s"
.segment "CODE2"

.proc stage_bar                         ; a new bar; "part" is right already
        lda stage
        cmp #VORTEX
        beq no
        cmp #3
        lda bar
        bcc :+
        cmp #HOLE_BAR - EARLY_BARS
        bcc no
        lda fall_way                        ; (2: hole_moves has found that it is on the left)
        bne no
        beq begins
:       cmp #HOLE_BAR
        bcc no
begins: lda #1
        sta fall_way
no:     rts
.endproc

.proc wave_spawn                        ; once per 32nd note
        dec until_rock
        beq :+
        rts
:       lda #WAVE_STEP                  ; the more rocks the mode wants, the closer they are
        clc
        adc m_step
        sta until_rock
        ldx wave_at
        inc wave_at
        lda waves,x
        bmi new
        beq no
        cmp #ME
        bne lanes
        jsr some_height                 ; which dragon?
        sbc #BAND_TOP - 8
        ldx #1
:       sbc #BAND_H                     ; 1, 2, 4 ... for its lane
        bcc :+
        pha
        txa
        asl
        tax
        pla
        jmp :-
:       txa
        bcc ready_                      ; always
lanes:  bit wave_flip
        bpl ready_
        ldx #BANDS                      ; upside down
        sta tmp
:       lsr tmp
        rol
        dex
        bne :-
        and #$3f
ready_: sta wave_row
        ldy #BANDS-1
lane:   sty band
        lda wave_row
        and lane_bit,y
        beq next
        jsr free_slot
        bcs next
        lda wave_kind
        sta new_kind                    ; (others use it too)
        jsr make_rock
        lda wave_speed                  ; all alike, and straight on
        sta r_vl,x
        lda wave_speed+1
        sta r_vh,x
        jsr with_song
        lda wave_colour
        sta r_col,x
        jsr still
        sta r_xl,x
next:   ldy band
        dey
        bpl lane
no:     rts
new:    lda #WAVE_PAUSE                      ; time to breathe
        sta until_rock
        jsr random
        sta wave_flip
        and #7
        tay
        lda wave_starts,y
        sta wave_at
        jsr random
        cmp #WAVE_MEDIUM
        lda #K_SMALL
        bcs :+
        lda #K_MED1
:       sta wave_kind
        jsr rock_colour
        sta wave_colour
        jsr random_64                   ; 2 pixels per frame and more
        and m_speed
        adc m_extra
        clc
        adc tempo_push
        sta wave_speed
        lda #0
        adc #1
        sta wave_speed+1
        rts
lane_bit: .byte 1, 2, 4, 8, 16, 32
.endproc
wave_row:     .res 1
.segment "BSS"

.segment "LATE"
; --- stage 3: the hole on its way --------------------------------------------------------
.proc hole_moves                        ; first of all in every frame: then it is on the screen before the beam comes there, all of it at once
        lda hole_rows
        cmp #HOLE_FULL                  ; not before hole_prepare is ready (so it is on its way, too)
        bne no
        lda $d012                       ; after a late frame the beam may be on its way through these rows: then in the next frame
        sbc #HOLE_BEAM                  ; (carry is set)
        cmp #HOLE_FIRST*8 + 51 + HOLE_FULL*8 - HOLE_BEAM
        bcc no
        ldx #HOLE_PACE
        jsr step_due
        bcc no
        dec hole_to
        jsr hole_columns
        ldx #3
third:                                  ; rows 0, 3, 6, then 1, 4, 7, then 2, 5, 8
        .repeat 3, i
        lda STILL + (HOLE_FIRST + 3*i)*40,y
        sta SCREEN + (HOLE_FIRST + 3*i)*40,y
        lda STILL_COLOURS + (HOLE_FIRST + 3*i)*40,y
        sta COLOURS + (HOLE_FIRST + 3*i)*40,y
        .endrepeat
        dey
        cpy tmp
        bne third
        lda tmp+1
        clc
        adc #40
        sta tmp+1
        tay
        lda tmp                         ; (it may be 255)
        adc #40
        sta tmp
        dex
        bne third
        stx hole_rows
        lda hole_to
        cmp #<(-HOLE3_W)
        bne :+
        stx hole_wait                   ; it has gone
        dex
        stx hole_shown
no:     rts
:       jmp hole_place
.endproc

.proc hole_prepare                      ; every frame: before the next step the hole is drawn at its next place, a part of it in each frame, only in the
        lda hole_wait                   ; still picture. Not earlier than necessary: shots bring back what is there
        beq no
        lda frame
        sec
        sbc hole_time
        cmp #HOLE_PACE - HOLE_READY - 1
        bcc no
        lda hole_rows
        cmp #HOLE_FULL
        bcs no                          ; A = 14 * A: the beginning of this row in its map
        asl
        sta tmp
        asl
        asl
        asl
        sec
        sbc tmp                         ; (carry stays set)
        sbc hole_to                     ; Y will be a column of the screen, so the map begins that much further left
        clc
        adc #41                         ; (40 - its next column = 1 ... 54, with the rows no more than 138)
        clc
        adc #<(HOLE_CELLS - 40)
        sta q
        sta u
        lda #>(HOLE_CELLS - 40)
        adc #0
        sta q+1
        adc #8                          ; the colours: in the next character set
        sta u+1
        lda #HOLE_ROWS
        sta count
        dec hole_to                     ; (only in here)
row:    jsr hole_row
        lda q
        clc
        adc #HOLE3_W
        sta q
        sta u
        bcc :+
        inc q+1
        inc u+1
:       inc hole_rows
        dec count
        bne row
        inc hole_to
no:     rts
.endproc


.ifdef CART
.segment "LATE"                         ; (room)
.else
.segment "CODE"
.endif
.proc hole_row                          ; one row of the hole in the still picture
        lda hole_rows
        clc
        adc #HOLE_FIRST
        tax
        jsr row_pointers
        jsr hole_columns
        bcs cells
        lda #0                          ; the column that it leaves
        sta (bk),y
        lda row_colour,x
        sta (bc),y
        dey
cells:  cpy tmp
        beq out
cell:   lda (q),y
        sta (bk),y
        lda (u),y
        sta (bc),y
        dey
        cpy tmp
        bne cell
out:    rts
.endproc
.ifdef TAPE
.segment "CODE2"
.else
.segment "HOLECODE"                     ; (CODE is full. Nobody needs it without the hole)
.endif
.proc hole_columns                      ; the hole at hole_to: tmp = the column in front of its first one that can be seen, Y = tmp+1 = its last
        ldy hole_to                     ; one or, with the carry clear, the one that it leaves; keeps X
        dey
        bpl :+
        ldy #$ff
:       sty tmp
        lda hole_to
        clc
        adc #HOLE3_W
        cmp #40
        bcc :+
        lda #39
:       sta tmp+1
        tay
        rts
.endproc
.segment "EXTRA"
; Stages 3 and 4: X = frames for one step of the hole. Carry set: it is time for the next one. Measured by the clock, so a frame that was late
; or had no time does not hold it up; what a step comes too late the next one comes earlier
.proc step_due
        stx tmp
        lda frame
        sec
        sbc hole_time
        sec
        sbc tmp
        bcc out
        cmp #4                          ; after a longer stop not all at once
        bcc :+
        lda #0
:       sta tmp
        lda frame
        sec
        sbc tmp
        sta hole_time
        sec
out:    rts
.endproc

.segment "CODE2"
.proc hole_place                        ; where its middle is, for everything that asks
        lda hole_to
        clc
        adc #HOLE3_W / 2
        sta hole_mid
        asl
        asl
        adc #12
        ldy hole_mid                    ; left of the screen: 0 will do
        bpl :+
        lda #0
:       sta hole_x
        lda hole_mid                    ; it has passed: now they fall the other way
        cmp #20
        bcs :+
        lda #2
        sta fall_way
:       rts
.endproc

.segment "CODE2"
.proc pull_around                       ; the hole pulls dragon X from all sides, the harder the nearer; keeps X
        lda hole_wait
        beq no
        jsr hole_side
        php
        sta tmp                         ; how far
        eor #$ff                        ; 255 - 1.25 * distance
        sec
        sbc tmp
        bcs :+
        lda #0
:       lsr
        sta tmp+1
        lda #HOLE_PULL                  ; and the longer the way of the red front in this mode
        sec
        sbc m_front
        sbc m_front
        sbc m_front
        sta tmp+2
        clc
        adc tmp+1
        bcc :+
        lda #$ff
:       sta tmp+1
        lsr                             ; and half of it once more
        clc
        adc tmp+1
        sta tmp+1
        lda #0
        rol
        sta tmp+3
        plp
        bcs left
        lda ship_xl,x
        adc tmp+1
        sta ship_xl,x
        lda ship_xh,x
        adc tmp+3
        sta ship_xh,x
        bcc up_down                     ; always
left:   lda ship_xl,x
        sbc tmp+1
        sta ship_xl,x
        lda ship_xh,x
        sbc tmp+3
        sta ship_xh,x
        clc
up_down:
        lda tmp                         ; near it: also up or down to its middle
        cmp #44
        bcs no
        lda tmp+2                       ; (carry is clear)
        adc #$40
        bcc :+
        lda #$ff
:       sta tmp+2
        lda ship_y,x
        cmp #HOLE_MIDDLE
        beq no
        lda ship_yl,x
        bcs up
        adc tmp+2
        sta ship_yl,x
        bcc no
        inc ship_y,x
no:     rts
up:     sbc tmp+2
        sta ship_yl,x
        bcs no
        dec ship_y,x
        rts
.endproc

pull_up_down := pull_around::up_down
.ifdef CART
.segment "EXTRA"                         ; (room)
.else
.segment "CODE"
.endif
.proc hole_draws                        ; the hole at the right edge: the largest one (HOLE_LARGE) draws dragon X to its height, too, if it is near
        lda tmp+3                       ; hole_pull of this bar. Four times this + 160 - 2 * m_front is the way for each frame, in 1/256 lines: who
        cmp #HOLE_LARGE                 ; only flies up or down against it (SHIP_SPEED_Y) loses, with "easy" in the last bars, with "hard" soon:
        bcc small                       ; one has to get away to the left
        sbc m_front
        sbc m_front
        adc #HOLE_LARGE
        jmp hole_lifts
small:                                  ; the smaller ones: always as much as a planet that is near
.ifdef CART
        jmp hole_small
.endproc
.segment "CODE"
.proc hole_small
.endif
        jsr hole_side
        sta tmp
        lda #2 * PLANET_PULL_Y - $40    ; (pull_up_down adds the other $40)
        sta tmp+2
        jmp pull_up_down
.endproc
.segment "CODE3"
.proc hole_lifts
        sta tmp+3
        jsr hole_side
        sta tmp
        jsr once
        jsr once
        jsr once
once:   lda tmp+3
        sta tmp+2
        jmp pull_up_down                ; (adds the other 64)
.endproc
.segment "CODE2"
.proc hole_side                         ; how far is dragon X from the hole's middle, to the side? Carry: it is on the right of it
        lda ship_xh,x
        clc
        adc #12                         ; its own middle
        sec
        sbc hole_x
.endproc                                ; falls through
.proc positive                          ; what a subtraction has left (carry clear: less than 0) without its sign; the carry stays
        bcs :+                          ; (what is less than 0 leaves the carry clear)
        eor #$ff
        adc #1
:       rts
.endproc
.proc hole_up                           ; and up or down? Carry: it is below it
        lda ship_y,x
        sec
        sbc hole_high
        jmp positive
.endproc
.proc around_hole                       ; is dragon X in the hole? Carry set: no. Keeps X
        lda hole_wait
        beq no
        jsr hole_side
        cmp #18
        bcs no
        lda ship_y,x
        sec
        sbc #HOLE_MIDDLE - 26
        cmp #52
        rts
no:     sec
        rts
.endproc


.segment "LATE"
.proc which_bar                         ; A = the bar as the game counts: three of the vortex tune are two
        lda music_bar
        ldy music_section
        cpy #KIND_VORTEX
        bne out
        asl
        ldy #$ff
        sec
loop:   iny
        sbc #3
        bcs loop
        tya
out:    rts
.endproc
