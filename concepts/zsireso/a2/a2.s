; ---------------------------------------------------------------------------
; Ending A2: "Hazateres", the way home. A film between two laps of the game (docs/BEFEJEZES.md); with ALONE a program of its own.
; The two pictures and what belongs to them only are in place.s.
; The whole window is run by one loop that takes exactly one line per round: it writes the sky's colour of the next line
; and one more register from a script (one entry per line). The script
;   - keeps the beam from fetching the picture until the line where it shall begin, so it can rise without being copied,
;   - changes from letters (rows 0-8) to the picture (rows 9-24),
;   - gives the sprites new places on the way down (stars, drops of grease).
; The sky is a table of 456 lines; the descent moves a window over it.
; ---------------------------------------------------------------------------
SPLIT_AT = 53                   ; (for parts of the engine that are not used here)
ZONE_AT  = 12
LINE_END = 34                   ; second timer: from cycle 51 of a line to cycle 22 of the next one it is not above this
HAS_LEAVE = 1
OWN_UNPACK = 1                  ; (nothing is packed here: tools/film.js and the loader do that)
.define MORE_IRQS do_lines
.include "engine.inc"
.include "song.inc"
.include "../../src/film/film.inc"
.include "gen/place.inc"
.include "gen/story.inc"

SCREEN  = $5c00
CHARS   = $6000
PICTURE = $6000 + 9 * 320
TOP     = 51                    ; first line of the window
NOTHING = $2f                   ; a register that does not exist
LANE    = 47                    ; the lines LANE + 5 * k of the script belong to $d011
KERNEL  = 45                    ; the loop's interrupt; it starts one line later
KID     = 4                     ; sprites
RAIN    = 5
.segment "LOADADDR"
        .word $0801
.segment "EXEHDR"
        .word nextline, 2026
        .byte $9e, "2061", 0
nextline: .word 0
        .assert * = $080d, lderror, "the film begins at $080d"
.ifdef ALONE
        jmp alone
.else
        jmp start
.endif

.segment "ZEROPAGE"
down_f:       .res 1            ; how far down it still is: part, dots
down:         .res 2
down_ptr:     .res 2            ; steps
down_on:      .res 1
down_step:    .res 1            ; dots in this picture
in_space:     .res 1            ; <> 0: the sky is black
row0:         .res 1            ; line of the first row
row0_is:      .res 1            ; the one the script has been made for
script_busy:  .res 1
logic_busy:   .res 1
cue:          .res 1
star_on:      .res 1            ; 0, 1 (bright) - 3 (dark)
star_v:       .res 1            ; 0-47
star_t:       .res 1
star_made:    .res 1            ; the script's star_v
star_twice:   .res 1
kid_on:       .res 1
kid_t:        .res 1
kid_x:        .res 2
kid_f:        .res 1
rain_on:      .res 1
rain_p:       .res 1            ; 0-51
rain_front:   .res 1            ; drops above this line only
rain_tail:    .res 1            ; ... and below this one
rain_stop:    .res 1
medal_n:      .res 1            ; medals so far
medal_t:      .res 1            ; time of the last one
line_t:       .res 1            ; <> 0: the last line is being written
line_n:       .res 1
last_from:    .res 2
last_to:      .res 2
last_at:      .res 1            ; the last line's first column, and how many
last_wide:    .res 1
used_n:       .res 1
drops_down:   .res 1            ; for place.s
drop_x:       .res 1
text_at:      .res 2            ; texts
glyph_at:     .res 2
number:       .res 2            ; what is on the medal
n_t:          .res 4
place_at:     .res 1            ; column of the number
r_t:          .res 6
m_t:          .res 6
p_t:          .res 12
.import __BSS_LOAD__: absolute, __BSS_SIZE__: absolute
.segment "BSS"
        .align 256
sreg:         .res 256          ; the script: which register at the beginning of which line
sval:         .res 256 + 64     ; (letters' lanes may go beyond the end)
star_x:       .res 20           ; five bands of four stars
star_h:       .res 20
rain_x:       .res 12           ; four drops in three columns
rain_y:       .res 12
rain_pic:     .res 3
used:         .res 48
digit_char:   .res 10
digits:       .res 4            ; a number as characters, blanks in front
last_dots:    .res 41 * 8       ; the last line's columns, four dots in each of 8 rows; first an empty one
pose_left = POSE_LEFT
pose_right = POSE_RIGHT

.segment "CODE"
start:  sei
        lda #$35
        sta $01
        ldx #FILM_STACK
        txs
        cld
        ldx #$f8
        lda #0
        sta D011
        sta $d015
        sta $d020
        sta $d021
:       sta $02,x               ; (not the player's two bytes)
        dex
        bne :-
        sta $02
:       .repeat 7, i            ; the variables
        sta $c200 + i * 256,x
        .endrepeat
        .assert __BSS_LOAD__ >= $c200 .and __BSS_LOAD__ + __BSS_SIZE__ <= $c900, lderror, "variables"
        inx
        bne :-
        sta shot_mode
        jsr steady_timer
        jsr second_timer
        jmp home

; --- the loop of the lines ---------------------------------------------------------
        .align 256
do_lines:
        lda script_busy
        beq :+
        inc late
:       lda #KERNEL + 1         ; always the same rhythm: the last round begins two lines before the end of the window
:       cmp LINE
        bne :-
kernel: .repeat 4, i            ; 37 cycles; when all sprites are on a line, 44 are left
        ldx LINE
        .if i = 0
kernel_end = * + 1
        cpx #246
        bcs lines_done
        .endif
        .ident(.sprintf("sky%d", i)) = * + 1
        ldy $ffff,x             ; colour of the next line
        lda sreg+1,x
        sta .ident(.sprintf("reg%d", i))
        lda sval+1,x
        ldx #LINE_END
:       cpx $dd06
        bcc :-
        sty $d021
        .ident(.sprintf("reg%d", i)) = * + 1
        sta $d02f
        .endrepeat
        jmp kernel
lines_done:
        lda rain_on
        beq :+
        lda rain_pic            ; the lowest drops may have hit the ground
        sta SCREEN + $3f8 + RAIN
        lda rain_pic+1
        sta SCREEN + $3f9 + RAIN
        lda rain_pic+2
        sta SCREEN + $3fa + RAIN
:       jmp iq_hard
        .assert >do_lines = >lines_done, warning, "the loop crosses a page"

scene_frame:                    ; (from the frame's interrupt, when the prepared sprites have been shown)
        lda logic_busy
        bne :+
        inc logic_busy
        rts
:       inc late                ; the last picture's work is not done: leave this one out
        pla
        pla
        jmp iq_hard

scene_logic:                    ; first the script for the picture that comes, for what has just been shown ...
        inc script_busy
        jsr script
        dec script_busy
        jsr descend             ; ... then everything moves on
        jsr do_flight
        jsr show_dragons
        jsr move_stars
        jsr move_rain
        jsr move_kid
        jsr move_medals
        jsr write_line
        dec logic_busy
        rts

.segment "INIT"
.proc second_timer              ; counts lines like the first one, but starts again in the middle of the line
        sei
        lda #0
        sta $dd0f
        sta $dd07
        lda #62
        sta $dd06
:       lda $dd04
        cmp #53
        bcs :-
        cmp #42
        bcc :-
        clc
        SLIDE SPLIT_AT          ; cycle 52
        ldx #5
:       dex
        bne :-
        lda #$11
        sta $dd0f
        rts
.endproc

; --- the script --------------------------------------------------------------------
.segment "CODE2"
.proc script
        lda star_on             ; if the stars have not moved up or down, only their places from the left are new
        beq new
        lda star_v
        cmp star_made
        beq quick
        bcs new                 ; (the bands have changed their places)
        lda star_made
        bmi new
        lda D011                ; up by a line or two: when music and events have taken much time the stars stay on their
        bpl new                 ; lines for this picture
        lda LINE
        cmp #<288
        bcc new
quick:  ldy star_made
        jsr star_quick
        jmp other
new:    lda #NOTHING            ; forget the old one: the stars ...
        ldy star_made
        bpl :+
        jmp @rain
:
        .repeat 36, i
        ldx star_lines + i * 48,y
        sta sreg,x
        .endrepeat
        ldx star_twice
        bne :+
        jmp @rain
:
        .repeat 36, i
        ldx star_lines + (36 + i) * 48,y
        sta sreg,x
        .endrepeat
        ldx #0
        stx star_twice
@rain:  ldx #$ff
        stx star_made
        ldx used_n              ; ... and the rain
        beq gone
:       ldy used-1,x
        sta sreg,y
        dex
        bne :-
gone:   stx used_n
        lda star_on
        beq :+
        ldy star_v
        sty star_made
        jsr star_script
:       lda rain_on
        beq other
        jsr rain_script
other:  lda in_space            ; the window over the sky
        beq :+
        lda #<(sky + 1)
        ldx #>(sky + 1)
        bne aim
:       lda #<(sky + 1 + SKY_HOME)
        sec
        sbc down
        tay
        lda #>(sky + 1 + SKY_HOME)
        sbc down+1
        tax
        tya
aim:    .repeat 4, i
        sta .ident(.sprintf("sky%d", i))
        stx .ident(.sprintf("sky%d", i)) + 1
        .endrepeat
        ldx #250
        lda in_space
        bne last
        lda row0
        cmp #250 - (HORIZON - TOP + SKY_END)
        bcs last
        adc #HORIZON - TOP + SKY_END ; below the horizon there is no sky any more
        tax
last:   stx kernel_end
        lda row0
        cmp row0_is
        beq :+
        jsr lanes
:       rts
.endproc
.macro BAND_HIGH b
        lda star_h + b * 4
        ora star_h + b * 4 + 1
        ora star_h + b * 4 + 2
        ora star_h + b * 4 + 3
        sta r_t
        lda $d010
        and #$0f
        ora r_t
.endmacro
.proc star_quick
        .repeat 4, b
        .repeat 4, i
        ldx star_lines + (b * 9 + 4 + i) * 48,y
        lda star_x + (b + 1) * 4 + i
        sta sval,x
        .endrepeat
        ldx star_lines + (b * 9 + 8) * 48,y
        BAND_HIGH (b + 1)
        sta sval,x
        .endrepeat
        lda star_twice
        bne :+
        rts
:       .repeat 4, b            ; the same once more
        .repeat 5, i
        ldx star_lines + (b * 9 + 4 + i) * 48,y
        lda sval,x
        ldx star_lines + (52 + b * 5 + i) * 48,y
        sta sval,x
        .endrepeat
        .endrepeat
        rts
.endproc

.proc lanes                     ; $d011 of the whole picture; A = row0
        tay
        cmp row0_is
        sty row0_is
        bcc lower
        ldy #LANE               ; it is farther down than before: everything above it is new
:       lda keep_off,y          ; always too late for the next line of fetching
        sta sval,y
        tya
        clc
        adc #5
        tay
        cpy #250
        bcc :-
        ldy row0
lower:  ldx lane_of - TOP,y   ; the first lane that belongs to the picture: from there on ...
        lda fill_at,x
        sta fill_jump+1
        lda lane_line,x
        tax
        tya
        and #7
        ora #$38
fill_jump: jsr fill             ; ... the picture's setting (its own mode from row 8 on, that is an empty one)
        and #$1f
        .repeat 14, i           ; the 14 lanes before that are for letters
        sta sval + i * 5,x
        .endrepeat
        rts
.endproc
        .align 256
fill:   .repeat 41, i
        sta sval + LANE + i * 5
        .endrepeat
        rts
        .assert >fill = >(* - 1), lderror, "fill lies in two pages"

; the stars of the bands 1-4 (band 0 has the places the frame's interrupt has written). Y = star_v; star_lines tells which
; line each of the 36 entries has (made by story2.py): per band four places from the top, when the sprites above have
; begun, then four from the left and the high bits, when they are over
.macro PUT reg, n
        ldx star_lines + (n) * 48,y
        sta sval,x
        lda #reg
        sta sreg,x
.endmacro
.proc star_script
        .repeat 4, b
        .repeat 4, i
        tya
        clc
        adc #8 + (b + 1) * 48 + (i * 11 .mod 16)
        PUT 9 + i * 2, b * 9 + i
        .endrepeat
        .repeat 4, i
        lda star_x + (b + 1) * 4 + i
        PUT 8 + i * 2, b * 9 + 4 + i
        .endrepeat
        BAND_HIGH (b + 1)
        PUT $10, b * 9 + 8
        .endrepeat
        lda in_space
        bne :+
        rts
:       sta star_twice
                                ; while the planet comes the loop may leave out a line (see next_line): everything once more,
                                ; on lines with another distance from the lines of fetching
        .repeat 4, b
        .repeat 4, i
        tya
        clc
        adc #8 + (b + 1) * 48 + (i * 11 .mod 16)
        PUT 9 + i * 2, 36 + b * 4 + i
        .endrepeat
        .repeat 4, i
        lda star_x + (b + 1) * 4 + i
        PUT 8 + i * 2, 52 + b * 5 + i
        .endrepeat
        ldx star_lines + (b * 9 + 8) * 48,y
        lda sval,x
        PUT $10, 52 + b * 5 + 4
        .endrepeat
        rts
.endproc

.proc rain_script               ; the drops 1-3 of every column
        ldx #2
column: stx r_t
        txa
        asl
        clc
        adc #<(RAIN * 2)
        sta r_t+1               ; register x
        lda rain_p
        clc
        adc rain_off,x
        cmp #52
        bcc :+
        sbc #52
        clc
:       adc #22                 ; the line when the drop above is over
        sta r_t+2
        txa
        clc
        adc #3
        tax
drop:   ldy r_t+2
        lda first_line,y
        tay
        lda rain_x,x
        sta r_t+3
        lda r_t+1
        jsr put
        lda rain_y,x
        sta r_t+3
        lda r_t+1
        ora #1
        jsr put
        lda r_t+2
        clc
        adc #52
        sta r_t+2
        inx
        inx
        inx
        cpx #12
        bcc drop
        ldx r_t
        dex
        bpl column
        rts
.endproc
.proc put                       ; A = register, r_t+3 = value, Y = line, or the next free one
        sta r_t+4
        bne test
:       lda next_line,y
        tay
test:   lda sreg,y
        cmp #NOTHING
        bne :-
        lda r_t+4
        sta sreg,y
        lda r_t+3
        sta sval,y
        sty r_t+5
        ldy used_n
        lda r_t+5
        sta used,y
        inc used_n
        ldy r_t+5
        rts
.endproc

; --- the way down ------------------------------------------------------------------
.proc descend
        lda #0
        sta down_step
        lda down_on
        beq place
        ldy #0
        lda (down_ptr),y
        cmp #255
        bne :+
        sty down_on
        sty down
        sty down+1
        jmp place
:       inc down_ptr
        bne :+
        inc down_ptr+1
:       asl                     ; 1/128 dots
        sta l_t
        tya
        rol
        sta l_t+1
        lda down
        sta l_t+2
        sec
        lda down_f
        sbc l_t
        sta down_f
        lda down
        sbc l_t+1
        sta down
        bcs :+
        dec down+1
:       lda l_t+2
        sec
        sbc down
        sta down_step
place:  lda down+1
        bne far
        lda down
        cmp #199
        bcc :+
far:    lda #199
:       clc
        adc #TOP
        ldx cue                 ; (its place in memory is being filled)
        cpx #2
        bcc :+
        lda #250
:       sta row0
        rts
.endproc

; --- stars ----------------------------------------------------------------------------
.proc move_stars
        lda star_on
        bne :+
        rts
:       inc star_t
        .repeat 4, i
        .scope
        .if i = 0               ; one layer moves in every second picture
        lda star_t
        lsr
        bcc :+
        jmp over
:
        .endif
        .repeat 5, b
        .scope
        lda star_x + b * 4 + i
        sec
        sbc #.max(1, (1 << i) / 2)
        sta star_x + b * 4 + i
        bcs on
        lda star_h + b * 4 + i
        eor #$10 << i
        sta star_h + b * 4 + i
        beq on                  ; it was beyond 255
        lda star_x + b * 4 + i  ; from the left edge to the right one
        clc
        adc #120
        sta star_x + b * 4 + i
on:
        .endscope
        .endrepeat
over:
        .endscope
        .endrepeat
        lda star_v              ; they go up with the sky
        sec
        sbc down_step
        bcc :+
        jmp same
:       ldy #0                  ; the bands change their places
        ldx #3
:       lda star_x,x
        pha
        lda star_h,x
        pha
        dex
        bpl :-
        .repeat 16, i
        lda star_x + 4 + i
        sta star_x + i
        lda star_h + 4 + i
        sta star_h + i
        .endrepeat
        ldy #16
:       pla
        sta star_h,y
        pla
        sta star_x,y
        iny
        cpy #20
        bne :-
        lda star_v
        sec
        sbc down_step
        clc
        adc #48
same:   ldx in_space
        bne :+                  ; (nothing moves up there)
        sta star_v
:       lda s_msb
        and #$0f
        ora star_h
        ora star_h+1
        ora star_h+2
        ora star_h+3
        sta s_msb
        lda star_on
        asl
        asl
        tay
        .repeat 4, i
        lda star_x + i
        sta s_xy + 8 + i * 2
        lda star_v
        clc
        adc #8 + (i * 11 .mod 16)
        sta s_xy + 9 + i * 2
        lda star_ink - 4 + i,y
        sta s_col + 4 + i
        lda #STAR0 + i
        sta s_pic + 4 + i
        .endrepeat
        lda s_en
        ora #$f0
        sta s_en
        rts
.endproc

; --- the rain of grease -----------------------------------------------------------------
.proc move_rain
        lda rain_on
        bne :+
        rts
:       lda rain_front
        cmp #254
        bcs :+
        adc #2
        sta rain_front
:       lda rain_stop
        beq :+
        lda rain_tail
        clc
        adc #2
        sta rain_tail
        cmp #210
        bcc :+
        lda #0                  ; it is over
        sta rain_on
        lda s_en
        and #$1f
        sta s_en
        rts
:       lda rain_p
        clc
        adc #2
        cmp #52
        bcc :+
        sbc #52
:       sta rain_p
        ldx #2
column: lda rain_p
        clc
        adc rain_off,x
        cmp #52
        bcc :+
        sbc #52
:       sta l_t
        cmp #2
        bcs :+
        lda rain_x+6,x          ; a new one on top
        sta rain_x+9,x
        lda rain_x+3,x
        sta rain_x+6,x
        lda rain_x,x
        sta rain_x+3,x
        jsr new_drop
:       stx l_t+1
        lda #DROP
        sta rain_pic,x
        txa
        clc
        adc #9
        tay                     ; the lowest first
        lda l_t
        clc
        adc #156
drop:   sta l_t+2
        cmp rain_front
        bcs hidden
        cmp rain_tail
        bcs :+
hidden: lda #255
        bne have
:       cmp rain_ground,x
        bcc have
        sbc rain_ground,x       ; it has arrived: drops jump up
        cmp #2
        bcs :+
        pha
        inc drops_down          ; (two lines per picture: this happens once)
        lda rain_x,y
        sta drop_x
        pla
:       cmp #12
        bcs hidden
        lsr
        lsr
        lsr
        clc
        adc #SPLASH0
        sta rain_pic,x
        lda rain_ground,x
have:   sta rain_y,y
        dey
        dey
        dey
        bmi :+
        lda l_t+2
        sec
        sbc #52
        jmp drop
:       lda #DROP
        sta s_pic+RAIN,x
        lda #7
        sta s_col+RAIN,x
        txa
        asl
        tay
        lda rain_x,x
        sta s_xy + RAIN * 2,y
        lda rain_y,x
        sta s_xy + RAIN * 2 + 1,y
        dex
        bmi :+
        jmp column
:       lda s_msb
        and #$1f
        ora #$80
        sta s_msb
        lda s_en
        ora #$e0
        sta s_en
        rts
new_drop: ldy rain_seed
        iny
        tya
        and #15
        sta rain_seed
        tay
        lda chance,y            ; 0-79
        clc
        adc rain_left,x
        sta rain_x,x
        rts
rain_seed: .byte 0
.endproc

; --- the small dragon ----------------------------------------------------------------------
.proc move_kid
        lda kid_on
        bne :+
        rts
:       lda #3
        sta s_col+KID
        lda s_en
        ora #1 << KID
        sta s_en
        inc kid_t
        lda kid_on
        cmp #2
        beq there
        lda kid_f               ; it runs, three dots in two pictures
        eor #1
        sta kid_f
        clc
        adc #1
        sta l_t
        lda kid_x
        sec
        sbc l_t
        sta kid_x
        bcs :+
        dec kid_x+1
:       lda kid_t
        lsr
        lsr
        and #3
        tay
        lda run_pics,y
        sta s_pic+KID
        ldy #0                  ; hops
        lda kid_t
:       cmp #12
        bcc :+
        sbc #12
        bcs :-
:       tay
        lda kid_t               ; the meadow goes down to the left
        cmp #KID_DOWN
        bcc :+
        lda #KID_DOWN
:       lsr
        lsr
        lsr
        clc
        adc #GROUND - KID_DOWN / 8
        sec
        sbc RUN_HOP,y
        sta s_xy + KID * 2 + 1
        lda kid_x+1
        bne place
        lda kid_x
        cmp #KID_TO
        bcs place
        inc kid_on
        lda #0
        sta kid_t
place:  lda kid_x
        sta s_xy + KID * 2
        lda kid_x+1
        beq :+
        lda s_msb
        ora #1 << KID
        bne :++
:       lda s_msb
        and #<~(1 << KID)
:       sta s_msb
        rts
there:  ldy kid_t
        cpy #UP_LEN
        bcc :+
        ldy #0
        sty kid_t
:       lda #GROUND
        sec
        sbc UP_HOP,y
        sta s_xy + KID * 2 + 1
        lda #KID_UP
        cpy #18
        bcc :+
        lda #KID_FRONT
:       sta s_pic+KID
        rts
.endproc

; --- medals: they fall, bounce, get a name and a number that counts up -------------------------
.proc move_medals
        ldx medal_n
        bne :+
out:    rts
:       dex
        ldy medal_t
        cpy #255
        beq out
        inc medal_t
        cpy #FALL_LEN
        bcs lies
        txa
        asl
        tax
        lda MEDAL_FALL,y
        sta s_xy + RAIN * 2 + 1,x
        ldx medal_n
        dex
        lda #7
        cpy #HIT
        bcc :+
        cpy #HIT + 5
        bcs :+
        lda #1                  ; a flash when it arrives
:       sta s_col+RAIN,x
lies:   cpy #HIT
        beq name
        bcs counts
none:   rts
name:   txa
        asl
        adc #1                  ; (line 1, 3, 5)
        jsr find_text
        ldx medal_n
        lda middle_of - 1,x
        jsr centred
        jsr print
        lda number+1            ; where the number will be: in the middle as it is at the end
        ldx number
        jsr decimal
        lda medal_n
        asl
        jsr find_text
        tya
        sec
        adc n_t                 ; digits, a blank, what it is
        tay
        ldx medal_n
        lda middle_of - 1,x
        jsr centred
        clc
        adc #40 - 4
        adc n_t
        sta place_at
        rts
counts: cpy #30
        bcc none
        cpy #30 + COUNT_LEN
        beq unit
        bcs none
        tya
        and #7
        eor #30 & 7
        bne :+
        lda #5
        sei
        jsr sfx_play
        cli
        ldy medal_t
        dey
:       cpy #29 + COUNT_LEN
        bne :+
        lda number+1
        ldx number
        jmp show
:       lda COUNTS - 30,y       ; a part of it: number * n / 256
        sta n_t
        lda #0
        sta n_t+1
        sta n_t+2
        sta n_t+3
        ldx #8
:       asl n_t+1
        rol n_t+2
        rol n_t+3
        asl n_t
        bcc :+
        clc
        lda n_t+1
        adc number
        sta n_t+1
        lda n_t+2
        adc number+1
        sta n_t+2
        bcc :+
        inc n_t+3
:       dex
        bne :--
        lda n_t+3
        ldx n_t+2
show:   jsr decimal
        ldx place_at
        ldy #0
:       lda digits,y
        sta SCREEN + 5 * 40,x
        inx
        iny
        cpy #4
        bne :-
        rts
unit:   lda medal_n
        asl
        jsr find_text
        lda place_at
        clc
        adc #5
.endproc                        ; falls through
.proc print                     ; the text at text_at, column A of row 5 (from 40 on: of row 6)
        tax
        ldy #0
:       lda (text_at),y
        beq out
        cmp #255
        bne :+
        lda #0
:       sta SCREEN + 5 * 40,x
        inx
        iny
        bne :--
out:    rts
.endproc
.proc centred                   ; Y = length, A = its middle -> A = first column
        sta n_t+3
        tya
        lsr
        eor #$ff
        sec
        adc n_t+3
        rts
.endproc
.proc decimal                   ; A, X = number, high byte first -> digits, n_t = how many
        sta n_t+2
        stx n_t+1
        ldx #0
        stx n_t
each:   ldy #255
        sec
:       iny
        lda n_t+1
        sbc ten_lo,x
        sta n_t+1
        lda n_t+2
        sbc ten_hi,x
        sta n_t+2
        bcs :-
        lda n_t+1               ; once too often
        adc ten_lo,x
        sta n_t+1
        lda n_t+2
        adc ten_hi,x
        sta n_t+2
        tya
        bne digit
        lda n_t
        bne digit
        cpx #3
        beq digit
        lda #0                  ; a blank in front
        beq have
digit:  inc n_t
        lda digit_char,y
have:   sta digits,x
        inx
        cpx #4
        bne each
        rts
ten_lo: .byte <1000, 100, 10, 1
ten_hi: .byte >1000, 0, 0, 0
.endproc

; --- texts: tools/film.js puts one language to film_text: how many pictures of letters, the pictures, then the lines -------------
.proc find_text                 ; A = line -> text_at, Y = its length
        tax
        lda film_text           ; behind the pictures
        jsr times_8
        lda text_at             ; (picture 0 does not exist: 8 further)
        adc #8
        sta text_at
        bcc next
        inc text_at+1
next:   ldy #0
:       lda (text_at),y
        beq :+
        iny
        bne :-
:       dex
        bmi out
        iny
        tya
        clc
        adc text_at
        sta text_at
        bcc next
        inc text_at+1
        bcs next
out:    rts
times_8: sta text_at            ; A = letter -> text_at = its picture; carry clear, X stays
        lda #0
        .repeat 3
        asl text_at
        rol
        .endrepeat
        tay
        lda text_at
        clc
        adc #<(film_text + 1 - 8)
        sta text_at
        tya
        adc #>(film_text + 1 - 8)
        sta text_at+1
        clc
        rts
.endproc

.proc write_line                ; the last line, column by column; then a gleam runs over it
LINE_COLOUR = $d800 + LAST_ROW * 40
        lda line_t
        bne :+
out:    rts
:       ldx line_n
        cpx last_wide
        bcc :+
        jmp gleam
:       inc line_t
        lda line_t
        lsr
        bcs out
        lda #0                  ; the letters are 3, their shadow one dot to the right and one down is 1, the ground's dots stay
        sta l_t
        tay
row:    lda (last_from),y       ; the column before: its last dot throws a shadow on this one
        sta l_t+2
        tya
        clc
        adc #8
        tay
        lda (last_from),y
        sta l_t+1
        tya
        sbc #7                  ; (carry is clear)
        asl
        tay
        jsr dots                ; the upper line with the shadow of the row before
        lda l_t+1
        lsr
        lsr l_t+2
        bcc :+
        ora #8
:       sta l_t
        iny
        jsr dots
        cpy #7
        bne :+
        lda last_to             ; the lower one of the two cells
        clc
        adc #<(320 - 8)
        sta last_to
        lda last_to+1
        adc #>(320 - 8)
        sta last_to+1
:       tya
        lsr
        tay
        iny
        cpy #8
        bne row
        lda last_to             ; the next column
        sec
        sbc #<(320 - 16)
        sta last_to
        lda last_to+1
        sbc #>(320 - 16)
        sta last_to+1
        lda last_from
        clc
        adc #8
        sta last_from
        bcc :+
        inc last_from+1
:       inc line_n
        lda #1
        sta line_t
        rts
dots:   ldx l_t                 ; line Y: letter l_t+1, shadow l_t
        lda four,x
        and #$55
        sta l_t+4
        lda l_t+1
        ora l_t
        tax
        lda four,x
        eor #$ff
        and (last_to),y
        ora l_t+4
        ldx l_t+1
        ora four,x
        sta (last_to),y
        rts
four:   .repeat 16, i
        .byte (i & 8) * 24 + (i & 4) * 12 + (i & 2) * 6 + (i & 1) * 3
        .endrepeat
gleam:  inc line_t
        bne :+
        inc line_t
:       lda line_t
        and #127
        tay
        cpy last_wide
        bcs :+
        adc last_at
        tax
        lda #1
        sta LINE_COLOUR,x
        sta LINE_COLOUR + 40,x
:       tya
        sec
        sbc #4
        bcc done
        cmp last_wide
        bcs done
        adc last_at
        tax
        lda #LETTERS_UP
        sta LINE_COLOUR,x
        lda #LETTERS_DOWN
        sta LINE_COLOUR + 40,x
done:   rts
.endproc

; --- events ------------------------------------------------------------------------------------
event_table: .word ev_nothing-1, ev_part-1, ev_boom-1, ev_sound-1, ev_colour0-1, ev_colour1-1, ev_cue-1, ev_drop-1, ev_stars-1, ev_nothing-1
        .word ev_kid-1, ev_rain-1, ev_medal-1, ev_line-1, ev_over-1
back_:  lda ev_ptr              ; this event again
        sec
        sbc #3
        sta ev_ptr
        bcs :+
        dec ev_ptr+1
:       rts
ev_nothing:
        cmp #1
        beq back_
        rts
ev_part: tax                    ; 0: on the way, 1: they are at home. Songs of the game
        lda tunes,x
        sei
        jsr music_part
        cli
        rts
tunes:  .byte MUSIC_MENU, MUSIC_WIN
ev_boom: sei
        jsr music_boom
        cli
        rts
ev_sound: sei
        jsr sfx_play
        cli
        rts
ev_colour0: sta fly_col
        rts
ev_colour1: sta fly_col+1
        rts
ev_cue: inc cue
        rts
ev_drop: tax                    ; 1: the planet comes, 2: down to it
        lda #<drop
        ldy #>drop
        dex
        beq :+
        stx down+1              ; (SKY_HOME is more than 255)
        lda #0
        sta in_space
        lda #<SKY_HOME
        sta down
        lda #<(drop + DROP2)
        ldy #>(drop + DROP2)
:       sta down_ptr
        sty down_ptr+1
        lda #0
        sta down_f
        inc down_on
        rts
        .assert SKY_HOME > 255 .and SKY_HOME < 512, error
ev_stars: sta star_on
        cmp #0
        bne :+
        lda s_en
        and #$0f
        sta s_en
        lda s_msb
        and #$0f
        sta s_msb
        lda #$ff                ; from now on all sprites have three colours
        sta $d01c
:       rts
ev_kid: sta kid_on
        lda #<KID_FROM
        sta kid_x
        lda #>KID_FROM
        sta kid_x+1
        rts
ev_rain: cmp #0
        beq :+
        sta rain_on
        rts
:       inc rain_stop
        rts
ev_medal: tax
        inx
        stx medal_n
        dex
        lda #0
        sta medal_t
        lda #$e0                ; twice as big
        sta $d017
        sta $d01d
        txa
        clc
        adc #MEDAL0
        sta s_pic+RAIN,x
        txa
        asl
        tay
        lda medal_x,x
        sta s_xy + RAIN * 2,y
        ldy count_what,x        ; how many: the game has counted them
        lda FILM_INFO,y
        sta number
        lda FILM_INFO + 1,y
        cpx #1
        bne :+
        lda #0                  ; (one byte)
:       cmp #>10000
        bcc set
        bne high
        ldy number
        cpy #<10000
        bcc set
high:   lda #<9999              ; there is room for four digits
        sta number
        lda #>9999
set:    sta number+1
        lda s_msb
        and #$7f
        cpx #2
        bne :+
        ora #$80
:       sta s_msb
        lda s_en
        ora bit_of+RAIN,x
        sta s_en
        rts
ev_line: sta line_t
        lda #<last_dots
        sta last_from
        lda #>last_dots
        sta last_from+1
        lda #40                 ; (40 - width) / 2 cells from the left
        sec
        sbc last_wide
        lsr
        sta last_at
        asl
        asl
        asl                     ; (up to 160)
        adc #<(CHARS + LAST_ROW * 320)
        sta last_to
        lda #0
        adc #>(CHARS + LAST_ROW * 320)
        sta last_to+1
        rts

; --- the end -------------------------------------------------------------------------------------
.segment "CODE2"
skip_film: lda frame+1          ; fire: not in the first second
        bne :+
        lda frame
        cmp #50
        bcc not_yet
:       lda #1
        bne leave
ev_over: lda #0
leave:  sei
        sta film_skip
        ldx #FILM_STACK
        txs
        lda #0
        sta $d01a
        sta $d011
        sta $d015
        sta $d017
        sta $d01d
        sta $d020
        sta $d418
        sta $dd0e
        sta $dd0f
        lda #$ff
        sta $d019
        jmp FILM_OVER
not_yet: rts

; --- the main program ----------------------------------------------------------------------------
.proc home
        ldx #0
        txa
:       sta SCREEN,x            ; no letters
        sta SCREEN + 9 * 40 - 256,x
        sta CHARS,x
        sta CHARS+$100,x
        sta CHARS+$200,x
        .repeat 3, i
        sta CHARS + 8 * 320 + i * 32,x ; row 8 of the picture is empty, too
        .endrepeat
        inx
        bne :-
        ldx #0
:       lda #7
        sta $d800,x
        lda film_text + 1,x     ; letter n is character n (64 at most)
        sta CHARS + 8,x
        lda film_text + 257,x
        sta CHARS + 8 + 256,x
        lda #NOTHING
        sta sreg,x
        lda #0
        sta sval,x
        inx
        bne :-
        ldx #39
:       lda #1
        sta $d800 + 6 * 40,x
        dex
        bpl :-
        ldy #LANE
:       lda #$11
        sta sreg,y
        tya
        clc
        adc #5
        tay
        cpy #250
        bcc :-
        lda #0
        sta $7fff               ; what the chip shows when it has nothing to show
        jsr place_first
        jsr texts
        ldx #19
:       lda stars,x
        asl
        sta star_x,x
        lda #0
        rol
        beq :+
        txa
        and #3
        tay
        lda bit_of+4,y
:       sta star_h,x
        dex
        bpl :--
        ldx #11
:       lda rain_drops,x
        sta rain_x,x
        lda #255
        sta rain_y,x
        dex
        bpl :-
        lda #20
        sta star_v
        lda #178
        sta down
        lda #TOP + 178
        sta row0
        inc in_space
        lda #$ff
        sta star_made
        lda #4
        sta mo_every
        lda #<flight
        ldy #>flight
        jsr take_flight
        lda #<(event_list + 1)
        sta ev_ptr
        lda #>(event_list + 1)
        sta ev_ptr+1
        lda event_list
        sta ev_wait
        lda #11
        sta $d025
        lda #1
        sta $d026
        lda #$0f
        sta $d01c
        lda #0
        sta $d017
        sta $d01d
        sta $d01b
        lda #$1f
        sta v_d011
        lda #$10                ; 38 columns: the colour changes have some room at both edges
        sta v_d016
        lda #$78
        sta v_d018
        lda #2
        sta v_bank
        ldx #2
:       lda irq_line,x
        sta iq_lo,x
        lda irq_do,x
        sta iq_do,x
        lda #0
        sta iq_hi,x
        dex
        bpl :-
        lda #3
        sta iq_end
        jsr script              ; the first one
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        lda #$ff
        sta $d019
        ldx #0
        stx iq_at
        jsr iq_arm
        lda #1
        sta $d01a
        cli
wait:   lda cue
        beq wait
        jsr place_change
        lda #0
        sta cue
live:   jsr place_live
        jmp live
.endproc

.segment "INIT"
.proc texts                     ; the digits, and the columns of the last line
        lda #0
        jsr find_text
        ldy #9
:       lda (text_at),y
        sta digit_char,y
        dey
        bpl :-
        lda #7
        jsr find_text
        lda text_at
        sta glyph_at
        lda text_at+1
        sta glyph_at+1
        lda #<(last_dots + 8)
        sta last_to
        lda #>(last_dots + 8)
        sta last_to+1
each:   ldy m_t
        inc m_t
        lda (glyph_at),y
        beq out
        cmp #255
        beq column              ; a blank: one column (the memory is empty)
        jsr find_text::times_8
        ldy #7                  ; which dots does it use from left to right?
        lda #0
:       ora (text_at),y
        dey
        bpl :-
        ldx #255
:       inx
        asl
        bcc :-
        stx m_t+1
        and #%00111111          ; three dots or fewer (the first one is out already): a narrow letter, one column
        beq narrow
        ldy #7
:       lda (text_at),y
        lsr
        lsr
        lsr
        lsr
        sta (last_to),y
        dey
        bpl :-
        jsr column_on
        ldy #7
:       lda (text_at),y
        and #15
        sta (last_to),y
        dey
        bpl :-
        bmi column
narrow: ldy #7
:       lda (text_at),y         ; from its first dot on, one dot from the left edge
        ldx m_t+1
        beq :++
:       asl
        dex
        bne :-
:       .repeat 5
        lsr
        .endrepeat
        sta (last_to),y
        dey
        bpl :---
column: jsr column_on
        cmp #38                 ; (more are not to be seen)
        bcc each
out:    rts
column_on: lda last_to
        clc
        adc #8
        sta last_to
        bcc :+
        inc last_to+1
:       inc last_wide
        lda last_wide
        rts
.endproc

.segment "DATA"
        .align 256
keep_off:                       ; the line that would fetch is 6 after a lane, one after the next lane; an entry may be written at the end of the line before
        .repeat 256, i
        .byte ((i + 254) & 7) | $18
        .endrepeat
; For the rain: the next free line, and the first one from a line on. Not the lanes, and not the second line after a line of
; fetching: when there are sprites on a line of fetching, too, the loop comes too late for it and leaves it out.
.define TAKEN(l) ((l) .mod 5 = LANE .mod 5 .or (l) .mod 8 = (TOP + 2) .mod 8)
.macro FREE_FROM l
        .if .not TAKEN(l)
        .byte <(l)
        .elseif .not TAKEN(l + 1)
        .byte <(l + 1)
        .else
        .byte <(l + 2)
        .endif
.endmacro
lane_of: .repeat 256 - TOP, i    ; for row0 = TOP + i: number of the first lane from line row0 - 6 on
        .byte (TOP + i - 6 - LANE + 4 + 5) / 5 - 1
        .endrepeat
fill_at: .repeat 48, i
        .byte <(fill + 3 * i)
        .endrepeat
lane_line: .repeat 42, i
        .byte <(LANE + 5 * i)
        .endrepeat
next_line: .repeat 256, i
        FREE_FROM i + 1
        .endrepeat
first_line: .repeat 256, i      ; (the loop's first round carries out the entry of line KERNEL + 2)
        .if i < KERNEL + 2
        FREE_FROM KERNEL + 2
        .else
        FREE_FROM i
        .endif
        .endrepeat
star_lines: .incbin "gen/starlines.bin"
sky:    .incbin "gen/sky.bin"
        .res 80, 7              ; (as below the horizon)
irq_line: .byte 255, 8, KERNEL
irq_do:   .byte IQ_FRAME, IQ_MUSIC, IQ_MORE
star_ink: .byte 11, 12, 15, 1,  11, 11, 12, 15,  11, 11, 11, 12
stars:  .byte 20, 150, 90, 61,  133, 40, 12, 170,  75, 101, 160, 20,  168, 9, 57, 120,  44, 128, 110, 84
rain_off:  .byte 0, 17, 34
chance: .byte 11, 64, 37, 78, 22, 50, 5, 70, 31, 57, 17, 74, 43, 2, 60, 27
run_pics: .byte KID_RUN0, KID_RUN1, KID_RUN2, KID_RUN1
medal_x:  .byte 56, 160, <264
middle_of: .byte 7, 20, 33      ; the medals' columns
count_what: .byte film_rocks - FILM_INFO, film_falls - FILM_INFO, film_grease - FILM_INFO
drop:   .incbin "gen/drop.bin"
event_list: .incbin "gen/events.bin"
.segment "SPRITES"
        .incbin "gen/sprites.bin"
flight: .incbin "gen/flight.bin"
.include "place.s"

.segment "TEXT"
film_text:
.ifdef ALONE
        .incbin "end-a2-text.bin"
.else
        .res $300
.endif
.ifdef ALONE                    ; to look at it without the game: what the loader would leave
.segment "ALONE"
alone:  sei
        ldx #0
:       lda stub,x
        sta FILM_OVER,x
        inx
        cpx #stub_end - stub
        bne :-
        ldx #4
:       lda facts,x
        sta film_rocks,x
        dex
        bpl :-
        jmp start
facts:  .word 1284
        .byte 3
        .word 92
stub:   lda #$37                ; back to BASIC
        sta $01
        jmp $fce2
stub_end:
.endif
