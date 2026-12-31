; ---------------------------------------------------------------------------
; What both endings share: a chain of raster interrupts whose times are exact to the cycle where
; it matters, sky colours that change per line, sprites from shadow registers, flight paths,
; a list of events, the game's music player.
;
; The program that includes this file gives:
;   zp_main ..      nothing here: everything below $80 of the zero page is defined in this file
;   scene_logic     called once a frame, may be interrupted
;   MORE_IRQS       .define: routines of its own interrupts, numbers from IQ_MORE on
;   event_table     addresses - 1 of what the events do (A = parameter)
;
; Interrupts: iq_lo, iq_hi (line), iq_do (number of the routine) hold the list of one picture; the first
; entry is always the frame's own, just below the picture. Routines that take long (music, logic) run with
; interrupts allowed ("soft").
; ---------------------------------------------------------------------------
.include "config.inc"
.import music_init, music_play, sfx_play, music_part, music_boom, shot_mode
VIC = $d000
D011 = $d011
D016 = $d016
D018 = $d018
LINE = $d012

; What both programs in the file END3 have (../common/join.py) lies in a segment of its own, at the same place in both, so it is there only once.
; So nothing in it may know an address that is not the same in both: only variables (the zero page and BSS begin alike), the music, and itself
.macro COMMON other
.ifdef FAREWELL
.segment "SHARED"
.else
.segment other
.endif
.endmacro
IRQS = 11                       ; kinds of interrupts

.segment "ZEROPAGE": zeropage
frame:        .res 2            ; pictures since the start
iq_at:        .res 1            ; the entry that is waited for
iq_first:     .res 1            ; the list may be anywhere in the tables, so there can be two, one for the next picture
iq_end:       .res 1
iq_strict:    .res 1            ; <> 0: the first entry is the only one after which the lines start again
pictures:     .res 1            ; counts pictures, for the main program
late:         .res 1            ; pictures that were not ready in time (for the tests)
v_d011:       .res 1            ; for the next picture (without the bits for closing the border)
v_d016:       .res 1
v_d018:       .res 1            ; upper characters
v_d018b:      .res 1            ; lower characters
v_bank:       .res 1
v_split:      .res 1            ; last line of the upper characters
ridge:        .res 1            ; <> 0: dark lines at the horizon, see do_open
glow:         .res 1            ; colour of the lines below them
s_en:         .res 1            ; sprites, for the next picture
s_msb:        .res 1
z_x:          .res 1            ; used by the hard interrupts
z_t:          .res 2
ev_ptr:       .res 2            ; events
ev_wait:      .res 1
mo_ptr:       .res 2            ; flight paths
mo_wait:      .res 1
mo_every:     .res 1            ; pictures per step
l_t:          .res 6            ; used by the logic
lz_src:       .res 2
lz_dst:       .res 2
lz_from:      .res 2
button:       .res 1            ; <> 0: fire or space has been pressed since it was released
held:         .res 1
.ifdef HAS_FLD                  ; a part of the picture is kept away from the beam for a while (fld_step, by the program)
fld_on:       .res 1
fld_s:        .res 1            ; first line of the part that is kept back
fld_due:      .res 1
fld_lim:      .res 1
fld_l:        .res 1
fld_q:        .res 1            ; fld_s - 7
fld_h:        .res 1            ; what $d011 has to be from there on
.endif

.segment "BSS"
IQ_MAX = 40
ZONES = 4
zone_col:     .res ZONES * 32   ; first, because it must not lie in two pages (times would differ by a cycle)
iq_lo:        .res IQ_MAX
iq_hi:        .res IQ_MAX
iq_do:        .res IQ_MAX
iq_arg:       .res IQ_MAX       ; for the routine, in X
s_xy:         .res 16           ; like the registers
s_col:        .res 8
s_pic:        .res 8
fly_x:        .res 6            ; two dragons: part of a dot, dots, dots / 256
fly_y:        .res 6
fly_dx:       .res 6            ; the same for one picture's step
fly_dy:       .res 6
fly_pose:     .res 2
fly_col:      .res 2
zone_lo:      .res ZONES * 2    ; first line of the zone; two sets here, too
.ifdef FAREWELL
iq_vec_lo:    .res IRQS
iq_vec_hi:    .res IRQS
.endif

; ---------------------------------------------------------------------------
COMMON "CODE"
LOOP_AT = ZONE_AT - 1           ; the same for a loop that waits: its first possible moment. With ZONE_AT the last 7 dots of the line had the new colour now and then
GLOW_AT = ZONE_AT + 10          ; (see do_open)
.macro SOFT                     ; from here on this interrupt may be interrupted
        jsr iq_next
        cli
.endmacro

irq:    pha
.ifdef HAS_FLD
        lda fld_on
        beq iq_all
        lda LINE                ; first of all put off the next line of fetching (see fld_step)
        cmp #85
        bcc iq_all
        cmp #91
        bcc iq_text
        sta fld_l
        cmp fld_s
        bcs iq_all
        cmp fld_q
        bcs :+
        sbc #0                  ; (one less)
        and #7
        ora #$38
        bne :++
:       lda fld_h
:
fld_quick: sta D011
        lda fld_due             ; was this all, and will it be all again? There are many of these
        beq iq_all
        lda fld_l
        clc
        adc #5
        cmp fld_lim
        bcs iq_all
        sta LINE
        lda #$ff
        sta $d019
        pla
        rti
iq_text:                        ; (still text)
        sbc #0
        and #7
        ora #$18
iq_text_w: sta D011
iq_all:
.endif
        txa
        pha
        tya
        pha
        cld
        lda #$ff
        sta $d019
.ifdef HAS_FLD
        lda fld_due
        beq :+
        dec fld_due
        ldx iq_at
        jsr iq_arm_quick        ; (its step has been done above)
        jmp iq_out
:
.endif
        ldx iq_at
        ldy iq_do,x
        lda iq_vec_lo,y
        sta iq_jump+1
        lda iq_vec_hi,y
        sta iq_jump+2
        lda iq_arg,x
        tax
iq_jump: jmp $ffff
iq_hard:                        ; the end of a short routine
        jsr iq_next
iq_out: sei
        pla
        tay
        pla
        tax
        pla
nmi:    rti

.proc iq_next                   ; arm the next entry of the list
        ldx iq_at
        inx
        cpx iq_end
        bcc :+
        ldx iq_first
:       stx iq_at
.endproc                        ; falls through
.proc iq_arm                    ; X = entry
.ifdef HAS_FLD
        lda fld_on
        beq plain
        lda D011
        bmi plain
        lda LINE
        cmp #86
        bcc plain
        cmp #247
        bcs plain
        cmp fld_s
        bcc :+
        sbc fld_s
        cmp #8
        bcs plain               ; the picture has begun, more than a row ago: nothing to be kept back or to be switched on
:       jsr fld_step            ; (keeps X)
quick:
        lda LINE
        cmp fld_s
        bcs plain               ; the picture has begun
        cmp #241
        bcs plain               ; the next line of fetching is out of the picture
        sta fld_lim
        lda fld_s               ; the extra interrupts end before the picture, the next entry or line 246
        sec
        sbc #1
        cmp #246
        bcc :+
        lda #246
:       ldy iq_hi,x
        bne :+
        cmp iq_lo,x
        bcc :+
        lda iq_lo,x
:       tay
        lda fld_lim
        sty fld_lim
        clc
        adc #4
        cmp fld_lim
        bcs plain
        sta LINE                ; an extra interrupt between two entries
        lda D011
        and #$7f
        sta D011
        inc fld_due
        rts
plain:
.endif
.ifdef NO_ZONES                 ; its lists are short, all in front of line 256
        lda iq_lo,x
        sta LINE
        lda D011
        and #$7f
        sta D011
        rts
.else
        lda iq_strict           ; is it too late for this line? Then as soon as possible
        beq go
        lda D011
        and #$80
        beq :+
        lda #1
:       cmp iq_hi,x
        beq same
        bcc go
        lda iq_lo,x             ; it is line 256 or later, the target is before: in the next picture, or missed?
        bpl go
        lda LINE
        clc
        adc #2
        bcc high
same:   lda LINE
        adc #1                  ; (carry is set)
        bcs high                ; already line 256 or 257
        cmp iq_lo,x
        bcc go
        ldy iq_hi,x
        bne high
        beq now                 ; always
go:     lda iq_lo,x
now:    sta LINE
        lda D011
        and #$7f
        ldy iq_hi,x
        beq set
        bne :+
high:   cmp #312 - 256          ; there is no line 312: that would never come again, the film would stand still
        bcs top
        sta LINE
        lda D011
:       ora #$80
set:    sta D011
        rts
top:    lda #1
        sta LINE
        lda D011
        and #$7f
        jmp set
.endif
.endproc
.ifdef HAS_FLD
iq_arm_quick = iq_arm::quick
.endif

; --- waiting for an exact cycle ---------------------------------------------
; Timer A of the second CIA counts one line, 62 to 0, in step with the raster. SLIDE k: goes on when the timer
; has come to a certain value, at once if that is over. Changes A; the carry must be clear.
SLIDE_LEN = 22
.macro SLIDE k
        .local ok, br, sl
        lda #k
        sbc $dd04
        cmp #SLIDE_LEN + 1
        bcc ok
        lda #SLIDE_LEN
ok:     sta br+1
        clc
br:     bcc sl
sl:     .repeat ::SLIDE_LEN / 2 - 1
        .byte $c9, $c9
        .endrepeat
        .byte $c5, $ea
.endmacro

COMMON "INIT"                   ; used once, at the start
.proc steady_timer              ; two interrupts one line apart, the second one lands within a cycle
        sei
        lda #0
        sta D011
        sta $d015
        lda #$7f
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        lda #0
        sta $dd0e
        sta $dd05
        lda #62
        sta $dd04
:       lda D011                ; (the picture is off from the next frame on)
        bpl :-
:       lda D011
        bmi :-
        lda #<first
        sta $fffe
        lda #>first
        sta $ffff
        lda #<nmi
        sta $fffa
        lda #>nmi
        sta $fffb
        lda #100
        sta LINE
        lda #1
        sta $d01a
        lda #$ff
        sta $d019
        cli
:       jmp :-
first:  lda #<second
        sta $fffe
        lda #101
        sta LINE
        lda #$ff
        sta $d019
        tsx
        cli
        .repeat 30
        nop
        .endrepeat
        .byte $02               ; never reached
second: txs                     ; cycle 9 or 10 (after 2 cycles of the no-operation that was interrupted)
        ldy #8
:       dey
        bne :-
        nop
        bit $ea                 ; (3 cycles. With one more both would read the next line, and the film ran one cycle later every second time)
        lda #101
        cmp LINE                ; reads in the last cycle of the line, or one later
        beq :+
:       ldy #11                 ; so that the timer starts again shortly after the beginning of a line (cycle 4)
:       dey
        bne :-
        lda #$11
        sta $dd0e
        pla
        pla
        pla
        lda #0
        sta $d01a
        lda #$ff
        sta $d019
        rts
.endproc
        .assert >steady_timer::first = >steady_timer::second, error, "vectors in two pages"

.segment "CODE"
; --- the interrupts themselves ----------------------------------------------
IQ_FRAME = 0
IQ_MUSIC = 1
IQ_SPLIT = 2
IQ_ZONE = 3
IQ_OPEN = 4
IQ_MORE = 5                     ; from here on defined by the program
.ifdef FAREWELL
iq_vec: .lobytes do_frame, do_music, do_split, do_zone, do_open, MORE_IRQS      ; (copied to iq_vec_lo, iq_vec_hi)
        .hibytes do_frame, do_music, do_split, do_zone, do_open, MORE_IRQS
        .assert * - iq_vec = IRQS * 2, error, "IRQS"
.else
iq_vec_lo: .lobytes do_frame, do_music, do_split, do_zone, do_open, MORE_IRQS
iq_vec_hi: .hibytes do_frame, do_music, do_split, do_zone, do_open, MORE_IRQS
.endif

do_frame:                       ; below the picture: show what has been prepared
        lda v_d011
        sta D011
        lda v_d016
        sta D016
        lda v_d018
        sta D018
        lda v_bank
        sta $dd00
        lda s_msb
        sta $d010
        .repeat 16, i
        lda s_xy + i
        sta VIC + i
        .endrepeat
        lda s_en
        sta $d015
        .repeat 8, i
        lda s_col + i
        sta $d027 + i
        .endrepeat
        jsr show_pointers
        .ifndef NO_SPLIT
        lda v_split
        sta split_line
        lda v_d018b
        sta split_chars
        .endif
        inc pictures
        jsr scene_frame         ; (short)
        SOFT
        jsr music_play
        jsr read_button
        inc frame
        bne :+
        inc frame+1
:       jsr do_events
        jsr scene_logic
        jmp iq_out

.ifdef NO_ZONES                 ; (else: sky.s)
COMMON "CODE"
do_music:
        SOFT
        jsr music_play
        jmp iq_out
.endif

.ifdef NO_SPLIT
do_split = iq_hard
.else
do_split:                       ; the line before: change the characters in the last cycles of the line
split_line = * + 1
        lda #0
:       cmp LINE
        bne :-
split_chars = * + 1
        ldy #0
        clc
        nop                     ; (the slide must not be too early either)
        nop
        nop
        SLIDE SPLIT_AT
split_now: sty D018
        jmp iq_hard
.endif

.ifdef NO_ZONES                 ; a film without a sky
do_open = iq_hard
do_zone = iq_hard
.else
do_open:                        ; between line 248 and 250: the chip misses the end of the picture
.ifdef HAS_FLD
        lda ridge
        beq open_
        lda D018
        and #$f0
        tax
        lda D011
        and #$5f
        tay
        and #7
        cmp #7
        bne :++
:       lda LINE                ; dots end with line 247, always: it is the last one in which the chip fetches a row. A picture that moves up
        cmp #247                ; would lose its lowest lines now and then. Here it does fetch one, and the CPU stands still until its end
        bcc :-
        bcs :+++
:       lda LINE
        cmp #247
        bcc :-
        bne :++                 ; (too late: at once)
        lda #ZONE_AT + 3
:       cmp $dd04
        bcc :-
:       sty D011
        stx D018
.endif
open_:  lda D011
        bmi too_late
        lda LINE
        cmp #248
        bcc open_
        lda D011
        and #$77                ; (the frame's interrupt puts it back)
        ldx ridge
        bne dark
        sta D011
too_late: jmp iq_hard
; With "ridge" the horizon glows, and pictures and letters come up from behind a straight edge although the last row of
; characters is cut anywhere: from line 248 on the chip shows characters from the 2 KB at the beginning of its bank, and
; there must be nothing but zeros.
dark:   and #$57                ; letters, not a picture
        sta D011                ; (at once: with the beginning of line 251 the border would be shut, and the stars in it gone until line 51)
        ldx glow
        lda glow_from,x
        tax
:       lda LINE                ; the first colour comes with line 252
        cmp #251
        bcc :-
next_:  ldy glow_lines,x        ; the colours change to the horizon's light, line by line
        beq :++++
        lda #GLOW_AT + 8
:       cmp $dd04
        bcs :-
        lda #GLOW_AT
:       cmp $dd04               ; this loop comes out within 7 cycles, but only 6 fit between the line's last dots and the stars' bytes:
        bcc :-
        lda #GLOW_AT - 11       ; whoever is early waits for 3 more
        cmp $dd04
        bcs :+
        bit $dd04
:       sty $d020
        sty $d021
        inx
        bne next_
:       jmp iq_hard
glow_from:  .byte 0, 1, 0, 5
glow_lines: .byte 0, 1, 3, 1, 0, 3, 14, 3, 0
.endif

.proc show_pointers
        lda v_bank              ; 2 = $4000, 1 = $8000, 0 = $c000
        eor #3
        asl
        asl
        asl
        asl
        asl
        asl
        sta z_t
        lda v_d018
        lsr
        lsr
        and #$3c
        ora z_t
        ora #3
        sta put+2
        sta put2+2
        ldx #3
:       lda s_pic,x
put:    sta $fff8,x
        lda s_pic+4,x
put2:   sta $fffc,x
        dex
        bpl :-
        rts
.endproc

.ifndef NO_ZONES
; --- a zone: 16 lines whose colours change from line to line ------------------
; zone_col: one byte per line, the colour of the picture and the border from the line's first dot on. The colours are
; written between the end of one line and the beginning of the next: 15 cycles without a dot.
; Two lines at a time. The first one has the time to wait for an exact cycle (a jump into a slide of 32 bytes that lies at
; the beginning of a page, segment SLIDE). The second one may be a line on which the chip stops the CPU for 43 cycles
; to fetch characters; for it a loop of 7 cycles that waits for the timer is exact enough. The last two bytes of a
; zone must be the same, because a zone may begin one line late to get the lines of fetching to the second place.
.segment "SLIDE"
zone_slide:
        .res 30, $c9
        .byte $c5, $ea
zone_now: sty $d020
        sty $d021
        ldy #LOOP_AT
:       cpy $dd04
        bcc :-
zone_then: sta $d020
        sta $d021
        inx
        inx
zone_go: cpx z_x
        bcs zone_done
        ldy zone_col,x
zone_exact:
        lda #ZONE_AT + 44
        sbc $dd04
        and #31
        sta zone_jump+1
        lda zone_col+1,x        ; (the second line's colour now: there may be no time for it when that is a line of fetching)
zone_jump: jmp zone_slide
zone_done: jmp iq_hard
        .assert <zone_slide = 0, lderror, "the slide has to be at the beginning of a page"
COMMON "CODE"
.assert (<zone_col) + ZONES * 32 <= 256, lderror, "zone_col lies in two pages"
.proc do_zone                   ; X = number of the zone (0-3, second set 4-7)
        ldy zone_lo,x
        dey                     ; the line before
        sty z_t
        txa
        asl
        asl
        asl
        asl
        tax
        ora #15
        sta z_x                 ; its end in the tables
        cpy #48                 ; above and below the picture no line fetches: there it must not follow the scrolling, or it trembles while the planet comes up
        bcc :+
        lda D011
        eor z_t
        lsr
        bcs :+
        inc z_t                 ; the lines of fetching have to be the second ones
        inx
:       ldy zone_col,x          ; (everything ready, there is little time after the beginning of the line)
        lda LINE
        sec
        sbc z_t
        bpl late
on_line: lda z_t
        clc
:       cmp LINE
        bne :-
        clc
        nop                     ; (the slide reaches back to cycle 15)
        nop
        jmp zone_exact
late:   clc                     ; go on two or three lines later, an even number of lines left out, and wait for that line, too
        adc #3
        and #$fe
        sta z_t+1
        clc
        adc z_t
        sta z_t
        txa
        clc
        adc z_t+1
        tax
        ldy zone_col,x
        cpx z_x
        bcc on_line
        jmp iq_hard
.endproc

.endif

; --- fire (either port), space or RUN/STOP -------------------------------------
.segment "CODE2"
.proc read_button
        lda #$7f                ; space: row 7, bit 4; the same bit is the fire button of port 1
        sta $dc00
        lda $dc01
        bpl down                ; RUN/STOP
        and $dc00               ; port 2
        and #$10
        bne up
down:   lda held
        bne out
        inc held
        inc button              ; (as long as before: this program is timed to the cycle)
.ifdef HAS_LEAVE
        jmp skip_film
.endif
out:    rts
up:     lda #0
        sta held
        rts
.endproc

.segment "CODE"
; --- events: wait (pictures), what, parameter -----------------------------------
.proc do_events
again:  lda ev_wait
        beq now
        dec ev_wait
        rts
now:    ldy #0
        lda (ev_ptr),y
        asl
        tax
        iny
        lda (ev_ptr),y
        sta l_t
        iny
        lda (ev_ptr),y          ; until the next one
        sta ev_wait
        lda ev_ptr
        clc
        adc #3
        sta ev_ptr
        bcc :+
        inc ev_ptr+1
:       lda #>(again - 1)
        pha
        lda #<(again - 1)
        pha
        lda event_table+1,x
        pha
        lda event_table,x
        pha
        lda l_t
        rts
.endproc

COMMON "CODE"
; --- flight paths: every four pictures how far (quarters of a dot per picture) and which picture, for both dragons
.macro TAKE_STEP to                     ; a signed byte of quarters -> 16 bits and a part
        .local minus, on
        ldy #0
        lda (mo_ptr),y
        inc mo_ptr
        bne :+
        inc mo_ptr+1
:       cmp #$80
        ror
        ror to,x
        cmp #$80
        ror
        ror to,x
        sta to+2,x
        cmp #$80
        lda #0
        sbc #0                          ; 0 or -1, the other way round
        eor #$ff
        sta to+4,x
        lda to,x
        and #$c0
        sta to,x
.endmacro
.proc do_flight
        dec mo_wait
        bne go
        lda mo_every
        sta mo_wait
        ldx #0
next:   TAKE_STEP fly_dx
        TAKE_STEP fly_dy
        lda (mo_ptr),y
        sta fly_pose,x
        inc mo_ptr
        bne :+
        inc mo_ptr+1
:       inx
        cpx #2
        bne next
go:     ldx #1
each:   .repeat 2, i
        clc
        .repeat 3, k
        lda fly_x + i * 6 + k * 2,x
        adc fly_dx + i * 6 + k * 2,x
        sta fly_x + i * 6 + k * 2,x
        .endrepeat
        .endrepeat
        dex
        bpl each
        rts
.endproc

.proc take_flight               ; A/Y = a path: first the places (dots, dots / 256: x, x, y, y), then the steps
        sta mo_ptr
        sty mo_ptr+1
        ldy #0
        ldx #0
:       lda #0
        sta fly_x,x
        sta fly_x+1,x
        lda (mo_ptr),y
        sta fly_x+2,x
        iny
        lda (mo_ptr),y
        sta fly_x+3,x
        iny
        lda (mo_ptr),y
        sta fly_x+4,x
        iny
        lda (mo_ptr),y
        sta fly_x+5,x
        iny
        txa
        clc
        adc #6
        tax
        cpx #12
        bne :-
        tya
        clc
        adc mo_ptr
        sta mo_ptr
        bcc :+
        inc mo_ptr+1
:       lda #1
        sta mo_wait
        rts
.endproc

; Both dragons into sprites 0-3. pose_left, pose_right: their pictures (0 = none), from the program.
.macro DRAGON d
        .local hide, all, right, msb
        ldy fly_pose + d
        lda pose_left,y
        beq hide
        sta s_pic + d * 2
        lda fly_y + 4 + d               ; above or below: nothing to see
        bne hide
        lda fly_y + 2 + d
        sta s_xy + 1 + d * 4
        sta s_xy + 3 + d * 4
        lda fly_col + d
        sta s_col + d * 2
        sta s_col + 1 + d * 2
        lda s_msb
        and #<~(3 << (d * 2))
        sta s_msb
        ldx fly_x + 4 + d
        lda fly_x + 2 + d
        sta s_xy + d * 4
        cpx #1                          ; carry: beyond 255
        bcc right
        bne hide                        ; beyond the left edge
        cmp #$58
        bcs hide
        lda s_msb
        ora #1 << (d * 2)
        sta s_msb
        lda fly_x + 2 + d
        clc
right:  adc #24
        sta s_xy + 2 + d * 4
        lda #0
        adc fly_x + 4 + d
        beq :+
        lda s_msb
        ora #2 << (d * 2)
        sta s_msb
:       lda pose_right,y
        sta s_pic + 1 + d * 2
        beq one
        lda s_en
        ora #3 << (d * 2)
        bne all
one:    lda s_en
        and #<~(3 << (d * 2))
        ora #1 << (d * 2)
        bne all
hide:   lda s_en
        and #<~(3 << (d * 2))
all:    sta s_en
.endmacro
.proc show_dragons
.scope
        DRAGON 0
.endscope
.scope
        DRAGON 1
.endscope
        rts
.endproc
bit_of:  .byte 1, 2, 4, 8, 16, 32, 64, 128
not_bit: .byte $fe, $fd, $fb, $f7, $ef, $df, $bf, $7f

.ifndef OWN_UNPACK
; --- unpacking (see pack in c64art.py) --------------------------------------------
.segment "CODE2"
.proc unpack                    ; A/Y = from, lz_dst = to
        sta lz_src
        sty lz_src+1
next:   ldy #0
        lda (lz_src),y
        bne :+
        rts
:       inc lz_src
        bne :+
        inc lz_src+1
:       tax
        bmi copies
        lda lz_src              ; plain bytes
        sta lz_from
        lda lz_src+1
        sta lz_from+1
        txa
        clc
        adc lz_src
        sta lz_src
        bcc run
        inc lz_src+1
run:    lda (lz_from),y
        sta (lz_dst),y
        iny
        dex
        bne run
        tya
        clc
        adc lz_dst
        sta lz_dst
        bcc next
        inc lz_dst+1
        bcs next
copies: cmp #$c0
        bcs far
        and #$3f
        adc #3
        tax
        lda lz_dst
        sec
        sbc (lz_src),y          ; (0 means 256)
        sta lz_from
        lda lz_dst+1
        sbc #0
        sta lz_from+1
        lda (lz_src),y
        bne :+
        dec lz_from+1
:       lda #1
        bne skip
far:    and #$3f
        clc
        adc #4
        tax
        lda lz_dst
        sec
        sbc (lz_src),y
        sta lz_from
        iny
        lda lz_dst+1
        sbc (lz_src),y
        sta lz_from+1
        dey
        lda #2
skip:   clc
        adc lz_src
        sta lz_src
        bcc run
        inc lz_src+1
        bcs run
.endproc
.endif
