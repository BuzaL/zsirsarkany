; ---------------------------------------------------------------------------
; Ending A2: "Hazateres", the way home. A program of its own.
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
.define MORE_IRQS do_lines
.include "engine.inc"
.include "song.inc"
.include "gen/sky.inc"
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
        jmp start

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
last_ptr:     .res 2
last_to:      .res 2
used_n:       .res 1
r_t:          .res 6
m_t:          .res 6
.segment "BSS"
        .align 256
sreg:         .res 256          ; the script: which register at the beginning of which line
sval:         .res 256
star_x:       .res 20           ; five bands of four stars
star_h:       .res 20
rain_x:       .res 12           ; four drops in three columns
rain_y:       .res 12
rain_pic:     .res 3
used:         .res 48
pose_left:    .res 40
pose_right:   .res 40

.segment "CODE"
start:  sei
        lda #$35
        sta $01
        ldx #$ff
        txs
        cld
        lda #0
        sta $d020
        sta $d021
        jsr steady_timer
        jsr second_timer
restart: sei
        ldx #$ff
        txs
        lda #0
        sta $d011
        sta $d015
        sta $d020
        sta $d021
        ldx #$f8
:       sta $02,x               ; (not the player's two bytes)
        dex
        bne :-
        sta $02
        sta shot_mode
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
        bne new
        ldy star_v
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
        cmp #250 - 131
        bcs last
        adc #131                ; below the horizon there is no sky any more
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
        rts
.endproc

.proc lanes                     ; $d011 of the whole picture
        sta row0_is
        and #7
        ora #$18
        sta r_t
        ora #$20
        sta r_t+1
        lda row0
        sec
        sbc #6
        sta r_t+2
        ldy #LANE               ; above the picture: always too late for the next line of fetching
        bne :++
:       lda keep_off,y
        sta sval,y
        tya
        clc
        adc #5
        tay
:       cpy r_t+2
        bcc :--
        lda row0                ; rows of letters
        clc
        adc #65
        bcc :+
        lda #255
:       sta r_t+2
        lda r_t
        bne :++
:       sta sval,y
        iny
        iny
        iny
        iny
        iny
        cpy #250
        bcs out
:       cpy r_t+2
        bcc :--
        lda r_t+1               ; the picture
:       sta sval,y
        iny
        iny
        iny
        iny
        iny
        cpy #250
        bcc :-
out:    rts
.endproc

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
        beq :+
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
        cmp #12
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
        cmp #56
        bcc :+
        lda #56
:       lsr
        lsr
        lsr
        clc
        adc #185
        sec
        sbc RUN_HOP,y
        sta s_xy + KID * 2 + 1
        lda kid_x+1
        bne place
        lda kid_x
        cmp #178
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
:       lda #192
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
        cpy #22
        bcc :+
        cpy #27
        bcs :+
        lda #1                  ; a flash when it arrives
:       sta s_col+RAIN,x
lies:   cpy #22
        bcc out
        bne number
        lda name_lo,x           ; the name
        sta l_t
        lda name_hi,x
        sta l_t+1
        lda name_at,x
        tax
        ldy #0
:       lda (l_t),y
        bmi out
        sta SCREEN + 5 * 40,x
        inx
        iny
        bne :-
number: cpy #30
        bcc out
        cpy #30 + COUNT_LEN
        bcs unit
        tya                     ; four digits every picture
        sec
        sbc #30
        sta l_t+2
        and #7
        bne :+
        txa
        pha
        lda #5
        sei
        jsr sfx_play
        cli
        pla
        tax
:       lda l_t+2
        ldy #0
        sty l_t+1
        asl
        asl
        clc
        adc count_lo,x
        sta l_t
        lda #0
        adc count_hi,x
        sta l_t+1
        lda count_at,x
        tax
:       lda (l_t),y
        sta SCREEN + 6 * 40,x
        inx
        iny
        cpy #4
        bne :-
        rts
unit:   bne done
        lda unit_lo,x
        sta l_t
        lda unit_hi,x
        sta l_t+1
        lda count_at,x
        clc
        adc #5
        tax
        ldy #0
:       lda (l_t),y
        bmi done
        sta SCREEN + 6 * 40,x
        inx
        iny
        bne :-
done:   rts
.endproc

.proc write_line                ; the last line, column by column; then a gleam runs over it
LAST_ROW = 22
AT = LAST_ROW * 40 + LAST_AT
        lda line_t
        bne :+
out:    rts
:       ldx line_n
        cpx #LAST_WIDE
        beq gleam
        inc line_t
        lda line_t
        lsr
        bcs out
        ldy #0
:       lda (last_ptr),y
        sta (last_to),y
        iny
        cpy #8
        bne :-
        lda last_to
        sta l_t
        clc
        adc #<(320 - 8)
        sta last_to
        lda last_to+1
        sta l_t+1
        adc #>(320 - 8)
        sta last_to+1
:       lda (last_ptr),y
        sta (last_to),y
        iny
        cpy #16
        bne :-
        lda (last_ptr),y
        sta SCREEN + AT,x
        iny
        lda (last_ptr),y
        sta SCREEN + AT + 40,x
        iny
        lda (last_ptr),y
        sta $d800 + AT,x
        iny
        lda (last_ptr),y
        sta $d800 + AT + 40,x
        lda l_t
        clc
        adc #8
        sta last_to
        lda l_t+1
        adc #0
        sta last_to+1
        lda last_ptr
        clc
        adc #20
        sta last_ptr
        bcc :+
        inc last_ptr+1
:       inc line_n
        lda #0
        sta line_t
        inc line_t
        rts
gleam:  inc line_t
        bne :+
        inc line_t
:       lda line_t
        and #127
        tay
        cpy #LAST_WIDE
        bcs :+
        lda #1
        sta $d800 + AT,y
        sta $d800 + AT + 40,y
:       tya
        sec
        sbc #4
        bcc done
        tay
        cpy #LAST_WIDE
        bcs done
        lda #7
        sta $d800 + AT,y
        lda #10
        sta $d800 + AT + 40,y
done:   rts
.endproc

; --- events ------------------------------------------------------------------------------------
event_table: .word ev_nothing-1, ev_part-1, ev_boom-1, ev_sound-1, ev_colour0-1, ev_colour1-1, ev_cue-1, ev_drop-1, ev_stars-1, ev_nothing-1
        .word ev_kid-1, ev_rain-1, ev_medal-1, ev_line-1, ev_loop-1, ev_nothing-1
ev_loop: lda #<(flight + FLIGHT_LOOP)   ; the last movements again and again
        sta mo_ptr
        lda #>(flight + FLIGHT_LOOP)
        sta mo_ptr+1
        lda #LOOP_LEN
        sta ev_wait
back_:  lda ev_ptr              ; this event again
        sec
        sbc #3
        sta ev_ptr
        bcs stay
        dec ev_ptr+1
stay:   rts
ev_nothing:
        cmp #1
        beq back_
        rts
ev_part: sei
        jsr music_part
        cli
        rts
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
        lda #<266
        sta kid_x
        lda #>266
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
        lda #<last_line
        sta last_ptr
        lda #>last_line
        sta last_ptr+1
        lda #<(CHARS + (22 * 40 + LAST_AT) * 8)
        sta last_to
        lda #>(CHARS + (22 * 40 + LAST_AT) * 8)
        sta last_to+1
        rts

; --- the main program ----------------------------------------------------------------------------
.macro UNPACK from, to
        lda #<(to)
        sta lz_dst
        lda #>(to)
        sta lz_dst+1
        lda #<(from)
        ldy #>(from)
        jsr unpack
.endmacro
.proc home
        ldx #0
        txa
:       sta SCREEN,x            ; no letters
        sta SCREEN+$100,x
        sta SCREEN+$200,x
        sta SCREEN+$300,x
        sta CHARS,x
        sta CHARS+$100,x
        sta CHARS+$200,x
        .repeat 3, i
        sta CHARS + 8 * 320 + i * 100,x ; row 8 of the picture is empty, too
        .endrepeat
        inx
        bne :-
        ldx #0
:       lda #7
        sta $d800,x
        lda chars,x
        sta CHARS,x
        lda chars + CHAR_BYTES - 256,x
        sta CHARS + CHAR_BYTES - 256,x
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
        UNPACK lz_sprites, $4000
        UNPACK lz_home_bitmap, PICTURE
        UNPACK lz_home_screen, SCREEN + 9 * 40
        UNPACK lz_home_colour, $d800 + 9 * 40
        ldx #POSES - 1
:       lda POSE_LEFT,x
        sta pose_left,x
        lda POSE_RIGHT,x
        sta pose_right,x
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
        ldx #11
:       lda drops,x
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
        lda #0
        sta button
wait:   jsr again
        lda cue
        beq wait
        ldx #5                  ; the dragons are down there: the planet goes dark
        stx m_t
:       jsr darker
        dec m_t
        bne :-
        inc cue                 ; (the picture is kept below the window from now on)
        lda pictures
        clc
        adc #3
:       cmp pictures
        bne :-
        UNPACK lz_place_bitmap, PICTURE
        UNPACK lz_place_screen, SCREEN + 9 * 40
        UNPACK lz_place_colour, $d800 + 9 * 40
        lda #0
        sta cue
hold:   jsr again
        jsr glitter
        jmp hold
again:  lda button              ; fire or space: from the beginning
        beq :+
        jmp restart
:       rts
.endproc
.proc glitter                   ; the sun on the lake: some lines of its way are pushed on by a dot
WATER = PICTURE + 8 * 320 + 10 * 8
        lda pictures
        cmp m_t
        bmi out
        clc
        adc #5
        sta m_t
        inc m_t+1
        lda m_t+1
        and #3
        tax
        lda order,x
        tax
        .repeat 2, r
        .scope
:       lda WATER + r * 320,x
        asl
        adc #0
        asl
        adc #0
        sta WATER + r * 320,x
        txa
        clc
        adc #4
        tax
        cpx #13 * 8
        bcc :-
        txa
        and #3
        tax
        .endscope
        .endrepeat
out:    rts
order:  .byte 0, 2, 1, 3
.endproc
.proc darker                    ; one step for all colours of the picture
        lda pictures            ; not faster than every fourth picture
        clc
        adc #4
        sta m_t+1
        ldx #0
        ldy #4
:       .repeat 4, i
        lda SCREEN + 9 * 40 + i * 160,x
        beq :+
        jsr both
        sta SCREEN + 9 * 40 + i * 160,x
        ldy $d800 + 9 * 40 + i * 160,x
        lda fade_to,y
        sta $d800 + 9 * 40 + i * 160,x
:       
        .endrepeat
        inx
        cpx #160
        beq :+
        jmp :-----
:       lda pictures
        cmp m_t+1
        bmi :-
        rts
both:   sta m_t+2
        and #15
        tay
        lda fade_to,y
        sta m_t+3
        lda m_t+2
        lsr
        lsr
        lsr
        lsr
        tay
        lda fade_to,y
        asl
        asl
        asl
        asl
        ora m_t+3
        rts
.endproc

.segment "DATA"
        .align 256
keep_off:                       ; the line that would fetch is 6 after a lane, one after the next lane; an entry may be written at the end of the line before
        .repeat 256, i
        .byte ((i + 254) & 7) | $18
        .endrepeat
next_line: .repeat 256, i       ; not the lanes
        .if (i + 1) .mod 5 = LANE .mod 5
        .byte <(i + 2)
        .else
        .byte <(i + 1)
        .endif
        .endrepeat
first_line: .repeat 256, i
        .if i < KERNEL + 1
        .byte KERNEL + 1
        .elseif i .mod 5 = LANE .mod 5
        .byte <(i + 1)
        .else
        .byte i
        .endif
        .endrepeat
star_lines: .incbin "gen/starlines.bin"
sky:    .incbin "gen/sky.bin"
        .res 80, 7
fade_to: .byte 0, 15, 9, 14, 6, 11, 0, 10, 9, 0, 2, 0, 11, 5, 4, 12
irq_line: .byte 255, 8, KERNEL
irq_do:   .byte IQ_FRAME, IQ_MUSIC, IQ_MORE
star_ink: .byte 11, 12, 15, 1,  11, 11, 12, 15,  11, 11, 11, 12
stars:  .byte 20, 150, 90, 61,  133, 40, 12, 170,  75, 101, 160, 20,  168, 9, 57, 120,  44, 128, 110, 84
rain_off:  .byte 0, 17, 34
rain_left: .byte 30, 150, 0
rain_ground: .byte 193, 196, 191
chance: .byte 11, 64, 37, 78, 22, 50, 5, 70, 31, 57, 17, 74, 43, 2, 60, 27
drops:  .byte 41, 214, 60,  94, 170, 22,  67, 228, 75,  36, 196, 40
run_pics: .byte KID_RUN0, KID_RUN1, KID_RUN2, KID_RUN1
medal_x:  .byte 56, 160, <264
name_lo:  .lobytes NAME0, NAME1, NAME2
name_hi:  .hibytes NAME0, NAME1, NAME2
name_at:  .byte 4, 17, 28
unit_lo:  .lobytes UNIT0, UNIT1, UNIT2
unit_hi:  .hibytes UNIT0, UNIT1, UNIT2
count_lo: .lobytes COUNTS, COUNTS + COUNT_LEN * 4, COUNTS + COUNT_LEN * 8
count_hi: .hibytes COUNTS, COUNTS + COUNT_LEN * 4, COUNTS + COUNT_LEN * 8
count_at: .byte 4, 14, 27
chars:  .incbin "gen/chars.bin"
drop:   .incbin "gen/drop.bin"
event_list: .incbin "gen/events.bin"
last_line: .incbin "gen/last.bin"
flight: .incbin "gen/flight.bin"
lz_sprites: .incbin "gen/sprites.lz"
lz_home_bitmap: .incbin "gen/home-bitmap.lz"
lz_home_screen: .incbin "gen/home-screen.lz"
lz_home_colour: .incbin "gen/home-colour.lz"
lz_place_bitmap: .incbin "gen/place-bitmap.lz"
lz_place_screen: .incbin "gen/place-screen.lz"
lz_place_colour: .incbin "gen/place-colour.lz"
