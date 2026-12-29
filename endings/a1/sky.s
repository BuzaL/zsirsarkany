; ---------------------------------------------------------------------------
; Ending A1, second part: the other side. The sky's colours change from line to line, in four zones of 16 lines that
; may stand anywhere; no upper and lower border; stars: three sprites used again six times on the way down; the
; credits scroll dot by dot; the planet is a multicolour picture that stays where it is in memory: the beam is kept from
; fetching it until the line where it shall begin (that is why it can rise without being copied).
; ---------------------------------------------------------------------------
SKY_LINE = 272                  ; the frame's interrupt, below everything
SCREEN_A = $6800
SCREEN_B = $6c00
SCREEN_P = $6000                ; with the planet
CHARS    = $6000
BLANK    = 128
SHOW_A   = $a8
SHOW_B   = $b8
SHOW_P   = $88
LAST_S   = 112                  ; first line of the planet when it has risen
SEA      = 261                   ; (above it, from line 250 on, the horizon gets brighter)

.segment "ZEROPAGE"
fly_on:       .res 1
show:         .res 1            ; which screen is on: SHOW_A, SHOW_B
rows:         .res 2            ; the credits' next row
row_to:       .res 2
row_from:     .res 2
scrolling:    .res 1
scroll:       .res 1            ; dots, 0-7
half:         .res 1
paint:        .res 1            ; <> 0: the main program shall paint the rows again
logo_ink:     .res 1
shade1:       .res 1            ; the two common colours of the logo
shade2:       .res 1
star_s:       .res 1            ; how far the stars have moved, 0-51
star_base:    .res 1            ; first band
star_wait:    .res 1
star_ink:     .res 1            ; <> 0: they twinkle, else white
rise:         .res 1            ; speed
planet_s:     .res 2            ; first line of the planet (part, line)
top_ink:      .res 1            ; colour above the first zone
set:          .res 1            ; the set of lists that the next picture will use, 0 or 1
repaint:      .res 1            ; <> 0: the next picture shows the other screen
n_ready:      .res 1            ; <> 0: it is complete
n_end:        .res 1
n_top:        .res 1
busy:         .res 1
n_ridge:      .res 1
words:        .res 1
glints:       .res 1
b_t:          .res 6            ; for the list
s_t:          .res 4            ; the main program under the sky

.segment "BSS2"
ENTRIES = 17
e_t:          .res ENTRIES      ; time in pairs of lines from SKY_LINE on, $ff = not now
e_do:         .res ENTRIES
e_arg:        .res ENTRIES
e_order:      .res ENTRIES
star_y:       .res 12
star_c:       .res 12
zone_pos:     .res ZONES * 2    ; 1/64 of a line
zone_goal:    .res ZONES * 2
row_class:    .res 26           ; colour of every row: 13 = the logo
row_ink:      .res 25           ; the colour it has on the screen
glint_t:      .res 4

E_FRAME = 0
E_MUSIC = 1                     ; 1, 2
E_OPEN  = 3
E_TOP   = 4
E_SHADE = 5
E_FLD   = 6
E_ZONE  = 7                     ; 7-10
E_STAR  = 11                    ; 11-16

IQ_SKY   = IQ_MORE
IQ_STAR  = IQ_MORE + 1
IQ_TOP   = IQ_MORE + 2
IQ_SHADE = IQ_MORE + 3
IQ_FLD   = IQ_MORE + 4

.segment "CODE"
lz_to:  sta lz_dst
        stx lz_dst+1
        rts
down:   clc                     ; row_to moves on
        adc row_to
        sta row_to
        bcc :+
        inc row_to+1
:       rts
.proc empty_row
        lda #BLANK
        ldy #39
:       sta (row_to),y
        dey
        bpl :-
        rts
.endproc
.proc next_row                  ; unpacks a row of the credits to row_to; A = its colour
        jsr empty_row
        jsr byte_
        beq none                ; nothing in it
        cmp #$ff
        beq last
        sta s_t+1
        jsr byte_
        sta s_t+2
        jsr byte_
        tay
:       jsr byte_
        sta (row_to),y
        iny
        dec s_t+1
        bne :-
        lda s_t+2
        rts
last:   lda rows                ; stay at the end mark
        bne :+
        dec rows+1
:       dec rows
none:   lda #1
        rts
byte_:  sty s_t+3
        ldy #0
        lda (rows),y
        inc rows
        bne :+
        inc rows+1
:       ldy s_t+3
        cmp #0
        rts
.endproc
.proc prepare                   ; the other screen: everything one row higher, a new row below
        ldx #>SCREEN_B
        ldy #>SCREEN_A
        lda show
        cmp #SHOW_A
        beq :+
        ldx #>SCREEN_A
        ldy #>SCREEN_B
:       stx row_to+1
        sty row_from+1
        lda #0
        sta row_to
        lda #40
        sta row_from
        ldx #4
        ldy #0
:       lda (row_from),y
        sta (row_to),y
        iny
        bne :-
        inc row_from+1
        inc row_to+1
        dex
        bne row
        beq :+
row:    cpx #1
        bne :-
part:   lda (row_from),y
        sta (row_to),y
        iny
        cpy #<(24 * 40)
        bne part
:       lda row_to+1            ; the last page: from its start
        and #$fc
        ora #>(24 * 40)
        sta row_to+1
        lda #<(24 * 40)
        sta row_to
        jsr next_row
        sta row_class+25
        lda #1
        sta ready
        rts
.endproc
.segment "CODE2"
.proc next_colours              ; everything is one row higher now (the main program may be painting, too)
        lda row_to
        pha
        lda row_to+1
        pha
        ldx #0
:       lda row_class+1,x
        sta row_class,x
        inx
        cpx #25
        bne :-
        jsr paint_rows
        pla
        sta row_to+1
        pla
        sta row_to
        rts
.endproc
.segment "CODE"
.proc paint_rows                ; colours of the rows that need others
        lda #<$d800
        sta row_to
        lda #>$d800
        sta row_to+1
        ldx #0
each:   lda row_class,x
        cmp #13
        bne letters
        lda logo_ink
        cpx #2
        bcs :+
        lda #14                 ; the logo leaves: blue on blue
        bne :+
letters: tay
        lda row_fade,x
        bne :+
        tya
:       cmp row_ink,x
        beq same
        sta row_ink,x
        ldy #39
:       sta (row_to),y
        dey
        bpl :-
same:   lda #40
        jsr down
        inx
        cpx #25
        bne each
        rts
.endproc

.segment "CODE3"
.proc sky
        sei
        lda #1
        sta scene
        lda #2                  ; no split any more
        sta iq_end
        cli
        ldx #0
        stx fly_on
        stx s_en
        stx fly_pose
        stx fly_pose+1
        lda #$0b                ; white: there is only border
        sta v_d011
        lda #<(sky_events + 1)
        sta ev_ptr
        lda #>(sky_events + 1)
        sta ev_ptr+1
        lda sky_events
        sta ev_wait
        lda pictures
        clc
        adc #2
:       cmp pictures
        bne :-
        ; --- the first 2 KB of the tunnel's characters make room for zeros, see do_open
        inc kept
        ldx #0
:       .repeat 8, i
        lda $4000 + i * 256,x
        sta $c000 + i * 256,x
        lda #0
        sta $4000 + i * 256,x
        .endrepeat
        inx
        bne :-
        ; --- unpack: nothing of it can be seen
        lda #<CHARS
        ldx #>CHARS
        jsr lz_to
        lda #<lz_chars
        ldy #>lz_chars
        jsr unpack
        lda #<($4000 + REST * 64)
        ldx #>($4000 + REST * 64)
        jsr lz_to
        lda #<lz_sprites
        ldy #>lz_sprites
        jsr unpack
        lda #<$8800
        ldx #>$8800
        jsr lz_to
        lda #<lz_flight
        ldy #>lz_flight
        jsr unpack
        jsr keep_sprites
        lda #0
        sta $7fff
        ; --- the first screen
        lda #<credits
        sta rows
        lda #>credits
        sta rows+1
        lda #<SCREEN_A
        sta row_to
        lda #>SCREEN_A
        sta row_to+1
        ldx #0
first:  stx s_t
        cpx #2
        bcs :+
        jsr empty_row           ; two empty rows on top
        lda #1
        bne :++
:       jsr next_row
:       ldx s_t
        sta row_class,x
        lda #40
        jsr down
        ldx s_t
        inx
        cpx #25
        bne first
        lda #9
        sta logo_ink
        lda #1
        sta shade1
        sta shade2
        ldx #0
:       lda #9
        sta $d800,x
        sta $d900,x
        sta $da00,x
        sta $db00,x
        inx
        bne :-
        ldx #24
        lda #9
:       sta row_ink,x
        dex
        bpl :-
        ; --- the zones wait above the picture
        ldx #ZONES * 2 - 1
:       lda zone_from,x
        sta zone_pos,x
        lda zone_to,x
        sta zone_goal,x
        dex
        bpl :-
        ldx #63
:       lda zones,x
        sta zone_col,x
        sta zone_col+64,x
        dex
        bpl :-
        lda #1
        sta top_ink
        sta e_long+E_OPEN
        ldx #S_POSES - 1
:       lda S_POSE_LEFT,x
        sta pose_left,x
        lda S_POSE_RIGHT,x
        sta pose_right,x
        dex
        bpl :-
        ldx #ENTRIES - 1
:       lda e_t_first,x
        sta e_t,x
        lda e_do_first,x
        sta e_do,x
        lda e_arg_first,x
        sta e_arg,x
        txa
        sta e_order,x
        dex
        bpl :-
        lda #$18                ; multicolour
        sta v_d016
        lda #SHOW_A
        sta show
        sta v_d018
        lda #2
        sta v_bank
        lda #$1f                ; 25 rows, scrolled 7 lines down
        sta v_d011
        lda #8
        sta mo_every
        lda #$0f
        sta $d01c
        lda #$fc                ; the second dragon and the stars are behind the letters
        sta $d01b
        sei
        lda #2
        sta scene
        lda #2                  ; a list with nothing but the frame and the music
        sta iq_strict
        sta iq_end
        lda #0
        sta iq_hi+1
        lda #116
        sta iq_lo+1
        lda #IQ_MUSIC
        sta iq_do+1
        lda #<SKY_LINE
        sta iq_lo
        lda #1
        sta iq_hi
        lda #IQ_SKY
        sta iq_do
        ldx #0
        stx iq_at
        jsr iq_arm
        cli

        ; --- the credits: always one screen ahead
credits_: jsr prepare
wait:   lda paint
        beq :+
        lda #0
        sta paint
        jsr paint_rows
:       lda cue
        cmp #2
        bcs after
        lda ready
        bne wait
:       lda repaint             ; taken: with the next picture it will be on and have its colours
        bne :-
        jmp credits_
after:  jmp planet_part
.endproc


; --- rows -----------------------------------------------------------------------
.segment "CODE3"
.proc keep_sprites              ; the sprites for the planet: most of them the tunnel has, too
        lda #0                  ; the new ones to $8f00 first
        ldx #$8e
        jsr lz_to
        lda #<lz_stay
        ldy #>lz_stay
        jsr unpack
        lda #<($4000 + STAY * 64)
        sta row_to
        lda #>($4000 + STAY * 64)
        sta row_to+1
        ldx #0
each:   stx s_t
        lda stay_from,x
        cmp #$ff
        beq out
        asl
        ldy #$f8                ; the third bank's copy of the tunnel's sprites
        bcc :+
        ldy #$8e
:       sty s_t+1
        lda stay_from,x         ; times 64
        lsr
        lsr
        and #$1f
        clc
        adc s_t+1
        sta row_from+1
        lda stay_from,x
        lsr
        ror
        ror
        and #$c0
        sta row_from
        ldy #63
:       lda (row_from),y
        sta (row_to),y
        dey
        bpl :-
        lda #64
        jsr down
        ldx s_t
        inx
        cpx #18
        bne each
out:    rts
.endproc

; --- the planet -------------------------------------------------------------------
.proc planet_part               ; the credits have gone, the screen is empty
        ldx #0                  ; one more empty screen, under the characters that are not needed any more
        lda #BLANK
:       sta SCREEN_P,x
        sta SCREEN_P + $100,x
        sta SCREEN_P + $200,x
        cpx #$f8
        bcs :+
        sta SCREEN_P + $300,x
:       inx
        bne :--
        lda #255                ; nothing of it yet
        sta planet_s+1
        lda #63
        sta e_t+E_FLD
        inc fld_on
        lda pictures
        clc
        adc #2
        ldx #SHOW_P
        stx show
        stx v_d018
:       cmp pictures
        bne :-
        ldx #0
        lda #6
:       sta $d800,x
        sta $d900,x
        sta $da00,x
        sta $db00,x
        inx
        bne :-
        lda #<(CHARS + BLANK * 8)
        ldx #>(CHARS + BLANK * 8)
        jsr lz_to
        lda #<lz_last
        ldy #>lz_last
        jsr unpack
        ldx #0                  ; pictures of the dragon that looks to the left: four that find room here
:       lda $4000 + REST * 64,x
        sta $4000 + LEFT * 64,x
        inx
        bne :-
        ldx #S_POSES - 1
:       lda P_POSE_LEFT,x
        sta pose_left,x
        lda P_POSE_RIGHT,x
        sta pose_right,x
        dex
        bpl :-
        lda #<(CHARS + 5 * 320)
        ldx #>(CHARS + 5 * 320)
        jsr lz_to
        lda #<lz_bitmap
        ldy #>lz_bitmap
        jsr unpack
        lda #<(SCREEN_P + 200)
        ldx #>(SCREEN_P + 200)
        jsr lz_to
        lda #<lz_screen
        ldy #>lz_screen
        jsr unpack
        lda #<($d800 + 200)
        ldx #>($d800 + 200)
        jsr lz_to
        lda #<lz_colour
        ldy #>lz_colour
        jsr unpack
        ldx #35
:       lda last_line,x
        sta SCREEN_P + 42,x
        lda last_line+36,x
        sta SCREEN_P + 82,x
        lda last_line+72,x
        sta SCREEN_P + 122,x
        dex
        bpl :-
        lda #$f0
        sta $d01b
        lda #$1b
        sta v_d011
        lda #0
        sta button
end:    lda button              ; fire or space: from the beginning
        beq end
        sei
        jmp restart
.endproc

; --- the interrupts under the sky ----------------------------------------------------
.segment "CODE2"
do_sky_frame:
        lda v_d011
        sta D011
        lda v_d016
        sta D016
        lda v_bank
        sta $dd00
        lda v_d018
        sta D018
        lsr
        lsr
        and #$3c
        ora #$43
        sta star_p+5
        sta star_p+11
        sta star_p+17
        sta drag_p+2
        lda $d010
        and #$f0
        ora s_msb
        sta $d010
        ldx #7
:       lda s_xy,x
        sta VIC,x
        dex
        bpl :-
        ldx #3
:       lda s_col,x
        sta $d027,x
        lda s_pic,x
drag_p: sta $6bf8,x
        dex
        bpl :-
        lda s_en
        ora #$e0                ; (sprite 4 stays off: it would take the cycles that do_zone needs)
        sta $d015
        lda #6                  ; the logo disappears into the blue at the upper edge
        ldx scrolling
        bne :+
        lda shade1
:       sta $d022
        sta $d023
        inc pictures
        lda planet_s+1
        sta fld_s
        tay
        and #7
        ora #$38
        sta fld_h
        tya
        sec
        sbc #7
        sta fld_q
        lda n_ready             ; the next list; without one the old one goes round again
        beq :+
        dec n_ready
        ldx set
        lda list_at,x
        sta iq_first
        sta iq_at
        lda n_end
        sta iq_end
        lda n_top
        sta top_ink
        lda n_ridge
        sta ridge
        txa
        eor #1
        sta set
:       SOFT
        lda repaint             ; a new screen: its colours before the beam comes
        beq :+
        jsr next_colours
        dec repaint
:       jsr read_button
        inc frame
        bne :+
        inc frame+1
:       jsr do_events
        jsr sky_logic
        lda busy                ; the lists for the next picture take long; the last one may still be at it
        ora n_ready
        ora half                ; while the text moves they are made when it has moved, that is every second picture
        bne :+
        lda fld_on              ; with the planet every second picture, too, and less often when it has risen
        beq make
        lda rise
        beq rare
        lda #1
        bne often
rare:   lda #3
often:  and frame
        bne :+
make:   inc busy
        jsr mark_zones
        jsr make_list
        inc n_ready
logic_end: dec busy
:       jmp iq_out
list_at: .byte 0, 20

do_top: lda top_ink
        sta $d020
        sta $d021
        jmp iq_hard
do_shade:
        lda shade1
        sta $d022
        lda shade2
        sta $d023
        jmp iq_hard
do_fld: jmp iq_hard             ; (arming the next one does it, see iq_arm)

do_star:                        ; X = 0-5: the next three groups of stars
        lda star_y,x
        cmp #165                ; no lower stars before they twinkle: they would be white on white, and with the small
        bcc :+                  ; dragons down there too much time would be gone for the colours
        ldy star_ink
        bne :+
        lda #150                ; (this line is over)
:       sta $d00b
        sta $d00d
        sta $d00f
        ldy star_c,x
        lda #0
        sta z_t
        .repeat 3, i
        lda star_bands + 4 - i * 2,y
        asl
        sta $d00e - i * 2
        rol z_t
        .endrepeat
star_p: .repeat 3, i
        lda star_bands + 1 + i * 2,y
        sta $6bfd + i
        .endrepeat
        lda z_t
        asl
        asl
        asl
        asl
        asl
        sta z_t
        lda $d010
        and #$1f
        ora z_t
        sta $d010
        lda fld_on              ; (this takes too long for one step)
        beq :+
        jsr fld_step
:       lda star_ink
        bne :+
        ldy #48                 ; all white
        bne plain
:       tya                     ; twinkling
        clc
        adc star_ink
        lsr
        and #31
        tay
plain:  .repeat 3, i
        lda twinkle + i * 5,y
        sta $d02c + i
        .endrepeat
        jmp iq_hard

; Keeps the chip from fetching the planet too early: vertical scrolling is always set so that the next line of fetching
; is seven lines away, until the planet's first line comes.
.proc fld_step
        lda D011
        bmi out
        lda LINE
        cmp #86
        bcc out                 ; the rows of text above
        cmp #91
        bcc text
        cmp #248
        bcs out
        cmp fld_q
        bcs here
        sbc #0                  ; (carry clear: one less)
        and #7
        ora #$38
        bne set
here:   lda fld_h
        bne set
text:   sbc #0                  ; (carry clear: one less)
        and #7
        ora #$18
set:
fld_write: sta D011
out:    rts
.endproc

; --- the list of a picture's interrupts, sorted by time ----------------------------------
.macro LINE_TIME                ; b_t, b_t+1 = line -> A = pairs of lines since SKY_LINE
        .local up, ok
        lda b_t+1
        beq up
        lda b_t
        cmp #<SKY_LINE
        bcc up
        sbc #<SKY_LINE
        lsr
        bcc ok
        bcs ok
up:     lda b_t
        clc
        adc #312 - SKY_LINE
        sta b_t
        bcc :+
        inc b_t+1
:       lsr b_t+1
        ror
ok:
.endmacro

.proc mark_zones                ; where the zones are in the next picture
        lda #$ff
        sta e_t+E_ZONE
        sta e_t+E_ZONE+1
        sta e_t+E_ZONE+2
        sta e_t+E_ZONE+3
        lda #1
        sta b_t+4               ; colour above everything
        ldx #ZONES - 1
        lda set
        beq each
        ldx #ZONES * 2 - 1
each:   txa
        and #ZONES - 1
        asl
        tay
        lda zone_pos+1,y        ; line = place / 64
        sta b_t+1
        bmi away
        lda zone_pos,y
        asl
        rol b_t+1
        asl
        rol b_t+1
        lda #0
        rol
        ldy b_t+1
        sty b_t
        sta b_t+1               ; 9 bits
        cmp #0
        bne :+
        cpy #15                 ; still above the picture
        bcs :+
away:   jmp next
:       lda b_t+1
        bne :+
        cpy #234                ; not where the border has to be kept open: jump over it
        bcc :+
        cpy #253
        bcs :+
        ldy #253
        sty b_t
:       lda b_t
        sta zone_lo,x
        txa
        asl
        asl
        asl
        asl
        sta b_t+2
        tay
        lda zone_col,y
        and #$0f
        sta b_t+4
time:   txa
        and #ZONES - 1
        tay
        lda b_t                 ; four lines earlier
        sec
        sbc #4
        sta b_t
        bcs :+
        dec b_t+1
:       LINE_TIME
        sta e_t+E_ZONE,y
        txa
        sta e_arg+E_ZONE,y
next:   txa
        dex
        and #ZONES - 1
        beq :+
        jmp each
:       lda b_t+4
        sta n_top
        rts
.endproc
.proc make_list
        ; --- stars: six bands, 52 lines apart
        ldx set
        beq :+
        ldx #6
:       ldy #0
        lda #51
        sec
        sbc star_s
        sta b_t+2               ; line of the band + 20, 9 bits
        lda #0
        sta b_t+3
        lda star_base
        sta b_t+4
star:   lda b_t+2               ; it is set 20 lines earlier than it is seen: line - 40
        sec
        sbc #20
        sta star_y,x
        lda b_t+4
        sta star_c,x
        clc
        adc #6
        cmp #12 * 6
        bcc :+
        lda #0
:       sta b_t+4
        lda b_t+3               ; line - 40 + 40 (since SKY_LINE)
        lsr
        lda b_t+2
        ror
        cmp #151                ; not in the last moment before the frame's own
        bcc :+
        lda #150
:       sta e_t+E_STAR,y
        txa
        sta e_arg+E_STAR,y
        lda b_t+2
        clc
        adc #52
        sta b_t+2
        bcc :+
        inc b_t+3
:       inx
        iny
        cpy #6
        bne star
        ; --- nobody may keep a zone waiting: what would come shortly before one or in it goes in front of it or behind it
        ldy #ENTRIES - 1
move:   lda movable,y
        bne :+
        jmp stay
:
        cpy #E_STAR
        bcs :+
        lda e_t_first,y
        sta e_t,y
:       lda fld_on              ; nor in the lines before the planet begins
        beq :+
        lda planet_s+1
        lsr
        clc
        adc #23
        cmp e_t,y
        bcc :+
        sta b_t
        sbc #10
        cmp e_t,y
        bcs :+
        lda b_t
        sta e_t,y
:       lda fld_on              ; nor where the first line has to be put off
        beq :+
        lda e_t,y
        cmp #59
        bcc :+
        cmp #65
        bcs :+
        lda #65
        sta e_t,y
:       lda e_t,y               ; nor shortly before the border has to be kept open
        cmp #140
        bcc :+
        cmp #146
        bcs :+
        lda #139
        sta e_t,y
:        ldx #ZONES - 1
zone:   lda e_t+E_ZONE,x
        cmp #$ff
        beq other
        sec
        sbc e_t,y               ; zone - entry: 4 or more is before it, -11 or less behind it
        cmp #4
        beq other
        bcs :+                  ; 0 to 3
        cpx #3                  ; (behind the last one there is always time enough, before it is the horizon)
        bne front
        beq behind
:
        cmp #<-10
        bcc other
        cpx #3
        beq behind
        cmp #<-2
        bcs front
behind:        lda e_t+E_ZONE,x        ; behind it
        clc
        adc #11
        bne to
front:  lda e_t+E_ZONE,x
        sec
        sbc #4
to:     sta e_t,y
other:  dex
        bpl zone
stay:   dey
        beq :+
        jmp move
:
        ; --- sort: nearly in order since the last picture
        ldx #1
sort:   ldy e_order,x
        lda e_t,y
        sta b_t
        sty b_t+1
        stx b_t+2
back:   ldy e_order-1,x
        lda b_t
        cmp e_t,y
        bcs here
        tya
        sta e_order,x
        dex
        bne back
here:   lda b_t+1
        sta e_order,x
        ldx b_t+2
        inx
        cpx #ENTRIES
        bne sort
        ; --- write it down, leave everybody enough time
        ldx set
        lda list_at,x
        tax
        lda #0
        sta b_t+2
        sta b_t                 ; earliest time for the next one
entry:  ldy b_t+2
        lda e_order,y
        tay
        lda e_t,y
        cmp #$ff
        beq end
        cmp b_t
        bcs :+
        lda b_t
:       sta b_t+1
        clc
        adc e_long,y
        sta b_t
        lda e_do,y
        sta iq_do,x
        cmp #IQ_ZONE            ; a zone ends where it ends, even if it could not begin in time
        bne :+
        lda e_t,y
        clc
        adc #11
        sta b_t
:
        lda e_arg,y
        sta iq_arg,x
        lda b_t+1               ; line = SKY_LINE + 2 * time; the picture has 312
        asl
        tay
        lda #0
        rol
        bne :+
        cpy #312 - SKY_LINE
        bcs :+
        tya
        adc #<SKY_LINE
        sta iq_lo,x
        lda #1
        bne hi
:       sta b_t+5
        tya
        sec
        sbc #312 - SKY_LINE
        sta iq_lo,x
        lda b_t+5
        sbc #0
hi:     sta iq_hi,x
        inx
        inc b_t+2
        lda b_t+2
        cmp #ENTRIES
        bne entry
end:    stx n_end
        rts
.endproc
e_t_first:   .byte 0, 30, 108, 143, 13, 51, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff
e_do_first:  .byte IQ_SKY, IQ_MUSIC, IQ_MUSIC, IQ_OPEN, IQ_TOP, IQ_SHADE, IQ_FLD, IQ_ZONE, IQ_ZONE, IQ_ZONE, IQ_ZONE, IQ_STAR, IQ_STAR, IQ_STAR, IQ_STAR, IQ_STAR, IQ_STAR
e_arg_first: .byte 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 0, 1, 2, 3, 4, 5
e_long:      .byte 9, 2, 2, 1, 2, 2, 2, 11, 11, 11, 11, 3, 3, 3, 3, 3, 3     ; pairs of lines
OUT = -40 * 64
zone_from:   .word .loword(-110 * 64), .loword(-70 * 64), .loword(-30 * 64), 10 * 64
zone_to:     .word 28 * 64, 186 * 64, 218 * 64, SEA * 64

; --- what moves under the sky -----------------------------------------------------------
.proc sky_logic
        lda scene
        cmp #2
        beq :+
        rts
:       ; --- the zones glide to their places
        ldx #(ZONES - 1) * 2
zone:   lda zone_goal,x
        sec
        sbc zone_pos,x
        sta l_t
        lda zone_goal+1,x
        sbc zone_pos+1,x
        .repeat 5
        cmp #$80
        ror
        ror l_t
        .endrepeat
        sta l_t+1
        lda l_t
        clc
        adc zone_pos,x
        sta zone_pos,x
        lda l_t+1
        adc zone_pos+1,x
        sta zone_pos+1,x
        dex
        dex
        bpl zone
        ; --- the stars rise slowly
        dec star_wait
        bpl twinkling
        lda #4
        sta star_wait
        inc star_s
        lda star_s
        cmp #52
        bne twinkling
        lda #0                  ; one band has left: the next one is the first now
        sta star_s
        lda star_base
        clc
        adc #6
        cmp #12 * 6
        bne :+
        lda #0
:       sta star_base
twinkling:
        lda star_ink
        beq :+
        lda frame
        and #15
        bne :+
        inc star_ink
        bne :+
        inc star_ink
:       ; --- the credits
        lda scrolling
        beq still
        lda half
        eor #1
        sta half
        beq still
        lda scroll
        clc
        adc #1
        cmp #8
        bcc line
        lda ready
        bne :+
        inc late                ; not ready: wait a picture
        lda #0
        sta half
        beq still
:       lda show
        eor #SHOW_A ^ SHOW_B
        sta show
        sta v_d018
        lda #1
        sta repaint
        lda #0
        sta ready
line:   sta scroll
        lda #$1f
        sec
        sbc scroll
        sta v_d011
still:  ; --- the planet
        lda rise
        beq :+
        asl
        asl
        asl
        asl
        sta l_t
        lda planet_s
        sec
        sbc l_t
        sta planet_s
        bcs :+
        dec planet_s+1
        lda planet_s+1
        cmp #LAST_S + 1
        bcs :+
        lda #0
        sta rise
:       lda fly_on
        beq :+
        jsr do_flight
        jsr show_dragons
:       lda glints
        beq :+
        jsr glint
:       lda words
        beq :+
        lda frame
        lsr
        bcc :+
        jmp shine
:       rts
.endproc

.proc shine                     ; the last line lights up from the left, then a gleam runs over it again and again
        inc words
        lda words
        and #63
        ldy #7
next:   sec                     ; column = words - 1 ... words - 8
        sbc #1
        bmi out
        cmp #36
        bcs other
        tax
        pha
        lda gleam,y
        sta $d800 + 42,x
        sta $d800 + 82,x
        sta $d800 + 122,x
        pla
other:  dey
        bpl next
out:    rts
.endproc

.proc glint                     ; two sparks on the ring, one after the other (more would take the cycles do_zone needs)
        ldx #1
each:   lda glint_t,x
        clc
        adc #1
        cmp #32
        bcc :+
        lda glints              ; another place
        clc
        adc #1
        cmp #17
        bcc :++
        lda #1
        bne :++
:       sta glint_t,x
        lsr
        lsr
        tay
        lda glint_pic,y
        sta s_pic,x
        jmp seen
:       sta glints
        tay
        txa
        pha
        asl
        tax
        lda glint_x-1,y
        asl
        sta s_xy,x
        lda glint_y-1,y
        sta s_xy+1,x
        pla
        tax
        lda s_msb
        and not_bit,x
        sta s_msb
        lda glint_x-1,y
        bpl :+
        lda s_msb
        ora bit_of,x
        sta s_msb
:       lda #0
        sta glint_t,x
        sta s_pic,x
seen:   lda s_en
        and not_bit,x
        ldy s_pic,x
        beq :+
        ora bit_of,x
:       sta s_en
        dex
        bpl each
        rts
glint_pic: .byte GLINT, GLINT + 1, GLINT, 0, 0, 0, 0, 0, 0, 0
.endproc
; places on the ring and on the ball (halves of a dot; lines)
glint_x: .incbin "gen/glints.bin", 0, 16
glint_y: .incbin "gen/glints.bin", 16, 16

ev_reveal:
        ldx #ZONES * 2 - 1
:       lda zone_to,x
        sta zone_goal,x
        dex
        bpl :-
        lda #<$8800
        ldy #>$8800
        jsr take_flight
        inc fly_on
        rts
ev_logo:                        ; the white letters cool down
        tax
        lda logo_1,x
        sta shade1
        lda logo_2,x
        sta shade2
        lda logo_c,x
        sta logo_ink
        inc paint
        lda star_ink
        bne :+
        inc star_ink
:       rts
logo_1: .byte 1, 13, 13, 13, 13
logo_2: .byte 1, 15, 12, 11, 0
logo_c: .byte 15, 15, 13, 13, 13
ev_sea: tax                     ; A = 0-5: other colours at the horizon
        lda glows,x
        sta glow
        beq :+
        stx n_ridge             ; (with the next list)
        lda #4
        sta e_long+E_OPEN
:       txa
        clc
        adc #3
        asl
        asl
        asl
        asl
        tay
        ldx #0
:       lda zones,y
        sta zone_col+48,x
        sta zone_col+112,x
        iny
        inx
        cpx #16
        bne :-
        rts
glows:  .byte 0, 1, 1, 1, 3, 3
ev_scroll: sta scrolling
        lda #0
        sta half
        rts
ev_dusk:                        ; the sky darkens, later it gets light again
        cmp #1
        bcc dusk0
        beq dusk1
        cmp #3
        bcc dusk2
        beq dusk3
        cmp #4
        beq dusk4
        ldx #4                  ; 5: and the third zone, too
        lda #206
        jsr zone_goes
        jsr zone_at_sea
        lda #3
        jmp ev_sea
dusk0:  rts
dusk1:  ldx #4
        jsr zone_away
        lda #4
        jmp ev_sea
dusk2:  ldx #2
        lda #218
        jmp zone_goes
dusk3:  ldx #2
        jsr zone_away
        lda #5
        jmp ev_sea
dusk4:  ldx #2
        lda #158
        jsr zone_goes
        jsr zone_at_sea
        lda #4
        jmp ev_sea
zone_goes:                      ; A * 64
        sta zone_goal+1,x
        lda #0
        lsr zone_goal+1,x
        ror
        lsr zone_goal+1,x
        ror
        sta zone_goal,x
        rts
zone_at_sea:
        lda #<(218 * 64)
        sta zone_pos,x
        lda #>(218 * 64)
        sta zone_pos+1,x
        rts
zone_away:
        lda #<OUT
        sta zone_pos,x
        sta zone_goal,x
        lda #>OUT
        sta zone_pos+1,x
        sta zone_goal+1,x
        rts
ev_rise: sta rise
        rts
ev_words: lda #64               ; (0 = not yet)
        sta words
        rts
ev_glint: sta glints            ; 0: the dragons have landed, 1: sparks
        lda #0
        sta fly_on
        sta $d01c
        sta s_en
        ldx #3
:       txa
        asl
        asl
        asl
        asl
        sta glint_t,x
        lda #0
        sta s_pic,x
        lda #1
        sta s_col,x
        dex
        bpl :-
        rts

.segment "STORE5"
credits:   .incbin "gen/credits.bin"
        .byte $ff
sky_events: .incbin "gen/sky-events.bin"
stay_from: .incbin "gen/stay-from.bin"
zones:     .incbin "gen/zones.bin"
.segment "STORE4"
lz_bitmap: .incbin "gen/sky-bitmap.lz"
lz_sprites: .incbin "gen/sky-sprites.lz"
lz_colour: .incbin "gen/sky-colour.lz"
.segment "STORE3"
lz_screen: .incbin "gen/sky-screen.lz"
.segment "STORE2"
lz_chars:  .incbin "gen/sky-chars.lz"
last_line: .incbin "gen/last-line.bin"
star_bands: .incbin "gen/star-bands.bin"
lz_stay:   .incbin "gen/sky-stay.lz"
movable:     .byte 0, 1, 1, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1
gleam:  .byte 7, 7, 1, 1, 1, 1, 3, 3
twinkle: .byte 1, 15, 1, 14, 1, 1, 15, 15, 12, 15, 1, 14, 14, 3, 14, 1, 1, 12, 14, 15, 15, 1, 1, 14, 12, 14, 15, 1, 3, 1, 15, 14
         .byte 14, 1, 15, 1, 12, 14, 1, 1, 15, 14, 14, 1, 3, 14, 15, 1
         .res 16, 1


.segment "STORE1"
lz_flight: .incbin "gen/sky-flight.lz"
.segment "STORE1"
row_fade: .byte 6, 6, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 3, 3
