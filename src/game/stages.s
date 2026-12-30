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
HOLE_PACE   = 13                ; stage 3: frames for one column of the hole's way
HOLE_PULL   = <320              ; stage 3: the higher, the stronger it pulls: this - 3 * m_front
HOLE_ROWS   = 2                 ; so many of its rows are drawn in one frame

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
.proc stage_scale                       ; the third stage is faster, how much depends on the setting of the rocks' speed. Z: another stage
        lda stage
        eor #2
        beq :+
        lda #0
        rts
:       ldy #2
        jsr setting_step
        tay
        lda music_bar                   ; from 190 beats a minute (normal) to 340, a little more with every bar: faster_bar
        lsr
        clc
        adc music_bar
        adc fast_scale,y
        sta music_scale
        rts
.endproc
fast_scale:   .byte 8, 20, 24, 56, 56           ; so it begins, in 128ths of its tempo as written; very easy, easy, normal, hard ...
.segment "LATE2"
.proc faster_bar                        ; the third stage: a new bar has begun
        lda stage
        cmp #2
        bne out
        tay
        jsr setting_step                ; normal and harder: every other bar twice as much
        lsr
        and bar
        cmp #1
        lda music_scale
        adc #1
        sta music_scale
out:    rts
.endproc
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
        lda frame                       ; which dragon?
        and first_slot
        tay
        lda ship_y,y
        sec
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
        jmp ready_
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
        lda #0
        sta r_amp,x
        sta r_wob,x
        sta r_wobv,x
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
        jsr random                      ; 2 pixels per frame and more
        and #$3f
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
.proc hole_moves                        ; every frame
        lda hole_wait
        beq no
        dec hole_wait
        bne rows
        lda #HOLE_PACE
        sta hole_wait
        dec hole_to
        lda hole_to
        cmp #<(-HOLE3_W - 1)
        bne :+
        lda #0                          ; it has gone
        sta hole_wait
        lda #$ff
        sta hole_shown
        rts
:       jsr hole_place
        lda #HOLE3_H
        sta hole_rows
rows:   lda hole_rows
        bne :+
no:     rts
:       lda #HOLE_ROWS
        sta count
        lda #HOLE3_H                    ; this row of its map
        sec
        sbc hole_rows
        tax
        ldy h_map_lo+3
        sty q
        ldy h_map_hi+3
        sty q+1
        beq first
:       dex
        bmi first
        lda q
        clc
        adc #HOLE3_W
        sta q
        bcc :-
        inc q+1
        bne :-
first:  lda q
        sta u
        lda q+1
        clc
        adc #8                          ; the colours: in the next character set
        sta u+1
row:    lda #12 - HOLE3_H/2 + HOLE3_H
        sec
        sbc hole_rows
        tax
        jsr row_pointers
        ldy row_layer,x
        lda layer_colour,y
        sta tmp
        lda p                           ; from now on Y counts its own columns
        clc
        adc hole_to
        sta p
        php
        lda hole_to                     ; (signed)
        asl
        lda #0
        bcc :+
        lda #$ff
:       plp
        tax
        adc p+1
        sta p+1
        jsr other_pointers
        lda #40                         ; columns Y with 0 <= hole_to + Y < 40
        sec
        sbc hole_to
        cmp #HOLE3_W + 1
        bcc :+
        ldy #HOLE3_W                    ; the column it has left
        lda #0
        sta (p),y
        sta (bk),y
        lda tmp
        sta (r),y
        sta (bc),y
        lda #HOLE3_W
:       tay
        dey
        bmi done
        lda #0                          ; the first one
        sec
        sbc hole_to
        bpl :+
        lda #0
:       sta tmp
cell:   cpy tmp
        bcc done
        lda (q),y
        sta (p),y
        sta (bk),y
        lda (u),y
        sta (r),y
        sta (bc),y
        dey
        bpl cell
done:   lda q
        clc
        adc #HOLE3_W
        sta q
        bcc :+
        inc q+1
        clc
:       lda u
        adc #HOLE3_W
        sta u
        bcc :+
        inc u+1
:       dec hole_rows
        beq :+
        dec count
        beq :+
        jmp row
:       rts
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

.segment "CODE2"
.proc hole_side                         ; how far is dragon X from the hole's middle, to the side? Carry: it is on the right of it
        lda ship_xh,x
        clc
        adc #12                         ; its own middle
        sec
        sbc hole_x
positive:
        bcs :+                          ; (what is less than 0 leaves the carry clear)
        eor #$ff
        adc #1
:       rts
.endproc
.proc hole_up                           ; and up or down? Carry: it is below it
        lda ship_y,x
        sec
        sbc hole_high
        jmp hole_side::positive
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
