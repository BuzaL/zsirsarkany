; ---------------------------------------------------------------------------
; Copies a window of 40 x 25 characters out of a map of 64 characters a row to a screen that is not
; shown, and its colours, through a table, behind the raster beam.
;   map_x, map_y   the window's corner        map_page, tint_page   the maps (whole pages)
;   to_page        the screen                 tab                   colour of each value of the colour map
; ---------------------------------------------------------------------------
.segment "ZEROPAGE": zeropage
map_x:        .res 1
map_y:        .res 1
map_page:     .res 1
tint_page:    .res 1
to_page:      .res 1
c_t:          .res 2
.segment "CODE2"
.macro ROWS_FROM first, size, gap, page ; patch the addresses of 25 rows (every size bytes, gap more after rows 3, 8, 13, 18), 64 bytes apart
        .local j
        .repeat 4, j
        lda map_y
        clc
        adc #j
        tay
        and #3
        lsr
        ror
        ror
        ora map_x
        .repeat (28 - j) / 4, m
          .if m * 4 + j < 25
        sta first + (m * 4 + j) * size + (m * 4 + j + 1 - (m * 4 + j = 24)) / 5 * gap
          .endif
        .endrepeat
        tya
        lsr
        lsr
        clc
        adc page
        .repeat (28 - j) / 4, m
          .if m * 4 + j < 25
            .if m > 0
        adc #1
            .endif
        sta first + 1 + (m * 4 + j) * size + (m * 4 + j + 1 - (m * 4 + j = 24)) / 5 * gap
          .endif
        .endrepeat
        .endrepeat
.endmacro

.proc copy_screen
part:   sta stop+1
line:   .repeat 25, r
        lda $ffff,x
        sta $ff00 + <(r * 40),x
        .endrepeat
        dex
stop:   cpx #$ff
        beq :+
        jmp line
:       rts
.endproc
.proc aim_screen                  ; first this, then copy_screen for the right part and the left one (which has less time)
        ROWS_FROM copy_screen::line + 1, 6, 0, map_page
        ldx to_page
        .repeat 4, p
        .repeat 25, r
          .if >(r * 40) = p
        stx copy_screen::line + 5 + r * 6
          .endif
        .endrepeat
        .if p < 3
        inx
        .endif
        .endrepeat
        rts
.endproc
.proc copy_right                ; (the last column is always behind the border)
        ldx #38
        lda #16
        jmp copy_screen::part
.endproc
.proc copy_left
        ldx #16
        lda #$ff
        jmp copy_screen::part
.endproc

.macro COLOUR_ROWS from, count
        .local again
        ldx #38
again:  .repeat count, r
        ldy $ffff,x
        lda tab,y
        sta $d800 + (from + r) * 40,x
        .endrepeat
        dex
        bpl again
.endmacro
.proc copy_colours                      ; a few rows at a time, so it stays behind the beam: start it when four rows have been shown
        COLOUR_ROWS 0, 4
        COLOUR_ROWS 4, 5
        COLOUR_ROWS 9, 5
        COLOUR_ROWS 14, 5
        COLOUR_ROWS 19, 6
        rts
.endproc
.proc aim_colours
        ROWS_FROM copy_colours + 3, 9, 5, tint_page
        rts
.endproc
