; ---------------------------------------------------------------------------
; The planet floats by, pixel by pixel: ten columns of characters form a ring, and
; the picture in them is shifted a few lines per frame. When it has moved by a whole
; character, the ring's window on the screen moves by one column.
; ---------------------------------------------------------------------------
PLANET_ROW   = 3
PLANET_ROWS  = 5
PLANET_COLUMNS = 10             ; 9 for the picture, 1 to move into
PLANET_LINES = 10               ; lines shifted per frame: 40 / 10 = 4 frames per pixel
PLANET_START = 40               ; just outside
PLANET_GONE  = $80
RING = CHARSET + DYN*8

.segment "CODE"
.proc planet_start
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
        ldx #39
        lda #0
:       sta RING+360,x
        dex
        bpl :-
        lda #7                          ; the first pixel comes with the first step
        sta planet_step
        lda #40
        sta planet_line
        lda #PLANET_START
        sta planet_at
        rts
.endproc
.assert PLANET_START .mod PLANET_COLUMNS = 0, error, "PLANET_START must be a multiple of ten"

.proc planet_update                     ; every frame
        lda planet_at
        cmp #PLANET_GONE
        bne :+
        rts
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
        cmp #<-PLANET_COLUMNS
        bne :+
        lda #PLANET_GONE
        sta planet_at
        rts
:       jsr planet_column
        ldx #0
shift:  lda #PLANET_LINES
        sta count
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
        adc #PLANET_ROW
        tax
        jsr set_row
        jsr other_pointers
        ldx tmp+1
        ldy column
        lda tmp
        sta (p),y
        sta (bk),y
        inc tmp
        lda planet_colours,x
        sta (r),y
        sta (bc),y
        inx
        cpx #PLANET_ROWS
        bne row
out:    rts
.endproc

.proc planet_leave                      ; empty sky in screen column A
        cmp #40
        bcs out
        sta column
        ldx #PLANET_ROW
row:    jsr set_row
        jsr other_pointers
        ldy row_layer,x
        lda layer_colour,y
        ldy column
        sta (r),y
        sta (bc),y
        lda #0
        sta (p),y
        sta (bk),y
        inx
        cpx #PLANET_ROW + PLANET_ROWS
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
