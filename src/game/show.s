; ---------------------------------------------------------------------------
; The table of the five best as a show: letters twice as large, dragons that write them with their fire, one for each line and
; the next one coming when the one before is half way (two at a time, with the same code), rocks that bounce
; off the lines, and the last name that was entered goes for a walk. It first was a program of its own (endings/best).
; Nothing of it is in the game's file. It comes from the disk while the menu or the table of a round is on the screen (disk.s),
; or from the cartridge's ROM (cart.s), in two pieces:
;   SHOW_REST  the heading, the lines, the dragons that write them, into the character sets 1 to 3 ($4F00-$5FFF), which only a
;      round and the opening picture use. It comes first, and the show begins as soon as it is there. show_table runs there and
;      moves what goes on to the copy of the still picture, behind the I/O chips and into the first set.
;   SHOW_CODE  rocks, blows, letters that nod and that fly, to where the opening picture and the black hole take turns ($E000).
;      It runs there, and it may come while the show goes on (late_ in show_irq): "rest" says that it is there.
; Its variables are those of a round: rocks, beams, the dragons. "over" makes everything usable again for the menu; when a name
; has flown, its letters lie where the first piece has been. "pieces" brings back what has only moved; the rest (SHOW1) comes from the
; disk again, that is the first AGAIN_BLOCKS blocks of the file.
;
; show_table: A = 0: nobody has asked for it. The table is there at once; it ends after 15 seconds, or when somebody
;                   touches something
;             A = 1: with the dragons, until a button, space, return, F7 or RUN/STOP
;             A = 2: the same after a game; it ends by itself, too
; It comes back when it is over. last_entry: the line whose name flies, as an offset in "table"; $ff = none: then all of them fly, one after the other.
;
; How it works
;   Letters    four characters each, made at the start from the game's own letters. A line trembles by the fine scroll,
;              a letter that nods has characters of its own meanwhile (NODS of them at a time).
;   Sprites    NO objects in any order; sorted by height and dealt out to the eight real sprites, a real one is used again
;              as soon as its old picture has ended. "crowd" keeps rocks away from places where a ninth would be needed.
;   Letters that fly  are sprites, 12 angles each, turned by hs_idle while other things happen.
;   Sparks     single characters with a dot in them, only where the screen is empty.
; ---------------------------------------------------------------------------
.include "show.inc"
SHOW_CODE = $e000               ; the two pieces, see cfg/game.cfg
SHOW_REST = $4f00
LAST_ROOM = SHOW_CODE + $1300 - 330 ; behind the first piece
.import __SHOWA_SIZE__
.ifdef CART
.assert SHOW_CODE + ((__SHOWA_SIZE__ + 63) & $ffc0) <= LAST_ROOM, lderror, "no room for the variables" ; (it comes in steps of 64 bytes)
.else
.assert SHOW_CODE + __SHOWA_SIZE__ <= LAST_ROOM, lderror, "no room for the variables"
.endif
AGAIN_BLOCKS = 6                ; of the first piece's file: so many hold all of SHOW1

LATE_LINE = 280                 ; DISK_LINE; a cartridge has none
.ifndef CART
.assert LATE_LINE = DISK_LINE, error, "one line, please"
.endif
CART_SLICES = 3                 ; of 64 bytes for each picture: from LATE_LINE to line 18 or so, before the first sprite

LINES_   = 6                    ; heading and five entries
PER_LINE = 13                   ; letters: place, six of the name, six digits
HEAD_LETTERS = 17               ; the longest heading; its letters come behind those of the entries
NAME     = NAME_LENGTH
ANGLES   = 12

NR       = 10                   ; objects: rocks,
O_LETTER = NR                   ; the letters of the name,
O_DRAGON = O_LETTER + NAME      ; tail, head, two pieces of fire, for two dragons,
O_PUFF   = O_DRAGON + 8         ; clouds of smoke
PUFFS    = 2
NO       = O_PUFF + PUFFS
HALF     = 32                   ; size of one half of the buffers; must be more than NO

NSP      = 10                   ; sparks
NODS     = 7                    ; letters that nod at the same time

; characters: blank, the game's stars, then ours
OUR_SET  = CHARSET + $800
CH_SPARK = CH_STAR_END
CH_NOD   = CH_SPARK + NSP       ; four high, two wide, column by column
CH_BLAZE = CH_NOD + NODS * 8    ; two pictures of flames
CH_BIG   = CH_BLAZE + 2         ; the large letters: upper left, lower left, upper right, lower right
BIG_MAX  = (256 - CH_BIG) / 4
SPARK_DATA = OUR_SET + CH_SPARK * 8
NOD_DATA = OUR_SET + CH_NOD * 8

SPR_LETTER = ($5000 - CHARSET) / 64 ; the letters as sprites: five of them here,
SPR_SIXTH  = ($4400 - CHARSET) / 64 ; and one there
SPR_DRAGON = SPR_LIVE           ; tails, heads, turning round: 16 pictures as in DRAGONS
S_TAIL_R = 0                    ; dragon_pics puts them there: as they were, both sides
S_HEAD_R = 3
SPR_FIRE   = SPR_DRAGON + 16    ; and six of the fire, see tools/show.js
.assert SPR_FIRE = SPR_HUD + 8, error, "SPR_LIVE and SPR_HUD must follow each other"
TO_COLOURS = (>SCREEN) ^ (>COLOURS)

SCROLL   = 4                    ; where a line stands that does not tremble
TOP_ROW  = 1                    ; of the heading
FIRST_ROW = 5                   ; of the entries, four rows each

; Places of things that fly: x in 2-pixel units with a fraction, as in the game; 12 = left edge of the picture.
; y of a rock: line of the picture + 40, so that ((y - 40) and 31) is its place between two lines of the table.
X_LEFT   = 8                    ; just outside
X_FAR    = 178
Y_END    = 245

; bits of d_flag; bit 0 is the ninth bit of x
FLAG_MULTI = 2                  ; three colours

; --- variables: whatever only a round needs ---
.macro room name, size          ; the next bytes of the place chosen by "from_here"
name    := place_ + used_
used_   .set used_ + size
.endmacro
.macro from_here label, bytes
        .undefine place_
        .define place_ label
        .assert used_ <= limit_, error, "the variables of the show do not fit"
used_   .set 0
limit_  .set bytes
.endmacro
.define place_ 0
used_   .set 0
limit_  .set 0

        from_here ship_xl, players - ship_xl    ; zero page: the dragons
        room m_at, 1            ; interrupt: next entry of the buffer
        room m_line, 1          ;            and its raster line
        room s_at, 1            ; interrupt: next fixed event
        room s_line, 1
        room irq_line, 1
        room ln, 1              ; line of the table
        room lt, 1              ; letter in it
        room pc, 2              ; colours
        room ct, 1              ; colour of the upper and
        room cb, 1              ; lower half
        room save, 1
        room save2, 1
        room cx, 1              ; a rock's middle
        room dx, 1              ; its distance from a line in pixels
        room dy, 1
        room sx, 1              ; on which side: 1, 0, $ff
        room sy, 1
        room rad, 1
        room rel, 1
        room bx0, 1
        room bx1, 1
        room force, 1
        room mf, 1              ; smul
        room mq, 1
        room ms, 1
        room bit_, 1            ; hs_build
        room run_msb, 1
        room run_mc, 1
        room gl, 2              ; the letter that is being turned
        room gr, 2
        room jd, 2
        room wu, 2
        room wv, 2
        room jb, 3
        room jm, 1
        room jn, 1
        room own, 1             ; the line whose name flies, $ff = not yet
        room job_line, 1        ; the one whose letters are being turned
        room job_phase, 1       ; 0 = nothing to do, 1 = all pictures, 2 = the first three angles, to where the dragons were, 3 = the others
        room home_y, 1          ; and its height as a sprite
        room mode, 1            ; as show_table was called
        room act, 1             ; 0 = the heading, 1 = the lines, 2 = the show goes on
        room act_t, 1
        room nm_state, 1        ; the name: 0 = at home, 1 = about to leave, 2 = away
; two halves: one for the interrupts, one being written
m_x      = b_x
m_y      = b_y
m_ptr    = b_ptr
m_col    = b_col
m_msb    = b_msb
        from_here r_kind, 20 * ROCKS
        .assert r_link + ROCKS - r_kind = 20 * ROCKS, error, "the rocks' variables have changed"
        room m_mc, 2 * HALF
        room m_next, 2 * HALF   ; raster line on which this entry has to be written, $ff = no more
; objects: a picture at a place
        room d_x, NO
        room d_y, NO            ; $ff = not there
        room d_ptr, NO
        room d_col, NO
        room d_flag, NO
        room order, NO
        room objects, 1         ; so many of them are in use
        room slot_flag, 8       ; d_flag of what the eight real sprites show
; rocks
        room ro_on, NR          ; 0 = none, 1 = flies, more = breaks
        room ro_xl, NR
        room ro_xh, NR
        room ro_yl, NR
        room ro_yh, NR
        room ro_vxl, NR
        room ro_vxh, NR
        room ro_vyl, NR
        room ro_vyh, NR
        room ro_kind, NR
        room ro_frame, NR
        room ro_tick, NR
        room ro_step, NR
        room ro_spin, NR
        room ro_wait, NR        ; frames until it may knock again
; sparks: places in 1/32 pixels, so the high byte is the column or row
        room sp_t, NSP
        room sp_xl, NSP
        room sp_xh, NSP
        room sp_yl, NSP
        room sp_yh, NSP
        room sp_vx, NSP
        room sp_vy, NSP
        room sp_g, NSP          ; pulls down, or up
        room sp_ramp, NSP
        room sp_at, NSP         ; its byte in SPARK_DATA
        room sp_cl, NSP
        room sp_ch, NSP
        room sp_row, NSP
; lines
        room name_end, LINES_   ; right end of the name (the heading: of all)
        room letters_in, LINES_
        room fl_r, LINES_       ; the light that runs along a line: how far it is, 0 = none
        room fl_c, LINES_       ; and where it has begun
        from_here LAST_ROOM, 330
        room map, LINES_ * 40   ; upper character of every cell, 0 = blank
        room letter_ch, 5 * PER_LINE + HEAD_LETTERS
        room knock, 1           ; wanted: line + 1
        room roar, 1            ; 1 = fire
        room burst_, 1          ; rocks that break: for music_boom
        room head_col, 1        ; where the heading begins
        room head_left, 1       ; the same as a place for rocks
        room time_left, 2       ; frames until it ends, 0 = it does not end by itself
        from_here bm_path, 160          ; beams
; letters that nod
        room job_end, 1         ; so many letters of the name have to be turned
        room l_down, 1          ; so many letters are characters again: their pictures can be made anew
        room rest, 1            ; 1 = the second piece is there
        room screen_, 1         ; $d011 in the picture
        room own_ink, 1         ; the name that flies: its colour
        room own_glow, 1        ; and that of its glimmer
        room nd_line, NODS      ; $ff = free
        room nd_lt, NODS
        room nd_wait, NODS
        room nd_t, NODS         ; place in nod_lines
        room nd_sign, NODS
        room nd_shown, NODS     ; 1 = its characters are on the screen
        room nd_off, NODS
        room nd_from_lo, NODS
        room nd_from_hi, NODS
        room nd_cl, NODS        ; the upper left one of its cells
        room nd_ch, NODS
        from_here hud_shown, 48 + TALLY_SIZE    ; score lines, table of the round
        .assert tally = hud_shown + 48, error, "hud_shown and tally must follow each other"
; the own name
        room l_way, NAME        ; 0 at home, 1 about to leave, 2 on the way out, 3 out there, 4 on the way home
        room l_t, NAME
        room l_away, NAME       ; 0 = characters, 1 = sprite, 2 = there is no letter
        room l_shown, NAME      ; as the screen has it
        room l_flash, NAME
        room line_ready, LINES_ ; rocks bounce off it
QUEUE = 4
WARM  = 3                       ; so many lines can be hot at the same time
DR_SIZE = 9
        room q_n, 1             ; blows that wait
        room q_ln, QUEUE + 1
        room q_lt, QUEUE + 1
        room q_sy, QUEUE + 1
        room q_force, QUEUE + 1
        room warm_line, WARM
        room warm_left, WARM       ; columns that are still hot
        room warm_done, WARM       ; 1 = all of its columns have been lit
        room warm_turn, 1
; turning letters
        room job_letter, 1
        room job_angle, 1
        room job_row, 1
        room job_ready, 1       ; 1 = all of them are done
        room job_u, 2
        room job_v, 2
        room ucos, 2
        room usin, 2
        room dropped, 1         ; sprites for which there was no room (for the tests)
        from_here so_x, 32              ; the dragons' sprites
        .assert live_shown - so_x = 32, error, "so_x to la_col: 32 bytes"
; the dragon
; (what belongs to one of the two that can be there at a time; dr_other, further down: the same of the other one)
        room dr_state, 1        ; 0 = not there, 1 = flies, 2 = has passed the middle
        room dr_xl, 1
        room dr_xh, 1           ; 32 more than other places
        room dr_y, 1
        room dr_t, 1
        room dr_fire, 1         ; frames since it has opened its mouth, 0 = shut
        room burn_line, 1       ; the line that it lights, LINES_ = all done
        room burn_col, 1
        room burn_to, 1
        room pf_t, PUFFS
        room pf_x, PUFFS
        room pf_y, PUFFS
        room pf_next, 1
        room sp_next, 1
        room next_rock, 1
        room rock_count, 1
        room gold_at, 1
        room wave_now, 1
        room far, 1             ; 5 = a rock takes 128 frames to its goal, 4 = 64
        room l_home, 1          ; a letter that has just sat down
        room nm_rest, 1         ; until the name may leave again, in steps of 4 frames
        room nm_wait, 1         ; ... and until somebody sees to it
        room kn_t, 1            ; sound
        room kn_note, 1
        room roar_at, 1
        .assert used_ <= limit_, error, "the variables of the show do not fit"
.segment "SHOWA"
        show_tables
.segment "SHOWB"
line_row:     .byte TOP_ROW
              .repeat LINES_ - 1, i
              .byte FIRST_ROW + 4 * i
              .endrepeat
.segment "SHOWD3"
times_40:     .repeat LINES_, i
              .byte i * 40
              .endrepeat
times_13:     .byte 5 * PER_LINE
              .repeat LINES_ - 1, i
              .byte i * PER_LINE
              .endrepeat
cols:         .byte 4, 7, 9, 11, 13, 15, 17, 23, 25, 27, 29, 31, 33
bits:         .byte 1, 2, 4, 8, 16, 32, 64, 128
; colours, upper and lower half: heading, then the five places: gold, silver, bronze, light green, dark green
place_top:    .byte 7, 7, 1, 10, 13, 5
place_low:    .byte 8, 8, 15, 8, 5, 5
; Fixed events of a picture: raster line, what. $80 = music, $c0 = the next picture, else twice the line of the table:
; its own fine scroll from here on; + 1 = back to normal behind it.
; (the text of line i begins at raster line 91 + 32 * i, the heading at 59)
; $a0 = the disk or the cartridge, at LATE_LINE, which is beyond 255: the first event after the next picture has been shown
sp_line:      .byte <LATE_LINE, PLAY_LINE_A, 51, 77, 83, 109, 115, 141, 147, 173, 179, PLAY_LINE_B, 205, 211, 237, 251
sp_what:      .byte $a0, $80, 0, 1, 2, 3, 4, 5, 6, 7, 8, $80, 9, 10, 11, $c0
.assert * - sp_what = sp_what - sp_line, error, "one event for each line_l, please"
EVENTS_ = * - sp_what
.assert PLAY_LINE_B > 181 && PLAY_LINE_B < 205, error, "the events must be in order"

; how letters cool down: first flames, then colours; the last one is the line's own
heat_colours:
              .byte 0, 7, 1, 1, 1, 7, 7, 10, 8, 8, 2, 9
HEAT_END = * - heat_colours
BLAZES   = 2                    ; so many steps are flames
blaze_top:    .byte CH_BLAZE
blaze_low:    .byte CH_BLAZE + 1, CH_BLAZE ; (its first one is the second one of blaze_top)

.segment "SHOWD2"
; sparks: colours from the end to the beginning, 4 frames each
ramps:        .byte 9, 9, 2, 8, 8, 7, 7, 1      ; from a rock
              .byte 11, 11, 11, 12, 12, 11, 12, 15 ; smoke
              .byte 9, 2, 8, 8, 10, 7, 7, 1     ; embers
              .byte 6, 14, 14, 3, 3, 13, 1, 1   ; a letter comes home
R_ROCK = 0
R_SMOKE = 8
R_EMBER = 16
R_HOME = 24
.segment "SHOWD3"
dots:         .byte $c0, $60, $30, $18, $0c, $06, $03, $03

.segment "SHOWA"
; rocks: small, medium, the other medium
.ifdef CART
.segment "SHOWB"
.endif
k_sprite:     .byte SPR_SMALL, SPR_MEDIUM1, SPR_MEDIUM2, SPR_SMALL
k_frames:     .byte SMALL_FRAMES, MEDIUM1_FRAMES, MEDIUM2_FRAMES, SMALL_FRAMES
k_radius:     .byte 5, 8, 8, 5
k_middle:     .byte 5, 1, 1, 5          ; 10 - line of the picture's middle
rock_ink:     .byte 12, 15, 8, 12, 10, 15, 12, 9
.segment "SHOWA"

; ---------------------------------------------------------------------------
; Interrupts
; ---------------------------------------------------------------------------
.segment "SHOWB"
show_irq:
        pha
        txa
        pha
        tya
        pha
        lda $01                         ; the main program may be looking behind the I/O chips
        pha
        lda #$35
        sta $01
        lda #1
        sta $d019
        bne irq_next                    ; always; is it really time? (one that came during another one has been served by it)
irq_more:
        lda m_line
        cmp s_line
        bcs fixed
irq_sprite:                             ; one sprite gets its next picture
        ldx m_at
        txa
        and #7
        asl
        tay
        lda m_y,x
        sta $d001,y
        lda m_x,x
        sta $d000,y
        lda m_msb,x
        sta $d010
        lda m_mc,x
        sta $d01c
        tya
        lsr
        tay
        lda m_ptr,x
        sta SPR_PTR,y
        lda m_col,x
        sta SPR_COL,y
        inx
        stx m_at
        lda m_next,x
        sta m_line
irq_next:
        jsr earlier
        sta irq_line
        sec
        sbc $d012
        bcc irq_more                    ; that line has gone already
        beq irq_more
        cmp #3
        lda irq_line
        bcs irq_set
:       lda $d012                       ; it is too near for an interrupt
        cmp irq_line
        bcc :-
        bcs irq_more                    ; always
irq_set:
        sta $d012
        pla
        sta $01
        pla
        tay
        pla
        tax
        pla
        rti

fixed:  ldx s_at
        lda sp_what,x
        bpl shake
        asl
        bmi new_picture
        bne late_
        jsr next_fixed                  ; the music; sprites may interrupt it
        jsr earlier
        sta $d012
        cli
        jsr hs_sound
        sei
        jmp irq_next                    ; (if it took longer than expected)
earlier:                                ; what comes first, a sprite or a fixed event?
        lda m_line
        cmp s_line
        bcc :+
        lda s_line
:       rts

shake:  lsr
        tay
        lda #SCROLL + 8
        bcs :+
        lda sh_now,y
:       sta $d016
        jsr next_fixed
        bne irq_next                    ; always

next_fixed:                             ; lines that stand still need nothing
        ldx s_at
:       inx
        lda sp_what,x
        bmi :+
        lsr
        tay
        lda sh_now,y
        cmp #SCROLL + 8
        beq :-
:       stx s_at
        lda sp_line,x
        sta s_line
        rts

late_:  lda screen_                     ; the other lines are below 256
        sta $d011
.ifdef CART
        lda rest
        bne have_it
        ldx #CART_SLICES
:       jsr cart_slice
        beq :+
        dex
        bne :-
        beq have_it                     ; always
:       inc rest                        ; that was the last one
have_it:
.else
        jsr disk_frame
.endif
        lda #$ff
        sta $d015
        jsr next_fixed
        jsr earlier
        jmp irq_set                     ; (still in front of the first line, whatever $d012 says)

new_picture:
        lda ready
        bne :+
        inc lost
        bne same_l                      ; (always, nearly)
:       lda #0
        sta ready
        lda front
        eor #HALF
        sta front
        ldx #LINES_ - 1
:       lda sh_next,x
        sta sh_now,x
        dex
        bpl :-
same_l: ldx front                       ; the first eight sprites
        ldy #0
:       lda m_y,x
        sta $d001,y
        lda m_x,x
        sta $d000,y
        inx
        iny
        iny
        cpy #16
        bcc :-
        lda m_msb-1,x
        sta $d010
        lda m_mc-1,x
        sta $d01c
        lda m_next,x
        sta m_line
        stx m_at
        ldy #7
:       dex
        lda m_ptr,x
        sta SPR_PTR,y
        lda m_col,x
        sta SPR_COL,y
        dey
        bpl :-
        lda #SCROLL + 8
        sta $d016
        ldx #0
        stx s_at
        stx $d015                       ; no sprites from LATE_LINE on: they match these lines, too. (Those that have begun go on)
        lda screen_
        ora #$80
        sta $d011
        lda sp_line
        sta s_line
        inc frame
        jsr earlier
        jmp irq_set

; ---------------------------------------------------------------------------
; Sound: the game's player, then two effects of our own on the arpeggio's voice. The envelope follows the player's rule
; (attack, decay and release alike), the loudness is moved by the sustain level. (100 calls a second)
; ---------------------------------------------------------------------------
KNOCK_CALLS = 13
.proc hs_sound
        lda burst_
        beq :+
        jsr music_boom
        lda #0
        sta burst_
:       jsr music_play
        ldx knock
        beq :+
        dex
        stx kn_note
        lda #KNOCK_CALLS
        sta kn_t
        lda #0
        sta knock
:       ldx kn_t
        beq fire
        dec kn_t
        cpx #KNOCK_CALLS
        bne :+
        lda #$10                        ; strike again
        sta $d40b
        lda #$11
        sta $d40c
        lda #$f1
        sta $d40d
        lda #$38                        ; a dry crack first, then the note
        sta $d408
        lda #$81
        sta $d40b
        rts
:       lda knock_loud - 1,x
        sta $d40d
        ldy kn_note
        lda note_lo,y
        sta $d407
        lda note_hi,y
        sta $d408
        lda #$11
        sta $d40b
        rts
fire:   lda roar
        beq out
        ldx roar_at                     ; two calls of fire, one of music
        inx
        cpx #ROAR_LEN
        bcc :+
        ldx #0
:       stx roar_at
        lda roar_pitch,x
        bne :+
        lda roar_fire                   ; the music gets its turn only when the fire burns evenly
        cmp #10
        bcs out
        lda #$16
:       clc                             ; it swells: higher and higher at first
        adc roar_fire
        adc roar_fire
        sta $d408
        lda #$81
        sta $d40b
        lda #$e1
        sta $d40d
        lda #$11
        sta $d40c
out:    rts
.endproc
.segment "SHOWD2"
knock_loud: .byte $01, $11, $21, $31, $41, $51, $61, $71, $91, $a1, $c1, $e1, $f1
.assert * - knock_loud = KNOCK_CALLS, error, "one loudness for each call"
; heading and lines ring like a marimba: A5, D5, A4, G4, E4, D4 (an octave higher); they fit both tunes
.define KNOCK_NOTES 29974, 20008, 14987, 13352, 11229, 10004
note_lo:    .lobytes KNOCK_NOTES
note_hi:    .hibytes KNOCK_NOTES
roar_pitch: .byte $13, $1c, 0, $10, $19, 0, $16, $11, 0, $1a, $14, 0, $0f, $18, 0, $12, $1e, 0, $15, $10, 0
ROAR_LEN = * - roar_pitch

; ---------------------------------------------------------------------------
; Letters twice as large
; ---------------------------------------------------------------------------
.segment "SHOW1"
; A = character of the game's font -> A = the first of its four large ones (0 for a blank, or when there is no room)
.proc big_letter
        cmp #0
        beq out
        ldx big_count
:       dex
        bmi new
        cmp big_code,x
        bne :-
        txa
        asl
        asl
        adc #CH_BIG                     ; carry is clear
out:    rts
new:    ldx big_count
        cpx #BIG_MAX
        bcs none
        sta big_code,x
        inc big_count
        ldx #gl                         ; its eight bytes in the font
        ldy #>CHARSET
        jsr by8
        lda big_count                   ; (one more already)
        asl
        asl
        adc #CH_BIG - 4                 ; carry is clear
        pha
        ldx #p
        ldy #>OUR_SET
        jsr by8
        ldy #0
        sty tmp                         ; the row above
row:    sty save
        lda (gl),y
        sta tmp+1                       ; this one
        iny
        lda #0
        cpy #8
        bcs :+
        lda (gl),y
:       sta tmp+2                       ; and the one below
        lda tmp+1
        lsr
        sta q                           ; its left neighbours
        lda tmp+1
        asl
        sta q+1                         ; and right ones
        eor q
        sta save2
        lda tmp                         ; a corner is rounded where two neighbours that touch are alike and the others differ
        eor tmp+2
        and save2
        sta save2
        lda tmp
        jsr both
        lda tmp+2
        jsr both
        lda tmp+1
        sta tmp
        ldy save
        iny
        cpy #8
        bcc row
        pla
        rts
none:   lda #0
        rts
both:   pha                             ; one of the two lines; A = above or below
        ldx q
        jsr corner
        sta r
        pla
        ldx q+1
        jsr corner
        sta r+1                         ; r = left halves of the dots, r+1 = right ones
        ldy #0
        jsr weave
        ldy #16
        jsr weave
        inc p
        bne :+
        inc p+1
:       rts
corner: stx r+1                         ; X = beside
        tax
        eor r+1
        eor #$ff
        and save2
        sta r+1                         ; where the neighbour's dot is taken
        txa
        eor tmp+1
        and r+1
        eor tmp+1
        rts
weave:  ldx #4
:       asl r
        rol
        asl r+1
        rol
        dex
        bne :-
        sta (p),y
        rts
.endproc

; A = character of the font, ln, lt = its place in the table
.proc set_letter
        jsr big_letter
        sta save
        jsr letter_at
        lda save
        sta letter_ch,y
        jsr letter_column                      ; A = column
        ldx ln
        clc
        adc times_40,x
        tay
        lda save
        beq :+
        sta map,y
        clc
        adc #2
        sta map+1,y
:       rts
.endproc
.segment "SHOWD1"
.proc letter_at                         ; A = first character of letter lt in line ln, Y = its place in letter_ch
        ldx ln
        lda times_13,x
        clc
        adc lt
        tay
        lda letter_ch,y
        rts
.endproc
.proc letter_column                     ; of letter lt in line ln: A, Y
        lda lt
        ldy ln
        bne :+
        asl
        adc head_col                    ; carry is clear
        tay
        rts
:       tay
        lda cols,y
        tay
        rts
.endproc

; pc = colours of the upper row of line ln; p = its characters
.proc line_pointers
        ldx ln
        ldy line_row,x
        lda row_lo,y
        sta p
        sta pc
        lda row_hi,y
        sta p+1
        eor #TO_COLOURS
        sta pc+1
        rts
.endproc

.proc own_paint                         ; letter lt of line ln gets the line's own colours. pc is set
        ldx ln
        jsr own_colours
        jsr letter_column
.endproc                                ; falls through
; The four cells of a letter get the colours ct, cb. A = column, pc is set
.proc paint
        tay
        lda ct
        sta (pc),y
        iny
        sta (pc),y
        tya
        clc
        adc #39
        tay
        lda cb
        sta (pc),y
        iny
        sta (pc),y
        rts
.endproc
.segment "SHOWB"
.proc own_colours                       ; ct, cb of the letters in line X (0 = heading)
        lda place_top,x
        sta ct
        lda place_low,x
        sta cb
        rts
.endproc

; ---------------------------------------------------------------------------
; Letters that nod: each has 2 x 4 characters of its own meanwhile, one row more above and below
; ---------------------------------------------------------------------------
.segment "SHOWA"
; ln, lt = the letter, A = strength (0-4), Y = frames to wait, sy = $ff from above, else from below
.proc nod
        sta tmp
        sty tmp+1
        ldx ln
        cpx own
        bne :+
        ldy lt
        beq :+
        cpy #NAME + 1
        bcs :+
        lda l_shown-1,y                 ; not at home
        ora l_away-1,y
        bne out
:       jsr letter_at
        beq out                         ; a blank
        ldy #$ff
        ldx #NODS-1
next:   lda nd_line,x
        bpl :+
        txa                             ; a free one
        tay
        bpl :++
:       cmp ln
        bne :+
        lda nd_lt,x
        cmp lt
        beq again
:       dex
        bpl next
        tya
        bmi out                         ; none is free: this letter stays quiet
        tax
        lda ln
        sta nd_line,x
        lda lt
        sta nd_lt,x
        lda #0
        sta nd_shown,x
        beq go
again:  lda nd_shown,x                  ; it nods already: a new blow only when the old one is nearly over
        beq out
        lda nd_off,x                    ; (when it passes its place; else it would jump)
        bne out
go:     lda tmp+1
        sta nd_wait,x
        ldy tmp
        lda nod_from,y
        sta nd_t,x
        lda sy
        sta nd_sign,x
out:    rts
.endproc

.proc nods_draw
        ldx #NODS-1
next:   lda nd_line,x
        bmi skip
        lda nd_wait,x
        beq :+
        dec nd_wait,x
skip:   dex
        bpl next
out:    rts
:       lda ready                    ; no time left: the others wait for one frame
        beq out
        stx save
        ldy nd_t,x
        inc nd_t,x
        lda nod_lines,y
        cmp #$80
        beq end
        ldy nd_sign,x
        bmi :+                          ; hit from above: down first
        eor #$ff
        clc
        adc #1
:       ldy nd_shown,x
        beq begin
        cmp nd_off,x
        beq :+
        sta nd_off,x
        jsr nod_picture
:       ldy nd_line,x
        lda fl_r,y                      ; colours only change while the light runs along the line
        beq skip
        jsr nod_ink
        bcs skip                        ; always
end:    jsr nod_end
        ldx save
        bpl skip                        ; always
begin:  sta nd_off,x                    ; put its characters on the screen
        inc nd_shown,x
        lda nd_lt,x
        sta lt
        ldy nd_line,x
        sty ln
        clc
        adc times_13,y
        tay
        lda letter_ch,y                 ; where the letter comes from
        ldx #q
        ldy #>OUR_SET
        jsr by8
        ldx save
        sta nd_from_hi,x
        lda q
        sta nd_from_lo,x
        jsr line_pointers
        jsr letter_column                      ; the row above
        ldx save
        sec
        sbc #40
        dec p+1
        clc
        adc p
        sta p
        sta nd_cl,x
        lda p+1
        adc #0
        sta p+1
        sta nd_ch,x
        txa
        asl
        asl
        asl
        adc #CH_NOD
        sta tmp
        ldx #7                          ; down the left column, then the right one
:       txa
        clc
        adc tmp
        ldy nod_cell,x
        sta (p),y
        dex
        bpl :-
        ldx save
        lda nd_off,x
        jsr nod_picture
        jsr nod_ink
        jmp skip
.endproc

.proc nod_picture                       ; X = which, A = lines downwards, -6 to 6
        clc
        adc #8                          ; (never negative)
        adc nod_lo,x
        sta to1+1
        sta q
        lda nod_hi,x
        adc #0
        sta to1+2
        sta q+1
        lda to1+1
        clc
        adc #32
        sta to2+1
        lda to1+2
        adc #0
        sta to2+2
        lda nd_from_lo,x
        sta from1+1
        clc
        adc #16
        sta from2+1
        lda nd_from_hi,x
        sta from1+2
        adc #0
        sta from2+2
        lda #0                          ; its old picture may stick out by two lines (the first two of most letters are empty)
        ldy #16
        jsr two
        ldy #48
        jsr two
        ldy #15
from2:  lda $ffff,y                     ; the right half: 16 bytes further there, 32 here
to2:    sta $ffff,y
from1:  lda $ffff,y
to1:    sta $ffff,y
        dey
        bpl from2
        rts
two:    sta (q),y
        iny
        sta (q),y
        rts
.endproc
nod_cell:     .byte 0, 40, 80, 120, 1, 41, 81, 121
nod_lo:       .repeat NODS, i
              .byte <(NOD_DATA + i * 64)
              .endrepeat
nod_hi:       .repeat NODS, i
              .byte >(NOD_DATA + i * 64)
              .endrepeat
.proc nod_ink                           ; X = which: the rows above and below follow the letter's colours
        lda nd_cl,x
        sta pc
        lda nd_ch,x
        eor #TO_COLOURS
        sta pc+1
        ldy #41
        lda (pc),y
        ldy #1
        sta (pc),y
        ldy #40
        lda (pc),y
        ldy #0
        sta (pc),y
        ldy #81
        lda (pc),y
        ldy #121
        sta (pc),y
        ldy #80
        lda (pc),y
        ldy #120
        sta (pc),y
        sec
        rts
.endproc
.proc nod_end                           ; save = which
        ldx save
        lda nd_line,x
        sta ln
        lda nd_lt,x
        sta lt
        lda #$ff
        sta nd_line,x
        lda nd_shown,x
        beq out
        lda nd_cl,x
        sta p
        sta pc
        lda nd_ch,x
        sta p+1
        eor #TO_COLOURS
        sta pc+1
        ldx ln
        ldy line_row,x
        lda row_colour+2,y
        pha
        lda row_colour-1,y              ; stars again, above ...
        ldy #0
        jsr stars_
        pla                             ; ... and below
        ldy #120
        jsr stars_
        jmp letter_show
stars_: sta tmp                         ; two cells: blank, colour A
        jsr :+
        iny
:       lda tmp
        sta (pc),y
        lda #0
        sta (p),y
out:    rts
.endproc

.segment "SHOWD1"
; the characters of letter lt in line ln
.proc letter_show
        jsr letter_at
.endproc
.proc letter_put                        ; A = first of its characters, or 0 to hide it
        sta tmp+3
        jsr line_pointers
        jsr letter_column
        lda tmp+3
        sta (p),y
        beq :+
        clc
        adc #2
:       iny
        sta (p),y
        tya
        clc
        adc #39
        tay
        lda tmp+3
        beq :+
        adc #1                          ; carry is clear, here and below
:       sta (p),y
        iny
        lda tmp+3
        beq :+
        adc #3
:       sta (p),y
        rts
.endproc
.segment "SHOWA"
.proc nod_stop                          ; letter lt of line ln stops nodding at once
        ldx #NODS-1
next:   lda nd_line,x
        cmp ln
        bne other
        lda nd_lt,x
        cmp lt
        bne other
        stx save
        lda nod_lo,x                    ; it may stop anywhere: nothing of it must remain
        sta q
        lda nod_hi,x
        sta q+1
        ldy #63
        lda #0
:       sta (q),y
        dey
        bpl :-
        jmp nod_end
other:  dex
        bpl next
        rts
.endproc

; Blows are carried out one in each frame
.proc hit_later                         ; ln, lt, sy, force; the sound comes at once
        ldy ln
        iny
        sty knock
        ldx q_n
        cpx #QUEUE
        bcs :+
        inc q_n
        lda ln
        sta q_ln,x
        lda lt
        sta q_lt,x
        lda sy
        sta q_sy,x
        lda force
        sta q_force,x
:       rts
.endproc
.assert q_force - q_ln = 3 * (QUEUE + 1), error, "the four lists must follow each other"
.proc hits
        lda q_n
        beq :++
        lda q_ln
        sta ln
        lda q_lt
        sta lt
        lda q_sy
        sta sy
        lda q_force
        sta force
        dec q_n
        ldx #0
:       lda q_ln+1,x
        sta q_ln,x
        inx
        cpx #4 * (QUEUE + 1) - 1
        bcc :-
        jmp hit_line
:       rts
.endproc

; ---------------------------------------------------------------------------
; A line is hit: ln, lt = nearest letter, sy = $ff from above, 1 from below, 0 from the side (sx), force = 0 hard, 1 soft
; ---------------------------------------------------------------------------
.proc hit_line
        ldx ln
        lda fl_r,x
        beq :+
        cmp #8                          ; the light of the last blow is still at its beginning
        bcc lit
:       lda #1
        sta fl_r,x
        lda lt
        sta fl_c,x
lit:    ldy force                       ; from the side: a full tremble
        lda sy
        beq :+
        lda sh_t,x
        bne nods
        ldy #1
:       lda #1
        sta sh_t,x
        tya
        sta sh_soft,x
nods:   lda lt                          ; the letter and its neighbours nod, one after the other
        pha
        lda force
        ldy #0
        jsr nod
        ldx #3
around: stx count
        pla
        pha
        clc
        adc beside,x
        bmi :+
        ldy ln
        cmp letters_in,y
        bcs :+
        sta lt
        lda beside+4,x                  ; frames to wait
        tay
        lsr
        clc
        adc force                       ; and so much weaker
        jsr nod
:       ldx count
        dex
        bpl around
        pla
        rts
.endproc
.segment "SHOWD1"
beside:       .byte <-2, 2, <-1, 1, 4, 4, 2, 2
.segment "SHOWA"

TREMBLES = 19

; The light that runs along a line from the place that was hit
.proc flash_draw
        ldx #LINES_ - 1
next:   lda fl_r,x
        beq skip
        txa                             ; one half of the lines now, the other in the next frame
        eor frame
        lsr
        bcs skip
        stx ln
        jsr line_pointers
        lda #1
        sta ct
        sta cb
        lda #0
        jsr both
        ldx ln
        lda #7
        cpx own
        bne :+
        bit last_entry                  ; (one after the other: as usual)
        bmi :+
        lda own_ink
:       sta ct
        lda #15
        sta cb
        lda #2
        jsr both
        lda #$80                        ; its own colours again
        sta ct
        lda #4
        jsr both
        ldx ln
        inc fl_r,x
        lda fl_r,x
        cmp #HEAD_LETTERS + 6
        bcc skip
        lda #0
        sta fl_r,x
skip:   dex
        bpl next
        rts
both:   sta tmp                         ; the letters that are so much behind the front, on both sides
        ldx ln
        lda fl_r,x
        sec
        sbc #1
        sbc tmp
        bcc done_l
        sta tmp
        clc
        adc fl_c,x
        cmp letters_in,x
        bcs :+
        jsr one
        ldx ln
:       lda tmp
        beq done_l
        lda fl_c,x
        sec
        sbc tmp
        bcc done_l
one:    sta lt
        lda ct
        bpl :+
        jsr own_paint
        lda #$80
        sta ct
        rts
:       jsr letter_column
        jmp paint
done_l:   rts
.endproc

; The first name in running gold (hs_frame)
gold_top:     .byte 7, 7, 7, 1, 1, 1, 7, 7, 7, 7, 8, 8, 8, 7, 7, 7
gold_low:     .byte 8, 8, 7, 7, 1, 7, 7, 8, 8, 8, 9, 9, 9, 8, 8, 8

; ---------------------------------------------------------------------------
; Lines appear: burn_col goes along the line burn_line up to burn_to, and what it has passed cools down.
; ---------------------------------------------------------------------------
.segment "SHOWC"
.proc burn_begin                        ; X = line
        stx burn_line
        ldy warm_of,x
        txa
        sta warm_line,y
        lda #0
        sta warm_left,y
        sta warm_done,y
        lda #2                          ; (the heading may be wider than the entries)
        sta burn_col
        rts
warm_of:  .byte 0, 1, 2, 0, 1, 2
.endproc

.proc burn                              ; light all columns up to burn_to
        lda burn_line
        cmp #LINES_
        bcs out
        ldy burn_col
        cpy #38
        bcs whole
        cpy burn_to
        bcs out
        inc burn_col
        sty save
        ldx burn_line
        tya
        clc
        adc times_40,x
        tax
        lda map,x
        beq burn
        ldx burn_line
        ldy burn_begin::warm_of,x
        ldx warm_left,y
        inx
        txa
        sta warm_left,y
        lda times_40,y
        clc
        adc save
        tax
        lda #1
        sta warmth,x
        jsr ember
        jmp burn
whole:  ldx burn_line
        ldy burn_begin::warm_of,x
        lda #1
        sta warm_done,y
out:    rts
.endproc

.segment "SHOWD2"
.proc ember                             ; something falls from the letter that has just been lit, or smoke goes up
        jsr random
        cmp #150
        bcs out
        pha
        jsr spark_new
        lda save
        sta sp_xh,x
        pla
        asl
        asl
        sta sp_xl,x
        asl
        sbc #60
        cmp #$80
        ror
        cmp #$80
        ror
        sta sp_vx,x
        ldy burn_line
        lda line_row,y
        bcs smoke
        adc #2
        sta sp_yh,x
        lda #R_EMBER
        sta sp_ramp,x
        lda #1
        sta sp_g,x
        lda #4
        bne last                        ; always
smoke:  sbc #1
        sta sp_yh,x
        lda #$e0
        sta sp_yl,x
        lda #R_SMOKE
        sta sp_ramp,x
        lda #0
        sta sp_g,x
        lda #<-9
last:   sta sp_vy,x
        lda #31
        sta sp_t,x
out:    rts
.endproc

.segment "SHOWB"
.proc warm_draw                         ; every column every third frame
        ldx warm_turn
        inx
        cpx #3
        bcc :+
        ldx #0
:       stx warm_turn
        ldx #WARM - 1
:       jsr third
        dex
        bpl :-
        rts
third:  lda warm_left,x
        beq empty_l
        stx save2
        lda warm_line,x
        sta ln
        jsr line_pointers
        ldy warm_turn
        ldx save2
        lda times_40,x
        clc
        adc warm_turn
        tax
next:   lda warmth,x
        beq cold
        jsr step_l
cold:   inx
        inx
        inx
        iny
        iny
        iny
        cpy #40
        bcc next
        ldx save2
empty_l:  lda warm_line,x                 ; cold from end to end?
        cmp #LINES_
        bcs :+
        lda warm_left,x
        bne :+
        lda warm_done,x
        beq :+
        ldy warm_line,x
        lda #1
        sta line_ready,y
        lda #LINES_
        sta warm_line,x
:       rts

step_l:   stx save                        ; A = how far this column has cooled
        sty tmp+2
        inc warmth,x
        cmp #HEAT_END
        bcs last
        tax
        lda heat_colours,x
        sta ct
        sta cb
        cpx #BLAZES + 1
        bcs :+
        lda blaze_top - 1,x             ; flames
        sta (p),y
        lda blaze_low - 1,x
        bne low                         ; always
:       cpx #BLAZES + 2
        bcs colour                      ; the letter is there already
        ldx ln                          ; the character in the upper row, column Y
        tya
        clc
        adc times_40,x
        tax
        lda map,x
        sta (p),y
        adc #1                          ; carry is clear
low:    pha
        tya
        clc
        adc #40
        tay
        pla
        sta (p),y
        ldy tmp+2
colour: lda ct
        sta (pc),y
        tya
        clc
        adc #40
        tay
        lda cb
        sta (pc),y
back_l:   ldy tmp+2
        ldx save
        rts
last:   lda #0
        sta warmth,x
        ldx save2
        dec warm_left,x
        lda #1                          ; the name or the rest?
        cpy #7
        bcc :+
        cpy #7 + 2 * NAME
        bcc :++
:       lda #0
:       sta lt
        ldx ln
        jsr own_colours
        ldy tmp+2
        jmp colour
.endproc

; ---------------------------------------------------------------------------
; Sparks
; ---------------------------------------------------------------------------
.segment "SHOWD2"
.proc spark_new                         ; X = a place for one
        ldx sp_next
        inx
        cpx #NSP
        bcc :+
        ldx #0
:       stx sp_next
        lda #0
        sta sp_xl,x
        sta sp_yl,x
        rts                             ; (if it was still flying, its old picture goes with the next step: sp_cl stays)
.endproc

.segment "SHOWA"
; A = how many, Y = colours; cx, tmp+3 = place (as that of a rock); dy pixels lower
.proc sparks
        sta save
        sty save2
next:   jsr spark_new
        lda cx
        sec
        sbc #12
        bcc out
        sta tmp
        lsr
        lsr
        sta sp_xh,x
        lda tmp
        lsr
        ror
        ror
        and #$c0
        sta sp_xl,x
        lda tmp+3
        sec
        sbc #40
        bcc out
        sta tmp
        lsr
        lsr
        lsr
        sta sp_yh,x
        lda tmp
        asl
        asl
        asl
        asl
        asl
        sta sp_yl,x
        jsr random
        and #127
        sbc #62
        sta sp_vx,x
        jsr random
        and #63
        ldy sy
        bmi up
        bne :+
        sbc #40
        clc
:       adc #0
        jmp set
up:     eor #$ff
set:    sta sp_vy,x
        lda #2
        sta sp_g,x
        lda save2
        sta sp_ramp,x
        jsr random
        and #15
        adc #9
        sta sp_t,x
        dec save
        bne next
out:    rts
.endproc

.segment "SHOWD3"
.proc by8                               ; A = character, Y = page of its set, X = place in the zero page: there comes its address. A = high byte then, carry clear
        sta 0,x
        lda #0
        .repeat 3
        asl 0,x
        rol
        .endrepeat
        sta 1,x
        tya
        adc 1,x
        sta 1,x
        rts
.endproc
.segment "SHOWB"
.proc sparks_draw                       ; each one has a character of its own
        ldx #NSP-1
next:   lda sp_t,x
        bne :+
skip:   dex
        bpl next
out:    rts
:       lda ready                    ; no time left: the others wait for one frame
        beq out
        lda sp_ch,x                     ; off its old place
        beq fresh
        sta p+1
        lda sp_cl,x
        sta p
        txa
        clc
        adc #CH_SPARK
        ldy #0
        cmp (p),y
        bne :+                          ; (something else has come there meanwhile)
        tya
        sta (p),y
        lda p+1
        eor #TO_COLOURS
        sta p+1
        ldy sp_row,x
        lda row_colour,y
        ldy #0
        sta (p),y
:       ldy sp_at,x
        lda #0
        sta SPARK_DATA,y
        sta SPARK_DATA+1,y
fresh:  dec sp_t,x
        beq gone_l
        ldy #0
        lda sp_vx,x
        bpl :+
        dey
:       clc
        adc sp_xl,x
        sta sp_xl,x
        tya
        adc sp_xh,x
        sta sp_xh,x
        cmp #40
        bcs gone_l
        ldy #0
        lda sp_vy,x
        clc
        adc sp_g,x
        sta sp_vy,x
        bpl :+
        dey
:       clc
        adc sp_yl,x
        sta sp_yl,x
        tya
        adc sp_yh,x
        sta sp_yh,x
        cmp #25
        bcc on
gone_l:   lda #0
        sta sp_t,x
hidden_l: lda #0
        sta sp_ch,x
        jmp skip
on:     tay
        sta sp_row,x
        lda row_lo,y
        adc sp_xh,x                     ; carry is clear
        sta p
        sta sp_cl,x
        lda row_hi,y
        adc #0
        sta p+1
        sta sp_ch,x
        ldy #0
        lda (p),y                       ; only where the sky is empty
        cmp #CH_SPARK
        bcs hidden_l
        txa
        adc #CH_SPARK                   ; carry is clear
        sta (p),y
        lda p+1
        eor #TO_COLOURS
        sta p+1
        lda sp_t,x
        lsr
        lsr
        clc
        adc sp_ramp,x
        tay
        lda ramps,y
        ldy #0
        sta (p),y
        lda sp_yl,x                     ; lines 0, 2, 4, 6
        and #$c0
        asl
        rol
        rol
        asl
        sta tmp
        txa                             ; and 8 bytes for each of them
        asl
        asl
        asl
        adc tmp                         ; carry is clear
        sta sp_at,x
        sta tmp
        lda sp_xl,x
        asl
        rol
        rol
        rol
        and #7
        tay
        lda dots,y
        ldy tmp
        sta SPARK_DATA,y
        lda sp_t,x                      ; two lines high at first
        cmp #9
        bcc :+
        lda SPARK_DATA,y
        sta SPARK_DATA+1,y
:       jmp skip
.endproc

; ---------------------------------------------------------------------------
; Rocks
; ---------------------------------------------------------------------------
.segment "SHOWA"
.proc rock_new                          ; one more; X = its number, or carry set: there is no place
        ldx #NR-1
:       lda ro_on,x
        beq :+
        dex
        bpl :-
        sec
        rts
:       inc ro_on,x
        inc rock_count
        jsr random
        and #3
        sta ro_kind,x
        jsr random
        and #7
        tay
        lda rock_ink,y
        sta d_col,x
        jsr random
        and #7
        sta ro_frame,x
        ldy ro_kind,x
        clc
        adc k_sprite,y
        sta d_ptr,x
        jsr random
        and #3
        clc
        adc #1
        sta ro_step,x
        jsr random
        ora #1
        and #$81                        ; 1 or -1
        bpl :+
        lda #$ff
:       sta ro_spin,x
        lda #0
        sta ro_tick,x
        sta ro_xl,x
        sta ro_yl,x
        sta ro_wait,x
        clc
        rts
.endproc

; X = rock: from the edge to the place (cx, tmp+3), which it would reach in 64 or 128 frames
.proc rock_aim
        lda tmp+3
        sec
        sbc ro_yh,x
        jsr part_l
        sta ro_vyh,x
        lda tmp
        sta ro_vyl,x
        lda cx
        sec
        sbc ro_xh,x
        jsr part_l
        sta ro_vxh,x
        lda tmp
        sta ro_vxl,x
        rts
part_l:   ldy #0                          ; A, tmp = difference / 64, or / 128
        sty tmp
        ror                             ; the carry is the sign
        eor #$80
        ror tmp
        ldy far
halves: cmp #$80                        ; A, tmp halved Y + 1 times
        ror
        ror tmp
        dey
        bpl halves
        rts
.endproc

.proc rock_spawn                        ; from any edge towards the table
        jsr rock_new
        bcs out
        jsr random
        sta tmp+1
        and #1
        ora #4
        sta far
        lda tmp+1
        and #6
        bne side
        jsr random                      ; from above
        and #127
        adc #24
        sta ro_xh,x
        lda #26
        sta ro_yh,x
        jsr random
        and #127
        adc #30
        sta cx
        lda #130
        bne aims                        ; always
side:   jsr side_in
        jsr random
        and #127
        adc #60
aims:   sta tmp+3
        jmp rock_aim
out:    rts
.endproc
.ifdef CART
.segment "SHOWD1"
.endif
.proc side_in                           ; X = rock: tmp+1 bit 3 = from the right
        lda tmp+1
        and #8
        beq :+
        lda #X_FAR
        sta ro_xh,x
        lda #148
        bne :++
:       lda #X_LEFT
        sta ro_xh,x
        lda #38
:       sta cx
        jsr random
        lsr
        adc #55
        sta ro_yh,x
        rts
.endproc
.segment "SHOWA"

.proc rocks_move
        ldx #NR-1
next:   lda ro_on,x
        beq none
        cmp #1
        beq fly
        jmp breaks
none:   lda #$ff
        sta d_y,x
skip:   dex
        bpl next
        rts
fly:    clc
        lda ro_xl,x
        adc ro_vxl,x
        sta ro_xl,x
        lda ro_xh,x
        adc ro_vxh,x
        sta ro_xh,x
        clc
        lda ro_yl,x
        adc ro_vyl,x
        sta ro_yl,x
        lda ro_yh,x
        adc ro_vyh,x
        sta ro_yh,x
        txa                             ; the rest for half of them now, for the others in the next frame
        eor frame
        lsr
        bcc shown
        lda ro_xh,x
        cmp #X_LEFT
        bcc leave
        cmp #X_FAR + 1
        bcs leave
        lda ro_yh,x
        cmp #Y_END
        bcs leave
        cmp #24
        bcs stays
leave:  dec rock_count
        lda #0
        sta ro_on,x
        beq none                        ; always
stays:  dec ro_tick,x                    ; it turns
        bpl :+
        lda ro_step,x
        sta ro_tick,x
        ldy ro_kind,x
        lda ro_frame,x
        clc
        adc ro_spin,x
        bmi under
        cmp k_frames,y
        bcc store
        lda #0
        beq store
under:  sec
        lda k_frames,y
        sbc #1
store:  sta ro_frame,x
        clc
        adc k_sprite,y
        sta d_ptr,x
:       lda ro_wait,x
        beq :+
        dec ro_wait,x
:
        jsr bounce
shown:
        ldy ro_kind,x
        lda ro_yh,x
        clc
        adc k_middle,y
        sta d_y,x
place:  lda ro_xl,x                      ; pixels: 2 * x - 12
        asl
        lda ro_xh,x
        rol
        bcs :+
        sbc #11                         ; (carry is clear)
        sta d_x,x                       ; at the left edge it is never less than 0
        lda #FLAG_MULTI
        bne :+++
:       sbc #12
        sta d_x,x
        lda #FLAG_MULTI
        bcc :+                          ; (it was only just beyond 255)
        ora #1
:
:       sta d_flag,x
        dex
        bmi :+
        jmp next
:       rts
breaks: inc ro_on,x                      ; the fire has got it
        lsr
        lsr
        sec
        sbc #1
        cmp #EXPLOSION_FRAMES
        bcc :+
        jmp leave
:       adc #SPR_EXPLOSION
        sta d_ptr,x
        lda #7
        sta d_col,x
        lda ro_yh,x
        sta d_y,x
        jmp place
.endproc

.proc turn_vx
        sec
        lda #0
        sbc ro_vxl,x
        sta ro_vxl,x
        lda #0
        sbc ro_vxh,x
        sta ro_vxh,x
        rts
.endproc

.proc turn_vy
        txa
        clc
        adc #ro_vyl - ro_vxl
        tax
        jsr turn_vx
        txa
        sec
        sbc #ro_vyl - ro_vxl
        tax
        rts
.endproc

; Rock X and the line it is at. The lines are boxes: the name with its place, and the score.
BOX_TOP = 9                             ; of the 32 lines from one entry to the next
BOX_END = 22
.proc bounce
        lda ro_yh,x
        sec
        sbc #40
        bcc no
        cmp #192
        bcs no
        tay
        lsr
        lsr
        lsr
        lsr
        lsr
        sta ln
        tya
        and #31
        sta rel
        ldy ln
        lda line_ready,y
        beq no
        lda ro_xh,x
        sta cx
        cpy #0
        bne entry
        lda head_left                   ; the heading
        sta bx0
        lda name_end
        bne have                        ; always
no:     rts
entry:  cmp #90
        bcs score_l
        lda #30
        sta bx0
        lda name_end,y
        cpy own
        bne have
        ldy nm_state
        cpy #2
        bcc have
        lda #37                         ; the name is out: only the number is there
        bne have
score_l:  lda #106
        sta bx0
        lda #152
have:   sta bx1
        ldy #0                          ; distance to the side
        lda bx0
        sec
        sbc cx
        bcs left
        lda cx
        sbc bx1                         ; (carry is clear: one more)
        bcc in_x
        iny
        adc #0                          ; carry is set
        bne side                        ; always
in_x:   lda #0
        beq side
left:   dey
side:   sty sx
        cmp #12
        bcs no
        asl
        sta dx
        ldy #0                          ; and up or down
        lda rel
        cmp #BOX_TOP
        bcs :+
        lda #BOX_TOP
        sbc rel                         ; (one less)
        adc #1
        dey
        bne ver                         ; always
:       cmp #BOX_END + 1
        lda #0
        bcc ver
        lda rel
        sbc #BOX_END
        iny
ver:    sty sy
        sta dy
        ldy ro_kind,x
        lda k_radius,y
        sta rad
        lda dy                          ; is it near enough?
        ora dx
        bne :+
        jmp inside
:       lda dx
        cmp dy
        bcs :+
        lsr
        clc
        adc dy
        bne :++                         ; always: dy is more than dx
:       lda dy
        lsr
        clc
        adc dx
:       cmp rad
        bcs away
        lda dx                          ; which way does it bounce? corners: at an angle
        beq vertical
        lsr
        cmp dy
        bcs horizontal
        lda dy
        beq horizontal
        lsr
        cmp dx
        bcs vertical
        jmp corner

vertical:
        lda sy
        eor ro_vyh,x
        bpl away                        ; it is leaving already
        lda #0
        sta sx
        jsr speed_y
        jsr turn_vy
        lda ro_vyh,x                     ; a little slower every time: so it does not rattle for ever between two lines
        ldy ro_vyl,x
        sty tmp
        ldy #2
        jsr rock_aim::halves
        sta tmp+1
        sec
        lda ro_vyl,x
        sbc tmp
        sta ro_vyl,x
        lda ro_vyh,x
        sbc tmp+1
        sta ro_vyh,x
        lda rad                         ; out of the line
        sec
        sbc dy
        ldy sy
        bpl :+
        eor #$ff
        clc
        adc #1
:       clc
        adc ro_yh,x
        sta ro_yh,x
        jmp touched_l
away:   rts

horizontal:
        lda sx
        eor ro_vxh,x
        bpl away
        lda #0
        sta sy
        jsr speed_x
        jsr turn_vx
        jmp touched_l

inside: lda ro_wait,x                    ; the name has come back and here is a rock in its place
        bne :+
        lda #6
        sta ro_wait,x
        lda #1
        sta force
        jsr strike
:       lda #1
        ldy rel
        cpy #16
        bcs :+
        lda #$ff
:       sta sy
        clc
        adc ro_yh,x
        clc
        adc sy
        sta ro_yh,x
        lda ro_vyh,x
        eor sy
        bpl away
        jmp turn_vy

corner: lda sx                          ; does it come nearer? (both speeds in pixels)
        eor ro_vxh,x
        bmi :+
        lda sy
        eor ro_vyh,x
        bpl away
:       jsr twice                       ; the speeds change places: 2 * x and y
        sta tmp+1
        lda ro_vyh,x
        cmp #$80
        ror
        sta ro_vxh,x
        lda ro_vyl,x
        ror
        sta ro_vxl,x
        lda tmp
        sta ro_vyl,x
        lda tmp+1
        sta ro_vyh,x
        lda ro_vxh,x                     ; and both lead away from the corner
        eor sx
        bpl :+
        jsr turn_vx
:       lda ro_vyh,x
        eor sy
        bpl :+
        jsr turn_vy
:       lda #0
        sta force

touched_l:
        lda #0                          ; it turns the other way round
        sec
        sbc ro_spin,x
        sta ro_spin,x
        lda ro_wait,x
        bne quiet
        lda force
        cmp #2
        bcs quiet                       ; only grazed
        lda #2
        sta ro_wait,x
strike: ldy sx                          ; where they touch
        beq @y
        bmi :+
        lda bx1
        bne :++
:       lda bx0
:       sta cx
@y:     lda ro_yh,x
        ldy sy
        beq @set
        bmi :+
        sbc rad
        bcs @set                        ; always
:       clc
        adc rad
@set:   sta tmp+3
        stx save_x
        lda #4
        ldy force
        beq :+
        lda #2
:       ldy #R_ROCK
        jsr sparks
        jsr nearest
        jsr own_hit
        jsr hit_later
        ldx save_x
quiet:  rts
.endproc

.proc speed_y                           ; force: 0 hard, 1 soft, 2 nothing to speak of
        lda ro_vyl,x
        sta tmp
        lda ro_vyh,x
.endproc
.proc speed_of
        bpl :+
        eor #$ff
        pha
        lda tmp
        eor #$ff
        sta tmp
        pla
:       ldy #0
        cmp #1
        bcs :+
        lda tmp
        cmp #$90
        bcs :+
        iny
        cmp #$38
        bcs :+
        iny
:       sty force
        rts
.endproc

.proc nearest                           ; lt = the letter of line ln that is nearest to cx
        lda cx
        sec
        sbc #14
        lsr
        lsr
        ldy ln
        bne entry
        sec
        sbc head_col
        bcs :+
        lda #0
:       lsr
within: cmp letters_in,y
        bcc set
        lda letters_in,y
        sbc #1
set:    sta lt
        rts
entry:  sec
        sbc #7
        bcs :+
        lda #0                          ; the place
        beq set
:       cmp #13
        bcs :+
        lsr                             ; the name
        adc #1
        cmp #NAME + 1
        bcc set
        lda #NAME
        bne set
:       sbc #16                         ; the score
        bcs :+
        lda #0
:       lsr
        clc
        adc #NAME + 1
        bne within                      ; always
.endproc

.proc own_hit                           ; may the name leave?
        lda ln
        cmp own
        bne out
        lda nm_state
        bne out
        lda nm_rest
        bne out
        lda job_ready
        beq out
        lda rock_count                  ; and not too many at all, for the time that it takes
        cmp #ROCKS_AWAY + 2
        bcs out
        ldx #NR-1                       ; its six letters are all in one line at first: only two rocks may be near
        ldy #2
        lda last_entry                  ; one after the other: "crowd" can make some room, and a short name leaves more
        bpl :+
        lda #10 + 1                     ; (carry is clear)
        sbc job_end
        tay
:       lda d_y,x
        clc
        adc #30
        sec
        sbc home_y
        cmp #60
        bcs :+
        dey
        bmi out
:       dex
        bpl :--
; It is told to go: by a rock (cx, tmp+3 = where it has hit) or because it is time
        lda #1
        sta nm_state
        ldx #NAME - 1
:       lda l_away,x
        bne :+
        lda #1
        sta l_way,x
        lda l_first,x
        sta l_t,x
:       dex
        bpl :--
        lda #WAVE_FROM
        sta wave_now
        lda last_entry
        bpl out
        lda #0                          ; one after the other: the next one's letters are made meanwhile, as far as there is room
        sta job_ready
        sta l_down
        lda #2
        sta job_phase
        jmp line_after
out:    rts
.endproc

.proc speed_x
        jsr twice
        jmp speed_of
.endproc
.proc twice                             ; A, tmp = 2 * the speed to the side
        lda ro_vxl,x
        asl
        sta tmp
        lda ro_vxh,x
        rol
        rts
.endproc

; Two rocks that touch: neighbours in "order"
.proc rocks_meet
        lda frame
        lsr
        bcs out
        ldy #0
next:   ldx order,y
        lda d_y,x
        cmp #$ff
        beq out
        iny
        cpx #NR
        bcs next
        lda ro_on,x
        cmp #1
        bne next
        sty save
        lda order,y
        cmp #NR
        bcs :+
        jsr pair
        ldy save
:       lda order+1,y
        cmp #NR
        bcs :+
        jsr pair
        ldy save
:       cpy #NO-2
        bcc next
out:    rts

pair:   tay
        lda ro_on,y
        cmp #1
        bne out
        lda ro_wait,x
        ora ro_wait,y
        bne out
        lda ro_yh,y                      ; how far?
        sec
        sbc ro_yh,x
        sta dy
        bpl :+
        eor #$ff
        adc #1
:       cmp #13
        bcs out
        sta tmp
        lda ro_xh,y
        sec
        sbc ro_xh,x
        sta dx
        bcs :+
        eor #$ff
        adc #1
:       cmp #7
        bcs out
        asl
        cmp tmp
        bcc upright
        jsr change                      ; side by side
        jmp met
upright: txa                            ; one above the other: the same with the other speed
        adc #ro_vyl - ro_vxl            ; (carry is clear)
        tax
        tya
        adc #ro_vyl - ro_vxl
        tay
        lda dy
        sta dx
        jsr change
        txa
        sec
        sbc #ro_vyl - ro_vxl
        tax
        tya
        sbc #ro_vyl - ro_vxl
        tay
met:    lda rel                         ; they did not come nearer
        beq far_
clack:  lda #4
        sta ro_wait,x
        sta ro_wait,y
        lda knock
        bne :+
        lda #1
        sta knock
:       lda ro_xh,x                      ; sparks between them
        clc
        adc ro_xh,y
        ror
        sta cx
        lda ro_yh,x
        clc
        adc ro_yh,y
        ror
        sta tmp+3
        lda #0
        sta sy
        lda save
        pha
        lda #4
        ldy #R_ROCK
        jsr sparks
        pla
        sta save
far_:   rts
change: lda #0                          ; rocks X and Y: do they come nearer? Then they change their speeds
        sta rel
        lda ro_vxl,y
        cmp ro_vxl,x
        lda ro_vxh,y
        sbc ro_vxh,x
        bvc :+
        eor #$80
:       eor dx
        bpl far_
        inc rel
        lda ro_vxl,x
        pha
        lda ro_vxl,y
        sta ro_vxl,x
        pla
        sta ro_vxl,y
        lda ro_vxh,x
        pha
        lda ro_vxh,y
        sta ro_vxh,x
        pla
        sta ro_vxh,y
        rts
.endproc

; ---------------------------------------------------------------------------
; The own name leaves its line and comes back
; ---------------------------------------------------------------------------
STEPS     = 48                          ; length of "ease"
OUT_TIME  = 180
BACK_STEP = 13
LEAVE_STEP = 6


.proc smul                              ; A (signed) * mf / 256: A = result, mq = fraction
        ldy #0
        cmp #$80
        bcc :+
        eor #$ff
        adc #0
        dey
:       sty ms
        lsr
        sta mq
        lda #0
        ldy #8
:       bcc :+
        clc
        adc mf
:       ror
        ror mq
        dey
        bne :--
        bit ms
        bpl :+
        pha
        tya
        sec
        sbc mq
        sta mq
        pla
        eor #$ff
        adc #0
:       rts
.endproc

.proc letters_move
        lda nm_state
        beq resting
        inc wave_now
        ldx #NAME-1
next:   ldy l_way,x                     ; 0 at home, 1 about to leave, 2 on the way out, 3 out there, 4 on the way home
        beq skip
        dec l_t,x
        bne :+
        jsr next_way
        ldy l_way,x
        beq skip
:       cpy #3
        beq full
        bcc :+
        jmp back_l
:       dey
        beq skip
        lda #STEPS
        sec
        sbc l_t,x
        tay
        lda ease,y
        jmp mixed_
skip:   dex
        bpl next
        lda nm_state                    ; are all at home again?
        cmp #2
        bne out
        ldx #NAME-1
:       lda l_way,x
        bne out
        dex
        bpl :-
        lda #0
        sta nm_state
        lda #REST_TIME
        sta nm_rest
        lda #WAIT
        sta nm_wait
out:    rts
resting:
        lda frame
        and #3
        bne out
        lda nm_rest
        beq out
        dec nm_rest
        cmp #REST_TIME                  ; one has just come home, and its letters are characters again
        bne out
        lda last_entry
        bpl out
        jmp name_turn                   ; nobody has a name of his own: the next one's turn

full:   jsr wave_place
        lda bx1
        asl
        lda bx0
        rol
        sta d_x + O_LETTER,x
        lda #0
        rol
        sta d_flag + O_LETTER,x
        lda rel
        sta d_y + O_LETTER,x
        jsr lean
        clc
        adc letter_base,x
        sta d_ptr + O_LETTER,x
        txa                             ; a glimmer goes round while they fly
        asl
        asl
        adc wave_now
        and #31
        cmp #3
        lda own_ink
        bcs :+
        lda own_glow
:
ink:    sta d_col + O_LETTER,x
        jmp skip

back_l:   ldy l_t,x
        lda ease-1,y
mixed_: sta mf                          ; how far from home, 0-255
        jsr wave_place                      ; its place out there: bx0, bx1 (fraction), rel = y
        lda bx0
        sec
        sbc home_x,x
        jsr smul
        clc
        adc home_x,x
        asl mq
        rol
        sta d_x + O_LETTER,x
        lda #0
        rol
        sta d_flag + O_LETTER,x
        lda rel
        sec
        sbc home_y
        jsr smul
        clc
        adc home_y
        sta d_y + O_LETTER,x
        jsr lean                        ; A = angle
        clc
        adc letter_base,x
        sta d_ptr + O_LETTER,x
        ldy l_flash,x
        beq :+
        dec l_flash,x
        lda #1
        bne :++
:
        lda own_ink
:       sta d_col + O_LETTER,x
        jmp skip

next_way:                               ; the time is over: what comes now?
        inc l_way,x
        lda l_way,x
        cmp #5
        bcc :+
        lda #0
        sta l_way,x
        jmp lands
:       tay
        cpy #3
        bne :+
        lda l_out,x
        bne :++
:       lda #STEPS
:       sta l_t,x
        cpy #2
        bne :+
        lda #1                          ; it takes off
        sta l_away,x
        lda #14
        sta l_flash,x
        lda #2
        sta nm_state
:       rts

lands:  sta l_away,x                    ; (A = 0)
        lda #$ff
        sta d_y + O_LETTER,x
        stx save_x
        lda home_x,x
        clc
        adc #6
        sta cx
        lda #0
        sta sy
        lda home_y
        clc
        adc #5
        sta tmp+3
        lda #4
        ldy #R_HOME
        jsr sparks
        lda own
        sta ln
        ldx save_x
        inx
        stx l_home                      ; hs_frame lets the letter nod when its characters are there
        dex
        rts
.endproc
WAVE_FROM = 92                          ; the place on the wave that is near the name
PAUSE = 6                               ; the line trembles, then they go
REST_TIME  = 12                              ; steps of 4 frames at home at least
WAIT  = 6                               ; then the director waits so long for a rock, before he sends one
.segment "SHOWD2"
l_first:      .repeat NAME, i
              .byte PAUSE + LEAVE_STEP * i
              .endrepeat
home_x:       .repeat NAME, i           ; as a sprite, in 2-pixel units
              .byte 4 * 7 + 11 + 8 * i
              .endrepeat
.ifdef CART
.segment "SHOWA"
.else
.segment "SHOWD3"
.endif
letter_base:  .repeat NAME - 1, i
              .byte SPR_LETTER + ANGLES * i
              .endrepeat
              .byte SPR_SIXTH
.segment "SHOWD2"
l_out:        .repeat NAME, i           ; frames out there
              .byte OUT_TIME + (BACK_STEP - LEAVE_STEP) * i
              .endrepeat

.segment "SHOWA"
; ... or one after the other on the wave
.segment "SHOWC"
.proc wave_place
        stx save_x
        lda wave_now
        sec
        sbc wave_lag,x
        sta path_at
        clc
        adc #64
        jsr sinus                       ; 128 = the middle; the sprite is 42 pixels further right
        clc
        adc #42
        ror
        sta bx0
        lda #0
        ror
        sta bx1
        lda path_at                     ; two rounds in height
        asl
        jsr sinus
        lsr
        clc
        adc #89                         ; 89 to 216: never more than 128 above the last line's name, nor 127 below the first one's (smul)
        sta rel
        ldx save_x
        rts
sinus:  tay                             ; A = angle, 256 = once round -> 128 + 127 * its sine
        and #$7f
        cmp #$40
        bcc :+
        eor #$7f
:       tax
        lda quarter,x
        cpy #$80
        bcc :+
        eor #$ff
:       rts
.endproc
.segment "SHOWA"
.proc lean                              ; once round on the way out and back; out there it leans into the curve
        lda l_way,x
        cmp #3
        bne :+
        lda path_at
        lsr
        lsr
        lsr
        tay
        lda bank,y
        rts
:       lda mf                          ; 0-15 -> 0-11
        lsr
        lsr
        lsr
        lsr
        sta tmp
        clc
        adc #3
        lsr
        lsr
        eor #$ff
        sec
        adc tmp
        rts
.endproc
.segment "SHOWD2"
wave_lag:     .byte 0, 11, 22, 33, 44, 55
.assert * - wave_lag = NAME, error, "one for each letter"
        .res 2                          ; (this segment fills the page that our characters write over: see SHOW1 in "pieces")


; ---------------------------------------------------------------------------
; The dragons that write. Their x is D_BIAS more than other places, so that they can come from outside.
; ---------------------------------------------------------------------------
D_BIAS   = 32
D_SPEED  = $0280                        ; 5 pixels per frame
D_FIRST  = D_BIAS - 18
D_GONE   = D_BIAS + 178
D_HALF   = (D_FIRST + D_GONE) / 2       ; here the next one comes
flap_pic:     .byte 0, 1, 2, 1
fire_near:    .byte 7, 7, 1, 7
fire_far:     .byte 8, 7, 8, 10
dragon_ink:   .byte 5, 10, 14, 7, 3

LINE_Y = 55                             ; its height is that + 32 * line

.segment "SHOWZ"
warmth:       .res WARM * 40            ; 0 = cold, 1.. = how far a column has cooled
dr_other:     .res DR_SIZE              ; the other dragon, see dr_state
dr_obj:       .res 1                    ; the first object of the one whose turn it is: 0 or 4
dr_line:      .res 1                    ; the next one's line
dr_go:        .res 1                    ; <> 0: it may come
dr_left:      .res 1                    ; so many still have to come or to fly away
roar_fire:    .res 1                    ; dr_fire of the one that is heard
sh_t:         .res LINES_               ; trembling: place in "trembles" + 1
sh_soft:      .res LINES_
sh_next:      .res LINES_
sh_now:       .res LINES_
big_count:    .res 1            ; large letters that have been made
big_code:     .res BIG_MAX
.assert big_count - warmth < 160, error, "wipe does not reach big_count"
.segment "SHOWB"
.proc dragon_move
        lda #$ff
        ldx #7
:       sta d_y + O_DRAGON,x
        dex
        bpl :-
        lda #0
        sta roar
        jsr one                         ; the one of the odd lines
        jsr other
        lda #4
        jsr one
other:  ldx #DR_SIZE - 1
:       lda dr_state,x
        ldy dr_other,x
        sta dr_other,x
        tya
        sta dr_state,x
        dex
        bpl :-
none:   rts

one:    sta dr_obj                      ; (0, 4)
        lda dr_state
        bne flies
        lda dr_go                       ; is it time for the next one, and is it this one?
        beq none
        ldx dr_line
        cpx #LINES_
        bcs none
        txa
        and #1
        eor #1
        asl
        asl
        cmp dr_obj
        bne none
        dec dr_go
        inc dr_line
        inc dr_state
        lda #D_FIRST
        sta dr_xh
        txa
        asl
        asl
        asl
        asl
        asl
        adc #LINE_Y                     ; (carry is clear)
        sta dr_y
        jsr burn_begin
        lda #0
        sta dr_fire

flies:  lda dr_xl
        clc
        adc #<D_SPEED
        sta dr_xl
        lda dr_xh
        adc #>D_SPEED
        sta dr_xh
        cmp #D_GONE
        bcc :+
        lda #0
        sta dr_state
        dec dr_left
        rts
:       cmp #D_HALF
        bcc :+
        lda dr_state
        lsr
        bcc :+                          ; (it has said so already)
        inc dr_state
        inc dr_go
:       ldx burn_col                    ; is there anything left to burn?
        cpx #38
        bcc burns
        lda dr_fire                     ; the mouth shuts, and a cloud comes out
        beq shows_l
        lda #0
        sta dr_fire
        ldx pf_next
        inx
        cpx #PUFFS
        bcc :+
        ldx #0
:       stx pf_next
        lda #1
        sta pf_t,x
        lda dr_xh
        clc
        adc #19
        sta pf_x,x
        lda dr_y
        sta pf_y,x
        bne shows_l                     ; always
burns:  lda dr_fire
        cmp #20
        bcs :+
        inc dr_fire
:       sta roar_fire
        lda #1
        sta roar
        jsr reach                       ; how far the fire goes: which columns does it light?
        lda dr_xh                       ; (2 * x - 46 + reach) / 8
        clc
        adc tmp
        sec
        sbc #23
        bcs :+
        lda #0
:       lsr
        lsr
        sta burn_to
        jsr burn
        lda rest
        beq shows_l
        jsr rocks_burn
shows_l: lda dr_xh
        sta cx
        lda frame                       ; a little up and down
        lsr
        lsr
        and #7
        tax
        lda dr_y
        clc
        adc bob,x
        sta tmp+3
        inc dr_t                        ; the wings
        lda dr_t
        lsr
        lsr
        and #3
        tax
        lda flap_pic,x
        clc
        adc #SPR_DRAGON + S_TAIL_R
        ldx dr_obj
        jsr piece
        lda dr_xh
        adc #12                         ; (carry is clear)
        sta cx
        ldy #SPR_DRAGON + S_HEAD_R
        lda dr_fire
        beq :+
        iny
:       tya
        ldx dr_obj
        inx
        jsr piece
        ; --- the fire ---
        lda dr_fire
        beq done_l
        inc tmp+3
        inc tmp+3
        lda frame
        lsr
        and #3
        sta tmp+2
        lda dr_t                        ; one of three pictures, a new one every other frame
        lsr
:       cmp #3
        bcc :+
        sbc #3
        bcs :-
:       asl
        adc #SPR_FIRE
        sta tmp+1
        lda dr_xh                       ; near part: x + 46
        adc #23
        sta cx
        lda dr_obj
        ora #2
        tax
        lda tmp+1
        jsr part_l
        ldy tmp+2
        lda fire_near,y
        sta d_col + O_DRAGON,x
        lda dr_fire
        cmp #4
        bcc done_l
        lda dr_xh
        clc
        adc #35
        sta cx
        inx
        ldy tmp+1
        iny
        tya
        jsr part_l
        ldy tmp+2
        lda fire_far,y
        sta d_col + O_DRAGON,x
done_l: rts

piece:  ldy burn_line                   ; object X shows picture A; in the colour of its line
        pha
        lda dragon_ink - 1,y
        sta d_col + O_DRAGON,x
        pla
part_l: sta d_ptr + O_DRAGON,x          ; at x = 2 * (cx - D_BIAS); keeps X
        lda dr_xl
        asl
        lda cx
        rol
        ldy #0
        bcc :+
        iny
:       sec
        sbc #2 * D_BIAS
        sta d_x + O_DRAGON,x
        tya
        sbc #0
        bmi :+                          ; outside
        ora #FLAG_MULTI
        sta d_flag + O_DRAGON,x
        lsr
        bcc in
        lda d_x + O_DRAGON,x
        cmp #<344
        bcs :+
in:     lda tmp+3
        sta d_y + O_DRAGON,x
:       clc
        rts
.endproc

.segment "SHOWD2"
.proc reach                             ; tmp = length of the fire in 2-pixel units
        lda dr_fire
        asl
        cmp #19
        bcc :+
        lda #19
:       sta tmp
        rts
.endproc

.segment "SHOWA"
.proc rocks_burn                        ; what flies through the fire, breaks
        jsr reach
        lda dr_xh
        sec
        sbc #40                         ; (x of the mouth) - 9
        sta bx0
        clc
        adc tmp
        sta bx1
        ldx #NR-1
next:   lda ro_on,x
        cmp #1
        bne no
        lda ro_xh,x
        cmp bx0
        bcc no
        cmp bx1
        bcs no
        lda ro_yh,x
        sec
        sbc dr_y
        clc
        adc #10
        cmp #28
        bcs no
        lda #4
        sta ro_on,x
        ldy ro_kind,x
        lda k_boom,y
        ora burst_
        sta burst_
        stx save_x
        lda ro_xh,x
        sta cx
        lda ro_yh,x
        sta tmp+3
        lda #0
        sta sy
        lda #6
        ldy #R_ROCK
        jsr sparks
        ldx save_x
no:     dex
        bpl next
        rts
.endproc
.ifdef CART
.segment "SHOWD1"
.endif
k_boom:       .byte 1, 2, 2, 1
.segment "SHOWA"

; ---------------------------------------------------------------------------
; Clouds of smoke: the explosion of the game in grey
; ---------------------------------------------------------------------------
.segment "SHOWC"
.proc puffs_move
        ldx #PUFFS - 1
next:   lda #$ff
        sta d_y + O_PUFF,x
        lda pf_t,x
        beq skip
        inc pf_t,x
        lsr
        bcc :+
        dec pf_y,x
:       lsr
        lsr
        cmp #EXPLOSION_FRAMES
        bcc :+
        lda #0
        sta pf_t,x
        beq skip
:       cmp #2                          ; darker and darker
        pha
        lda #12
        bcc :+
        lda #11
:       sta d_col + O_PUFF,x
        pla
        clc
        adc #SPR_EXPLOSION
        sta d_ptr + O_PUFF,x
        lda pf_x,x
        asl
        tay
        lda #0
        rol
        sta tmp
        tya
        sec
        sbc #2 * D_BIAS
        sta d_x + O_PUFF,x
        lda tmp
        sbc #0
        ora #FLAG_MULTI
        sta d_flag + O_PUFF,x
        lda pf_y,x
        sta d_y + O_PUFF,x
skip:   dex
        bpl next
        rts
.endproc

; ---------------------------------------------------------------------------
; Who comes when
; ---------------------------------------------------------------------------
ROCKS_HOME = 8                          ; so many at once
ROCKS_AWAY = 6
.proc director
        inc act_t
        lda act
        bne lines
        lda act_t                       ; the heading, from the left
        cmp #12
        bcc out
        bne :+
        ldx #0
        jsr burn_begin
        lda #2
        sta burn_to
:       inc burn_to
        jsr burn
        lda burn_col
        cmp #38
        bcc out
        inc act
        lda #0
        sta act_t
        ldx #1
        stx dr_line
        stx dr_go
        dex
        stx dr_state
        stx dr_other
        lda #LINES_ - 1
        sta dr_left
out:    rts

lines:  ldx rest
        cmp #2
        bcc :+
        txa
        beq out                         ; nothing but the table for the time being
        jmp goes_on
:       lda dr_left                     ; the dragons do it
        beq :+
        txa
        beq out
        lda rock_count                  ; and get something to shoot at
        cmp #3
        bcs out
        lda act_t
        cmp #46
        bcc out
        lda #0
        sta act_t
        jmp rock_spawn
:
        inc act
        jmp no_dragon
.endproc
.segment "SHOWB"
.proc no_dragon                         ; it and its smoke are gone: fewer objects to sort
        ldx #O_DRAGON
        stx objects
:       txa
        sta order,x
        dex
        bpl :-
        lda #1
        sta next_rock
        sta nm_wait
        lda #FIRST_REST
        sta nm_rest
gone:   rts
.endproc
.segment "SHOWA"
.proc goes_on
        dec next_rock
        bne name
        jsr random
        and #15
        adc #12
        sta next_rock
        lda rock_count
        ldy nm_state                    ; (fewer already when it is time for the next departure)
        bne few
        ldy last_entry                  ; one after the other: it is always nearly time
        bmi few
        ldy nm_rest
        bne :+
few:    cmp #ROCKS_AWAY
        bcs name
:       cmp #ROCKS_HOME
        bcs name
        jsr rock_spawn
name:   lda nm_state
        bne that_is_all
        lda own
        bmi that_is_all                      ; nobody has a name to be proud of
        sta ln
        lda frame                       ; at home the letters of the own line hop, one after the other: place, name, first digit
        and #7
        bne that_is_all                      ; (everything from here on: every eighth picture)
        lda frame
        lsr
        lsr
        lsr
        and #7
        sta lt
        lda #1
        sta sy
        tay
        jsr nod
        lda nm_rest
        bne that_is_all
        lda job_ready
        beq that_is_all
        lda last_entry                  ; one after the other: they do not wait for a rock
        bpl :+
        jmp own_hit
:
        dec nm_wait
        lda nm_wait
        asl
        bne that_is_all
        bcc :+
        jsr own_hit                     ; the rock has missed it: it goes all the same, if there is room (ln = own)
        lda nm_state
        bne that_is_all
:       lda #$80 + 7                    ; a rock flies there
        sta nm_wait
.endproc                                ; falls through
.proc rock_at_own                       ; straight to the own name
        jsr rock_new
        bcs out
        lda #0
        sta ro_kind,x
        lda #4
        sta far
        jsr random
        sta tmp+1
        jsr side_in
        jsr random
        and #31
        adc home_y
        sec
        sbc #17
        sta ro_yh,x
        lda #74
        sta cx
        ldy home_y
        dey
        tya
        sta tmp+3
        jmp rock_aim
out:    rts
.endproc
that_is_all := rock_at_own::out
FIRST_REST = 1

; ---------------------------------------------------------------------------
; The objects, sorted by height, become the list for the interrupts
; ---------------------------------------------------------------------------
GAP = 26                                ; lines from one picture of a sprite to its next: 21 and the time for the change
NEAR = 37                               ; so near they are kept apart already
.segment "SHOWC"
.proc hs_build
        ldx #1                          ; nearly sorted already
sort:   lda order,x
        sta save
        tay
        lda d_y,y
        ldy order-1,x
        cmp d_y,y
        bcs sorted
        sta tmp
        stx save2
:       tya
        sta order,x
        dex
        beq :+
        ldy order-1,x
        lda tmp
        cmp d_y,y
        bcc :-
:       lda save
        sta order,x
        ldx save2
sorted: inx
        cpx objects
        bcc sort

        lda #0
        sta run_msb
        sta run_mc
        sta save2                       ; which object
        sta bit_                        ; which sprite
        ldy #7
:       sta slot_flag,y
        dey
        bpl :-
        lda front
        eor #HALF
        tax
        clc
        adc #8
        sta save                        ; the first eight end here
more:   ldy save2
        cpy objects
        bcs end
        lda order,y
        tay
        lda d_y,y
        cmp #$ff
        beq end
        sta m_y,x
        cpx save
        bcc put_it
        sbc m_y-8,x                     ; how long has that sprite been free?
        cmp #NEAR
        bcs :+
        jsr crowd
        cmp #GAP
        bcs :+
        inc dropped                     ; no room
        bcc no_room                     ; always
:       lda m_y-8,x
        adc #21                         ; carry is set
        sta m_next,x
put_it: lda d_x,y
        sta m_x,x
        lda d_ptr,y
        sta m_ptr,x
        lda d_col,y
        sta m_col,x
        lda d_flag,y                    ; is it like what this sprite has shown before?
        ldy bit_
        cmp slot_flag,y
        beq same_
        sta slot_flag,y
        lsr
        sta tmp
        lda run_msb
        ora bits,y
        bcs :+
        eor bits,y
:       sta run_msb
        lsr tmp
        lda run_mc
        ora bits,y
        bcs :+
        eor bits,y
:       sta run_mc
same_:  lda run_msb
        sta m_msb,x
        lda run_mc
        sta m_mc,x
        iny
        tya
        and #7
        sta bit_
        inx
no_room:
        inc save2
        jmp more
end:    cpx save                        ; fewer than eight
        bcs :+
        lda #$ff
        sta m_y,x
        lda run_msb
        sta m_msb,x
        lda run_mc
        sta m_mc,x
        inx
        bne end                         ; always
:       lda #$ff
        sta m_next,x
        rts

crowd:  pha                             ; nine sprites are nearly in one line: they make room, the two lowest downwards,
        sty tmp+1                       ; the two highest upwards
        stx tmp+2
        ldx tmp+1
        jsr down
        ldy save2
        ldx order-1,y
        jsr down
        ldy save2
        ldx order-8,y
        jsr up
        ldy save2
        ldx order-7,y
        jsr up
        ldy tmp+1
        ldx tmp+2
        pla
        rts
up:     lda #$ff
        bne away
down:   lda #0
away:   sta tmp                         ; object X flies up ($ff) or down (0) from now on
        cpx #NR
        bcs letter_l
        lda ro_yh,x
        cmp #Y_END - 1
        bcs turn_l
        cmp #26
        bcc turn_l
        bit tmp                         ; one line further (carry is set)
        bmi :+
        adc #0
        bcc :++                         ; always
:       sbc #1
:       sta ro_yh,x
turn_l:   lda ro_vyh,x
        eor tmp
        bpl :+
        jmp turn_vy
letter_l:
:       rts
.endproc

; ---------------------------------------------------------------------------
; Six letters in 12 angles, made from the large characters while there is time: three angles are calculated dot by
; dot, the others are the same a quarter further round. One call: one line of a picture, or a third of one dot by dot.
; When one name after the other flies, those three are made while the one before it is out there. Each letter that comes
; home makes room for the others then.
; ---------------------------------------------------------------------------
; where the upper left dot of the sprite comes from: turned around (12, 10) in the sprite = (6, 9) in the letter
.macro turned cs, sn                    ; cosine and sine * 256: what job_u, job_v, ucos and usin begin with
        .word .loword($600 - (23 * cs + 19 * sn) / 2), .loword($900 + (23 * sn - 19 * cs) / 2), cs, sn
.endmacro
.segment "SHOWA"
turns:                                  ; 0, 30, 60 degrees
        turned 256, 0
        turned 222, 128
        turned 128, 222
.assert usin + 2 - job_u = 8, error, "job_u, job_v, ucos and usin must follow each other"
.segment "SHOWD2"
bob:          .byte 0, 1, 1, 2, 2, 1, 1, 0      ; the dragons, up and down
.segment "SHOWA"
sample:       .byte 128, 64, 32, 16, 8, 4, 2, 1, 128, 64, 32, 16, 8, 4, 2, 1
.proc hs_idle
        ldy job_phase
        bne :+
nothing: rts
:       cpy #2
        bcc :++
        bne :+
        lda $d012                       ; (while they fly there is not much time: not when the next picture is near, it must not be late)
        cmp #236
        bcs nothing
        bcc :++                         ; always
:       lda job_letter                  ; has the one before it come home?
        cmp l_down
        bcs nothing
:       lda job_angle                   ; jd = the picture to be made
        jsr dest_at
        sta jd+1
        lda p
        sta jd
        lda job_row
        ora jm
        bne line_l
        ldy #63                         ; a new picture
:       sta (jd),y                      ; (A = 0)
        dey
        bpl :-
        jsr start_l
line_l: lda job_angle
        cmp #ANGLES / 4
        bcs turn_l
        ldy job_phase
        cpy #3
        beq :+
        jmp dots_
:       jsr buffer_at                   ; it has been made already
        ldy #62
:       lda (p),y
        sta (jd),y
        dey
        bpl :-
        bmi whole                       ; always
turn_l: cmp #ANGLES / 2
        bcc quarter
        bit last_entry
        bpl quarter
        sbc #ANGLES / 2                 ; the picture before that upside down: the same as two quarters, but faster
        jsr sprite_at
        ldy job_row                     ; (here: bytes)
half:   sty tmp
        lda #20 * 3 - 1
        sec
        sbc tmp
        tay
        lda (p),y
        beq :++
        sta tmp+1
        ldx #8
:       lsr tmp+1
        rol
        dex
        bne :-
        ldy tmp
        sta (jd),y
:       ldy tmp
        iny
        cpy #20 * 3
        bcs whole
        tya
        and #15
        bne half
        sty job_row
        rts
whole:  jmp next_picture
quarter:
; the picture before that a quarter further
        sec
        sbc #ANGLES / 4
        jsr sprite_at
        lda job_row                     ; its line j becomes column 21 - j
        sta tmp
        asl
        adc tmp
        tay
        ldx #0
:       lda (p),y
        sta jb,x
        iny
        inx
        cpx #3
        bne :-
        lda #21
        sec
        sbc tmp
        tax
        and #7
        tay
        lda sample,y
        sta jn
        txa
        lsr
        lsr
        lsr
        tay
        asl jb+2                        ; the first two dots fall over the edge
        rol jb+1
        rol jb
        asl jb+2
        rol jb+1
        rol jb
        ldx #21
:       asl jb+2
        rol jb+1
        rol jb
        bcc :+
        lda (jd),y
        ora jn
        sta (jd),y
:       iny
        iny
        iny
        dex
        bne :--
        jmp row_done

dots_:  lda jm                          ; one byte of three at a time
        bne byte
        ldx #3
:       lda job_u,x
        sta wu,x
        dex
        bpl :-
        .assert job_v = job_u + 2 && wv = wu + 2, error, "job_u, job_v and wu, wv must follow each other"
byte:   ldy #8
        sty jn
dot:    ldx wu+1
        cpx #16
        bcs off
        ldy wv+1
        cpy #16
        bcs off
        cpx #8
        bcs right
        lda (gl),y
        bcc :+                          ; always
right:  lda (gr),y
:       and sample,x
        cmp #1                          ; carry clear: no dot
        bcs put
off:    clc
put:    rol jb
        clc
        lda wu
        adc ucos
        sta wu
        lda wu+1
        adc ucos+1
        sta wu+1
        sec
        lda wv
        sbc usin
        sta wv
        lda wv+1
        sbc usin+1
        sta wv+1
        dec jn
        bne dot
        lda job_row
        asl
        adc job_row
        adc jm
        tay
        lda jb
        sta (jd),y
        inc jm
        lda jm
        cmp #3
        bcc part
        lda #0
        sta jm
        ldx #2                          ; the next line: v and the cosine, then u and the sine
        ldy #0
:       clc
        lda job_u,x
        adc ucos,y
        sta job_u,x
        lda job_u+1,x
        adc ucos+1,y
        sta job_u+1,x
        iny
        iny
        dex
        dex
        bpl :-
row_done:
        inc job_row
        lda job_row
        cmp #21
        bcs next_picture
part:   rts
next_picture:
        lda #0
        sta job_row
        inc job_angle
        lda job_angle
        ldy job_phase
        cpy #2
        bne :+
        adc #ANGLES - ANGLES / 4 - 1    ; (only three; carry is set)
:       cmp #ANGLES
        bcc :+
        lda #0
        sta job_angle
        inc job_letter
        lda job_letter
        cmp job_end
        bcc :+
        inc job_phase
        lda #0
        sta job_letter
        cpy #2
        beq :+
        sta job_phase
        inc job_ready
:       rts

start_l: lda job_angle                  ; a new picture
        cmp #ANGLES / 4
        bcs kept
        asl
        asl
        asl
        tax
        ldy #0
:       lda turns,x
        sta job_u,y
        inx
        iny
        cpy #8
        bne :-
        lda job_letter
        jsr own_letter                  ; the letter: left half, right half
        ldx #gl
        ldy #>OUR_SET
        jsr by8
        sta gr+1
        lda gl
        clc
        adc #16
        sta gr
        bcc kept
        inc gr+1
kept:   rts

dest_at:                                ; where angle A is made: Y = job_phase
        cpy #2
        bne sprite_at
buffer_at:                              ; the first three angles of the next name
        clc
        adc job_letter
        adc job_letter
        adc job_letter
        adc #SPR_DRAGON
        bne :+                          ; always
sprite_at:                              ; angle A of the letter: p = its place, A = high byte
        ldx job_letter
        clc
        adc letter_base,x
:       ldx #0
        stx p
        lsr
        ror p
        lsr
        ror p
        adc #>CHARSET                   ; carry is clear
        sta p+1
        rts
.endproc
; ---------------------------------------------------------------------------
; Whose name flies: that of the last entry, or one after the other
; ---------------------------------------------------------------------------
.proc name_turn                         ; it is the turn of job_line
        ldx job_line
        stx own
        txa
        asl
        asl
        asl
        asl
        asl
        adc #57
        sta home_y
        lda place_top,x                 ; its colour,
        ldy #1                          ; and a white glimmer for the first of all
        cpx #1
        beq :+
        ldy #7
        bit last_entry
        bmi :+
        lda #13
:       sta own_ink
        sty own_glow
        ldy #NAME
        sty l_down
        dey
next:   tya
        jsr own_letter
        cmp #1                          ; a blank?
        lda #2
        bcc :+
        lda #0
:       sta l_away,y
        sta l_shown,y
        dey
        bpl next
        rts
.endproc
.proc line_after                        ; job_line = the one below, but no empty ones; job_end = where the name ends
        ldx job_line
        inx
        cpx #LINES_
        bcc :+
        ldx #1
:       stx job_line
        ldy #NAME
:       sty job_end
        dey
        bmi empty
        tya
        jsr own_letter
        beq :-
        rts
empty:  ldx job_line
        cpx own
        bne line_after
        rts
.endproc
.proc own_letter                        ; A = character of letter A in line job_line. Keeps Y
        ldx job_line
        clc
        adc times_13,x
        tax
        lda letter_ch + 1,x
        rts
.endproc

; ---------------------------------------------------------------------------
; Begin: runs where it was loaded, before the turned letters come there
; ---------------------------------------------------------------------------
.import __SHOWB_LOAD__, __SHOWB_RUN__, __SHOWB_SIZE__, __SHOWC_LOAD__, __SHOWC_RUN__, __SHOWC_SIZE__
.import __SHOWD2_LOAD__, __SHOWD2_RUN__, __SHOWD2_SIZE__, __SHOWD3_LOAD__, __SHOWD3_RUN__, __SHOWD3_SIZE__
.segment "SHOW1"
dragon_pics:  .byte DR_TAIL0, DR_TAIL1, DR_TAIL2, DR_HEAD, DR_HEAD + 1
              .byte DR_TAIL0 | MIRRORED, DR_TAIL1 | MIRRORED, DR_TAIL2 | MIRRORED, DR_HEAD | MIRRORED, (DR_HEAD + 1) | MIRRORED
              .byte DR_HALF_L, DR_HALF_R, DR_FRONT, DR_FRONT | MIRRORED, DR_HALF_R | MIRRORED, DR_HALF_L | MIRRORED
blaze:        .byte %01000101, %10110110, %01111011, %11011110, %01111101, %11110110, %10111101, %01101010
              .byte %00100010, %01010100, %10101011, %01011010, %11010110, %00111001, %01010100, %00100100
IDLE_TIME = MENU_FRAMES                 ; 15 seconds
GAME_TIME = 2000                        ; 40 after a game
.proc show_table
        pha
        jsr take_shape
        jsr blank                       ; dark; the game's interrupts go on with the music
        jsr clear_field                 ; (into the copy of the still picture, too)
        lda #1
        jsr stars_speed
        jsr behind
; both sides of the dragon, 16 pictures as sprites. The place of the unpacked one is free then
        .assert (CHARSET + SPR_LIVE * 64) .mod 256 = 0, error, "SPR_LIVE has to begin a page"
        ldx #0
:       stx shape_here
        txa
        ror
        ror
        ror
        and #$c0
        sta tmp
        txa
        lsr
        lsr
        clc
        adc #>(CHARSET + SPR_LIVE * 64)
        tay
        lda dragon_pics,x
        ldx tmp
        jsr copy_dragon
        ldx shape_here
        inx
        cpx #16
        bne :-
        stx shape_here                  ; (none)
        ldx #0                          ; the pieces to their places; first what lies where our characters will be
:       ldy #0
        jsr piece
        cpx #PIECE_D2
        bne :-
        ldx #0                          ; the last one has to wait until the letters are there, but our characters will lie over it:
:       lda __SHOWD2_LOAD__,x           ; to where SHOWB has been
        sta WAITS,x
        inx
        bne :-
        jsr front_again
        ldx #0
        jsr wipe
        pla
        sta mode
        ldy #0                          ; our characters
        sty p
        lda #>OUR_SET
        sta p+1
        tya
        ldx #8
:       sta (p),y
        iny
        bne :-
        inc p+1
        dex
        bne :-
        ldx #2 * HALF - 1
        lda #$ff
:       sta m_y,x
        sta m_next,x
        dex
        bpl :-
        ldx #CH_STAR_END * 8 - 1
:       lda CHARSET,x
        sta OUR_SET,x
        dex
        bne :-
        ldx #15
:       lda blaze,x
        sta OUR_SET + CH_BLAZE * 8,x
        dex
        bpl :-
        lda #$ff
        sta nm_rest                     ; not before all lines have been written
        ldx #NODS-1
:       sta nd_line,x
        dex
        bpl :-
        ldx #NO
        stx objects
        dex
:       lda #$ff
        sta d_y,x
        txa
        sta order,x
        dex
        bpl :-
        ldx #LINES_ - 1
:       lda #SCROLL + 8
        sta sh_now,x
        sta sh_next,x
        lda #PER_LINE
        sta letters_in,x
        dex
        bpl :-
        lda #LINES_
        sta warm_line
        sta warm_line+1
        sta warm_line+2
        sta burn_line

        lda #1                          ; --- the entries ---
entry:  sta ln
        ldy #0
        sty lt
        jsr digit_                      ; the place
        ldx ln
        lda table_draw::times_9 - 1,x
        tax
:       lda table,x
        stx save_x
        pha
        beq :+                          ; how far does the name go?
        lda lt
        asl
        asl
        asl
        adc #4 * 5 + 20                 ; its column is 5 + 2 * lt
        ldy ln
        sta name_end,y
:       pla
        jsr letter_
        ldx save_x
        inx
        lda lt
        cmp #NAME + 1
        bcc :--
        inx                             ; the score, last byte first
        inx
        stx save_x
        lda #3
        sta count
:       ldx save_x
        lda table,x
        lsr
        lsr
        lsr
        lsr
        jsr digit_
        ldx save_x
        lda table,x
        and #15
        jsr digit_
        dec save_x
        dec count
        bne :-
        lda ln
        clc
        adc #1
        cmp #LINES_
        bcc entry
        jsr heading

        lda #$ff                        ; --- whose name flies? --- (hs_full does the rest, as soon as it is there)
        sta own
        ldx #0
        lda last_entry
        bmi :++                         ; job_line = 0: they take turns
        ldy #NAME
        sty job_end
        sec
:       inx                             ; / 9
        sbc #ENTRY
        bcs :-
        stx job_line
:
        ldx #0                          ; now that all letters are there: over the last ones of the language
:       lda WAITS,x
        sta __SHOWD2_RUN__,x
        inx
        bne :-
        lda #<fire_pictures
        sta lz_src
        lda #>fire_pictures
        sta lz_src+1
        lda #<(CHARSET + SPR_FIRE * 64)
        sta lz_dst
        lda #>(CHARSET + SPR_FIRE * 64)
        sta lz_dst+1
:       jsr lz_token
        bcc :-

        lda mode                        ; --- how does it begin? ---
        beq at_once
        lda #MUSIC_WIN
        sei
        jsr music_part
        cli
        ldx #<GAME_TIME
        ldy #>GAME_TIME
        lda mode
        lsr
        bcc time                        ; 1: it does not end by itself
        ldx #0
        ldy #0
        beq time                        ; always
at_once:
        lda #2
        sta act
        jsr no_dragon
        ldx #LINES_ - 1
all:    stx ln
        inc line_ready,x
        lda letters_in,x
        sta lt
:       dec lt
        bmi :+
        jsr letter_show
        jsr own_paint
        jmp :-
:       ldx ln
        dex
        bpl all
        ldx #<IDLE_TIME
        ldy #>IDLE_TIME
time:   stx time_left
        sty time_left+1
                                        ; (here and not in SHOWA: that is a block less on the disk)
        sei
        lda #<show_irq
        sta $fffe
        lda #>show_irq
        sta $ffff
        lda #$0b                        ; (dark; DISK_LINE may have left the ninth bit of the next line there)
        sta $d011
        sta screen_
.ifdef CART
        lda #ITEM_SHOW1                 ; late_ brings it. (Not before take_shape, which may need the ROM, too)
        ldx #<SHOW_CODE
        ldy #>SHOW_CODE
        jsr cart_find
.endif
        ldx #EVENTS_ - 1                ; the first event is "the next picture"
        stx s_at
        lda #251
        sta s_line
        sta $d012
        lda #$ff
        sta m_line
        lda set_bits+1
        sta $d018
        ldx #1
        stx ready                       ; an empty picture to begin with
        stx $d019
        cli
        jmp show_begins
digit_: clc                             ; A = 0 to 9
        adc #CH_0
letter_: jsr set_letter                 ; A = character
        inc lt
        rts
.endproc

.proc heading                           ; best_text: blanks, up to 17 letters, blanks; the last one has bit 7
        ldx #$ff
:       inx
        lda best_text,x
        beq :-
        stx first_
        ldx #24
:       dex
        lda best_text,x
        asl
        beq :-
        txa
        sec
        sbc first_
        tax
        inx
        stx letters_in
        txa                             ; in the middle, two columns for each
        eor #$ff
        sec
        adc #20
        sta head_col
        asl
        asl
        adc #14
        sta head_left
        lda letters_in
        asl
        asl
        asl
        adc head_left
        sbc #1
        sta name_end
        lda #0
        sta ln
        sta lt
:       jsr code
        beq :+                          ; a blank
        jsr set_letter
        lda save
        beq tiny                        ; too many different letters in all these names
:       inc lt
        lda lt
        cmp letters_in
        bcc :--
        rts
tiny:   ldx #39                         ; so the heading stays small and nobody touches it
        lda #0
:       sta map,x
        dex
        bpl :-
        sta lt
        lda letters_in
        lsr
        eor #$ff
        sec
        adc #20 + 2 * 40
        sta place
next:   jsr code
        ldx #q
        ldy #>CHARSET
        jsr by8
        lda lt                          ; characters 255, 254 ... : the entries do not need so many
        eor #$ff
        ldx place
        sta SCREEN,x
        inc place
        ldx #p
        ldy #>OUR_SET
        jsr by8
        ldy #7
:       lda (q),y
        sta (p),y
        dey
        bpl :-
        inc lt
        lda lt
        cmp letters_in
        bcc next
        ldx #39
        lda #7
:       sta COLOURS + 80,x
        dex
        bpl :-
        lda #0
        sta letters_in
        sta head_left
        sta name_end
        rts
code:   lda first_                      ; its letter lt: A = tmp+3 = character
        clc
        adc lt
        tax
        lda best_text,x
        and #$7f
        jsr letter
        sta tmp+3
        cmp #0
        rts
first_: .byte 0
place:  .byte 0
.endproc
fire_pictures: .incbin "show-fire.bin"

; ---------------------------------------------------------------------------
; The loop, and the end
; ---------------------------------------------------------------------------
.segment "SHOWD1"
; What lies in the first piece's file and runs somewhere else: X = one of these to its place, Y = 0, or back to where it has come from, Y = 2.
; X = the next one then. (jsr behind first)
.proc piece
        sty tmp
:       lda pieces,x                    ; p = from, q = to, or the other way round
        sta p,y
        inx
        iny
        tya
        and #3
        tay
        cpy tmp
        bne :-
        lda pieces,x
        sta tmp
        lda pieces + 1,x
        sta tmp+1
        inx
        inx
        ldy #0
next:   lda tmp                         ; as many bytes as tmp says
        bne :+
        lda tmp+1
        beq out
        dec tmp+1
:       dec tmp
        lda (p),y
        sta (q),y
        iny
        bne next
        inc p+1
        inc q+1
        bne next                        ; always
out:    rts
.endproc
.assert q = p + 2, error, "p and q must follow each other"
pieces:       .word __SHOWB_LOAD__, __SHOWB_RUN__, __SHOWB_SIZE__
              .word __SHOWC_LOAD__, __SHOWC_RUN__, __SHOWC_SIZE__
              .word __SHOWD3_LOAD__, __SHOWD3_RUN__, __SHOWD3_SIZE__
PIECE_D2 = * - pieces
              .word __SHOWD2_LOAD__, __SHOWD2_RUN__, __SHOWD2_SIZE__
PIECES_END = * - pieces
WAITS = (__SHOWB_LOAD__ + $ff) & $ff00
.assert __SHOWD2_SIZE__ = $100, lderror, "it has to be one page"
.ifndef CART
.import __SHOW1_LOAD__, __SHOW1_SIZE__
.assert __SHOW1_LOAD__ >= OUR_SET + $800, lderror, "our characters would lie over SHOW1"
.assert __SHOW1_LOAD__ + __SHOW1_SIZE__ <= SHOW_REST - 2 + AGAIN_BLOCKS * 254, lderror, "more blocks, please"
.endif
.segment "SHOWB"
.proc show_begins
loop:   lda ready
        beq now
        lda rest
        beq loop
        jsr hs_idle
        jmp loop
now:
.ifdef CART
        jsr cart_input                  ; (its function keys are for the menu)
.else
        jsr read_input
.endif
        lda f7_hit
        ora stop_key
        bne over
        lda mode
        bne button                      ; it stays until somebody says so
        jsr anybody
        bne over
        beq time
button: lda pressed
        ora pressed+1
        and #16
        bne over
time:   lda time_left+1
        ora time_left
        beq :++
        lda time_left
        bne :+
        dec time_left+1
:       dec time_left
        bne :+
        lda time_left+1
        beq over
:
        jsr hs_frame
        lda #$1b                        ; (dark until the first picture is complete)
        sta screen_                     ; ($d011 and $d015 belong to the interrupts: see new_picture)
        bne loop                        ; always

over:   sei
        jsr blank
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        ldx #0
        stx event
        stx ready
        lda ev_line
        sta $d012
        cli
.ifdef CART
        jsr wipe                        ; the variables are those of the game again
        jsr copy_sets                   ; and the characters
.else
        jsr behind                      ; what has moved goes back to where it was loaded: there it stays until a round begins
        ldx #0
:       ldy #2
        jsr piece
        cpx #PIECES_END
        bne :-
        jsr front_again
        lda own                         ; have there been letters over the rest, SHOW1? Then the first blocks of that file have to come from the disk
        bmi :+                          ; again: see table_half and disk_end in disk.s. (Before: the second piece may still be on its way)
        lda #>(SHOW_REST - 2 + AGAIN_BLOCKS * 254)
        sta disk_end
        lda #$80
        sta table_half
        lda #NOTHING
        sta disk_have
:       ldx #0
        jsr wipe                        ; the variables are those of the game again
.endif
        txa                             ; the live sprites have to be drawn again (menu_open clears those behind them)
:       sta CHARSET + SPR_LIVE * 64,x
        sta CHARSET + SPR_LIVE * 64 + $100,x
        inx
        bne :-
        ldx #3
        lda #$ff
:       sta live_id,x
        sta live_old,x
        dex
        bpl :-
        lda #SPR_HUD                    ; empty ones, until the game has its own
        ldx #2 * HALF - 1
:       sta b_ptr,x
        dex
        bpl :-
        sta la_ptr
        sta la_ptr+1
        sta la_ptr+2
        rts
.endproc

.proc wipe                              ; X = 0, too
        txa
:       sta r_kind,x
        sta r_kind + $100,x
        sta r_kind + 20 * ROCKS - $100,x
        sta LAST_ROOM,x
        sta LAST_ROOM + 330 - $100,x
        inx
        bne :-
:       sta bm_path,x
        sta warmth,x
        inx
        cpx #160
        bcc :-
        ldx #0
:       sta hud_shown,x
        inx
        cpx #48 + TALLY_SIZE
        bcc :-
        ldx #31
:       sta so_x,x
        dex
        bpl :-
        ldx #players - ship_xl - 1
:       sta ship_xl,x
        dex
        bpl :-
        inx
        rts
.endproc

.proc hs_frame
        lda rest
.ifdef CART
        beq :+
.else
        bne all
        lda disk_have                   ; has it come?
        cmp #FILE_TABLE
        bne :+
        inc rest
.endif
all:    jmp hs_full
:       lda #$34                        ; no: the first piece alone
        sta $01
        jsr director
        jsr dragon_move
        jsr puffs_move
        jsr sprites_done
        jsr sparks_draw
        jsr warm_draw
        lda ready
        beq :+
        jmp stars_update
:       rts
.endproc
.proc sprites_done
        jsr hs_build
        lda #$35
        sta $01
        lda $d012
        sta busy
        lda $d011
        sta busy+1
        inc ready                       ; from here on only characters: they may take some of the next picture's time
        rts
.endproc
.segment "SHOWA"
.proc hs_full                           ; one picture with everything
        lda own
        bpl :++
        inc job_phase
        lda job_line
        bne :+
        lda #LINES_ - 1
        sta own
        jsr line_after
:       jsr name_turn
:
; characters <-> sprites: belongs to the picture that has just begun
        ldx #NAME-1
swap:   lda l_away,x
        cmp #2
        beq swapped
        cmp l_shown,x
        beq swapped
        sta l_shown,x
        stx save_x
        ldy own
        sty ln
        inx
        stx lt
        cmp #0
        beq swap_in
        jsr nod_stop
        lda #0
        jsr letter_put
        jmp :+
swap_in:  jsr letter_show
        jsr own_paint
:       ldx save_x
swapped:   dex
        bpl swap
        lda l_home                      ; one has just sat down: it nods, and so do its neighbours
        beq hs_next
        sta lt
        sta l_down
        lda #0
        sta l_home
        lda own
        sta ln
        lda #$ff
        sta sy
        lda #1
        sta force
        jsr hit_later
hs_next:
        lda #$34                        ; (not "behind": show_irq looks after itself)
        sta $01
        jsr director                    ; the next one: first the sprites, they have to be ready in time
        jsr rocks_move
        lda #$35
        sta $01
        lda $d012                       ; (not when time is short: in the next frame but one they still touch)
        cmp #90
        bcc :+
        cmp #251
        bcc :++
:       jsr rocks_meet
:       lda #$34                        ; (not "behind": show_irq looks after itself)
        sta $01
        jsr letters_move
        jsr dragon_move
        jsr puffs_move
; trembling: the fine scroll of the next picture
        ldx #LINES_ - 1
shakes:   lda #0
        ldy sh_t,x
        beq no_shake
        inc sh_t,x
        lda sh_soft,x
        cmp #1                          ; carry: only half as much
        lda trembles-1,y
        bcc :+
        cmp #$80
        ror
:       cpy #TREMBLES
        bcc no_shake
        pha
        lda #0
        sta sh_t,x
        pla
no_shake:  clc
        adc #SCROLL + 8
        sta sh_next,x
        dex
        bpl shakes
        jsr sprites_done
        jsr hits
        jsr sparks_draw
        jsr flash_draw
        jsr nods_draw
        jsr warm_draw
        lda ready
        beq hs_done
; the first name in running gold
        lda line_ready + 1
        beq gold_done
        lda fl_r + 1                    ; the light of a blow goes first
        bne gold_done
        lda frame
        lsr
        bcc gold_done
        dec gold_at
        ldx #1
        stx ln
        jsr line_pointers
        ldy #7                          ; the name's columns
gold:   lda map + 40,y
        beq no_gold
        tya
        clc
        adc gold_at
        and #15
        tax
        lda gold_top,x
        sta (pc),y
        tya
        clc
        adc #40
        tay
        lda gold_low,x
        sta (pc),y
        tya
        sbc #39                         ; carry is clear
        tay
no_gold:   iny
        cpy #7 + 2 * NAME
        bcc gold
gold_done: jmp stars_update
hs_done: rts
.endproc
