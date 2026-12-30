; ---------------------------------------------------------------------------
; The dragons' breath: long beams made of characters. A beam has its own height in
; every column (bm_path), so the black hole can bend it. It moves every second frame.
; ---------------------------------------------------------------------------
BEAM_LIFE = (40 + 20) / BEAM_STEP + 2    ; at most; a beam ends when it has left the screen
HOLE_Y    = 98                  ; the hole's middle, pixels from the top of the picture
BEND      = 9000                ; strength of the hole's pull on beams

.segment "RODATA"
beam_base   = row_lo                    ; 0, 40, 80, 120
.assert <SCREEN = 0, error, "beam_base"
; how much the slope changes per column, by the distance from the hole's middle in columns
bend_lo:    .repeat 40, i
            .byte <(BEND / (i*i + 10))
            .endrepeat
bar_lines:  .byte 10                    ; (hud.s; it goes on with the first five of these: 3, 3, 2, 1, 1)
bend_hi:    .repeat 40, i
            .if BEND / (i*i + 10) > 255
            .byte >(BEND / (i*i + 10))
            .endif
            .endrepeat
BEND_NEAR = * - bend_hi                 ; further away it is 0
swallow_columns: .byte 1, 1, 2, 3       ; black radius of the four sizes
.segment "EXTRA"                         ; (room)
swallow_lines:   .byte 7, 12, 17, 22
.segment "RODATA"

.segment "CODE"
.proc fire_beam                         ; Y = player, with a weapon that is a beam; keeps Y; carry set: not possible now
        tya
        asl
        tax
        lda bm_on,x
        beq free
        inx
        lda bm_on,x
        beq free
        sec
        rts
free:   jsr mouth
        sta bm_head,x
        lda ship_y,y                    ; the mouth is 11 lines below the sprite's top
        sta tmp
        lda #54                         ; pebbles: from 4 lines below a beam's top to 11 above it
        sta bm_under,x
        lda #16
        sta bm_wide,x
        lda weapon,y
        sta bm_weapon,x
        cmp #W_GUN
        bne :+
        jsr random                      ; its shots scatter
        and #7
        adc tmp                         ; carry is set: 1 to 8 lines lower ...
        sbc #4                          ; ... or up to 4 higher (carry clear: one more)
        sta tmp
        lda #W_GUN
:       cmp #W_WAVE
        bne height
        lda #64                         ; it sweeps the pebbles away that it goes up and down between
        sta bm_under,x
        lda #36
        sta bm_wide,x
        lda tmp                         ; the wave needs room
        cmp #39 + WAVE_HIGH + 2
        bcs :+
        lda #39 + WAVE_HIGH + 2
:       cmp #39 + 192 - WAVE_HIGH
        bcc :+
        lda #39 + 191 - WAVE_HIGH
:       sta tmp
height: lda tmp
        sta bm_y0,x
        sec
        sbc #39
        sta bm_yh,x
        lda #0
        sta bm_yl,x
        sta bm_vl,x
        sta bm_vh,x
        sta bm_phase,x
        lda #$ff
        sta bm_hit,x
        lda #1
        sta bm_tip,x
        lda face,y                      ; 0, 1 -> 1, $ff
        beq :+
        lda #$fe
:       clc
        adc #1
        sta bm_dir,x
        lda #BEAM_LIFE
        sta bm_on,x
        clc
        rts
.endproc

.proc beams_update
        ldx #1
:       lda beam_pause,x
        beq :+
        dec beam_pause,x
:       dex
        bpl :--
        ldx #NUM_BEAMS-1
next:   lda bm_on,x
        beq :++
        lda bm_weapon,x
        cmp #W_LASER                    ; four times as fast
        bne :+
        jsr move_beam
        lda bm_on,x
        beq :++
        bne go
:       txa                             ; every second frame
        eor frame
        lsr
        bcs :+
go:     jsr move_beam
:       dex
        bpl next
        rts
.endproc

.proc move_beam
        stx save_x
        txa
        lsr
        sta shooter
        lda beam_base,x
        sta path_at
        dec bm_on,x
        ldy bm_weapon,x
        lda w_length,y
        sta beam_len
        lda w_ink,y
        sta beam_ink
        clc
        adc beam_len
        sta ink_end
        lda bm_head,x                   ; has all of it left the screen? (its last step wipes it)
        ldy bm_dir,x
        bpl :+
        eor #$ff
        clc
        adc #40                         ; as if it flew to the right: 39 - head
:       cmp #100                        ; (it may begin a little outside)
        bcs :+
        sbc #39                         ; carry is clear: 40
        bcc :+
        cmp beam_len
        bcc :+
        lda #1                          ; this is the last step
        sta bm_on,x
        dec bm_on,x
:       lda bm_weapon,x
        cmp #W_WAVE
        beq :+
        ldy hole_shown
        bpl :+
        jmp move_straight
:
        ; --- the tip flies on ---
        lda #BEAM_STEP
        sta count
step:   lda bm_head,x
        clc
        adc bm_dir,x
        sta bm_head,x
        cmp #40
        bcs next_step
        lda bm_tip,x
        beq next_step
        jsr bend
        bcs no_beam
        lda bm_yh,x
        beq no_beam                     ; 0 means: no beam
        cmp #196
        bcs no_beam
        pha
        lda bm_head,x
        adc path_at
        tay
        jsr tip_colour
        beq :+
        pla
        sta bm_path,y
        bne next_step
:       pla
        jmp next_step
no_beam: lda #0
        sta bm_tip,x
next_step:
        dec count
        bne step
        ; --- wipe what is behind the tail ---
        lda bm_head,x
        ldy bm_dir,x
        bmi :+
        sec
        sbc beam_len
        jmp :++
:       clc
        adc beam_len
:       sta column
        lda #BEAM_STEP
        sta count
wipe:   lda column
        cmp #40
        bcs next_wipe
        adc path_at
        tay
        lda bm_path,y
        beq next_wipe
        sta height
        lda #0
        sta bm_path,y
        jsr wipe_column
next_wipe:
        lda column
        sec
        sbc bm_dir,x
        sta column
        dec count
        bne wipe
        ; --- draw from the tip backwards ---
        lda #$ff
        sta last_row
        lda frame                       ; the edge ripples
        lsr
        sta tmp+1
        lda bm_head,x
        sta column
        lda bm_dir,x
        sta tmp+2
        ldx beam_ink
draw:   lda column
        cmp #40
        bcs next_cell
        adc path_at
        tay
        lda bm_path,y
        beq next_cell
        sta height
        lsr
        lsr
        lsr
        cmp last_row
        beq :+
        sta last_row
        tay
        lda row_lo,y
        sta p
        sta r
        lda row_hi,y
        sta p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta r+1
:       lda column
        eor tmp+1
        lsr                             ; carry = which of the two pictures
        lda height
        and #7
        rol
        sta tmp
        ldy column
        lda (p),y
        cmp #CH_PEBBLE_END              ; is there a pebble?
        bcs :+
        cmp #CH_PEBBLE
        bcc :+
        jsr pebble_shot
:       lda tmp
        clc
        adc #CH_BEAM
        sta (p),y
        lda beam_colour,x
        sta (r),y
        lda tmp
        cmp #10
        bcc next_cell
        tya                             ; it reaches into the row below
        adc #39
        tay
        lda tmp
        clc
        adc #CH_BEAM_LOW - 10
        sta (p),y
        lda beam_colour,x
        sta (r),y
next_cell:
        lda column
        sec
        sbc tmp+2
        sta column
        inx
        cpx ink_end
        bne draw
        ldx save_x
        rts
.endproc

.proc wipe_column                       ; a beam's cell in "column" at "height" goes; X = save_x afterwards
        jsr row_of_height
        ldy column
        jsr restore_cell
        lda height
        and #7
        cmp #5
        bcc :+
        tya
        adc #39                         ; carry is set: the row below
        tay
        jsr restore_cell
:       ldx save_x
        rts
.endproc

; The laser ends in the first rock that is not small. X = the rock it is about to hit, "column" = where; carry set:
; there is another one in its way, so this one is not hit. Keeps X.
.proc laser_meets
        stx laser_rock
        lda column
        sta laser_at
        ldy #ROCKS-1
look:   ldx r_kind,y
        cpx #K_MED1
        bcc no
        lda k_flags,x
        asl                             ; F_SHOT
        bpl no
        lda r_xh,y                      ; the same sums as in rocks_hits
        clc
        adc k_left,x
        sec
        sbc #8
        bcc no
        lsr
        lsr
        cmp #40
        bcs no
        sta tmp
        sec
        sbc laser_at
        beq no
        ldx shot_beam
        eor bm_dir,x                    ; bit 7: nearer to the mouth
        bpl no
        lda tmp
        clc
        adc beam_base,x
        tax
        lda bm_path,x
        beq no
        clc
        adc #50
        sta tmp+1
        ldx r_kind,y
        lda r_cy,y
        clc
        adc k_top,x
        sta tmp
        adc k_height,x
        cmp tmp+1
        bcc no
        beq no
        lda tmp+1
        adc #4 - 1                      ; carry is set
        cmp tmp
        bcs back_x                      ; carry is set
no:     dey
        bpl look
        ldx laser_rock
        lda r_kind,x
        cmp #K_MED1
        bcc back_x                      ; small: it flies on
        ldx shot_beam                   ; everything in front of it goes
        stx save_x
        lda #0
        sta bm_tip,x
        lda laser_at
        sta column
wipe:   lda column
        clc
        adc bm_dir,x
        sta column
        cmp #40
        bcs gone
        adc beam_base,x                 ; carry is clear
        tay
        lda bm_path,y
        beq wipe
        sta height
        lda #0
        sta bm_path,y
        jsr wipe_column
        jmp wipe
gone:   clc
back_x: ldx laser_rock
        rts
.endproc

; The fast way for a beam that flies straight: all of it is in one row, only its two ends
; change characters, the rest only changes colours.
.proc move_straight                     ; X = save_x = beam, path_at is set
        lda bm_yh,x
        sta height
        jsr row_of_height
        ldx save_x
        lda height
        and #7
        asl
        sta tmp                         ; 10 and more: it reaches into the row below
        lda #$88                        ; from the tip backwards: dey, or iny
        ldy bm_dir,x
        bpl :+
        lda #$c8
:       sta back1
        ; --- the tip flies on ---
        lda #BEAM_STEP
        sta count
tip:    lda bm_head,x
        clc
        adc bm_dir,x
        sta bm_head,x
        cmp #40
        bcs next_tip
        tay
        lda bm_tip,x                    ; the rocket has hit something: only its rest leaves
        beq next_tip
        lda (p),y
        cmp #CH_PEBBLE_END              ; is there a pebble? (between the shots of a row they break too)
        bcs :+
        cmp #CH_PEBBLE
        bcc :+
        jsr pebble_shot
:       jsr tip_colour
        beq next_tip
        sta (r),y                       ; colour first: the raster beam may be just here
        tya
        clc
        adc path_at
        tax
        lda height
        sta bm_path,x
        ldx save_x
        lda (bk),y                      ; the planet needs more work, see below
        bmi :+
        lda tmp
        clc
        adc #CH_BEAM
        sta (p),y
:
        lda tmp
        cmp #10
        bcc next_tip
        tya
        adc #39
        tay
        jsr tip_colour
        sta (r),y
        lda (p),y
        cmp #CH_PEBBLE_END
        bcs :+
        cmp #CH_PEBBLE
        bcc :+
        jsr pebble_shot
:       lda (bk),y
        bmi next_tip
        lda tmp
        clc
        adc #CH_BEAM_LOW - 10
        sta (p),y
next_tip:
        dec count
        bne tip
        ; --- in front of the planet ---
        lda planet_at                   ; the planet's rows
        cmp #PLANET_GONE
        beq :+
        lda height
        sec
        sbc planet_top
        cmp #PLANET_ROWS * 8 + 3
        bcs :+
        jsr beam_on_planet
        jsr row_of_height
        ldx save_x
:
        ; --- the tail leaves ---
        lda bm_head,x
        ldy bm_dir,x
        bmi :+
        sec
        sbc beam_len
        jmp :++
:       clc
        adc beam_len
:       sta column
        lda #BEAM_STEP
        sta count
tail:   lda column
        cmp #40
        bcs next_tail
        tay
        adc path_at
        tax
        lda bm_path,x
        beq no_cell
        lda #0
        sta bm_path,x
        jsr restore_cell
        lda tmp
        cmp #10
        bcc no_cell
        tya
        adc #39
        tay
        jsr restore_cell
no_cell:
        ldx save_x
next_tail:
        lda column
        sec
        sbc bm_dir,x
        sta column
        dec count
        bne tail
        ; --- colours, all in one go: the planet's cells too ---
        lda bm_tip,x                    ; (no tip: no new colours either)
        beq done
        lda #BEAM_LIFE                  ; how much of it has left the mouth
        sec
        sbc bm_on,x
        asl
        asl
        cmp beam_len
        bcc :+
        lda beam_len
:       clc
        adc beam_ink
        sta count
        jsr dye
        lda tmp
        cmp #10
        bcc done
        lda r                           ; the same one row further down
        adc #39
        sta r
        bcc :+
        inc r+1
:       jsr dye
done:   rts
dye:    ldy bm_head,x                   ; X = save_x
        ldx beam_ink
colour: cpy #40
        bcs back1
        lda beam_colour,x
        beq back1
        sta (r),y
back1:  dey
        inx
        cpx count
        bne colour
        ldx save_x
        rts
.endproc
.assert BEAM_STEP = 4, error, "move_straight multiplies by 4"

; The planet is made of characters itself, so a shot in front of it is drawn into copies of
; them: every cell where both meet gets its own character with the planet's picture and the
; beam on top, a dark line around it. They get the beam's colours, so the planet glows in its light.
; A cell of the planet always has the same copy, so nothing jumps while the shot flies on.
; There is room for that behind the planet's ring, as long as no hole is loaded.
MIXED       = DYN + PLANET_COLUMNS * PLANET_ROWS        ; first free character
MIXED_EACH  = (256 - MIXED) / NUM_BEAMS                 ; for one beam
.assert MIXED_EACH >= PLANET_COLUMNS * 2 - 1, error, "no room to draw shots over the planet"
.segment "RODATA"
mixed_first:  .repeat NUM_BEAMS, i
              .byte MIXED + i * MIXED_EACH
              .endrepeat
beam_lines:   .byte 0, $cc, $ff, $ff, $33, 0, 0, 0, 0, 0, 0, 0, 0, 0    ; dark, the beam, dark
.segment "CODE"
.proc beam_on_planet                    ; X = save_x = beam; height, path_at are set
        lda planet_step                 ; all of it when the planet has just moved on by a character,
        and #7                          ; and every fourth time: it is slower than the shot
        beq :+
        lda frame
        and #6
        beq :+
        lda beam_len                    ; else only the four new columns
        sec
        sbc #BEAM_STEP
        bcs :+
        lda #0
:       sta along_from
        lda planet_at                   ; the copy of column c is the first one + 2 * (c - planet_at),
        asl                             ; and one more for the lower row
        eor #$ff
        sec
        adc mixed_first,x
        sta mixed
        lda height
        and #7
        sta offset                      ; the beam's first line in its row
        clc
        adc #<CH_BEAM
        adc offset
        sta plain
        lda height
        lsr
        lsr
        lsr
        tax
        lda #1                          ; beam_lines + 1 belongs to that line
        sec
        sbc offset
        sta shift
        jsr row
        lda offset
        cmp #5                          ; does it reach into the row below?
        bcc none
        inc mixed
        asl
        clc
        adc #CH_BEAM_LOW - 10
        sta plain
        lda height
        lsr
        lsr
        lsr
        tax
        inx
        lda #9
        sec
        sbc offset
        sta shift
        jsr row
none:   ldx save_x
        rts

row:    jsr row_pointers                     ; row X: "shift" = what line 0 of its cells is in beam_lines
        ldx save_x
        lda bm_head,x
        sta column
        lda #0
        sta along
cell:   ldy column
        cpy #40
        bcs skip
        tya
        adc path_at
        tax
        lda bm_path,x
        beq skip
        lda (bk),y
        bmi mix
        lda plain                       ; the planet may just have left this cell
        bne show                        ; always
skip:   jmp next
mix:    tax                             ; q = the planet's character
        lsr
        lsr
        lsr
        lsr
        lsr
        ora #>CHARSET
        .assert <CHARSET = 0 && (>CHARSET & 7) = 0, error, "a character set begins at a multiple of $800"
        sta q+1
        txa
        asl
        asl
        asl
        sta q
        tya                             ; u = the copy
        asl
        adc mixed                       ; (carry: planet_at may be negative, it all goes round at 256)
        cmp #MIXED                      ; the very last corner has none
        bcs :+
        lda plain
        bne show
:       sta tmp+3
        tax
        lsr
        lsr
        lsr
        lsr
        lsr
        ora #>CHARSET
        sta u+1
        txa
        asl
        asl
        asl
        sta u
        ldy #7
        lda shift
        clc
        adc #7
        tax                             ; from the last line up
line:   cpx #6                          ; outside of the beam: the planet
        bcs sky
        lda beam_lines,x
        bcc put                         ; always
sky:    lda (q),y
put:    sta (u),y
        dex
        dey
        bpl line
        ldy column
        lda tmp+3
show:   sta (p),y
next:   ldx save_x
        lda column
        sec
        sbc bm_dir,x
        sta column
        inc along
        lda along_from                  ; what is there already is not drawn anew every time
        clc
        adc along
        cmp beam_len
        bcs :+
        jmp cell
:       rts
.endproc

.proc tip_colour                        ; of the new column number "count" (4 ... 1); 0 = a gap. Keeps X, Y
        stx keep+1
        lda count
        clc
        adc beam_ink
        tax
        lda beam_colour-1,x
keep:   ldx #0
        ora #0
        rts
.endproc

.proc put_both                          ; character A in colour "plain" at column Y, on the screen and in the still picture. Keeps X, Y
        sta (p),y
        sta (bk),y
        lda plain
        sta (r),y
        sta (bc),y
        rts
.endproc
.proc restore_cell                      ; the still picture back at column Y
        lda (bk),y
        sta (p),y
        lda (bc),y
        sta (r),y
        rts
.endproc

; One column further: the hole bends beam X. Carry set = it has been swallowed.
.proc bend
        lda bm_weapon,x
        cmp #W_WAVE
        bne :+
        ldy bm_phase,x
        lda bm_yh,x
        clc
        adc wave_step,y
        sta bm_yh,x
        iny
        tya
        and #15
        sta bm_phase,x
:       lda hole_shown
        bpl :+
        clc
        rts
:       lda hole_mid
        sec
        sbc bm_head,x
        bcs :+
        eor #$ff
        adc #1
:       cmp #40                         ; (it may be outside of the screen)
        bcs free
        tay                             ; distance in columns
        lda #0
        cpy #BEND_NEAR
        bcs :+
        lda bend_hi,y
:       sta tmp+1
        lda bm_yh,x
        cmp hole_y
        bcs up
        lda bm_vl,x                     ; above the hole: bend down
        adc bend_lo,y
        sta bm_vl,x
        lda bm_vh,x
        adc tmp+1
        sta bm_vh,x
        jmp move
up:     lda bm_vl,x
        sbc bend_lo,y
        sta bm_vl,x
        lda bm_vh,x
        sbc tmp+1
        sta bm_vh,x
move:   lda bm_yl,x
        clc
        adc bm_vl,x
        sta bm_yl,x
        lda bm_yh,x
        adc bm_vh,x
        sta bm_yh,x
        tya
        ldy hole_shown
        cmp swallow_columns,y
        bcs free
        lda bm_yh,x
        sec
        sbc hole_y
        bcs :+
        eor #$ff
        adc #1
:       cmp swallow_lines,y
        bcs free
        sec
        rts
free:   clc
        rts
.endproc

.proc beams_clear
        lda #0
        sta beam_pause
        sta beam_pause+1
        ldx #NUM_BEAMS-1
:       sta bm_on,x
        dex
        bpl :-
        ldx #NUM_BEAMS*40
:       sta bm_path-1,x
        dex
        bne :-
        jmp orbs_clear
.endproc
