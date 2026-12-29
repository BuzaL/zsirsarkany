; ---------------------------------------------------------------------------
; The planet floats by, pixel by pixel: ten columns of characters form a ring, and
; the picture in them is shifted a few lines per frame. When it has moved by a whole
; character, the ring's window on the screen moves by one column.
; ---------------------------------------------------------------------------
PLANET_LINES = 10               ; lines shifted per frame: 40 / 10 = 4 frames per pixel; the fast ones 2
PLANET_START = 40               ; just outside
RING = CHARSET + DYN*8
PLANET_SLOW = HOLE_BAR - 23     ; the last bar for a slow one: it needs half a minute, and the hole needs its characters
PLANET_LAST = HOLE_BAR - 12     ; and for a fast one
.segment "LATE"
; five neighbours, one for each row of characters
planet_palette: .byte 4, 10, 7, 8, 10, 2, 4, 14, 3, 13, 5, 13

.segment "CODE"
.proc planet_start                      ; none yet, but its picture is ready
        jsr behind
        ldx #0                          ; the picture into columns 0-8 of the ring, column 9 is empty
:       lda planet_data,x
        sta RING,x
        inx
        bne :-
:       lda planet_data+256,x
        sta RING+256,x
        inx
        cpx #<360
        bne :-
        jsr front_again
        ldx #39
        lda #0
:       sta RING+360,x
        dex
        bpl :-
        jsr random                      ; the first one after a bar or two
        and #31
        ora #16
wait:   sta planet_wait
        lda #PLANET_GONE
        sta planet_at
no:     rts
.endproc
.segment "CODE2"
.proc planet_comes                      ; a new one: another height, other colours. On its way its picture has gone round
        ldy first_slot                  ; the ring five times, so it is all there again
        lda bar
        cmp plan_last,y
        bcs no
        lda music_scale                 ; a faster song: only if the field will be played again (twice, for a slow one)
        beq :+
        lda music_again
        cmp plan_again,y
        bcc no
:
        jsr random                      ; two dragons keep the computer busy: high up they shoot over it less,
        and plan_rows,y                 ; and it is slow
        clc
        adc #1
        sta planet_row
        asl
        asl
        asl
        sbc #3 - 1                      ; (carry is clear) a shot from here on touches it
        sta planet_top
        jsr random
        and #7
        cpy #1
        bcs slow
        ldx bar
        cpx #PLANET_SLOW
        bcc :+
        and #6                          ; an even number: a fast one
        .byte $2c                       ; skips the next instruction
slow:   ora #1
:       sta planet_ink
        lda #7                          ; the first pixel comes with the first step
        sta planet_step
        lda #40
        sta planet_line
        sta planet_at
no:     rts
plan_last: .byte PLANET_LAST, PLANET_SLOW
plan_rows: .byte 15, 3
plan_again: .byte 1, 2
.endproc
.segment "CODE"
.assert PLANET_START = 40, error, "see planet_comes"
.assert (PLANET_START + PLANET_COLUMNS) .mod PLANET_COLUMNS = 0, error, "PLANET_START must be a multiple of ten"

.proc planet_update                     ; every frame
        lda planet_at
        cmp #PLANET_GONE
        bne :+
        lda frame
        and #7
        bne planet_start::no
        dec planet_wait
        bne planet_start::no
        jmp planet_comes
:       ldx planet_line
        cpx #40
        bcc shift
        ldx #0                          ; one more pixel
        inc planet_step
        lda planet_step
        and #7
        bne shift
        dec planet_at                   ; a whole character: the window moves on
        lda planet_at
        clc
        adc #PLANET_COLUMNS             ; the last column is empty now
        jsr planet_leave
        lda planet_at
        cmp #<(-PLANET_COLUMNS - 1)     ; (one step more than it takes to be gone: then its picture has gone round exactly
        bne :+                          ; five times)
        jsr random                      ; the next one: 2 to 12 seconds later
        and #63
        adc #11
        jmp planet_start::wait
:       jsr planet_column
        ldx #0
shift:  lda planet_ink
        lsr
        lda #PLANET_LINES
        bcs :+
        asl                             ; every other one is twice as fast
:       sta count
:       lda RING,x                      ; a ring: what leaves on the left comes back on the right
        asl
        .repeat ::PLANET_COLUMNS, i
        rol RING + (PLANET_COLUMNS-1-i)*40,x
        .endrepeat
        inx
        dec count
        bne :-
        stx planet_line
        rts
.endproc

.proc planet_column                     ; show the ring in screen column A, if it is on the screen
        cmp #40
        bcs out
        sta column
:       sec
        sbc #PLANET_COLUMNS
        bcs :-
        adc #PLANET_COLUMNS
        sta tmp
        asl
        asl
        adc tmp
        adc #DYN
        sta tmp
        ldx #0
row:    stx tmp+1
        txa
        clc
        adc planet_row
        tax
        jsr row_pointers
        ldx tmp+1
        ldy column
        lda tmp
        sta (p),y
        sta (bk),y
        inc tmp
        txa
        clc
        adc planet_ink
        tax
        lda planet_palette,x
        sta (r),y
        sta (bc),y
        ldx tmp+1
        inx
        cpx #PLANET_ROWS
        bne row
out:    rts
.endproc

.proc planet_leave                      ; empty sky in screen column A
        cmp #40
        bcs out
        sta column
        lda #PLANET_ROWS
        sta tmp+1
        ldx planet_row
row:    jsr row_pointers
        ldy row_layer,x
        lda layer_colour,y
        ldy column
        sta (r),y
        sta (bc),y
        lda #0
        sta (p),y
        sta (bk),y
        inx
        dec tmp+1
        bne row
out:    rts
.endproc

.proc planet_stop                       ; its characters are needed for the hole
        lda planet_at
        cmp #PLANET_GONE
        beq done
        ldx #PLANET_COLUMNS-1
:       txa
        pha
        clc
        adc planet_at
        jsr planet_leave
        pla
        tax
        dex
        bpl :-
        lda #PLANET_GONE
        sta planet_at
done:   rts
.endproc

; --- a planet pulls a little ------------------------------------------------------------------------
; A = where it is: planet_x = its middle in 2-pixel units, planet_y = in lines as sprites count them. Carry set: no planet
.segment "TITLES"                       ; (there is some room)
planet_x:     .res 1
planet_y:     .res 1
.segment "CODE"
.proc planet_middle
        lda planet_at
        bpl :+
        cmp #<-7                        ; nearly gone ($80: none there)
        bcc no
:       asl
        asl
        clc
        adc #12 + 18
        sta planet_x
        lda planet_row
        asl
        asl
        asl
        adc #50 + 20                    ; carry is clear
        sta planet_y
        clc
        rts
no:     sec
        rts
.endproc

.proc planet_pull                       ; dragon X; keeps X
        jsr planet_middle
        bcs no
        lda ship_xh,x
        adc #12
        sec
        sbc planet_x
        php                             ; carry: the dragon is on its right
        bcs :+
        eor #$ff
        adc #1
:       cmp #PLANET_NEAR_X
        bcs far
        cmp #PLANET_NEAR_X / 2
        lda #PLANET_PULL_X
        ldy #PLANET_PULL_Y
        bcs :+
        lda #2 * PLANET_PULL_X
        ldy #2 * PLANET_PULL_Y
:       sta tmp
        sty tmp+1
        lda ship_y,x
        clc
        adc #10
        sec
        sbc planet_y
        bcs :+
        eor #$ff
        adc #1
:       cmp #PLANET_NEAR_Y
        bcs far
        cmp #3                          ; there
        bcc side
        lda ship_y,x
        adc #9                          ; carry is set
        cmp planet_y
        bcs up
        lda ship_yl,x
        adc tmp+1
        sta ship_yl,x
        bcc side
        inc ship_y,x
        bcs side
up:     lda ship_yl,x
        sbc tmp+1
        sta ship_yl,x
        bcs side
        dec ship_y,x
side:   plp
        bcs left
        lda ship_xl,x
        adc tmp
        sta ship_xl,x
        bcc no
        inc ship_xh,x
no:     rts
left:   lda ship_xl,x
        sbc tmp
        sta ship_xl,x
        bcs no
        dec ship_xh,x
        rts
far:    plp
        rts
.endproc

.proc planet_bends                      ; the way of small and medium rocks: a quarter of them in every frame
        lda planet_at
        cmp #40                         ; (mostly there is none)
        bcc :+
        cmp #<-7
        bcs :+
        rts
:       jsr planet_middle
        lda frame
        and #3
        clc
        adc #ROCKS-4
        tax
next:   ldy r_kind,x
        beq skip
        cpy #K_BIG
        bcs skip
        lda r_link,x                    ; two copies must stay alike
        bne skip
        lda r_xh,x
        clc
        adc #6
        sec
        sbc planet_x
        bcs :+
        eor #$ff
        adc #1
:       cmp #PLANET_NEAR_X
        bcs skip
        lda r_cy,x
        clc
        adc #10
        sec
        sbc planet_y
        ldy #$ff                        ; it has to go up
        bcs :+
        ldy #1
        eor #$ff
        adc #1
:       cmp #PLANET_NEAR_Y
        bcs skip
        cmp #4
        bcc skip
        sty tmp
        lda r_dir,x
        beq straight
        cmp tmp
        bne away
        lda r_wobv,x                    ; it is on its way there: faster
        cmp #$a0
        bcs skip
        adc #PLANET_BENDS
        sta r_wobv,x
        bcc skip                        ; always
away:   lda r_wobv,x
        sbc #PLANET_BENDS - 1
        sta r_wobv,x
        bcs skip
straight:
        lda r_cy,x                      ; from now on it flies at an angle
        sta r_y,x
        tya
        sta r_dir,x
        lda #0
        sta r_amp,x
        sta r_wob,x
        lda #PLANET_BENDS
        sta r_wobv,x
skip:   dex
        dex
        dex
        dex
        bpl next
        rts
.endproc
