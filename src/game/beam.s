; ---------------------------------------------------------------------------
; The dragons' breath: long beams made of characters. A beam has its own height in
; every column (bm_path), so the black hole can bend it. It moves every second frame.
; ---------------------------------------------------------------------------
BEAM_LIFE = (40 + BEAM_LENGTH) / BEAM_STEP + 2
HOLE_Y    = 98                  ; the hole's middle, pixels from the top of the picture
BEND      = 9000                ; strength of the hole's pull on beams

.segment "RODATA"
; colours from the tip backwards
beam_colour: .byte 1,1,1,7,7,7,7,8,8,10,8,2,2,2,9,9,9,9,9,9,9,9,9,9
.assert BEAM_LENGTH + BEAM_STEP < 24, error, "beam_colour is too short"
beam_base:  .repeat NUM_BEAMS, i
            .byte i * 40
            .endrepeat
; how much the slope changes per column, by the distance from the hole's middle in columns
bend_lo:    .repeat 40, i
            .byte <(BEND / (i*i + 10))
            .endrepeat
bend_hi:    .repeat 40, i
            .byte >(BEND / (i*i + 10))
            .endrepeat
swallow_columns: .byte 1, 1, 2, 3       ; black radius of the four sizes
swallow_lines:   .byte 7, 12, 17, 22

.segment "CODE"
.proc fire_beam                         ; Y = player; keeps Y
        tya
        asl
        tax
        lda bm_on,x
        beq free
        inx
        lda bm_on,x
        beq free
        rts
free:   lda part
        cmp #HOLE_PART
        lda #BEAM_PAUSE
        bcc :+
        lda #BEAM_PAUSE_HOLE
:       sta beam_pause,y
        lda ship_y,y                    ; the mouth is 11 lines below the sprite's top
        sta bm_y0,x
        sec
        sbc #39
        sta bm_yh,x
        lda #0
        sta bm_yl,x
        sta bm_vl,x
        sta bm_vh,x
        lda #1
        sta bm_tip,x
        lda face,y
        bne left
        lda ship_xh,y
        clc
        adc #6
        lsr
        lsr
        sta bm_head,x
        lda #1
        bne go
left:   lda ship_xh,y
        sec
        sbc #8
        lsr
        lsr
        sta bm_head,x
        lda #$ff
go:     sta bm_dir,x
        lda #BEAM_LIFE
        sta bm_on,x
        lda shots
        ora shot_bit,y
        sta shots
        rts
shot_bit: .byte 1, 2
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
        beq :+
        txa                             ; every second frame
        eor frame
        lsr
        bcs :+
        jsr move_beam
:       dex
        bpl next
        rts
.endproc

.proc move_beam
        stx save_x
        lda beam_base,x
        sta path_at
        dec bm_on,x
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
        bcs lost
        lda bm_yh,x
        beq lost                        ; 0 means: no beam
        cmp #196
        bcs lost
        pha
        lda bm_head,x
        adc path_at
        tay
        pla
        sta bm_path,y
        bne next_step
lost:   lda #0
        sta bm_tip,x
next_step:
        dec count
        bne step
        ; --- wipe what is behind the tail ---
        lda bm_head,x
        ldy bm_dir,x
        bmi :+
        sec
        sbc #BEAM_LENGTH
        jmp :++
:       clc
        adc #BEAM_LENGTH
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
        lda height
        lsr
        lsr
        lsr
        tax
        jsr set_row
        jsr other_pointers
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
        ldx #0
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
        lda row_chi,y
        sta r+1
:       lda column
        eor tmp+1
        lsr                             ; carry = which of the two pictures
        lda height
        and #7
        rol
        sta tmp
        ldy column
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
        cpx #BEAM_LENGTH
        bne draw
        ldx save_x
        rts
.endproc

; The fast way for a beam that flies straight: all of it is in one row, only its two ends
; change characters, the rest only changes colours.
.proc move_straight                     ; X = save_x = beam, path_at is set
        lda bm_yh,x
        sta height
        lsr
        lsr
        lsr
        tax
        jsr set_row
        jsr other_pointers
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
        sta back2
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
        adc path_at
        tax
        lda height
        sta bm_path,x
        ldx save_x
        lda (bk),y                      ; the planet is in front of it
        bmi :+
        lda tmp
        adc #CH_BEAM                    ; carry is clear
        sta (p),y
:
        lda tmp
        cmp #10
        bcc next_tip
        tya
        adc #39
        tay
        lda (bk),y
        bmi next_tip
        lda tmp
        clc
        adc #CH_BEAM_LOW - 10
        sta (p),y
next_tip:
        dec count
        bne tip
        ; --- the tail leaves ---
        lda bm_head,x
        ldy bm_dir,x
        bmi :+
        sec
        sbc #BEAM_LENGTH
        jmp :++
:       clc
        adc #BEAM_LENGTH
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
        ; --- colours ---
        lda #BEAM_LIFE                  ; how much of it has left the mouth
        sec
        sbc bm_on,x
        asl
        asl
        cmp #BEAM_LENGTH
        bcc :+
        lda #BEAM_LENGTH
:       sta count
        ldy bm_head,x
        ldx #0
colour: cpy #40
        bcs back1
        lda (bk),y
        bmi back1
        lda beam_colour,x
        sta (r),y
back1:  dey
        inx
        cpx count
        bne colour
        lda tmp
        cmp #10
        bcc done
        lda r                           ; the same one row further down
        adc #39
        sta r
        sta bk
        bcc :+
        inc r+1
        inc bk+1
:       ldx save_x
        ldy bm_head,x
        ldx #0
colour2: cpy #40
        bcs back2
        lda (bk),y
        bmi back2
        lda beam_colour,x
        sta (r),y
back2:  dey
        inx
        cpx count
        bne colour2
done:   ldx save_x
        rts
.endproc
.assert BEAM_STEP = 4, error, "move_straight multiplies by 4"

.proc restore_cell                      ; the still picture back at column Y
        lda (bk),y
        sta (p),y
        lda (bc),y
        sta (r),y
        rts
.endproc

; One column further: the hole bends beam X. Carry set = it has been swallowed.
.proc bend
        lda hole_shown
        bpl :+
        clc
        rts
:       lda hole_mid
        sec
        sbc bm_head,x
        bcs :+
        eor #$ff
        adc #1
:       tay                             ; distance in columns
        lda bm_yh,x
        cmp #HOLE_Y
        bcs up
        lda bm_vl,x                     ; above the hole: bend down
        adc bend_lo,y
        sta bm_vl,x
        lda bm_vh,x
        adc bend_hi,y
        sta bm_vh,x
        jmp move
up:     lda bm_vl,x
        sbc bend_lo,y
        sta bm_vl,x
        lda bm_vh,x
        sbc bend_hi,y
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
        sbc #HOLE_Y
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
        rts
.endproc
