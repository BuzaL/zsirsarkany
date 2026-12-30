; ---------------------------------------------------------------------------
; Ending A2: "Hazateres", the way home. A film between two laps of the game (docs/BEFEJEZES.md); with ALONE a program of its own.
; Two small dragons freeze beside a dying star; their parents bring grease until it burns again. The pictures and what belongs to them only are in place.s.
; While the ground comes into the picture, the whole window is run by one loop that takes exactly one line per round and writes one register from a
; script (one entry per line). The script
;   - keeps the beam from fetching the picture until the line where it shall begin, so it can rise without being copied,
;   - changes from letters (rows 0-8) to the picture (rows 9-24),
;   - gives the sprites new places on the way down (stars).
; When it stands still, one interrupt between letters and picture is enough ("still"), and the main program has time to paint.
; ---------------------------------------------------------------------------
SPLIT_AT = 53                   ; (for parts of the engine that are not used here)
ZONE_AT  = 12
LINE_END = 34                   ; second timer: from cycle 51 of a line to cycle 22 of the next one it is not above this
HAS_LEAVE = 1
NO_SPLIT = 1
NO_ZONES = 1
OWN_UNPACK = 1                  ; (nothing is packed here: tools/film.js and the loader do that)
.define MORE_IRQS do_lines, do_lower
.include "engine.inc"
.import music_tick
.include "song.inc"
.include "../../src/film/film.inc"
.include "place.inc"           ; (gen/rock or gen/sand)
.include "gen/story.inc"

SCREEN  = $5c00
CHARS   = $6000
PICTURE = $6000 + 9 * 320
TOP     = 51                    ; first line of the window
NOTHING = $2f                   ; a register that does not exist
LANE    = 47                    ; the lines LANE + 5 * k of the script belong to $d011
KERNEL  = 45                    ; the loop's interrupt; it starts one line later
DROP4   = 4                     ; sprites: from here on stars, then drops of grease
RAIN    = 5                     ; medals
SPARKS  = 5                     ; 0-4: sparks, when the parents are in the picture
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
row0:         .res 1            ; line of the first row
row0_is:      .res 1            ; the one the script has been made for
script_busy:  .res 1
still:        .res 1
logic_busy:   .res 1
cue:          .res 1            ; 1: the star flares up, 2: the family is in the picture
flash_t:      .res 1
seed:         .res 1
star_on:      .res 1            ; 0, 1 (bright) - 3 (dark)
star_v:       .res 1            ; 0-47
star_t:       .res 1
star_made:    .res 1            ; the script's star_v
star_twice:   .res 1
medal_n:      .res 1            ; medals so far
medal_t:      .res 1            ; time of the last one
fade:         .res 1
drops_down:   .res 1            ; for place.s: how many have reached the star
text_at:      .res 2            ; texts
glyph_at:     .res 2
number:       .res 2            ; what is on the medal
n_t:          .res 4
place_at:     .res 1            ; column of the number
r_t:          .res 6
m_t:          .res 6
p_t:          .res 20
.import __BSS_LOAD__: absolute, __BSS_SIZE__: absolute
.segment "BSS"
        .align 256
black:        .res 256          ; the sky
keep_off:     .res 256          ; the line that would fetch is 6 after a lane, one after the next lane; an entry may be written at the end of the line before
sreg:         .res 256          ; the script: which register at the beginning of which line
sval:         .res 256 + 64     ; (letters' lanes may go beyond the end)
star_x:       .res 20           ; five bands of four stars
star_h:       .res 20
throw_t:      .res 4            ; four drops: how long they still fly, 0 = none
throw_x:      .res 12           ; place: part of a dot, dots, dots / 256
throw_dx:     .res 8            ; for one picture
throw_y:      .res 8
throw_dy:     .res 8
spark_x:      .res SPARKS
spark_y:      .res SPARKS
spark_t:      .res SPARKS
digit_char:   .res 10
digits:       .res 4            ; a number as characters, blanks in front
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
:       .repeat 9, i            ; the variables
        sta $c200 + i * 256,x
        .endrepeat
        .assert __BSS_LOAD__ >= $c200 .and __BSS_LOAD__ + __BSS_SIZE__ <= $cb00, lderror, "variables"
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
        ldy black,x             ; (colour of the next line)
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
lines_done: jmp iq_hard
        .assert >do_lines = >lines_done, warning, "the loop crosses a page"

do_lower:                       ; still: the picture begins
        lda #$3b
        sta D011
        jmp iq_hard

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
        lda still
        bne :+
        inc script_busy
        jsr script
        dec script_busy
        jsr descend             ; ... then everything moves on
        jsr move_stars
:       lda cue
        bne :+
        jsr do_flight
        jsr show_dragons
        jsr move_drops
        jmp :++
:       jsr flash
        jsr move_sparks
:       jsr move_medals
        lda fade                ; the music fades out: 60 ... 1
        beq :+
        dec fade
        lda fade
        lsr
        lsr
        ora #$10
        sta $d418
:       dec logic_busy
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
        jmp @gone
:
        .repeat 36, i
        ldx star_lines + i * 48,y
        sta sreg,x
        .endrepeat
        ldx star_twice
        bne :+
        jmp @gone
:
        .repeat 36, i
        ldx star_lines + (36 + i) * 48,y
        sta sreg,x
        .endrepeat
        ldx #0
        stx star_twice
@gone:  ldx #$ff
        stx star_made
        lda star_on
        beq other
        ldy star_v
        sty star_made
        jsr star_script
other:  lda row0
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
        lda #1
        sta star_twice
                                ; while the ground comes the loop may leave out a line (see next_line): everything once more,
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
        sta row0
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
        lda s_msb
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

; --- grease: it flies from a dragon's mouth to the star ------------------------------------------
STAR_SX = STAR_X + 24 - 12              ; the drop's sprite when it has arrived
STAR_SY = STAR_Y + 50 - 14
ev_throw: tay                           ; A = dragon
        ldx #3
:       lda throw_t,x
        beq :+
        dex
        bpl :-
        rts
:       lda #FALL + 1
        sta throw_t,x
        txa                             ; tables of 2 and 3 bytes
        asl
        sta l_t+2
        lda fly_x+2,y                   ; from its middle
        clc
        adc #12
        sta throw_x+4,x
        lda fly_x+4,y
        adc #0
        sta throw_x+8,x
        lda #128
        sta throw_x,x
        lda fly_y+2,y
        clc
        adc #4
        ldy l_t+2
        sta throw_y+1,y
        lda #128
        sta throw_y,y
        sec                             ; as far as it is, / 32: * 8 in parts of a dot
        lda #STAR_SX
        sbc throw_x+4,x
        sta l_t
        lda #0
        sbc throw_x+8,x
        .repeat 3
        asl l_t
        rol
        .endrepeat
        sta throw_dx+1,y
        lda l_t
        sta throw_dx,y
        sec
        lda #STAR_SY
        sbc throw_y+1,y
        sta l_t
        lda #0
        sbc #0
        .repeat 3
        asl l_t
        rol
        .endrepeat
        sta throw_dy+1,y
        lda l_t
        sta throw_dy,y
        rts
.proc move_drops
        lda still
        bne :+
        rts
:       ldx #3
each:   lda throw_t,x
        beq hide
        dec throw_t,x
        bne fly
        inc drops_down                  ; it has arrived
hide:   lda s_en
        and not_bit+4,x
        sta s_en
        jmp next
fly:    txa
        asl
        tay
        clc
        lda throw_x,x
        adc throw_dx,y
        sta throw_x,x
        lda throw_x+4,x
        adc throw_dx+1,y
        sta throw_x+4,x
        sta s_xy + DROP4 * 2,y
        lda throw_dx+1,y
        and #$80
        beq :+
        lda #$ff
:       adc throw_x+8,x
        sta throw_x+8,x
        beq :+
        lda s_msb
        ora bit_of+4,x
        bne :++
:       lda s_msb
        and not_bit+4,x
:       sta s_msb
        clc
        lda throw_y,y
        adc throw_dy,y
        sta throw_y,y
        lda throw_y+1,y
        adc throw_dy+1,y
        sta throw_y+1,y
        sta l_t
        sty l_t+1
        ldy throw_t,x                   ; and higher in the middle of its way
        lda l_t
        sec
        sbc HUMP,y
        ldy l_t+1
        sta s_xy + DROP4 * 2 + 1,y
        lda #DROP
        sta s_pic+DROP4,x
        lda #7
        sta s_col+DROP4,x
        lda s_en
        ora bit_of+4,x
        sta s_en
next:   dex
        bmi :+
        jmp each
:       rts
.endproc

; --- the star flares up: everything is white, meanwhile place.s brings the other picture; then the sky gets dark again ----------
.proc flash
        ldx flash_t
        beq out
        cpx #12
        bcc :+
        lda cue                         ; not before the picture is there
        cmp #2
        bne wait
:       inc flash_t
wait:   lda LINE                ; the lower border can still be seen
        cmp #<288
        bcc wait
        lda flash_colour-1,x
        cpx #12
        bcs sky
        sta $d020
        rts
sky:    sta $d021
        lda #0
        sta $d020
        lda #$1b
        sta v_d011
        sta D011                ; (with the black border, not one picture later)
        cpx #FLASH_LEN
        bne out
        lda #0
        sta flash_t
out:    rts
.endproc
flash_colour: .byte 1,1,1,1,1,1,1,1,1,1,1, 1,1,7,7,7,10,10,10,8,8,8,2,2,2,9,9,9,0
FLASH_LEN = * - flash_colour

; --- sparks over the fire -------------------------------------------------------------------------------
.proc random                            ; keeps X, Y
        lda seed
        asl
        bcc :+
        eor #$1d
:       sta seed
        rts
.endproc
.proc move_sparks
        ldx #SPARKS - 1
each:   lda spark_t,x
        bne alive
        jsr random                      ; a new one, sooner or later
        cmp #24
        bcs hide
        and #15
        asl
        adc #STAR_X + 24 - 12 - 15
        sta spark_x,x
        lda #STAR_Y + 50 - 26
        sta spark_y,x
        jsr random
        and #15
        adc #34
        sta spark_t,x
alive:  dec spark_t,x
        lda spark_t,x
        lsr
        lsr
        lsr
        tay
        lda spark_colour,y
        sta s_col,x
        txa                             ; two speeds
        lsr
        lda #<-1
        bcc :+
        lda pictures
        lsr
        lda #<-1
        bcc :+
        lda #<-2
:       clc
        adc spark_y,x
        sta spark_y,x
        lda spark_t,x                   ; to and fro
        clc
        adc bit_of,x
        and #15
        tay
        lda sway,y
        clc
        adc spark_x,x
        sta l_t
        txa
        asl
        tay
        lda l_t
        sta s_xy,y
        lda spark_y,x
        sta s_xy+1,y
        txa
        and #3
        clc
        adc #STAR0
        sta s_pic,x
        lda s_en
        ora bit_of,x
        sta s_en
        jmp next
hide:   lda s_en
        and not_bit,x
        sta s_en
next:   dex
        bmi :+
        jmp each
:       lda s_msb
        and #$e0
        sta s_msb
        rts
sway:   .byte 0,1,1,2,2,2,1,1,0,<-1,<-1,<-2,<-2,<-2,<-1,<-1
spark_colour: .byte 9,2,8,10,7,1,1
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

; --- events ------------------------------------------------------------------------------------
event_table: .word ev_nothing-1, ev_part-1, ev_boom-1, ev_sound-1, ev_colour0-1, ev_colour1-1, ev_flare-1, ev_drop-1, ev_stars-1, ev_still-1
        .word ev_throw-1, ev_medal-1, ev_over-1, ev_fade-1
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
        bne @new
        lda film_skip           ; behind another film the loader's music goes on, it is the same tune; this one begins with a half of a bar then
        cmp #2
        bne @new
        lda #$1f
        sta $d418
        lda music_tick
        and #15
        cmp #2
        bcc :+
        lda #1                  ; not yet: with the next picture again
        sta ev_wait
        jmp back_
:       lda ev_wait
        rts
@new:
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
ev_drop: lda #<drop             ; the ground comes
        sta down_ptr
        lda #>drop
        sta down_ptr+1
        lda #0
        sta down_f
        inc down_on
        rts
ev_still: lda #115              ; it is there: no more script
        sta iq_lo+2
        lda #IQ_MORE + 1
        sta iq_do+2
        lda #$1b
        sta v_d011
        sta D011                ; (at once: the coming picture has no script any more. We are below the last one)
        inc still
        rts
ev_flare: lda #$0b               ; (we are below the picture: all of it at once, or the old picture is seen once more with half of the new registers)
        sta v_d011
        sta D011
        lda #1
        sta cue
        sta flash_t
        lda #0
        sta $d015
        sta s_en
        sta s_msb
        lda #$e0                ; sparks are fine, medals have three colours
        sta $d01c
        rts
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
        bne toobig
        ldy number
        cpy #<10000
        bcc set
toobig: lda #<9999              ; there is room for four digits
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
; --- the end -------------------------------------------------------------------------------------
.segment "CODE2"
skip_film: lda frame+1          ; fire: not in the first second
        bne :+
        lda frame
        cmp #50
        bcc not_yet
:       lda #1
        bne leave
ev_fade: lda #60
        sta fade
        rts
ev_over: lda #'3'               ; the farewell comes next: it lies in END3, too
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
        jsr place_first         ; (moves something away from the place of the characters)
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
        txa
        clc
        adc #254
        and #7
        ora #$18
        sta keep_off,x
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
        jsr texts
        ldx #sky_far - sky_at - 1 ; some stars that stand still, in the rows of letters
:       ldy sky_at,x
        txa
        and #1
        clc
        adc #STAR_CHAR
        sta SCREEN,y
        lda #1
        sta $d800,y
        dex
        bpl :-
        ldx #sky_end - sky_far - 1
:       ldy sky_far,x
        txa
        and #1
        clc
        adc #STAR_CHAR
        sta SCREEN + 256,y
        lda #1
        sta $d800 + 256,y
        dex
        bpl :-
        ldx #15
:       lda star_chars,x
        sta CHARS + STAR_CHAR * 8,x
        dex
        bpl :-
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
        lda #20
        sta star_v
        lda #178
        sta down
        lda #TOP + 178
        sta row0
        lda #$5b
        sta seed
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
        jmp place_live
.endproc

.segment "INIT"
.proc texts                     ; the digits
        lda #0
        jsr find_text
        ldy #9
:       lda (text_at),y
        sta digit_char,y
        dey
        bpl :-
        rts
.endproc

.segment "DATA"
        .align 256
lane_of: .repeat 256 - TOP, i    ; for row0 = TOP + i: number of the first lane from line row0 - 6 on
        .byte (TOP + i - 6 - LANE + 4 + 5) / 5 - 1
        .endrepeat
fill_at: .repeat 48, i
        .byte <(fill + 3 * i)
        .endrepeat
lane_line: .repeat 42, i
        .byte <(LANE + 5 * i)
        .endrepeat
star_lines: .incbin "gen/starlines.bin"
irq_line: .byte 255, 8, KERNEL
irq_do:   .byte IQ_FRAME, IQ_MUSIC, IQ_MORE
star_ink: .byte 11, 12, 15, 1,  11, 11, 12, 15,  11, 11, 11, 12
stars:  .byte 20, 150, 90, 61,  133, 40, 12, 170,  75, 101, 160, 20,  168, 9, 57, 120,  44, 128, 110, 84
medal_x:  .byte 56, 160, <264
STAR_CHAR = 72                  ; (letters are 1-64)
star_chars: .byte 0, 0, 0, $10, 0, 0, 0, 0,  0, 0, $08, $1c, $08, 0, 0, 0
middle_of: .byte 7, 20, 33      ; the medals' columns
count_what: .byte film_rocks - FILM_INFO, film_falls - FILM_INFO, film_grease - FILM_INFO
sky_at:  .byte SKY_ROWS
sky_far: .byte SKY_FAR
sky_end:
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
        stx film_skip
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
