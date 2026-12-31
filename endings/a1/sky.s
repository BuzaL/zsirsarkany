; ---------------------------------------------------------------------------
; Ending A1, second part: the other side. The sky's colours change from line to line, in four zones of 16 lines that
; may stand anywhere; no upper and lower border; stars: three sprites used again six times on the way down; the
; credits scroll dot by dot; the planet is a multicolour picture that stays where it is in memory: the beam is kept from
; fetching it until the line where it shall begin (that is why it can rise without being copied).
; With FAREWELL (../bye) and ARRIVE (../arrive, always both) it is another film. ARRIVE: no words, the home planet comes, and a black
; hole that has lost its way: 3 x 2 sprites, three of them used again exactly under each other, over a large black one.
; ---------------------------------------------------------------------------
.ifdef FAREWELL
.ifndef ARRIVE
WORDS = 1                       ; the name of the game and the credits
.endif
.endif
SKY_LINE = 272                  ; the frame's interrupt, below everything
SCREEN_A = $6800
SCREEN_B = $6c00
.ifdef ARRIVE
SCREEN_P = $4000                ; with the planet: not where the dots of its picture's first rows are, they would be seen when the dark comes
.else
SCREEN_P = $6000
.endif
CHARS    = $6000
.ifdef WORDS
LETTERS  = $7000                ; the credits' letters have characters of their own (the planet's picture comes there later)
.endif
BLANK    = 128
PARTS    = $8000                ; the logo's characters, the planet's colours: 2 x 680 bytes
.ifndef ARRIVE
STEP     = 8                    ; a step of the flight, pictures
.endif
SHOW_A   = $a8
SHOW_B   = $b8
.ifdef ARRIVE
SHOW_P   = $08
.else
SHOW_P   = $88
.endif
.ifdef ARRIVE
LAST_S   = 91                   ; first line of the planet when it has risen: where the chip fetches it by itself
.else
LAST_S   = 112
.endif
; the picture with which the sky begins; test/ends.py says whether another one is as good
.ifndef SKY_AT
.ifdef ARRIVE
SKY_AT   = 23
.elseif .defined(FAREWELL)
SKY_AT   = 76
.else
SKY_AT   = 705
.endif
.endif
STAR_GO   = 14                  ; how fast the stars rise in the open sky, and what makes a line: one in five pictures
STAR_LINE = 5 * STAR_GO
.ifndef STAR_MORE               ; so much quicker than a quarter of the planet: then they come to rest where no edge of the sky's colours gets in their way (test/ends.py)
.ifdef WORDS
STAR_MORE = 6
.else
STAR_MORE = 2
.endif
.endif
SEA      = 261                   ; (above it, from line 250 on, the horizon gets brighter)

.segment "ZEROPAGE"
fly_on:       .res 1
show:         .res 1            ; which screen is on: SHOW_A, SHOW_B
rows:         .res 1            ; the credits' next row
logo_at:      .res 2            ; the logo's next row
next_char:    .res 1            ; the next free character
glyph_t:      .res 4            ; for the letters
glyph_n:      .res 2
text_at:      .res 2
glyph_at:     .res 2
char_at:      .res 2
logo_t:       .res 4
row_to:       .res 2
row_from:     .res 2
scrolling:    .res 1
scroll:       .res 1            ; dots, 0-7
half:         .res 1
logo_ink:     .res 1
star_s:       .res 1            ; how far the stars have moved, 0-51
star_base:    .res 1            ; first band
star_wait:    .res 1            ; parts of a line that they still owe
star_go:      .res 1            ; their speed: that of the planet ("rise"), of which they make a quarter. When it stands, they stand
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
music_busy:   .res 1            ; <> 0: the player is at work; how many calls it has to do
logic_due:    .res 1            ; <> 0: the frame's work waits until it has finished
stale:        .res 1            ; <> 0: something has moved, the list has to be made again (that takes a third of a picture)
n_ridge:      .res 1
words:        .res 1
fade:         .res 1
glints:       .res 1
b_t:          .res 6            ; for the list
s_t:          .res 4            ; the main program under the sky
.ifdef FAREWELL
bitbuf:       .res 1            ; for the unpacker
len:          .res 2
offs:         .res 2
class:        .res 1
.endif
; (from here on the two programs of END3 are different, see COMMON)
.ifdef WORDS
risen:        .res 1            ; dots that the credits have moved, 8 bits
v_lag:        .res 1            ; how many dots the fading may be late: 4 while a new row is being made, else 2
v_next:       .res 1            ; the fading row that was made last
gap_row:      .res 1            ; a row between the name of the game and the credits: there the characters change
char_page:    .res 1            ; where the letters get theirs
hidden:       .res 1            ; page of the screen that is not on
top_slot:     .res 1            ; the next one, 0-3
low_slot:     .res 1            ; 4-7
spare_char:   .res 1            ; the next character for a copy
v_s:          .res 1
v_n:          .res 1
v_y:          .res 1
v_own:        .res 1            ; <> 0: no copies
v_src:        .res 2
v_dst:        .res 2
v_m:          .res 8
row_as:       .res 1            ; (in the interrupts)
.endif

.ifdef ARRIVE
hole_t:       .res 2            ; pictures since it came
hole_on:      .res 1
hole_y:       .res 1            ; where it will be; 0 = nowhere
hole_x:       .res 1            ; halves of a dot
hole_ink:     .res 1
hole_low:     .res 1
landed:       .res 1
night:        .res 1
.segment "BSS2"
h_x:          .res 8            ; for both lists: 0-2, 4-6
h_y:          .res 8
h_p:          .res 8
.segment "BSS2"
ENTRIES = 20
.else
.segment "BSS2"
ENTRIES = 17
.endif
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
.ifndef ARRIVE
small_of:     .res 96           ; character of every letter
big_of:       .res 96           ; the first of its four
.endif

E_FRAME = 0
E_MUSIC = 1                     ; 1, 2
E_OPEN  = 3
E_TOP   = 4
E_SHADE = 5
E_FLD   = 6
E_ZONE  = 7                     ; 7-10
E_STAR  = 11                    ; 11-16
E_HOLE  = 17                    ; 17-19

IQ_SKY   = IQ_MORE
IQ_STAR  = IQ_MORE + 1
IQ_TOP   = IQ_MORE + 2
IQ_SHADE = IQ_MORE + 3
IQ_FLD   = IQ_MORE + 4
IQ_HOLE  = IQ_MORE + 5

.ifdef ARRIVE
LAST_AT = 0
BASE = 6
.endif
.ifdef FAREWELL
.include "gen/logo.inc"
.endif
COMMON "CODE"
.ifdef FAREWELL
lz_to:  sta lz_dst
        stx lz_dst+1
        rts
.endif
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
.segment "CODE3"
.ifndef ARRIVE
; The credits: one byte for every row. 0 empty, 1 the logo's next row, $20 + n line n of the texts in small letters,
; $40 + n, $80 + n the upper and the lower half of line n in big ones, $ff nothing any more
.ifdef FAREWELL
WRITTEN = 0                     ; the lines, as in ../bye/texts/hu.txt
AUTHORS = 1
STORY = 2
AUTHOR1 = 3
WORK = 4
AUTHOR2 = 5
THANKS = 6
FLOWN = 7
LAST = 8
MARKS1 = 9                      ; accents that stand in the row above the big letters of AUTHORS and LAST
MARKS2 = 10
HOME = 11                       ; when they have landed
LAST_AT = 0                     ; first row of the last line (its accents)
BASE = 6                        ; colour of the sky
credit_rows: .byte 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0
        .byte $20 + WRITTEN, $40 + MARKS1, $40 + AUTHORS, $80 + AUTHORS, 0, 0, 0, 0, 0
        .byte $20 + STORY, 0, $40 + AUTHOR1, $80 + AUTHOR1, 0, 0, 0, 0, 0
        .byte $20 + WORK, 0, $40 + AUTHOR2, $80 + AUTHOR2, 0, 0, 0, 0, 0
        .byte $20 + THANKS, 0, $20 + FLOWN, $ff
.else
QUESTION = 0                    ; as in texts/hu.txt
LAST = 1
MARKS2 = 2
LAST_AT = 40
FLOWN = $ff
BASE = 4
credit_rows: .byte $ff          ; no credits here
LOGO_CHARS = 126
.endif
.ifdef WORDS
.proc next_row                  ; makes a row of the credits at row_to; A = its colour
        jsr empty_row
        ldx rows
        lda credit_rows,x
        cmp #$ff
        beq none                ; stay at the end mark
        inc rows
        cmp #1
        bcc none
        .ifdef FAREWELL
        beq logo_row
        .endif
        cmp #$40
        bcs large
        and #$1f                ; small letters
        pha
        jsr small_text
        pla
        cmp #FLOWN
        beq :+
        lda #3
        rts
:       lda #7
        rts
large:  pha
        and #$1f
        tax
        pla
        and #$80
        jsr big_text
.ifdef WORDS
        ldx rows
        lda credit_rows-1,x
        cmp #$40 + MARKS1
        bne none
        lda #$41                ; accents: they belong to the row below
        rts
.endif
none:   lda #1
        rts
.ifdef FAREWELL
logo_row: ldy #0
        lda (logo_at),y
        sta s_t+1
        iny
        lda (logo_at),y
        clc
        adc row_to              ; (row_to stays: the row begins at its place)
        sta char_at
        lda row_to+1
        adc #0
        sta char_at+1
        lda #2
        jsr skip
        ldy #0
:       lda (logo_at),y
        sta (char_at),y
        iny
        cpy s_t+1
        bne :-
        tya
        jsr skip
        lda #13
        rts
skip:   clc
        adc logo_at
        sta logo_at
        bcc :+
        inc logo_at+1
:       rts
.endif
.endproc
.endif

.proc find_text                 ; A = line -> text_at, Y = its length
        tax
        lda film_text           ; behind the pictures
        sta text_at+1
        lda #0
        .repeat 3
        asl text_at+1           ; (at most 95 pictures: 8 * n < 768)
        rol
        .endrepeat
        tay
        lda text_at+1
        clc
        adc #<(film_text + 1)
        sta text_at
        tya
        adc #>(film_text + 1)
        sta text_at+1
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
.endproc
.proc middle                    ; Y = width in characters -> char_at = place in the row; Y = 0
        sty s_t+1
        lda #40
        sec
        sbc s_t+1
        lsr
        clc
        adc row_to
        sta char_at
        lda row_to+1
        adc #0
        sta char_at+1
        ldy #0
        sty glyph_n
        rts
.endproc
.proc picture_of                ; A = letter -> glyph_at
        sta glyph_at
        lda #0
        .repeat 3
        asl glyph_at
        rol
        .endrepeat
        tay
        lda glyph_at
        clc
        adc #<(film_text + 1 - 8)
        sta glyph_at
        tya
        adc #>(film_text + 1 - 8)
        sta glyph_at+1
        rts
.endproc
.proc place_of                  ; A = character -> row_from = its dots (row_from is free then)
        sta row_from
        lda #0
        .repeat 3
        asl row_from
        rol
        .endrepeat
        .ifdef WORDS
        adc char_page
        .else
        adc #>CHARS
        .endif
        sta row_from+1
        rts
.endproc

.ifdef WORDS
.proc small_text                ; A = line
        jsr find_text
        jsr middle
each:   ldy glyph_n
        lda (text_at),y
        beq out
        cmp #255
        beq blank
        tax
        lda small_of,x
        bne have
        .ifdef WORDS
        jsr veil_in
        .endif
        txa
        jsr picture_of
        jsr free_char
        sta small_of,x
        jsr place_of
        ldy #7
:       lda (glyph_at),y
        sta (row_from),y
        dey
        bpl :-
        lda small_of,x
have:   ldy glyph_n
        sta (char_at),y
blank:  inc glyph_n
        bne each
out:    rts
.endproc
free_char: lda next_char
        inc next_char
        rts
.endif

.proc big_text                  ; X = line, A = 0 upper, $80 lower half
        sta glyph_n+1
        txa
        jsr find_text
        tya
        asl
        tay
        jsr middle
each:   ldy glyph_n
        lda (text_at),y
        beq out
        cmp #255
        beq blank
        tax
        lda big_of,x
        bne have
        .ifdef WORDS
        jsr veil_in
        .endif
        lda next_char           ; four characters: left above, right above, left below, right below
        sta big_of,x
        clc
        adc #4
        sta next_char
        txa
        jsr picture_of
        lda big_of,x
        jsr place_of
        jsr enlarge
have:   lda big_of,x
        ldy glyph_n+1
        bpl :+
        clc
        adc #2
:       sta s_t+2
        lda glyph_n
        asl
        tay
        lda s_t+2
        sta (char_at),y
        iny
        clc
        adc #1
        sta (char_at),y
blank:  inc glyph_n
        bne each
out:    rts
.endproc

.proc enlarge                   ; glyph_at -> 16 x 16 dots at row_from, with rounded corners; keeps X
        txa
        pha
        ldy #0
line:   sty s_t+3
        lda #0                  ; the line above, this one, the one below
        cpy #0
        beq :+
        dey
        lda (glyph_at),y
        iny
:       sta glyph_t
        lda (glyph_at),y
        sta glyph_t+1
        iny
        lda #0
        cpy #8
        beq :+
        lda (glyph_at),y
:       sta glyph_t+2
        lda glyph_t+1           ; a corner changes only where above and below differ, and left and right
        lsr
        sta s_t+1
        lda glyph_t+1
        asl
        eor s_t+1
        sta s_t+2
        lda glyph_t
        eor glyph_t+2
        and s_t+2
        sta s_t+2
        ldy #0                  ; upper half: with the line above
        lda glyph_t
        jsr half_line
        ldy #1
        lda glyph_t+2
        jsr half_line
        ldy s_t+3
        iny
        cpy #8
        bne line
        pla
        tax
        rts
half_line: sty glyph_t+3        ; A = the line next to this half. A dot takes the neighbour where that one is like the side's
        tax
        eor glyph_t+1
        and s_t+2
        pha                     ; dots that may change
        txa
        eor s_t+1               ; left neighbour like this one?
        eor #$ff
        sta logo_t
        pla
        pha
        and logo_t
        eor glyph_t+1
        sta logo_t+1            ; the left ones of the double dots
        lda glyph_t+1
        asl
        sta logo_t
        txa
        eor logo_t
        eor #$ff
        sta logo_t
        pla
        and logo_t
        eor glyph_t+1
        sta logo_t+2            ; the right ones
        ldx #8
:       asl logo_t+1
        rol logo_t+3
        rol logo_t
        asl logo_t+2
        rol logo_t+3
        rol logo_t
        dex
        bne :-
        lda s_t+3               ; line 2 * n + half, in the upper or the lower pair of characters
        asl
        ora glyph_t+3
        cmp #8
        bcc :+
        adc #8 - 1
:       tay
        lda logo_t
        sta (row_from),y
        tya
        clc
        adc #8
        tay
        lda logo_t+3
        sta (row_from),y
        rts
.endproc
.endif
.segment "CODE"
.ifdef WORDS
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
        .ifdef WORDS
        lda #2
        sta v_lag
        stx hidden
        .endif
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
        .ifdef WORDS
        txa
        pha
        jsr veil                ; (this and the new letters take long: the fading goes on)
        pla
        tax
        ldy #0
        .endif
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
        .ifdef WORDS
        jsr new_fades
        .endif
        lda #<(24 * 40)
        sta row_to
        jsr next_row
        sta row_class+25
        .ifdef WORDS
        jsr low_fade
        lda top_slot            ; what is new has to be ready with the screen
        sec
        sbc #1
        and #3
        tay
        jsr veil_found
        lda low_slot
        sec
        sbc #1
        and #3
        ora #4
        tay
        jsr veil_found
        .endif
        lda #1
        sta ready
        rts
.endproc
.segment "CODE2"
.proc next_colours              ; everything is one row higher now (the main program may be using row_to, too)
        ldx #0
:       lda row_class+1,x
        sta row_class,x
        inx
        cpx #25
        bne :-
.endproc                        ; falls through
.proc paint_rows                ; colours of the rows that need others: right below the picture, then it stays ahead of the beam
        lda row_to
        pha
        lda row_to+1
        pha
        lda #<$d800
        sta row_to
        lda #>$d800
        sta row_to+1
        ldx #0
each:   lda row_class,x
        cmp #13
        bne letters
        lda logo_ink
        .ifdef WORDS
        bne inked
        .else
        cpx #2
        bcs :+
        lda #14                 ; the logo leaves: blue on blue
        bne :+
        .endif
letters:
        .ifdef WORDS            ; besides the dots the colours fade: white, turquoise, light blue ...
        stx row_as
        cmp #$40                ; (accents: like the row below)
        bcc :+
        inc row_as
:       and #$0f
        ldy row_as
        beq last_blue
        cpy #23
        bcs green
        cpy #1
        bne :+
        cmp #3
        beq last_blue
green:  lda #3
        bne :+
last_blue: lda #14
        .else
        tay
        lda row_fade,x
        bne :+
        tya
        .endif
:
inked:  cmp row_ink,x
        beq same
        sta row_ink,x
        ldy #39
:       sta (row_to),y
        dey
        sta (row_to),y
        dey
        bpl :-
same:   lda #40
        jsr down
        inx
        cpx #25
        bne each
        pla
        sta row_to+1
        pla
        sta row_to
        rts
.endproc
.segment "CODE"
.endif

.segment "CODE3"
.ifdef WORDS
; --- the credits come out of the sky and go back into it ---------------------------------------------------------
; Between two heights (FULL_1 .. GONE_1 at the top, FULL_2 .. GONE_2 below) every line of a letter has fewer dots than the line before. So a row in there
; needs characters of its own: a "slot" is such a row, a list of characters and of what they are copies of. "veil" makes them again with every dot that the
; credits rise. The rows of the logo need no copies, no other row has the same characters.
GONE_1 = 55                     ; raster lines
FULL_1 = 71
FULL_2 = 223
GONE_2 = 239
SLOT = 32                       ; characters in a row, at most
slot_src  = $c400               ; 8 slots: 0-3 at the top, 4-7 below
slot_dst  = $c500
copy_of   = $c600               ; while a slot is made: 0 or the character's copy
source_of = $c700               ; of a copy
level_of  = $c800               ; for every raster line how many dots there are, 0-16, * 4
slot_n    = $c900
slot_p    = $c908               ; its first line + "risen"
slot_page = $c910               ; the page of its characters
slot_done = $c918               ; <> 0: nothing or everything of it is seen, and that has been done
slot_at   = $c930               ; "risen" when it was made
char_lo   = $ca00               ; character * 8
char_hi   = $cb00
pairs     = $c920               ; 16: for the logo, a bit becomes two
.proc start_fades
        ldx #0
line:   lda #0
        cpx #GONE_1
        bcc put
        cpx #GONE_2
        bcs put
        lda #16 * 4
        cpx #FULL_1
        bcc up
        cpx #FULL_2
        bcc put
        txa                     ; below: from 16 to 1
        eor #$ff
        adc #GONE_2             ; (carry is set)
        bcc :+
:       asl
        asl
        bne put
up:     txa                     ; 1 to 16 (carry is clear)
        sbc #GONE_1 - 2
        asl
        asl
put:    sta level_of,x
        lda #0
        sta slot_n,x            ; (and what lies behind)
        sta copy_of,x
        txa
        asl
        asl
        asl
        sta char_lo,x
        txa
        lsr
        lsr
        lsr
        lsr
        lsr
        sta char_hi,x
        lda #0
        .repeat 8, i
        sta LETTERS + i * 256,x
        .endrepeat
        inx
        bne line
        ldx #15
:       txa
        ldy #4
        sty v_n
two:    asl                     ; bits 3-0, the upper one first
        pha
        and #$10
        cmp #$10
        rol v_y
        cmp #$10
        rol v_y
        pla
        dec v_n
        bne two
        lda v_y
        sta pairs,x
        dex
        bpl :-
        rts
.endproc

next_risen: lda risen           ; "risen" when the hidden screen will be on
        ora #7
        clc
        adc #1
        rts
first_fades:                    ; row X of the first screen
        lda #0
        cpx #2
        beq top_row
        cpx #22
        bcc no_fade
        bcs low_row

; the other screen, everything has moved up: the row that will reach the upper zone next, and the one that has left the lower one
.proc new_fades
        lda row_to+1
        pha
        lda #80
        sta row_to
        lda hidden
        sta row_to+1
        jsr next_risen
        ldx #3                  ; (its class is still one row lower)
        jsr top_row
        lda #<(21 * 40)
        sta row_to
        lda hidden
        clc
        adc #>(21 * 40)
        sta row_to+1
        ldy #39
:       lda (row_to),y
        cmp #129
        bcc :+
        tax
        lda source_of,x
        sta (row_to),y
:       dey
        bpl :--
        pla
        sta row_to+1
        rts
.endproc
low_fade: jsr next_risen
        ldx #25
        ; falls through: row 24, its class is at 25
low_row: ldy low_slot           ; A = risen then, X = where its class is
        pha
        inc low_slot
        lda low_slot
        and #3
        ora #4
        sta low_slot
        pla
        clc
        adc low_line - 22,x
        jmp make_slot
low_line: .byte 55 + 22 * 8, 55 + 23 * 8, 55 + 24 * 8 & 255, 55 + 24 * 8 & 255
times_32: asl
        asl
        asl
        asl
        asl
no_fade: rts
top_row: ldy top_slot
        pha
        inc top_slot
        lda top_slot
        and #3
        sta top_slot
        pla
        clc
        adc #55 + 2 * 8
        ; falls through
.proc make_slot                 ; Y = slot, A = its place, X = where its class is, row_to = the row (it stays)
        sty v_s
        pha
        lda #>LETTERS
        sta v_n
        lda row_class,x
        and #$40                ; accents fade with the row below them
        beq :+
        lda #8
:       sta v_y
        lda #0
        sta slot_n,y
        sta slot_done,y
        sta v_own
        lda row_class,x
        cmp #13
        bne :+
        sta v_own
        sta slot_done,y         ; (all of it is there)
        lda #>CHARS
        sta v_n
:       lda v_n
        sta slot_page,y
        pla
        clc
        adc v_y
        sta slot_p,y
        tya
        jsr times_32
        sta v_n                 ; place in the lists
        ldy #39
each:   lda (row_to),y
        beq next
        cmp #BLANK
        beq next
        tax
        lda copy_of,x
        bne have
        sty v_y
        ldy v_n
        inc v_n
        txa
        sta slot_src,y
        lda v_own
        bne own
        lda spare_char
        inc spare_char
        bne :+
        pha
        lda #129
        sta spare_char
        pla
:       sta slot_dst,y
        sta copy_of,x
        tay
        txa
        sta source_of,y
        tya
        ldy v_y
have:   sta (row_to),y
next:   dey
        bpl each
        lda v_s
        jsr times_32
        tay
count:  cpy v_n
        beq :+
        ldx slot_src,y
        lda #0
        sta copy_of,x
        iny
        bne count
:       lda v_s                 ; how many (the lists may end with the page)
        asl
        asl
        asl
        asl
        asl
        eor #$ff
        sec
        adc v_n
        ldy v_s
        sta slot_n,y
        lda risen
        eor #$80                ; (at once)
        sta slot_at,y
        rts
own:    txa
        sta slot_dst,y
        sta copy_of,x
        ldy v_y
        bpl next                ; always
.endproc

veil_in:                        ; keeps X, and what the letters need
        txa
        pha
        jsr veil
        pla
        tax
        rts
.proc veil                      ; one slot, the next one that needs it; Z = nothing to do
        ldx #7
look:   ldy v_next
        dey
        bpl :+
        ldy #7
:       sty v_next
        lda slot_n,y
        beq :+
        lda risen               ; with every dot or two, or if it has never been done
        sec
        sbc slot_at,y
        cmp v_lag
        bcs found
:       dex
        bpl look
        inx                     ; (0)
        rts
found:  lda slot_n,y
        beq out
        lda risen
        sta slot_at,y
        sty v_s
        tax
        tya
        pha
        stx v_y
        lda slot_p,y
        sec
        sbc v_y
        tay                     ; its first line
        pla
        tax
        lda level_of,y
        cmp level_of+7,y
        bne some
        cmp #16 * 4             ; (the same in all lines: nothing or everything)
        beq :+
        cmp #0
        bne some
:       lda slot_done,x
        bne out
        inc slot_done,x
        bne make                ; always
some:   lda #0
        sta slot_done,x
make:   jsr make_masks
        jsr make_copies
        lda #1
out:    rts
make_masks:
        ldx #0
:       txa
        and #3
        ora level_of,y
        sta v_src
        sty v_dst
        ldy v_src
        lda dots,y
        ldy v_s
        pha
        lda slot_page,y
        cmp #>CHARS
        bne hires
        pla
        and #15
        tay
        lda pairs,y
        .byte $2c               ; (skips two bytes)
hires:  pla
        nop
        sta v_m,x
        ldy v_dst
        iny
        inx
        cpx #8
        bne :-
        rts
make_copies:
        lda v_s
        jsr times_32
        tax
        ldy v_s
        clc
        adc slot_n,y
        sta v_n
        lda slot_page,y
        sta v_y
copy:   ldy slot_src,x
        lda char_lo,y
        sta v_src
        lda char_hi,y
        ora v_y
        sta v_src+1
        ldy slot_dst,x
        lda char_lo,y
        sta v_dst
        lda char_hi,y
        ora v_y
        sta v_dst+1
        ldy #7
        .repeat 8, k
        lda (v_src),y
        and v_m + 7 - k
        sta (v_dst),y
        dey
        .endrepeat
        inx
        cpx v_n
        bne copy
        rts
.endproc
veil_found = veil::found
dots:                           ; 0-16 of 16 dots, four lines each; more dots never lose one
        .byte $00, $00, $00, $00
        .byte $88, $00, $00, $00
        .byte $88, $00, $22, $00
        .byte $aa, $00, $22, $00
        .byte $aa, $00, $aa, $00
        .byte $aa, $44, $aa, $00
        .byte $aa, $44, $aa, $11
        .byte $aa, $55, $aa, $11
        .byte $aa, $55, $aa, $55
        .byte $ee, $55, $aa, $55
        .byte $ee, $55, $bb, $55
        .byte $ff, $55, $bb, $55
        .byte $ff, $55, $ff, $55
        .byte $ff, $dd, $ff, $55
        .byte $ff, $dd, $ff, $77
        .byte $ff, $ff, $ff, $77
        .byte $ff, $ff, $ff, $ff
.endif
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
        ; --- zeros at the beginning of the bank, see do_open
        ldx #0
        txa
:       .repeat 8, i
        sta $4000 + i * 256,x
        .endrepeat
        sta CHARS + $400,x      ; and the empty character
        inx
        bne :-
        ; --- unpack: nothing of it can be seen
        ldx #0                  ; characters 0-126, 129-
:       .repeat 4, i
        .ifdef WORDS
        lda PARTS + i * 256,x
        .else
        lda #0
        .endif
        sta CHARS + i * 256,x
        .endrepeat
        .repeat 2, i            ; (and something behind them: the letters come there)
        .ifdef WORDS
        lda PARTS + 127 * 8 + i * 256,x
        .endif
        sta CHARS + 129 * 8 + i * 256,x
        .endrepeat
        .ifndef FAREWELL
        .repeat 7, i            ; the tunnel's sprites, from the third bank's copy
        lda $f800 + i * 256,x
        sta $4000 + OLD_SPRITES * 64 + i * 256,x
        .endrepeat
        .endif
        .ifdef ARRIVE
        sta CHARS + 5 * 320 - 256,x
        .repeat 4, i            ; what lies below the planet's picture
        sta CHARS + 22 * 320 + i * 256,x
        .endrepeat
        .endif
        inx
        bne :-
        txa
        ldx #15
:       sta CHARS + 127 * 8,x
        dex
        bpl :-
        .ifndef ARRIVE
        ldx #192                ; no letter has a character
:       sta small_of-1,x
        dex
        bne :-
        .ifndef WORDS
        lda #LOGO_CHARS + 2
        sta next_char
        .endif
        .endif
        .ifndef FAREWELL
        ldx #0
:       .repeat (::NEW_COUNT * 64 + 255) / 256, i
        lda look_sprites + i * 256,x
        sta $4000 + NEW_SPRITES * 64 + i * 256,x
        .endrepeat
        inx
        bne :-
        .endif
        lda #0
        sta $7fff
        .ifndef ARRIVE
        ; --- the first screen
        .ifndef WORDS
        ldx #0                  ; nothing on it
        lda #BLANK
:       .repeat 4, i
        sta SCREEN_A + i * 256,x
        .endrepeat
        inx
        bne :-
        .else
        jsr start_fades
        lda #0
        sta rows
        .ifdef FAREWELL
        lda #<logo_rows
        sta logo_at
        lda #>logo_rows
        sta logo_at+1
        .endif
        lda #<SCREEN_A
        sta row_to
        lda #>SCREEN_A
        sta row_to+1
        ldx #0
        .ifdef WORDS
        lda #>LETTERS
        sta char_page
        lda #1
        sta next_char
        lda #11
        sta gap_row
        lda #4
        sta low_slot
        lda #129
        sta spare_char
        ldx #0
        .endif
first:  stx s_t
        cpx #2
        bcs :+
        jsr empty_row           ; two empty rows on top
        lda #1
        bne :++
:       jsr next_row
:       ldx s_t
        sta row_class,x
        .ifdef WORDS
        jsr first_fades
        .endif
        lda #40
        jsr down
        ldx s_t
        inx
        cpx #25
        bne first
        ldx #0                  ; all is white: the logo with three times the same colour, the letters with one (they have no colours like the logo's)
:       lda #9
        sta $d800,x
        sta $d800 + 9 * 40 - 256,x
        lda #1
        sta $d800 + 9 * 40,x
        sta $da00,x
        sta $db00,x
        inx
        bne :-
        sta $d022
        sta $d023
        ldx #24
:       cpx #8
        bne :+
        lda #9
:       sta row_ink,x
        dex
        bpl :--
        sta logo_ink
        lda #3                  ; (and row 23 has its colour at once: painting must not take longer than it does. Of row 24 four lines can be seen
        sta row_ink+23          ; already, they stay white)
        ldx #39
:       sta $d800 + 23 * 40,x
        dex
        bpl :-
        .endif
        .endif
        ; --- the zones wait above the picture
        ldx #ZONES * 2 - 1
:       lda zone_from,x
        sta zone_pos,x
        .ifndef ARRIVE
        lda zone_to,x
        .endif
        sta zone_goal,x
        dex
        bpl :-
        ldx #63
:       lda zones,x
        sta zone_col,x
        sta zone_col+64,x
        dex
        bpl :-
        .ifdef ARRIVE
        lda #4
        sta e_long+E_OPEN
        lda #0                  ; out of the dark
        sta top_ink
        sta $d025               ; (the hole's black; the dragons' outlines, too)
        sta hole_ink
        lda #HOLE_LOW
        sta hole_low
        lda #1
        sta star_ink
        sta n_ridge             ; a straight edge below, but no light
        .else
        lda #1
        sta top_ink
        sta e_long+E_OPEN
        .endif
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
        .ifndef ARRIVE
        lda #$1f                ; 25 rows, scrolled 7 lines down
        sta v_d011
        .endif
        lda #STEP
        sta mo_every
        lda #STAR_GO
        sta star_go
        lda #STAR_LINE - STAR_GO        ; (the first line at once)
        sta star_wait
        lda #$0f
        sta $d01c
        lda #$fc                ; the second dragon and the stars are behind the letters
        sta $d01b
:       lda frame               ; always with the same picture, however long all that has taken: stars, dragons and the sky's edges meet as they have been tried
        cmp #<SKY_AT
        bne :-
        sei
        lda #2
        sta scene
        sta stale
        sta iq_strict           ; a list with nothing but the frame and the music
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
        ldx #1                  ; the first list that is made goes to the second place: here it would overwrite the music's entry, and the tune would stand still for a picture
        stx set
        dex
        stx iq_at
        jsr iq_arm
        cli

        .ifndef ARRIVE
        ; --- the credits: always one screen ahead
        .ifdef WORDS
credits_: jsr prepare
wait:   lda #1
        sta v_lag
        jsr veil
        lda cue
        cmp #2
        bcs after
        lda ready
        bne wait
:       lda repaint             ; taken: with the next picture it will be on and have its colours
        bne :-
        jmp credits_
        .else
wait:   lda cue
        cmp #2
        bcc wait
        .endif
        .endif
after:  jmp planet_part
.endproc


; --- rows -----------------------------------------------------------------------
.segment "CODE3"
; --- the planet -------------------------------------------------------------------
.proc planet_part               ; the credits have gone, the screen is empty
        ldx #0                  ; one more empty screen, under the characters that are not needed any more
        .ifdef ARRIVE
        txa                     ; (character 0 has no dots, neither here nor where do_open looks for it)
:       sta CHARS,x
        sta CHARS + $100,x
        sta CHARS + $200,x
        sta CHARS + $300,x
        sta SCREEN_P,x
        .else
        lda #BLANK
:       sta SCREEN_P,x
        .endif
        sta SCREEN_P + $100,x
        sta SCREEN_P + $200,x
        cpx #$f8
        bcs :+
        sta SCREEN_P + $300,x
:       inx
        bne :--
        .ifdef HAS_FLD
        lda #255                ; nothing of it yet
        sta planet_s+1
        lda #63
        sta e_t+E_FLD
        sta stale
        .endif
        .ifdef WORDS
        lda #$18                ; the planet has many colours (with one, everything that is kept back would be black)
        sta v_d016
        .endif
        lda pictures
        clc
        adc #2
        ldx #SHOW_P
        stx show
        stx v_d018
:       cmp pictures
        bne :-
        ldx #0
        lda #BASE
:       sta $d800,x
        sta $d900,x
        sta $da00,x
        sta $db00,x
        inx
        bne :-
        .ifdef FAREWELL
        lda #$f0
        sta $d01b
        lda #$1b                ; (the stars can be seen while the planet is being unpacked; and only so all five rows of text are
        sta v_d011              ; over before the planet: else the fifth, the screen itself as dots, would be its first one)
        .endif
        .ifndef ARRIVE
        .ifdef WORDS
        lda #>CHARS
        sta char_page
        .endif
        ldx #95                 ; the last lines get the characters 129 to 199, the credits' ones are free again
        lda #0
:       sta big_of,x
        sta small_of,x
        dex
        bpl :-
        lda #129
        sta next_char
        .endif
.ifdef FAREWELL
        lda #<(CHARS + 5 * 320)
        ldx #>(CHARS + 5 * 320)
        jsr lz_to
        lda #<pack_3
        ldy #>pack_3
        jsr unpack
        .ifdef ARRIVE
:       lda zone_pos+1          ; as long as the sky's edge passes there is no time to keep the planet back
        cmp #17                 ; (line 68)
        bcs :-
        .endif
        lda pictures            ; (until now the screen is one with letters, all of them empty: the planet's dots cannot be seen)
:       cmp pictures            ; (not in the middle of a picture)
        beq :-
        inc fld_on
        inc stale
        lda pictures            ; until lists that know of it are on
        clc
        adc #6
:       cmp pictures
        bne :-
        ldx #0                  ; the planet's colours, 680 bytes each
:
        lda PARTS + LOGO_CHARS * 8 + 0,x
        sta SCREEN_P + 200 + 0,x
        lda PARTS + LOGO_CHARS * 8 + 680 + 0,x
        sta $d800 + 200 + 0,x
        lda PARTS + LOGO_CHARS * 8 + 256,x
        sta SCREEN_P + 200 + 256,x
        lda PARTS + LOGO_CHARS * 8 + 680 + 256,x
        sta $d800 + 200 + 256,x
        lda PARTS + LOGO_CHARS * 8 + 424,x
        sta SCREEN_P + 200 + 424,x
        lda PARTS + LOGO_CHARS * 8 + 680 + 424,x
        sta $d800 + 200 + 424,x
        inx
        bne :-
.else
        lda #<(SCREEN_P + 5 * 40)
        ldy #0
        ldx #QUESTION
        jsr last_half
        lda #<(SCREEN_P + 6 * 40)
        ldy #$80
        ldx #QUESTION
        jsr last_half
.endif
        .ifndef ARRIVE
        lda #<(SCREEN_P + LAST_AT)
        ldy #0
        ldx #MARKS2
        jsr last_half
        lda #<(SCREEN_P + LAST_AT + 40)
        ldy #0
        ldx #LAST
        jsr last_half
        lda #<(SCREEN_P + LAST_AT + 80)
        ldy #$80
        ldx #LAST
        jsr last_half
        .ifdef WORDS
        lda #<(SCREEN_P + 160)
        sta row_to
        lda #>(SCREEN_P + 160)
        sta row_to+1
        lda #HOME
        jsr small_text
        .endif
        .endif
        .ifndef FAREWELL
        lda #$f0
        sta $d01b
        lda #$1b
        sta v_d011
        .endif
        .ifdef ARRIVE
        jmp darken
        .endif
end:    jmp end                 ; until the event "over" or fire
        .ifndef ARRIVE
last_half: sta row_to
        lda #>SCREEN_P
        sta row_to+1
        tya
        jmp big_text
        .endif
.endproc
.ifdef ARRIVE
.proc darken
:       lda landed
        beq :-
        inc landed
        ldx #0                  ; the dark comes from above: what lies above its edge is not in the picture any more
row:    lda dark_row,x          ; line of the row's end * 64 / 256
:       cmp zone_pos+1
        bcs :-
        ldy night
        beq :-
        lda dark_lo,x
        sta lz_dst
        sta lz_from
        lda dark_hi,x
        sta lz_dst+1
        clc
        adc #>($d800 - SCREEN_P)
        sta lz_from+1
        ldy #39
        lda #0
:       sta (lz_dst),y
        sta (lz_from),y
        dey
        bpl :-
        inx
        cpx #22
        bne row
end:    jmp end
.endproc
dark_row: .repeat 22, i
        .byte >((LAST_S - 40 + 8 * i + 8) * 64)
        .endrepeat
dark_lo: .repeat 22, i
        .byte <(SCREEN_P + 40 * i)
        .endrepeat
dark_hi: .repeat 22, i
        .byte >(SCREEN_P + 40 * i)
        .endrepeat
.endif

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
        .ifdef ARRIVE
        ldx hole_on             ; but the hole needs it, and is never as high as that
        beq :+
        ora #$10
:
        .endif
        sta $d015
        .ifdef WORDS
        lda v_d018
        ora #4
        sta v_d018b
        .endif
        inc pictures
        .ifdef HAS_FLD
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
        .endif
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
        .ifdef WORDS
        lda repaint             ; a new screen: its colours before the beam comes
        beq :+
        jsr next_colours
        dec repaint
:
        .endif
        lda music_busy          ; The zones of the sky and the scrolling can hold up the player until here. Then it comes first: if it had to wait
        beq the_rest            ; for all this work, too, its next call would begin inside this one, and notes would slide to wrong places
        inc logic_due
        jmp iq_out
the_rest:
        jsr read_button
        inc frame
        bne :+
        inc frame+1
:       jsr do_events
        jsr sky_logic
        lda fade                ; the music fades out: 60 ... 1
        beq :+
        dec fade
        lda fade
        lsr
        lsr
        ora #$10
        sta $d418
:       lda busy                ; the lists for the next picture take long; the last one may still be at it
        ora n_ready
        .ifdef WORDS
        ora half
        .endif                  ; while the text moves they are made when it has moved, that is every second picture
        bne :+
        .ifdef HAS_FLD
        .ifdef WORDS
        lda show                ; with the planet every second picture, too, and less often while it is being unpacked and when it has risen
        cmp #SHOW_P
        bne make
        .else
        lda fld_on
        beq make
        .endif
        lda rise
        beq rare
        lda #1
        bne often
rare:   lda #3
often:  and frame
        bne :+
        .endif
make:   lda stale
        beq :+
        lda #0
        sta stale
        inc busy
        jsr mark_zones
        jsr make_list
        inc n_ready
logic_end: dec busy
:       jmp iq_out
list_at: .byte 0, 20

do_music:
        SOFT
        inc music_busy
        lda music_busy
        cmp #2                  ; the last call is not over: it does this one, too, when it is
        bcs :++
:       jsr music_play
        dec music_busy
        bne :-
        lda logic_due
        beq :+
        dec logic_due
        jmp the_rest
:       jmp iq_out

do_top: lda top_ink
        sta $d020
        sta $d021
        jmp iq_hard
.ifdef ARRIVE
do_shade = iq_hard              ; (never called)
.else
do_shade:
        .ifdef WORDS
        lda v_d018b             ; above are the characters of the logo, below those of the letters
        sta D018
        jmp iq_hard
        .endif
.endif
do_fld: jmp iq_hard             ; (arming the next one does it, see iq_arm)
.ifdef ARRIVE
do_hole: txa                    ; X = row, + 4 with the second list
        and #3
        beq first_row
        ldy h_p,x
        lda h_y,x               ; while the row above is being shown its place can be changed already: the chip looks at it in the last line
        sta $d009
        sta $d00b
        sta $d00d
:       cmp LINE                ; its last line; then its dots have been fetched
        beq :+
        bcs :-
:       nop
        nop
        sty SCREEN_P + $3fc
        iny
        sty SCREEN_P + $3fd
        iny
        sty SCREEN_P + $3fe
        lda hole_low            ; only the one in the middle gets another colour
        sta $d02c
        jmp iq_hard
first_row: lda #0               ; three sprites for the light, behind them the black, twice as large; all in front of the planet
        sta $d01b
        sta $d02e
        lda h_y,x
        sta $d009
        sta $d00b
        sta $d00d
        sta $d00f
        ldy h_p,x
        sty SCREEN_P + $3fc
        iny
        sty SCREEN_P + $3fd
        iny
        sty SCREEN_P + $3fe
        lda #HOLE + HOLE_PHASES * 6
        sta SCREEN_P + $3ff
        lda #$80
        sta $d017
        sta $d01d
        lda h_x,x
        asl
        sta $d008
        ror z_t                 ; (bits 4-7)
        .repeat 3, i
        lda h_x,x
        clc
        adc #.lobyte(12 + i * 12 - (i / 2) * 30)        ; 24, 48; the black one 12 dots to the right
        asl
        sta $d00a + i * 2
        ror z_t
        .endrepeat
        lda $d010
        and #$0f
        sta z_t+1
        lda z_t
        and #$f0
        ora z_t+1
        sta $d010
        lda hole_ink            ; 0: its own colours, else it flashes up in this one
        bne flash
        lda #HOLE_LEFT
        sta $d02b
        .if HOLE_MID <> HOLE_LEFT
        lda #HOLE_MID
        .endif
        sta $d02c
        lda #HOLE_RIGHT
        bne :+                  ; always
flash:  sta $d02b
        sta $d02c
:       sta $d02d
        jmp iq_hard
.endif

do_star:                        ; X = 0-5: the next three groups of stars
        lda star_y,x
        cmp #140                ; no lower stars before they twinkle: they would be white on white, and with the
        bcc :+                  ; dragons down there too much time would be gone for the colours (no line fetches letters, sprites and is in time)
        ldy star_ink
        bne :+
        lda #100                ; (this line is over)
:
        .ifdef ARRIVE
        ldy #0                  ; (after the hole)
        sty $d017
        sty $d01d
        ldy #$f0
        sty $d01b
        .endif
        sta $d00b
        sta $d00d
        sta $d00f
        ldy star_c,x
        .repeat 3, i
        lda star_bands + i * 2,y
        asl
        sta $d00a + i * 2
        ror z_t                 ; (bits 5-7)
        .endrepeat
star_p: .repeat 3, i
        lda star_bands + 1 + i * 2,y
        sta $6bfd + i
        .endrepeat
        lda $d010
        eor z_t
        and #$1f
        eor z_t
        sta $d010
        .ifdef HAS_FLD
        lda fld_on              ; (this takes too long for one step)
        beq :+
        lda LINE                ; (but not when the planet has begun)
        cmp fld_s
        bcs :+
        jsr fld_step
:
        .endif
        lda star_ink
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
.ifdef HAS_FLD
COMMON "CODE2"
.proc fld_step
        lda D011
        bmi out
        lda LINE
        cmp #86
        bcc out                 ; the rows of text above
        cmp #248
        bcs out
        cmp fld_q               ; (first of all: a planet that begins shortly below the text gets no other step)
        bcs here
        cmp #91
        bcc text
        sbc #1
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
.segment "CODE2"
.endif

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
        .ifdef ARRIVE
        lda #0
        .else
        lda #1
        .endif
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
        .ifdef ARRIVE
        cmp #0
        beq :+                  ; below the picture: there is only the dark
        cpy #<262               ; (behind it the frame's own interrupt would keep it waiting)
        bcs away
:       lda b_t+1
        .endif
        cmp #0
        bne :+
        cpy #15                 ; still above the picture
        bcs :+
away:   jmp next
:       lda b_t+1
        bne :+
        cpy #230                ; not where the border has to be kept open: jump over it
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
.ifdef ARRIVE
        jsr place_hole
.endif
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
        .ifdef ARRIVE
        lda hole_y              ; no stars where the hole is
        beq seen
        lda b_t+3
        beq :+
        lda star_y,x            ; (line 256 and more; with 8 bits only what is beyond them by less than 20 is seen here)
        cmp #236
        bcc seen
:       lda star_y,x
        sec
        sbc hole_y
        clc
        adc #30
        cmp #30 + 86
        bcs seen
        lda #$ff
        bne :+
seen:
        .endif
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
        ldy #E_HOLE - 1
move:   lda movable,y
        bne :+
        jmp stay
:
        cpy #E_STAR
        bcs :+
        lda e_t_first,y
        sta e_t,y
:
        .ifdef HAS_FLD
        lda fld_on              ; nor in the lines before the planet begins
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
:
        .endif
        lda e_t,y               ; nor shortly before the border has to be kept open
        cmp #138
        bcc :+
        cmp #144
        bcs :+
        lda #137
        sta e_t,y
:        ldx #ZONES - 1
zone:   lda e_t+E_ZONE,x
        cmp #$ff
        beq other
        sec
        sbc e_t,y               ; zone - entry: 4 or more is before it (the music: 7), -11 or less behind it
        cmp #6
        bcs :+                  ; 0 to 5
        cpy #E_SHADE            ; (behind it there would be letters already)
        beq front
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
        cpy #E_OPEN             ; the music goes there before a star does: both in one place would make the zone late, and it would leave out lines
        bcs to
        sbc #2                  ; (carry clear: three)
to:     sta e_t,y
other:  dex
        bpl zone
stay:   dey
        beq :+
        jmp move
:
        .ifdef ARRIVE
        ldx #1                  ; the hole: 4 or 5 lines before each of its two rows, the first one 4 more
hole_rows: lda #$ff
        ldy hole_y
        beq :+
        lda hole_y
        clc
        adc rows_of,x
        lsr
        clc
        adc #(312 - SKY_LINE - 4) / 2
:       sta e_t+E_HOLE,x
        txa
        ldy set
        beq :+
        ora #4
:       sta e_arg+E_HOLE,x
        dex
        bpl hole_rows
        .endif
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
.ifdef ARRIVE
rows_of: .byte 256 - 4, 21
; Where the hole will be when the next list is on, from its path: one place for every two pictures, y (0 = away) and x / 2.
.proc place_hole
        lda #0
        sta hole_y
        lda hole_on
        bne :+
        rts
:       lda hole_t+1
        lsr
        lda hole_t
        ror
        tay
        lda hole_path_y,y
        bne :+
        sta hole_on             ; it has gone
        rts
:       sta hole_y
        ldx set
        beq :+
        ldx #4
:       sta h_y,x
        clc
        adc #21
        sta h_y+1,x
        lda hole_path_x,y
        sta h_x,x
        lda hole_t              ; its pictures, eight frames each
        lsr
        lsr
        lsr
:       cmp #HOLE_PHASES
        bcc :+
        sbc #HOLE_PHASES
        bcs :-
:       asl                     ; six sprites each
        sta h_p,x
        asl
        adc h_p,x
        adc #HOLE
        sta h_p,x
        adc #3
        sta h_p+1,x
        rts
.endproc
e_t_first:   .byte 0, 26, 108, 141, 13, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff
.elseif .defined(WORDS)
.ifndef MUSIC_AT
MUSIC_AT = 24                   ; (as far as possible from the zones and the scrolling below, which hold the player up: test/ends.py)
.endif
.ifndef MUSIC_2
MUSIC_2 = 107
.endif
e_t_first:   .byte 0, MUSIC_AT, MUSIC_2, 141, 13, 91, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff     ; (91: between the logo and the letters, gap_row = 11; one row further down a zone on its way could push it into the letters)
.else
e_t_first:   .byte 0, 30, 108, 141, 13, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff, $ff
.endif
COMMON "CODE2"
e_do_first:  .byte IQ_SKY, IQ_MUSIC, IQ_MUSIC, IQ_OPEN, IQ_TOP, IQ_SHADE, IQ_FLD, IQ_ZONE, IQ_ZONE, IQ_ZONE, IQ_ZONE, IQ_STAR, IQ_STAR, IQ_STAR, IQ_STAR, IQ_STAR, IQ_STAR, IQ_HOLE, IQ_HOLE, IQ_HOLE
e_arg_first: .byte 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 0, 1, 2, 3, 4, 5, 0, 1, 2
e_long:      .byte 9, 2, 2, 1, 2, 2, 2, 11, 11, 11, 11, 3, 3, 3, 3, 3, 3, 5, 5, 5     ; pairs of lines
.segment "CODE2"
OUT = -40 * 64
.ifdef ARRIVE
NIGHT = 400 * 64                ; far below
zone_from:   .word 300 * 64, .loword(OUT), .loword(OUT), .loword(OUT)
zone_to:     .word 28 * 64, .loword(OUT), .loword(OUT), .loword(OUT)
.else
zone_from:   .word .loword(-110 * 64), .loword(-70 * 64), .loword(-30 * 64), 10 * 64
zone_to:     .word 28 * 64, 186 * 64, 218 * 64, SEA * 64
.endif

; --- what moves under the sky -----------------------------------------------------------
.segment "CODE4"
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
        ora l_t
        beq :+                  ; it is there
        sta stale
        lda l_t
        clc
        adc zone_pos,x
        sta zone_pos,x
        lda l_t+1
        adc zone_pos+1,x
        sta zone_pos+1,x
:       dex
        dex
        bpl zone
        ; --- the stars rise slowly, and slower and slower with the planet, until both stand
        lda star_wait
        clc
        adc star_go
        sta star_wait
        cmp #STAR_LINE
        bcc twinkling
        sbc #STAR_LINE
        sta star_wait
        lda #1
        sta stale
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
:
        .ifndef ARRIVE
        ; --- the credits
        .ifdef WORDS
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
        bcc one_up
        lda ready
        bne :+
        inc late                ; not ready: wait a picture
        lda #0
        sta half
        beq still
:       lda show
        eor #SHOW_A ^ SHOW_B
        sta show
        .ifdef WORDS
        dec gap_row
        bmi letters_only
        sta v_d018
        lda gap_row             ; line 55 + 8 * row, in pairs since SKY_LINE
        asl
        asl
        adc #(55 + 312 - SKY_LINE) / 2
        bne :+
letters_only: ora #4            ; nothing is left of the logo: the colours 8-15 are for the letters now
        sta v_d018
        lda #8
        sta v_d016
        lda #0
        sta gap_row
        lda #$ff
:       sta e_t_first+E_SHADE
        inc stale
        .else
        sta v_d018
        .endif
        lda #1
        sta repaint
        lda #0
        sta ready
one_up:
        .ifdef WORDS
        inc risen
        .endif
line:   sta scroll
        lda #$1f
        sec
        sbc scroll
        sta v_d011
        .endif
        .endif
still:  ; --- the planet
        .ifdef HAS_FLD
        lda rise
        beq :+
        sta stale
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
        sta star_go
        .ifdef ARRIVE
        inc landed
        .endif
:
        .ifdef ARRIVE
        lda landed              ; from now on the chip fetches it by itself: a picture from the first line to the last
        beq :++
        cmp #2
        bcc :++                 ; (the main program is not ready for it)
        bne :+
        inc landed
        lda #$3b
        sta v_d011
        bne :++
:       lda #0
        sta fld_on
        lda #$ff
        sta e_t+E_FLD
        sta e_t_first+E_FLD
        sta stale
:       lda hole_on
        beq :+
        sta stale
        inc hole_t
        bne :+
        inc hole_t+1
:
        .endif
        .endif
        lda fly_on
        beq :+
        jsr do_flight
        jsr show_dragons
:
        .ifndef ARRIVE
        .ifdef WORDS
        lda glints
        beq :+
        jsr glint
:
        .endif
        lda words
        beq :+
        lda frame
        lsr
        bcc :+
        jmp shine
:
        .endif
        rts
.endproc

.ifndef ARRIVE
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
        sta $d800 + LAST_AT + 2,x
        sta $d800 + LAST_AT + 42,x
        sta $d800 + LAST_AT + 82,x
        pla
other:  dey
        bpl next
out:    rts
.endproc

.ifdef WORDS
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
.endif
.endif

ev_reveal:
        ldx #ZONES * 2 - 1
:       lda zone_to,x
        sta zone_goal,x
        dex
        bpl :-
        lda #<FLIGHT
        ldy #>FLIGHT
        jsr take_flight
        inc fly_on
        rts
.ifdef ARRIVE
ev_logo: lda #1                 ; the hole comes
        sta hole_on
        rts
.elseif .defined(FAREWELL)
ev_logo:                        ; the white letters cool down
        tax
        lda logo_1,x
        sta $d022
        lda logo_2,x
        sta $d023
        lda logo_c,x
        sta logo_ink
        cpx #3                  ; (they twinkle)
        bne :+
        inc star_ink
:       jmp paint_rows
logo_1: .byte 1, 13, 13, 13, 13
logo_2: .byte 1, 3, 14, 14, 6             ; (its shadow: at last the sky's colour. In black it looked cut out)
logo_c: .byte 15, 15, 13, 13, 13
.else
ev_logo: tax                    ; 0: the stars begin to twinkle, 1, 2: the question marks come and go
        bne :+
        inc star_ink
        rts
:       lda ask_ink-1,x
        ldx #79
:       sta $d800 + 5 * 40,x
        dex
        bpl :-
        rts
ask_ink: .byte 1, BASE
.endif
.ifdef ARRIVE
ev_sea: sta hole_ink
        tax
        bne :+
        lda #HOLE_LOW
:       sta hole_low
        rts
ev_dusk: lda #<NIGHT            ; the dark comes back
        sta zone_goal
        lda #>NIGHT
        sta zone_goal+1
        inc night
        rts
ev_scroll: rts
.else
ev_sea: tax                     ; A = 0-5: other colours at the horizon
        inc stale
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
.ifdef FAREWELL
glows:  .byte 0, 1, 1, 1, 3, 3
.else
glows:  .res 6, 0
.endif
.ifdef WORDS
ev_scroll: sta scrolling
        lda #0
        sta half
        rts
.endif
ev_dusk:                        ; the sky darkens, later (in the farewell) it gets light again
        cmp #1
        bcc dusk0
        beq dusk1
        .ifdef WORDS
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
        .endif
dusk2:  ldx #2
        lda #218
        jmp zone_goes
dusk0:  rts
dusk1:  ldx #4
        jsr zone_away
        lda #4
        jmp ev_sea
        .ifdef WORDS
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
        .endif
zone_goes:                      ; A * 64
        sta zone_goal+1,x
        lda #0
        lsr zone_goal+1,x
        ror
        lsr zone_goal+1,x
        ror
        sta zone_goal,x
        rts
.ifdef WORDS
zone_at_sea:
        inc stale
        lda #<(218 * 64)
        sta zone_pos,x
        lda #>(218 * 64)
        sta zone_pos+1,x
        rts
.endif
zone_away:
        inc stale
        lda #<OUT
        sta zone_pos,x
        sta zone_goal,x
        lda #>OUT
        sta zone_pos+1,x
        sta zone_goal+1,x
        rts
.endif
.ifdef HAS_FLD
ev_rise: sta rise
        clc
        adc #STAR_MORE
        sta star_go
        rts
.endif
ev_fade:
        .ifndef ARRIVE          ; (there: from the volume that the tune has)
        lda #60
        .endif
        sta fade
        rts
ev_home:                        ; A = colour of the line "home"
        .ifdef WORDS
        ldx #39
:       sta $d800 + 160,x
        dex
        bpl :-
        .endif
        rts
.ifdef ARRIVE
ev_words: sta $d418             ; the tune is softer now
ev_glint: rts
.else
ev_words: lda #64               ; (0 = not yet)
        sta words
        rts
.ifndef WORDS
ev_rise: sta star_go            ; (no planet here, but the dragons stop and look around)
        rts
ev_scroll:
ev_glint: rts
.else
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
.endif
.endif

.segment "CODE"
.ifdef ARRIVE
sky_events: .incbin "gen/arrive-events.bin"
hole_path_y: .incbin "gen/hole-y.bin"
hole_path_x: .incbin "gen/hole-x.bin"
.elseif .defined(FAREWELL)
sky_events: .incbin "gen/sky-events.bin"
.else
sky_events: .incbin "gen/look-events.bin"
.endif
.ifdef FAREWELL                 ; (what both films in the file END3 have, at the same places: ../common/join.py)
.segment "PARTS"
        .byte $ff
        .assert * = PARTS, lderror, "the logo's characters"
.ifdef WORDS
        .incbin "gen/logo-chars.bin"
.else
        .res LOGO_CHARS * 8
.endif
        .incbin "gen/sky-colours.bin"
        .byte $ff
.segment "STORE"
pack_3: .incbin "gen/sky-3.pak"
        .byte $ff
.endif
.segment "STORE2"
.ifdef ARRIVE
zones:     .byte 0, 0, 0, 6, 0, 0, 6, 0, 6, 0, 6, 6, 0, 6, 6, 6       ; from the dark to the sky
        .res 48, 6
.elseif .defined(FAREWELL)
logo_rows: .incbin "gen/logo-rows.bin"
zones:     .incbin "gen/zones.bin"
.else
zones:     .incbin "gen/look-zones.bin"
.endif
COMMON "STORE2"
star_bands: .incbin "gen/star-bands.bin"
movable:     .byte 0, 1, 1, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1
twinkle: .byte 1, 15, 1, 14, 1, 1, 15, 15, 12, 15, 1, 14, 14, 3, 14, 1, 1, 12, 14, 15, 15, 1, 1, 14, 12, 14, 15, 1, 3, 1, 15, 14
         .byte 14, 1, 15, 1, 12, 14, 1, 1, 15, 14, 14, 1, 3, 14, 15, 1
         .res 11, 1              ; (all white)
.segment "STORE3"
        .byte $ff               ; (see the end of a1.s)
.segment "DATA"
        .byte $ff               ; (the packed data can begin with zeros, and there is a gap in front of it)
.ifdef ARRIVE
FLIGHT: .incbin "gen/arrive-flight.bin"
        .byte $ff
.segment "NEWSPRITES"
        .byte $ff
        .incbin "gen/sky-sprites.bin"
.ifdef ALONE                    ; (in END3 the farewell's flight lies here)
        .byte $ff
.endif
.segment "DATA"
.elseif .defined(FAREWELL)
.segment "NEWSPRITES"           ; in their places from the beginning (the $ff: see the end of a1.s). The sprites and the colours are in both programs
        .byte $ff
        .assert * = $4000 + NEW_SPRITES * 64, lderror, "the new sprites"
        .incbin "gen/sky-sprites.bin"
FLIGHT: .incbin "gen/sky-flight.bin"
        .byte $ff
.else
look_sprites: .incbin "gen/look-sprites.bin"
FLIGHT: .incbin "gen/look-flight.bin"
.endif
.ifndef ARRIVE
gleam:  .byte 7, 7, 1, 1, 1, 1, 3, 3
.endif


.ifdef FAREWELL
; --- unpacking what tools/pack.js has packed (endings/common/strong.js) -------------------------------------
LONG_BITS  = 3
SHORT_BITS = 3
.include "decrunch.inc"
COMMON "CODE2"
.proc unpack                    ; A/Y = from: 48 bytes of offset classes, the packed bytes. lz_dst = to
src = lz_src
dst = lz_dst
from = lz_from
offset_width = tab              ; (the tunnel's colours are not needed any more)
offset_lo = tab + 16
offset_hi = tab + 32
        sta lz_src
        sty lz_src+1
        ldy #47
:       lda (lz_src),y
        sta tab,y
        dey
        bpl :-
        lda lz_src
        clc
        adc #48
        sta lz_src
        bcc :+
        inc lz_src+1
:       lda #$80
        sta bitbuf
        ldy #0
        decrunch_main
finish: rts
        decrunch_subs
copy_literals = copy
getbyte: lda (src),y
        inc src
        bne :+
        inc src+1
:       rts
.endproc
.endif
