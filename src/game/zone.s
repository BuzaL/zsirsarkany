; ---------------------------------------------------------------------------
; The red zone: behind the red front (front.s) embers glow. A haze of dots rises there, the thinner the farther from the front, and
; sparks flare up in it.
;
; This part is only there while it is needed. When the third size of the hole is on the screen, the packed pictures of the first three
; have done their duty, and this comes from the disk (or the cartridge) to their place: FILE_ZONE in disk.s. The next round needs the
; hole again and loads it over this. On tape it stays in memory.
;
; What it needs is little, because the front does half of the work: it puts the still picture back into every column that it leaves
; (front_wipe). So the embers go into the still picture under the front, a few cells in each frame (fill), and appear when it moves on. Shots
; and rings bring the still picture back, too. The haze rises because its characters are shifted by two lines from set to set: they turn
; with the hole. What is left are the cells whose haze gets thinner, five at a time with fixed addresses, and the sparks.
; The hole leaves characters ZC to 255 free in its largest size; the zone never touches its cells.
; ---------------------------------------------------------------------------
ZC          = 243               ; first character: six of haze, four of sparks
ZONE_CHARS  = 10
LINE_CHAR   = ZC + ZONE_CHARS   ; and three for the front with haze behind it: they come together with the last three of the others
.assert LINE_CHAR + 3 <= 256, error, "no room for the characters of the front"
SPARKS_N    = 12
SPARKS_EACH = 2                 ; so many of them take a step in every frame
THIN_EACH   = 1                 ; five cells each
ZONE_MAGIC  = $5a
SPARK_LIFE  = 10                ; steps

; The hole's largest picture must still be there, and what tells where this file lies on the disk.
.if .not .defined(TAPE)
.import __ZONE_SIZE__, __ZONE2_SIZE__
.assert __PACKED_RUN__ + __ZONE_SIZE__ + __ZONE2_SIZE__ <= hole3_packed, lderror, "the red zone is too long"
.endif
.segment "ZONE"
zone_frame_:  jmp zone_frame    ; behind the stars, in every frame
zone_map_:    jmp zone_map      ; instead of draw_map for the hole
zone_magic:   .byte ZONE_MAGIC
zone_state:   .byte 0           ; 1 = there are embers, 3 = the front has stopped, they go out, 2 = they are gone
zone_step:    .byte 0           ; characters that are ready
fill_col:     .byte 0           ; the column that gets its haze: the one under the front, or one that the front has left without it
fill_k:       .byte 0           ; and which fifth of it is next
thin_ch:      .byte 0
thin_co:      .byte 0
spark_n:      .byte 0
fringe_n:     .byte 0           ; cells of the hole's edge that are red already
out_col:      .byte 0
map_row:      .byte 0
spark_lo:     .res SPARKS_N, 0  ; place on the screen
spark_hi:     .res SPARKS_N, 0
spark_col:    .res SPARKS_N, 0
spark_age:    .res SPARKS_N, SPARK_LIFE     ; behind SPARK_LIFE they wait
forties:      .byte 0, 40, 80, 120, 160
haze:         .byte ZC, ZC, ZC+1, ZC+1, ZC+1, ZC+2, ZC+2, ZC+2, ZC+3, ZC+3, ZC+3, ZC+4, ZC+4, ZC+4, ZC+4      ; by the distance from the front in columns
              .res 25, ZC+5
haze_colour:  .res 19, 2
              .res 21, 9
.segment "ZONE2"                        ; (room on tape)
spark_kind:   .byte ZC+6, ZC+7, ZC+8, ZC+9, ZC+9, ZC+8, ZC+8, ZC+7, ZC+7, ZC+6
.assert * - spark_kind = SPARK_LIFE, error, "one picture for each step, please"
spark_colour: .byte 10, 8, 7, 1, 7, 7, 8, 8, 10, 2
.segment "ZONE"
zone_shapes:                    ; the haze: dots spread evenly, 36, 27, 19, 13, 8 and 5 of 64; then the sparks with a halo (demos/redzone/build.py made them)
              .byte 106, 213, 90, 173, 117, 155, 100, 155,  73, 164, 83, 148, 41, 83, 148, 170,  130, 41, 66, 164, 18, 160, 10, 84
              .byte 8, 128, 42, 128, 10, 128, 42, 128,  4, 32, 0, 66, 0, 9, 32, 128,  128, 0, 16, 2, 0, 64, 8, 0
              .byte 33, 64, 130, 24, 152, 0, 65, 20,  33, 64, 154, 60, 188, 24, 65, 20,  33, 80, 190, 62, 252, 60, 73, 20,  49, 90, 190, 126, 255, 60, 91, 28
.assert * - zone_shapes = ZONE_CHARS * 8, error, "eight bytes for each character, please"
sky           = row_colour      ; the colour of the stars in each row

.ifndef TAPE
ZONE_BLOCKS = 7                         ; what this file has written over in BLACK HOLE
.assert __ZONE_SIZE__ + __ZONE2_SIZE__ <= ZONE_BLOCKS * 254 - 2, lderror, "ZONE_BLOCKS"
.endif
.ifndef TAPE
hole_again:                             ; the hole is needed again at once, if the round goes on from here. It lies here, and only what we have
        lda #>(__PACKED_RUN__ - 2 + ZONE_BLOCKS * 254)     ; covered has to come back. (What of ours it covers first: see next_file)
        sta disk_end
        lda #FILE_HOLE
        sta disk_want
        rts
.endif
.proc zone_frame
.ifndef TAPE
        lda flying                      ; everybody has fallen (or got away): the front stands still
        bne :+
        sta front_on
        beq hole_again                  ; always
:
.endif
        lda zone_step                   ; first the characters, one in each frame, as soon as the hole has its last size but one: in a fast song
        cmp #ZONE_CHARS                 ; the last one comes behind the front, and by then its first columns have to be filled
        bcs made
        lda hole_shown                  ; 2 or 3 ($ff = none)
        lsr
        cmp #1
        bne out
        lda #0
        sta fringe_n                    ; (on tape this part is not loaded again)
        sta fill_k
        lda #39
        sta fill_col
        jmp zone_shape
out:    rts
made:   lda front_on                    ; (not "ready": that name hid the variable from "filled" below, which then never saw that time was short)
        bne burns
        lda zone_state
        lsr
        bcc out
        jmp burn_out
burns:  sta zone_state
        lda #LINE_CHAR
        sta front_haze
.if ::FRONT_RED
        lda #2
        sta front_glow
.endif
        lda front_col
        sta pebble_end                  ; pebbles end at the front. Their room gets smaller, so fewer of them come: there are as many
        lda frame                       ; as before in what is left, and the time they do not take is that of the embers
        and #3
        bne :+
        inc until_pebble
:       lda ready
        bne in_time
        lda fill_col                    ; no time: the column under the front can wait, but not when the front leaves it soon, or has left it
        cmp front_col
        bne :+
        lda front_x
        and #2
        bne :++
:       jsr fill
:       rts
in_time:
        lda fill_col
        cmp front_col
        beq :+
        jsr fill                        ; there are still some columns behind the front without haze: this comes before the other things
        jsr fill
        jmp flare
:       lda first_slot                  ; with two dragons there is less time: one thing is enough for a frame
        beq :+
        jsr fringe
        bcc flare
:       jsr fill
        lda first_slot
        beq :+
        lda fill_k
        cmp #5
        bne flare
:       jsr fringe
        bcc flare                       ; that was enough for this frame
        .repeat ::THIN_EACH
        jsr thinner
        .endrepeat
flare:  lda spark_n
        clc
        adc #SPARKS_EACH
        cmp #SPARKS_N
        bcc :+
        lda #0
:       sta spark_n
        tax
        .repeat ::SPARKS_EACH - 1
        jsr spark
        ldx spark_n
        inx
        .endrepeat
.endproc                                ; falls through
.proc spark                             ; one step of spark X
        inc spark_age,x
        ldy spark_age,x
        cpy #SPARK_LIFE
        bcc old
        bne fresh
        lda spark_col,x                 ; it goes out: the haze again
        sbc front_col                   ; carry is set
        bcc gone
        tay
        lda haze_colour,y
        sta thin_co
        lda haze,y
        bne put                         ; always
gone:   rts
none:   lda #SPARK_LIFE                 ; not yet, or no place this time
        sta spark_age,x
        rts
fresh:  jsr random                      ; a new one, near the front
        cmp #64
        bcs none
        and #15
        sec
        adc front_col
        cmp #40
        bcs none
        sta spark_col,x
        jsr random
        and #31
        cmp #25
        bcs none
        tay
        lda row_lo,y
        clc
        adc spark_col,x
        sta spark_lo,x
        lda row_hi,y
        adc #0
        sta spark_hi,x
        ldy #0
        tya
        sta spark_age,x
old:    lda spark_colour,y
        sta thin_co
        lda spark_kind,y
put:    sta thin_ch                     ; --- one cell: thin_ch, thin_co ---
        lda spark_lo,x
        sta p
        sta r
        sta bk
        sta bc
        lda spark_hi,x
        sta p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta r+1
        lda spark_hi,x
        adc #>(STILL - SCREEN)          ; (carry is clear)
        sta bk+1
        adc #>(STILL_COLOURS - STILL)
        sta bc+1
        ldy #0
        lda (bk),y
        cmp #ZC                         ; only over haze: not in the hole
        bcc out
        lda thin_ch
        sta (bk),y
        lda (p),y
        cmp #CH_PEBBLE_END              ; a shot is there: it will bring it back itself
        bcc :+
        cmp #DYN
        bcc out
:       lda thin_ch
        sta (p),y
        lda thin_co
        sta (r),y
        sta (bc),y
out:    rts
.endproc

.proc inside                            ; column A, fifth X: inside the hole, rows 9 to 12, where its picture leaves some cells free, it is
        pha                             ; dark: tmp+2 = 0 if the third cell of the five lies there, tmp+3 = 0 if the second one does. Else
        sec                             ; $ff. Keeps A, X; carry is clear
        sbc hole_mid
        clc
        adc #2
        ldy #$ff
        sty tmp+2
        sty tmp+3
        cmp #5
        bcs out
        iny
        cpx #4
        bne :+
        sty tmp+3
:       cpx #3
        bcs out
        sty tmp+2
out:    pla
        clc
        rts
.endproc
.proc thinner                           ; every fifth cell of some column gets the haze that belongs to its distance from the front
        jsr random
        and #31
        tax
        lda haze,x
        sta thin_ch
        lda haze_colour,x
        sta thin_co
        txa
        sec
        adc front_col
        cmp #40
        bcc :+
        rts
:       sta tmp
        jsr random
        and #7
        cmp #5
        bcc :+
        sbc #5
:       tax
cells:  lda tmp                         ; --- fifth X of column tmp: thin_ch, thin_co ---
        jsr inside
        adc forties,x                   ; (carry is clear)
        tay
        .repeat 5, i
        .scope
        lda STILL + i*200,y
        cmp #DYN
        bcc cell
        cmp #ZC
        bcc no
        cmp #ZC + 6                     ; a spark burns there
        bcs no
cell:   lda thin_ch
        .if i = 2 .or i = 1
        and tmp+4-i
        .endif
        sta STILL + i*200,y
        lda thin_co
        sta STILL_COLOURS + i*200,y
        lda SCREEN + i*200,y
        cmp #CH_PEBBLE_END
        bcc show
        cmp #DYN
        bcc no                          ; a shot
        cmp #LINE_CHAR
        bcs no                          ; the front
show:   lda STILL + i*200,y
        sta SCREEN + i*200,y
        lda thin_co
        sta COLOURS + i*200,y
no:
        .endscope
        .endrepeat
        rts
.endproc
.proc fill                              ; the next fifth of a column gets its haze. One after the other from the right border to the front, and none is left out:
        ldx fill_k                      ; from the disk this program may come when the front is already on its way: then the first
        cpx #5                          ; columns wait here until we have caught up
        bcc go
        lda fill_col
        cmp front_col
        beq out                         ; all of them, the one under the front, too
        dec fill_col
        ldx #0
        stx fill_k
go:     inc fill_k
        lda fill_col
        sta tmp
        sec
        sbc front_col
        tay
        lda haze,y
        sta thin_ch
        lda haze_colour,y
        sta thin_co
        jmp thinner::cells
out:    rts
.endproc

.segment "ZONE2"
; The edge of the hole. A cell has one colour besides black, so the haze cannot come into the cells of the bright ring. But where the
; hole has only some dots at its edge, the whole cell may be red: then there are no black steps around it. All 90 characters of the
; hole are used once, so they can be changed where they are, in all four sets; its map of colours, too, for the next step to the left.
; Nothing has to be put back: the next round unpacks the hole again. One cell in a frame, as soon as the front has passed it.
FRINGE_HAZE = ZC + 2            ; it stays like that while the haze around gets thinner: something in between
HOLE_MAP    = MAPS + HOLE3_CHARS*8
HOLE_TINTS  = HOLE_MAP + $800
; Places in the map (row * 14 + column), from the right to the left: at most 25 dots in each of the four pictures, 24 or more free ones
; outside of the ring. They belong to gfx/sheets/hole-14.png: another picture needs another list. No empty cell may be here (it would be
; character 0, the sky).
.ifdef TAPE
.ifndef CART
.segment "LATE"                         ; (room)
.endif
.endif
fringe_cells: .byte 97, 111, 125, 68, 82, 53, 67, 52, 136, 37, 149, 36, 148, 35, 34
              .byte 33, 145, 32, 144, 31, 115, 129, 44, 100, 43, 57, 99, 56, 70, 84
              .byte 0
.segment "ZONE2"
.assert HOLE3_W = 14 && HOLE3_H = 14 && HOLE3_CHARS = 90, error, "another hole: fringe_cells has to be made anew"
.proc fringe                            ; carry clear: one cell more is red
        lda hole_shown                  ; these are the characters of its last size
        eor #3
        ora load_step
        bne none
        ldy fringe_n
        lda fringe_cells,y
        beq none                        ; all of them
        tay
        ldx #12 - HOLE3_H/2 - 1         ; X = its row on the screen, A = its column in the hole
        sec
:       inx
        sbc #HOLE3_W
        bcs :-
        adc #HOLE3_W                    ; (carry is clear, and then set)
        clc
        adc hole_to
        cmp front_col                   ; only behind the front, not under it: the hole may take a step to the left
        bcc none
        beq none
        sta tmp
        inc fringe_n
        lda #2
        sta HOLE_TINTS,y
        lda HOLE_MAP,y
        sta tmp+1
        asl
        asl
        asl
        sta q
        lda tmp+1
        lsr
        lsr
        lsr
        lsr
        lsr
        ora #>CHARSET
        sta q+1
        lda #<(CHARSET + FRINGE_HAZE*8)
        sta u
        lda #>(CHARSET + FRINGE_HAZE*8)
        sta u+1
        jsr row_pointers
        ldy tmp
        lda (p),y
        cmp tmp+1
        bne :+                          ; a shot is there: it will bring the colour itself
        lda #2
        sta (r),y
:       lda #2
        sta (bc),y
        ldx #4
set:    ldy #7
:       lda (u),y                       ; (the haze of the same set: it rises here, too)
        ora (q),y
        sta (q),y
        dey
        bpl :-
        lda q+1
        clc
        adc #8
        sta q+1
        lda u+1
        adc #8
        sta u+1
        dex
        bne set
        rts                             ; carry is clear
none:   sec
        rts
.endproc

.proc burn_out                          ; the front has stopped: from there on it gets dark, two fifths of a column in each frame
        lda zone_state
        cmp #1
        bne :+
        lda #3
        sta zone_state
        lda front_col
        sta out_col
:       jsr fifth                       ; (from ZONE_CHARS on zone_step counts them)
fifth:  lda zone_step
        sec
        sbc #ZONE_CHARS
        tax
        clc
        lda out_col
        cmp #40
        bcc :+
        lda #2                          ; done
        sta zone_state
        lda #40
        sta pebble_end
        rts
:       adc forties,x
        tay
        .repeat 5, i
        .scope
        lda STILL + i*200,y
        cmp #ZC
        bcc no
        lda #0
        sta STILL + i*200,y
        sta SCREEN + i*200,y
        lda sky + i*5,x
        sta STILL_COLOURS + i*200,y
        sta COLOURS + i*200,y
no:
        .endscope
        .endrepeat
        inc zone_step
        cpx #4
        bcc :+
        lda #ZONE_CHARS
        sta zone_step
        inc out_col
:       rts
.endproc

.proc zone_shape                             ; the next character into all four sets
        lda zone_step
        inc zone_step
        asl
        asl
        asl
        sta tmp
        ora #7
        tay
        cmp #6*8
        bcs sparks
haze_:  tya                             ; the haze: from set to set two lines higher
        .repeat 4, s
        and #7
        ora tmp
        tax
        lda zone_shapes,x
        sta CHARSET + s*$800 + ZC*8,y
        .if s < 3
        txa
        clc
        adc #2
        .endif
        .endrepeat
        dey
        cpy tmp
        bpl haze_1
        rts
haze_1: bpl haze_                       ; always
sparks: lda zone_shapes,y
        .repeat 4, s
        sta CHARSET + s*$800 + ZC*8,y
        .endrepeat
        dey
        cpy tmp
        bpl sparks
        lda tmp                         ; and the front? (tmp = 8 * the number of the character)
        sec
        sbc #(ZONE_CHARS - 3) * 8
        bcc :+
        jmp line_shape
:       rts
.endproc
.ifdef TAPE
.ifndef CART
.segment "EXTRA"                        ; (room)
.endif
.endif
.proc line_shape                        ; A = 0, 8, 16: the line at 0, 2 or 4 pixels, to its right the haze that begins in the next column, in all
        ora #7                          ; four sets. No seam, because all the haze has the same phase. The line and the haze share a cell, so
        tax                             ; they have one colour
        lsr
        lsr
        lsr
        tay
        lda right_of,y
        sta tmp
        lda front_draw::bits,y
        sta tmp+1
        ldy #7
:       .repeat 4, s
        lda CHARSET + s*$800 + ZC*8,y
        and tmp
        ora tmp+1
        sta CHARSET + s*$800 + LINE_CHAR*8,x
        .endrepeat
        dex
        dey
        bpl :-
        rts
right_of: .byte %00111111, %00001111, %00000011
.endproc
.segment "ZONE2"

; The hole at its new place: q = characters, u = colours, X = row, Y = column, tmp = width, tmp+1 = height. Unlike draw_map it leaves alone what
; is around the hole, and it wipes the cells that the hole has left: one column more than its square.
.proc zone_map
        lda zone_state
        ora front_on
        bne :+
        jmp draw_map
:       sty at+1
        stx map_row
        lda #0                          ; (hole_draw has nothing to wipe)
        sta hole_edge
row:    ldx map_row
        lda row_lo,x
        clc
at:     adc #0
        sta p
        sta r
        sta bk
        sta bc
        lda row_hi,x
        adc #0
        sta p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta r+1
        lda p+1
        adc #>(STILL - SCREEN)          ; (carry is clear)
        sta bk+1
        adc #>(STILL_COLOURS - STILL)
        sta bc+1
        ldy tmp
        jmp empty
cell:   lda (q),y
        beq empty
        sta (p),y
        sta (bk),y
        lda (u),y
        sta (r),y
        sta (bc),y
next:   dey
        bpl cell
        lda q
        clc
        adc tmp
        sta q
        bcc :+
        inc q+1
        clc
:       lda u
        adc tmp
        sta u
        bcc :+
        inc u+1
:       inc map_row
        dec tmp+1
        bne row
        rts
empty:  lda (bk),y
        cmp #DYN
        bcc next
        cmp #ZC
        bcs next
        sty keep+1                      ; the hole was here
        lda map_row                     ; inside of it (rows 10 and 11, columns 5 to 8 of the hole) it stays dark, see "inside"
        lsr
        eor #5
        bne :+
        cpy #5
        bcc :+
        cpy #9
        bcc dark
:
        tya
        clc
        adc at+1
        ldx zone_state
        dex
        bne dark
        sec                             ; in the zone?
        sbc front_col
        bcc dark
        beq under
        tax
        lda haze_colour - 1,x
        sta thin_co
        lda haze - 1,x
        bne put                         ; always
dark:   ldx map_row
        lda sky,x
        sta thin_co
        lda #0
put:
keep:   ldy #0
        sta (p),y
        sta (bk),y
        lda thin_co
        sta (r),y
        sta (bc),y
        jmp next
under:  ldy keep+1                      ; the front is just there: the line stays, but what is behind it must be the haze, for this
        lda #ZC                         ; column has had its turn ("fill_col") while the hole was still here
        sta (bk),y
        lda #2
        sta (bc),y
        jmp next
.endproc
