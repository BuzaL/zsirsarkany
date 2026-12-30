; ---------------------------------------------------------------------------
; The red zone: what the area behind the red line (src/game/front.s) could look like. This is the game itself, its program
; from build/game-raw.prg, with these pieces in places that are free while a round is played; build.py turns some of its
; calls to here. It begins two bars before the line does, and when the line has stopped, once more from there, for ever.
;   keys 1-5: the variants     fire (joystick 2) or space: the next one     joystick 2: fly by yourself
; Everything works as it would in the game: a cell goes to the screen and to the "still picture" ($C800), so shots, rings and the
; line itself bring it back by the game's own code. The zone never touches the hole, sprites are in front of it.
; ---------------------------------------------------------------------------
.include "game.inc"             ; addresses in the game, made by build.py
SCREEN  = $6000
STILL   = $c800
COLOURS = $d800
SCREEN_TO_COLOURS = >(COLOURS - SCREEN)
CHARSET = $4000
DYN     = 128
ZC      = 243                   ; characters behind the hole's and its maps: 13 are free in all four sets
DOT     = 63                    ; variant 1 has two that stars and pebbles may cross (in the game they are the boxes on the settings' page)
CH_FRONT = 61
CH_BEAM = 30
CH_PEBBLE = 17
CH_PEBBLE_END = 30
CH_STAR_END = 17
FIRST_BAR = 47                  ; one before the line starts
LINE_STAR = 218                 ; behind this raster line there is no time for the zone in this frame
DOTS = 1
TURNS = 2
PASSES = 3
EMBERS = 4
NOTHING = 5
UP = 1
DOWN = 2
LEFT = 4
RIGHT = 8
FIRE = 16

.segment "ZONE"
; ---- the calls that build.py changes come to these ----
        jmp z_begin             ; $E000 instead of first_screen
        jmp z_input             ; $E003 instead of read_input
        jmp z_front             ; $E006 instead of front_update
        jmp z_stars             ; $E009 instead of stars_update
        jmp z_map               ; $E00C instead of draw_map in hole_draw
        jmp z_pebbles           ; $E00F instead of pebbles_update
variant:   .byte 1
wanted:    .byte 1              ; ... from the next beginning on
ending:    .byte 0              ; frames since the line has stopped
z_row:     .byte 0
z_col:     .byte 0
z_ch:      .byte 0
z_co:      .byte 0
dense:     .byte 0              ; variant 3: 1 = as it is after the second pass
fill_col:  .byte 0              ; first pass: the column being filled, and how many of its cells are there
fill_n:    .byte 0
over_col:  .byte 0              ; second pass
over_n:    .byte 0
clock_:    .byte 0
spark:     .byte 0              ; <> 0: put_cell shows this instead
spark_co:  .byte 0
spark_n:   .byte 0
heal_row:  .byte 0
heal_col:  .byte 0
rock_at:   .byte 0
by_hand:   .byte 0              ; frames until the pilot takes over again
goal:      .byte 0
key_was:   .byte 0
fire_was:  .byte 0
young:     .byte 20
crowd:     .byte 0              ; <> 0: as many rocks as in a round of the game, and they are not cleared at the beginning (measure.py)
rate:      .byte 0

; ---- the beginning: straight into the last bars of a round, normal, one player, stage 2 of a later lap (the line goes its full way) ----
.proc z_begin
        ldx #0
        lda #$80                ; no texts: every one of them is one blank
:       sta $0400,x
        sta $0500,x
        sta $0600,x
        sta $0700,x
        inx
        bne :-
        lda #1                  ; the hole's pictures are there
        sta disk_have
        lda #6
        sta round
        lda #1
        sta players
        sta set_level
        jsr no_menu
        jsr planet_stop
        lda #0
        sta m_damage            ; rocks do no harm here
        sta m_damage+1
        sta m_damage+2
        lda #FIRST_BAR          ; (the hole is unpacked first)
.endproc                        ; falls through
.proc begin_at                  ; A = bar
        pha
        lda #0
        sta front_on
        sta ending
        sta hole_edge
        jsr clear_field
        lda #0
        ldx crowd
        bne :+
        jsr rocks_clear
        lda #14                 ; half as many as the game has here: so there is more to see of the zone
:       sta m_step
        lda #40                 ; (tempo and kind of the section are set where it begins)
        sei
        jsr music_init
        pla
        jsr music_init
        cli
        ldx #$ff
        stx bar
        stx last_tick
        stx ready_bar
        lda wanted
        sta variant
        jsr shapes
        lda #39
        sta fill_col
        sta over_col
        lda #0
        sta fill_n
        sta over_n
        ldx #1                  ; it looks to the left: away from the hole
        stx face
        lda #1
        sta fall_way
        ldy variant
        lda label_at - 1,y
        tay
        ldx #0
:       lda labels,y
        beq :+
        cmp #' '
        bne have
        lda #0
have:   sta SCREEN + 24 * 40,x
        sta STILL + 24 * 40,x
        lda #7
        sta COLOURS + 24 * 40,x
        sta STILL + $400 + 24 * 40,x
        iny
        inx
        bne :-
:       rts
.endproc

; ---- the line: as front_update, but nobody is eaten and nobody survives. When it has stopped, a moment to look at it ----
.proc z_front
        lda #40
        sta hp
        lda ending
        beq run
        inc ending
        lda music_bar
        cmp #53                 ; the last bar before everything falls: go back in its last beat
        bcc out
        bne again
        lda music_tick
        cmp #26
        bcc out
again:  lda #FIRST_BAR
        jmp begin_at
run:    lda wanted
        cmp variant
        bne again
        lda front_on
        beq out
        lda music_scale
        lsr
        clc
        adc #FRONT_SPEED
        sta tmp
        lda front_xl
        sec
        sbc tmp
        sta front_xl
        bcs out
        dec front_x
        jsr front_draw
        lda m_front
        cmp front_x
        bcc out
        inc ending
out:    rts
.endproc

.segment "ZONEA"
; ---- who flies: the player, or if he does nothing for four seconds a simple pilot ----
.proc z_input
        jsr read_input
        lda #0                  ; the numbers
        sta stop_key            ; (there is nowhere to go)
        sta tmp
        ldy #4
:       lda key_col,y
        sta $dc00
        lda $dc01
        and key_bit,y
        bne :+
        iny
        sty tmp
        dey
:       dey
        bpl :--
        lda #$ff
        sta $dc00
        lda $dc01               ; (joystick 1 looks like them)
        cmp #$ff
        bne :+
        lda tmp
        cmp key_was
        sta key_was
        beq :+
        tax
        beq :+
        sta wanted
:       lda input
        and #15
        beq :+
        lda #200
        sta by_hand
:       lda input
        and #FIRE
        ldy bomb_hit            ; (that is what the space bar is while a joystick plays)
        beq :+
        lda #FIRE
:       cmp fire_was
        sta fire_was
        beq :+
        tax
        beq :+
        ldx wanted
        inx
        cpx #NOTHING + 1
        bcc set
        ldx #1
set:    stx wanted
:       lda young               ; (what is down when it begins does not count)
        beq :+
        dec young
        lda #1
        sta wanted
:       lda #0
        sta bomb_hit
        lda by_hand
        beq pilot
        dec by_hand
        rts
pilot:  lda input               ; (his own shots only)
        and #<~FIRE
        sta input
        lda frame
        and #63
        bne :+
        ldx goal
        inx
        cpx #GOALS
        bcc keep
        ldx #0
keep:   stx goal
:       ldx goal
        lda goals_y,x
        sec
        sbc ship_y
        ldy #DOWN
        bcs :+
        eor #$ff
        ldy #UP
:       cmp #5
        bcc :+
        tya
        ora input
        sta input
:       lda goals_x,x
        cmp ship_xh
        bcs :+
        lda input
        ora #LEFT
        sta input
:       lda frame
        and #63
        cmp #20
        bcc no
        cmp #24
        bcs no
        lda input
        ora #FIRE
        sta input
        lda #FIRE
        sta pressed
no:     rts
key_col: .byte $7f, $7f, $fd, $fd, $fb          ; 1 2 3 4 5
key_bit: .byte $01, $08, $01, $08, $01
goals_y: .byte 70, 130, 200, 160, 96, 180, 120, 60
goals_x: .byte 34, 26, 38, 30, 24, 40, 28, 36
GOALS = 8
.endproc

.segment "ZONE"
; ---- behind the game's own stars: the work of the zone ----
.proc z_stars
        jsr stars_update
        lda variant
        cmp #DOTS
        bne :+
        jsr over_stars          ; stars go on through the dots
:       lda front_on
        beq out
        lda #LINE_STAR
        jsr too_late
        bcc z_work
out:    rts
.endproc
.proc z_work
        inc clock_
        ldx variant
        lda work_hi - 1,x
        pha
        lda work_lo - 1,x
        pha
        rts
work_lo: .lobytes w_dots - 1, w_turns - 1, w_passes - 1, w_embers - 1, w_out - 1
work_hi: .hibytes w_dots - 1, w_turns - 1, w_passes - 1, w_embers - 1, w_out - 1
.endproc
w_out:  rts

.proc z_pebbles
        jsr pebbles_update
        lda variant
        cmp #DOTS
        bne w_out
        lda front_on
        beq w_out
        ldx pebble_last         ; ... and so do pebbles
next:   lda pb_on,x
        beq no
        ldy pb_at,x
        cpy front_col
        bcc no
        beq no
        lda pb_lo,x
        sta p
        sta r
        sta bk
        lda pb_hi,x
        sta p+1
        clc
        adc #SCREEN_TO_COLOURS
        sta r+1
        lda pb_hi,x
        adc #>(STILL - SCREEN)
        sta bk+1
        dey                     ; the cell it has just left
        cpy front_col
        beq :+
        lda (p),y
        bne :+
        lda (bk),y
        sta (p),y
        lda #2
        sta (r),y
:       iny
        stx save_x
        lda pb_frac,x
        tax
        lda star_char,x
        tax
        jsr dotted
        bne :+
        lda pebble_left - 1,x
        sta (p),y
:       cpy #39
        beq :+
        iny
        jsr dotted
        bne :+
        lda pebble_right - 1,x
        sta (p),y
:       ldx save_x
no:     dex
        bpl next
        rts
dotted: lda (p),y
        cmp #DOT
        beq :+
        cmp #DOT + 1
:       rts
.endproc

.proc w_dots                    ; 1: from top to bottom, and dots that something has left behind come back
        ldy #6
        jsr filling
        jmp heal
.endproc
.proc w_turns                   ; 2: one column from both ends to the middle, the next one from the middle to both ends
        ldy #3
        jsr filling
        jsr heal
        jmp boil
.endproc
.proc w_passes                  ; 3: every column twice: thin from the ends to the middle, dense from the middle to the ends
        lda #0
        sta dense
        ldy #3
        jsr filling
        lda #1
        sta dense
        lda over_col
        ldy ending
        bne :+
        sec
        sbc #4
        bcc done
:       cmp front_col
        bcc done
        beq done
        lda #3
        sta rate
more:   ldy over_n
        ldx from_middle,y
        ldy over_col
        jsr put_cell
        inc over_n
        lda over_n
        cmp #25
        bcc :+
        lda #0
        sta over_n
        dec over_col
        lda #0
        sta rate                ; (the next column in the next frame)
        beq done
:       dec rate
        bne more
done:   jsr heal
        jmp boil
.endproc

.proc filling                   ; the first pass: Y cells
        sty rate
more:   lda fill_col
        cmp front_col
        bcc out
        beq out
        ldy fill_n
        lda variant
        cmp #DOTS
        bne :+
        tya                     ; from the top
        tax
        bpl have
:       cmp #TURNS
        bne in
        lda fill_col
        lsr
        bcs in
        ldx from_middle,y
        bpl have
in:     ldx from_ends,y
have:   ldy fill_col
        jsr put_cell
        inc fill_n
        lda fill_n
        cmp #25
        bcc :+
        lda #0
        sta fill_n
        dec fill_col
:       dec rate
        bne more
out:    rts
.endproc
from_ends:   .repeat 25, i
        .byte (i & 1) * (24 - i / 2) + (1 - (i & 1)) * (i / 2)
        .endrepeat
from_middle: .repeat 25, j
        .byte ((24 - j) & 1) * (24 - (24 - j) / 2) + (1 - ((24 - j) & 1)) * ((24 - j) / 2)
        .endrepeat

.proc put_cell                  ; X = row, Y = column. Not on the hole
        stx z_row
        sty z_col
        lda row_lo,x
        sta p
        sta r
        sta bk
        sta bc
        lda row_hi,x
        sta p+1
        clc
        adc #SCREEN_TO_COLOURS
        sta r+1
        lda row_hi,x
        adc #>(STILL - SCREEN)
        sta bk+1
        adc #4
        sta bc+1
        lda (bk),y
        cmp #DYN
        bcc :+
        cmp #ZC
        bcc out
:       jsr look
        lda z_ch
        sta (bk),y
        lda z_co
        sta (bc),y
        cpy front_col
        beq out
        lda (p),y
        cmp #CH_BEAM
        bcc :+
        cmp #DYN
        bcs :+
        cmp #DOT
        bcc out                 ; a shot is there: it will bring it back itself
:       tax
        lda z_co
        sta (r),y
        lda z_ch
        bne :+
        cpx #CH_STAR_END        ; (a blank leaves the star alone)
        bcc out
:       sta (p),y
out:    rts
.endproc

.proc look                      ; what is to be seen in row z_row, column z_col: z_ch, z_co. Keeps Y
        tya                     ; inside the hole it is dark (some cells that its picture leaves free)
        clc
        adc #2 + 1
        sbc hole_mid
        cmp #5
        bcs :+
        lda z_row
        sbc #10 - 1
        cmp #3
        bcc blank
:       lda spark
        beq :+
        sta z_ch
        lda spark_co
        sta z_co
        rts
:
        ldx z_row
        lda row_mix,x
        clc
        adc column_mix,y
        tax
        lda mix,x
        ldx variant
        cpx #DOTS
        bne :+
        and #1                  ; two kinds of thin dots, dark red
        adc #DOT - 1            ; (carry is set)
        ldx #2
        bne have
:       cpx #EMBERS
        beq embers
        and #31
        tax
        lda variant
        cmp #PASSES
        bne :+
        lda dense
        bne :+
        cpx #13                 ; the first pass: only some of them
        bcs blank
:       lda rock_colour,x
        sta z_co
        lda rock_kind,x
        sta z_ch
        rts
blank:  lda #0
        ldx #2
have:   sta z_ch
        stx z_co
        rts
embers: tya                     ; a red haze: the farther from the line, the thinner
        sec
        sbc front_col
        bcs :+
        lda #0
:       tax
        lda haze,x
        sta z_ch
        lda haze_colour,x
        sta z_co
        rts
.endproc

.proc heal                      ; four cells per frame: what shots, rings, stars and pebbles have left blank
        lda #4
        sta rate
next:   ldx heal_row
        ldy heal_col
        cpy front_col
        bcc around
        beq around
        lda row_lo,x
        sta p
        sta bk
        sta r
        lda row_hi,x
        sta p+1
        clc
        adc #>(STILL - SCREEN)
        sta bk+1
        lda row_hi,x
        adc #SCREEN_TO_COLOURS
        sta r+1
        lda (p),y
        bne :+
        lda (bk),y
        cmp #ZC
        bcs back
        cmp #DOT
        beq back
        cmp #DOT + 1
        bne :+
back:   sta (p),y
        lda bk
        sta bc
        lda bk+1
        clc
        adc #4
        sta bc+1
        lda (bc),y
        sta (r),y
:       dec heal_col
        bpl :+
around: lda #39
        sta heal_col
        inc heal_row
        lda heal_row
        cmp #25
        bcc :+
        lda #0
        sta heal_row
:       dec rate
        bne next
        rts
.endproc

.proc boil                      ; every sixth frame one of the six kinds of rocks turns on
        lda clock_
        and #3
        bne out
        ldx rock_at
        inx
        cpx #6 * 4
        bcc :+
        ldx #0
:       stx rock_at
        lda turn_kind,x         ; kind * 8
        tay
        lda turn_from,x
        tax
        lda #8
        sta rate
:       lda rocks,x
        sta CHARSET + ZC * 8,y
        sta CHARSET + $800 + ZC * 8,y
        sta CHARSET + $1000 + ZC * 8,y
        sta CHARSET + $1800 + ZC * 8,y
        iny
        inx
        dec rate
        bne :-
out:    rts
.endproc
turn_kind: .repeat 24, i        ; (kinds in turn, not all rocks at once)
        .byte (i .mod 6) * 8
        .endrepeat
turn_from: .repeat 24, i
        .byte (i .mod 6) * 32 + (i / 6) * 8
        .endrepeat

.proc w_embers                  ; 4: new columns, the haze gets thinner here and there, and sparks flare up in it
        ldy #4
        jsr filling
        lda #6
        sta rate
next:   lda #31
        jsr somewhere
        bcs :+
        jsr put_cell
:       dec rate
        bne next
        lda clock_              ; three of the twelve sparks
        and #3
        clc
        adc #8
one:    sta spark_n
        tax
        inc spark_age,x
        ldy spark_age,x
        cpy #SPARK_LIFE
        bcc burns
        bne :+
        ldy spark_col,x         ; it goes out: the haze again
        cpy front_col
        bcc :+
        beq :+
        lda spark_row,x
        tax
        jsr put_cell
        jmp done
:       lda #15                 ; a new one, near the line
        jsr somewhere
        bcs done
        stx tmp
        ldx spark_n
        lda tmp
        sta spark_row,x
        tya
        sta spark_col,x
        lda #0
        sta spark_age,x
        tay
burns:  lda spark_kind,y
        sta spark
        lda spark_colour,y
        sta spark_co
        ldy spark_col,x
        lda spark_row,x
        tax
        jsr put_cell
        lda #0
        sta spark
done:   lda spark_n
        sec
        sbc #4
        bcs one
        rts
somewhere: sta tmp              ; a cell of the zone, at most A columns from the line: X = row, Y = column; carry set: this time none
        jsr random
        and #31
        cmp #25
        bcs none
        tax
        jsr random
        and tmp
        sec
        adc front_col
        cmp #40
        bcs none
        cmp fill_col            ; (not before it has been filled)
        beq none
        tay
        rol
        eor #1
        lsr
none:   rts
.endproc

.proc z_map                     ; the hole at its new place: q = characters, u = colours, X = row, Y = column, tmp = width, tmp+1 = height.
                                ; Unlike draw_map it leaves alone what is outside the hole, and it wipes the cells the hole has left
        sty at+1
        stx z_row
        lda #0                  ; (and hole_draw has nothing to wipe)
        sta hole_edge
row:    ldx z_row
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
        adc #SCREEN_TO_COLOURS
        sta r+1
        lda p+1
        adc #>(STILL - SCREEN)
        sta bk+1
        adc #4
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
:       inc z_row
        dec tmp+1
        bne row
        rts
empty:  lda (bk),y
        cmp #DYN
        bcc next
        cmp #ZC
        bcs next
        sty keep+1              ; the hole was here
        tya
        clc
        adc at+1
        sta z_col
        tay
        lda #0
        ldx front_on
        beq sky
        cpy fill_col            ; in the zone, and it is filled already?
        bcc sky
        beq sky
        ldx variant
        cpx #NOTHING
        beq sky
        ldx #0
        cpy over_col
        bcc :+
        beq :+
        inx
:       stx dense
        jsr look
        jmp put
sky:    sta z_ch
        lda #2
        sta z_co
        cpy front_col
        bcs put
        ldx z_row
        ldy row_layer,x
        lda layer_colour,y
        sta z_co
put:
keep:   ldy #0
        lda z_ch
        sta (p),y
        sta (bk),y
        lda z_co
        sta (r),y
        sta (bc),y
        jmp next
.endproc

.proc shapes                    ; the variant's characters into all four sets
        ldy #15                 ; the two of dots
:       lda dots,y
        .repeat 4, s
        sta CHARSET + s * $800 + DOT * 8,y
        .endrepeat
        dey
        bpl :-
        lda variant
        cmp #EMBERS
        beq fire
        ldy #47
:       lda turn_first,y
        tax
        lda rocks,x
        .repeat 4, s
        sta CHARSET + s * $800 + ZC * 8,y
        .endrepeat
        dey
        bpl :-
        rts
fire:   ldy #6 * 8 - 1          ; the haze: from set to set it goes up by two lines, so it moves with the turning hole: that costs no time
:       tya
        and #$f8
        sta tmp
        tya
        .repeat 4, s
        and #7
        ora tmp
        tax
        lda flames,x
        sta CHARSET + s * $800 + ZC * 8,y
        txa
        clc
        adc #2
        .endrepeat
        dey
        bpl :-
        ldy #4 * 8 - 1          ; sparks
:       lda sparks,y
        .repeat 4, s
        sta CHARSET + s * $800 + (ZC + 6) * 8,y
        .endrepeat
        dey
        bpl :-
        rts
turn_first: .repeat 6, k
        .repeat 8, i
        .byte k * 32 + i
        .endrepeat
        .endrepeat
.endproc

.include "tables.inc"           ; made by build.py: mix, row_mix, column_mix, dots, rocks, flames, labels, label_at

; which rocks: 13 of 32 come with the first pass; 14 red, 9 gold, 4 dark, 5 blank: black
rock_kind:   .byte ZC,ZC+1,ZC+2,ZC+3,ZC+4,ZC+5,ZC,ZC+2,ZC+1,ZC+3,ZC+5,ZC+4,ZC+1
             .byte ZC,ZC+3,ZC+5,ZC+2,ZC+4,ZC+1,ZC,ZC+3,ZC+2,ZC+5,ZC+4,ZC,ZC+2,ZC+1, 0,0,0,0,0
rock_colour: .byte 2,2,2,7,2,8,2,10,2,7,2,8,9
             .byte 2,2,8,2,7,10,2,2,8,2,7,9,10,2, 2,2,2,2,2
; the haze by the distance from the line in columns, and a spark's life
haze:    .byte ZC,ZC,ZC+1,ZC+1,ZC+1,ZC+2,ZC+2,ZC+2,ZC+3,ZC+3,ZC+3,ZC+4,ZC+4,ZC+4,ZC+4,ZC+5,ZC+5,ZC+5,ZC+5,ZC+5,ZC+5,ZC+5,ZC+5,ZC+5,ZC+5,ZC+5
haze_colour: .byte 2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,2,9,9,9,9,9,9,9
spark_kind:   .byte ZC+6,ZC+7,ZC+8,ZC+9,ZC+9,ZC+8,ZC+8,ZC+7,ZC+7,ZC+6
SPARK_LIFE = * - spark_kind
spark_colour: .byte 10,8,7,1,7,7,8,8,10,2
spark_row: .res 12, 0
spark_col: .res 12, 0
spark_age: .byte 10, 13, 16, 19, 22, 25, 28, 31, 34, 37, 40, 43

; ---- stars over the dots (variant 1): the game's star does not enter a cell with a dot, so it is put there, and the dot comes back
.macro over n, row
        .local line, left, no
line = SCREEN + (row) * 40
        ldy st_col + n
        cpy front_col
        bcc no
        beq left
        lda line,y
        cmp #DOT
        bcc left
        cmp #DOT + 2
        bcs left
        ldx st_frac + n
        lda star_char,x
        .if .strat(ROW_LAYERS, row) = '2'
        clc
        adc near_char
        .endif
        sta line,y
left:   cpy #39
        beq no
        lda line + 1,y
        bne no
        lda STILL + (row) * 40 + 1,y
        sta line + 1,y
no:
.endmacro
.define ROW_LAYERS "1010201002101020010201010"
.segment "ZONEB"
.proc over_stars
        lda front_on
        bne :+
        rts
:       .repeat 15, k
        over 23 - k, (k * 7) .mod 25
        .endrepeat
        jmp over_more
.endproc
.segment "ZONEA"
.proc over_more
        .repeat 9, k
        over 23 - (k + 15), ((k + 15) * 7) .mod 25
        .endrepeat
        rts
.endproc
