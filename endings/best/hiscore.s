; ---------------------------------------------------------------------------
; The five best, as a show: letters twice as large, rocks, fire and a name that goes for a walk.
; One source, three programs (make best-b1 best-b3 best-mix); they differ by these symbols:
;   FIRE     1 = a dragon burns the lines in, one after the other; 0 = they are swept in
;   BOUNCE   1 = rocks bounce off the lines and off each other; 0 = they drift by behind the letters
;   SCATTER  1 = the own name flies apart when it is hit; 0 = its letters circle around the table on a wave
;   VICTORY  which tune best.s starts: 1 = that of the victory, 0 = that of the menu
;
; Written to be moved into the game (src/game/table.s): it uses the game's sprites at the game's places, its stars,
; its table format, and only memory that the game does not need while a table is on the screen (see best.s).
; From outside: hs_open, hs_frame (once for every picture), hs_idle (in the time that is left), hs_irq, hs_sound.
;
; How it works
;   Letters    four characters each, made at the start from the game's own letters. A line trembles by the fine scroll,
;              a letter that nods has characters of its own meanwhile (NODS of them at a time).
;   Sprites    NO objects in any order; sorted by height and dealt out to the eight real sprites, a real one is used again
;              as soon as its old picture has ended. "crowd" keeps rocks away from places where a ninth would be needed.
;   Letters that fly  are sprites, 16 angles each, turned by hs_idle while other things happen.
;   Sparks     single characters with a dot in them, only where the screen is empty.
; ---------------------------------------------------------------------------

LINES_   = 6                    ; heading and five entries
OWN      = 4                    ; the player's own line (in the game: from table_place)
PER_LINE = 13                   ; letters: place, six of the name, six digits
NAME     = 6

NR       = 10                   ; objects: rocks,
O_LETTER = NR                   ; the letters of the name,
O_DRAGON = O_LETTER + NAME      ; tail, head, two pieces of fire,
O_PUFF   = O_DRAGON + 4         ; clouds of smoke
PUFFS    = 2
NO       = O_PUFF + PUFFS
HALF     = 32                   ; size of one half of the buffers; must be more than NO

NSP      = 10                   ; sparks
NODS     = 8                    ; letters that nod at the same time

; characters: blank, the game's stars, then ours
CH_SPARK = CH_STAR_END
CH_NOD   = CH_SPARK + NSP       ; four high, two wide, column by column
CH_BLAZE = CH_NOD + NODS * 8    ; two pictures of flames
CH_BIG   = CH_BLAZE + 2         ; the large letters: upper left, lower left, upper right, lower right
SPARK_DATA = CHARSET + CH_SPARK * 8
NOD_DATA = CHARSET + CH_NOD * 8

LETTER_SPRITES = $4800          ; 16 angles for each letter of the name
LETTER_PTR = (LETTER_SPRITES - CHARSET) / 64
TO_COLOURS = (>SCREEN) ^ (>COLOURS)

SCROLL   = 4                    ; where a line stands that does not tremble
TOP_ROW  = 1                    ; of the heading
FIRST_ROW = 5                   ; of the entries, four rows each

; Places of things that fly: x in 2-pixel units with a fraction, as in the game; 12 = left edge of the picture.
; y of a rock: line of the picture + 40, so that ((y - 40) and 31) is its place between two lines of the table.
X_LEFT   = 8                    ; just outside
X_RIGHT  = 178
Y_END    = 245

; bits of d_flag; bit 0 is the ninth bit of x
FLAG_MULTI = 2                  ; three colours
FLAG_BEHIND = 4                 ; behind the characters (only where rocks do not bounce)

.segment "ZEROPAGE": zeropage
hs_front:     .res 1            ; the half that is on the screen, 0 or HALF
hs_ready:     .res 1            ; the next picture is complete
m_at:         .res 1            ; interrupt: next entry of the buffer
m_line:       .res 1            ;            and its raster line
s_at:         .res 1            ; interrupt: next fixed event
s_line:       .res 1
irq_line:     .res 1
ln:           .res 1            ; line of the table
lt:           .res 1            ; letter in it
pc:           .res 2            ; colours
ct:           .res 1            ; colour of the upper and
cb:           .res 1            ; lower half
save:         .res 1
save2:        .res 1
cx:           .res 1            ; a rock's middle
dx:           .res 1            ; its distance from a line in pixels
dy:           .res 1
sx:           .res 1            ; on which side: 1, 0, $ff
sy:           .res 1
rad:          .res 1
rel:          .res 1
bx0:          .res 1
bx1:          .res 1
force:        .res 1
mf:           .res 1            ; smul
mq:           .res 1
ms:           .res 1
bit_:         .res 1            ; hs_build
run_msb:      .res 1
run_mc:       .res 1
run_pri:      .res 1
gl:           .res 2            ; the letter that is being turned
gr:           .res 2
jd:           .res 2
wu:           .res 2
wv:           .res 2
jb:           .res 3
jm:           .res 1
jn:           .res 1
rx:           .res 4            ; random numbers

.segment "HSBSS"
.import __HSBSS_RUN__, __HSBSS_SIZE__
; two halves: one for the interrupts, one being written
m_x:          .res 2 * HALF
m_y:          .res 2 * HALF
m_ptr:        .res 2 * HALF
m_col:        .res 2 * HALF
m_msb:        .res 2 * HALF
m_mc:         .res 2 * HALF
.if .not BOUNCE
m_pri:        .res 2 * HALF
.endif
m_next:       .res 2 * HALF     ; raster line on which this entry has to be written, $ff = no more
f_msb:        .res 2 * HALF     ; (only two bytes of each are used)
f_mc          = f_msb + 1
f_pri         = f_msb + 2
; objects: a picture at a place
d_x:          .res NO
d_y:          .res NO           ; $ff = not there
d_ptr:        .res NO
d_col:        .res NO
d_flag:       .res NO
order:        .res NO
objects:      .res 1            ; so many of them are in use
slot_flag:    .res 8            ; d_flag of what the eight real sprites show
; rocks
r_on:         .res NR           ; 0 = none, 1 = flies, more = breaks
r_xl:         .res NR
r_xh:         .res NR
r_yl:         .res NR
r_yh:         .res NR
r_vxl:        .res NR
r_vxh:        .res NR
r_vyl:        .res NR
r_vyh:        .res NR
r_kind:       .res NR
r_frame:      .res NR
r_tick:       .res NR
r_step:       .res NR
r_spin:       .res NR
r_wait:       .res NR           ; frames until it may knock again
; sparks: places in 1/32 pixels, so the high byte is the column or row
sp_t:         .res NSP
sp_xl:        .res NSP
sp_xh:        .res NSP
sp_yl:        .res NSP
sp_yh:        .res NSP
sp_vx:        .res NSP
sp_vy:        .res NSP
sp_g:         .res NSP          ; pulls down, or up
sp_ramp:      .res NSP
sp_at:        .res NSP          ; its byte in SPARK_DATA, $ff = not drawn
sp_cl:        .res NSP
sp_ch:        .res NSP
sp_back:      .res NSP          ; colour of the row
sp_next:      .res 1
; letters that nod
nd_line:      .res NODS         ; $ff = free
nd_lt:        .res NODS
nd_wait:      .res NODS
nd_t:         .res NODS         ; place in nod_lines
nd_sign:      .res NODS
nd_shown:     .res NODS         ; 1 = its characters are on the screen
nd_off:       .res NODS
nd_from_lo:   .res NODS
nd_from_hi:   .res NODS
nd_cl:        .res NODS         ; the upper left one of its cells
nd_ch:        .res NODS
; lines
map:          .res LINES_ * 40  ; upper character of every cell, 0 = blank
letter_ch:    .res LINES_ * PER_LINE
name_end:     .res LINES_       ; right end of the name
line_ready:   .res LINES_       ; rocks bounce off it
fl_r:         .res LINES_       ; the light that runs along a line: how far it is, 0 = none
fl_c:         .res LINES_       ; and where it has begun
sh_t:         .res LINES_       ; trembling: place in "trembles" + 1
sh_soft:      .res LINES_
sh_next:      .res LINES_
sh_now:       .res LINES_
heat:         .res 80           ; two lines at a time: 0 = cold, 1.. = how far a column has cooled
heat_line:    .res 2
heat_left:    .res 2            ; columns that are still hot
heat_done:    .res 2            ; 1 = all of its columns have been lit
heat_turn:    .res 1
burn_line:    .res 1            ; the line that is being lit, LINES_ = all done
burn_col:     .res 1
burn_to:      .res 1
burn_left:    .res 1            ; 1 = to the left
big_count:    .res 1            ; large letters that have been made
big_code:     .res 40
; the own name
nm_state:     .res 1            ; 0 = at home, 1 = about to leave, 2 = away
nm_rest:      .res 1            ; frames until it may leave again
nm_wait:      .res 1            ; ... and until it leaves without being asked, in steps of 4
nm_x:         .res 1
nm_y:         .res 1
l_way:        .res NAME
l_t:          .res NAME
l_vx:         .res NAME
l_vy:         .res NAME
l_turn:       .res NAME
l_spin:       .res NAME
l_away:       .res NAME         ; 0 = characters, 1 = sprite, 2 = there is no letter
l_shown:      .res NAME         ; as the screen has it
l_flash:      .res NAME
wave_at:      .res 1
; the dragon
dr_state:     .res 1            ; 0 = not there, 1 = flies, 2 = turns round
dr_left:      .res 1
dr_xl:        .res 1
dr_xh:        .res 1            ; 32 more than other places
dr_vl:        .res 1
dr_vh:        .res 1
dr_y:         .res 1
dr_t:         .res 1
dr_fire:      .res 1            ; frames since it has opened its mouth, 0 = shut
flip_at:      .res 1            ; pictures of the fire still to be mirrored
pf_t:         .res PUFFS
pf_x:         .res PUFFS
pf_y:         .res PUFFS
pf_next:      .res 1
; turning letters
job_letter:   .res 1            ; NAME = done
job_angle:    .res 1
job_row:      .res 1
job_u:        .res 2
job_v:        .res 2
next_rock:    .res 1
rock_count:   .res 1
gold_at:      .res 1
clock2:       .res 1
; sound
knock:        .res 1            ; wanted: line + 1
kn_t:         .res 1
kn_note:      .res 1
roar:         .res 1            ; 1 = fire
roar_at:      .res 1
burst_:       .res 1            ; rocks that break: for music_boom
; for the tests
lost:         .res 1            ; pictures that came late
dropped:      .res 1            ; sprites for which there was no room
busy:         .res 1            ; raster line / 2 at which the last picture was ready
job_ready:    .res 1            ; 1 = all letters have been turned

.segment "HSDATA"
line_row:     .byte TOP_ROW
              .repeat LINES_ - 1, i
              .byte FIRST_ROW + 4 * i
              .endrepeat
times_40:     .repeat LINES_, i
              .byte i * 40
              .endrepeat
times_13:     .repeat LINES_, i
              .byte i * PER_LINE
              .endrepeat
letters_in:   .byte 12, 13, 13, 13, 13, 13
col_table:    .byte 13, 0, 0, 0, 0, 0   ; where the line's columns begin in "cols"
cols:         .byte 4, 7, 9, 11, 13, 15, 17, 23, 25, 27, 29, 31, 33
              .byte 8, 10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 30, 30
bits:         .byte 1, 2, 4, 8, 16, 32, 64, 128
sample:       .byte 128, 64, 32, 16, 8, 4, 2, 1, 128, 64, 32, 16, 8, 4, 2, 1
; colours: upper and lower half of the name, then of place and score
.if FIRE
name_top:     .byte 7, 7, 1, 1, 13, 1
name_low:     .byte 8, 8, 15, 15, 5, 15
rest_top:     .byte 7, 7, 15, 15, 13, 15
rest_low:     .byte 8, 8, 12, 12, 5, 12
.else
name_top:     .byte 3, 7, 1, 1, 13, 1
name_low:     .byte 14, 8, 15, 15, 5, 15
rest_top:     .byte 3, 7, 15, 15, 13, 15
rest_low:     .byte 14, 8, 12, 12, 5, 12
.endif
.include "best/tables.inc"

; Fixed events of a picture: raster line, what. $80 = music, $c0 = the next picture, else twice the line of the table:
; its own fine scroll from here on; + 1 = back to normal behind it.
; (the text of line i begins at raster line 91 + 32 * i, the heading at 59)
sp_line:      .byte PLAY_LINE_A, 51, 77, 83, 109, 115, 141, 147, 173, 179, PLAY_LINE_B, 205, 211, 237, 251
sp_what:      .byte $80, 0, 1, 2, 3, 4, 5, 6, 7, 8, $80, 9, 10, 11, $c0
.assert * - sp_what = sp_what - sp_line, error, "one event for each line, please"
.assert PLAY_LINE_B > 181 && PLAY_LINE_B < 205, error, "the events must be in order"

; how letters cool down: first flames, then colours; the last one is the line's own
heat_colours:
.if FIRE
              .byte 0, 7, 1, 1, 1, 7, 7, 10, 8, 8, 2, 9
.else
              .byte 0, 14, 3, 1, 1, 3
.endif
HEAT_END = * - heat_colours
BLAZES   = 2                    ; so many steps are flames
blaze_top:    .byte CH_BLAZE, CH_BLAZE + 1
blaze_low:    .byte CH_BLAZE + 1, CH_BLAZE

; sparks: colours from the end to the beginning, 4 frames each
ramps:        .byte 9, 9, 2, 8, 8, 7, 7, 1      ; from a rock
              .byte 11, 11, 11, 12, 12, 11, 12, 15 ; smoke
              .byte 9, 2, 8, 8, 10, 7, 7, 1     ; embers
              .byte 6, 14, 14, 3, 3, 13, 1, 1   ; a letter comes home
R_ROCK = 0
R_SMOKE = 8
R_EMBER = 16
R_HOME = 24
dots:         .byte $c0, $60, $30, $18, $0c, $06, $03, $03

; rocks: small, medium, the other medium
k_sprite:     .byte SPR_SMALL, SPR_MEDIUM1, SPR_MEDIUM2, SPR_SMALL
k_frames:     .byte SMALL_FRAMES, MEDIUM1_FRAMES, MEDIUM2_FRAMES, SMALL_FRAMES
k_radius:     .byte 5, 8, 8, 5
k_middle:     .byte 5, 1, 1, 5          ; 10 - line of the picture's middle
rock_ink:     .byte 12, 15, 8, 12, 10, 15, 12, 9

.segment "HISCORE"
; ---------------------------------------------------------------------------
; Interrupts
; ---------------------------------------------------------------------------
hs_irq: pha
        txa
        pha
        tya
        pha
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
        .if .not ::BOUNCE
        lda m_pri,x
        sta $d01b
        .endif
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
irq_next:                               ; what comes first, a sprite or a fixed event?
        lda m_line
        cmp s_line
        bcc :+
        lda s_line
:       sta irq_line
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
        tay
        pla
        tax
        pla
hs_nmi: rti

fixed:  ldx s_at
        lda sp_what,x
        bpl shake
        asl
        bmi new_picture
        jsr next_fixed                  ; the music; sprites may interrupt it
        lda m_line
        cmp s_line
        bcc :+
        lda s_line
:       sta $d012
        cli
        jsr hs_sound
        sei
        jmp irq_next                    ; (if it took longer than expected)

shake:  lsr
        tay
        lda #SCROLL + 8
        bcs :+
        lda sh_now,y
:       sta $d016
        jsr next_fixed
        jmp irq_next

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

new_picture:
        lda hs_ready
        bne :+
        inc lost
        jmp same
:       lda #0
        sta hs_ready
        lda hs_front
        eor #HALF
        sta hs_front
        ldx #LINES_ - 1
:       lda sh_next,x
        sta sh_now,x
        dex
        bpl :-
same:   ldx hs_front                    ; the first eight sprites
        .repeat 8, i
        lda m_y+i,x
        sta $d001 + 2*i
        lda m_x+i,x
        sta $d000 + 2*i
        lda m_ptr+i,x
        sta SPR_PTR + i
        lda m_col+i,x
        sta SPR_COL + i
        .endrepeat
        lda f_msb,x
        sta $d010
        lda f_mc,x
        sta $d01c
        .if .not ::BOUNCE
        lda f_pri,x
        sta $d01b
        .endif
        lda m_next+8,x
        sta m_line
        txa
        clc
        adc #8
        sta m_at
        lda #SCROLL + 8
        sta $d016
        ldx #0
        stx s_at
        lda sp_line
        sta s_line
        inc frame
        cmp m_line
        bcc :+
        lda m_line
:       jmp irq_set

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
        lda dr_fire                     ; the music gets its turn only when the fire burns evenly
        cmp #10
        bcs out
        lda #$16
:       clc                             ; it swells: higher and higher at first
        adc dr_fire
        adc dr_fire
        sta $d408
        lda #$81
        sta $d40b
        lda #$e1
        sta $d40d
        lda #$11
        sta $d40c
out:    rts
.endproc
.segment "HSDATA"
knock_loud: .byte $01, $11, $21, $31, $41, $51, $61, $71, $91, $a1, $c1, $e1, $f1
.assert * - knock_loud = KNOCK_CALLS, error, "one loudness for each call"
; heading and lines ring like a marimba: A5, D5, A4, G4, E4, D4 (an octave higher); they fit both tunes
.define KNOCK_NOTES 29974, 20008, 14987, 13352, 11229, 10004
note_lo:    .lobytes KNOCK_NOTES
note_hi:    .hibytes KNOCK_NOTES
roar_pitch: .byte $13, $1c, 0, $10, $19, 0, $16, $11, 0, $1a, $14, 0, $0f, $18, 0, $12, $1e, 0, $15, $10, 0
ROAR_LEN = * - roar_pitch

.segment "HISCORE"
; ---------------------------------------------------------------------------
; Letters twice as large
; ---------------------------------------------------------------------------
; A = character of the game's font -> A = the first of its four large ones (0 for a blank)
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
        sta big_code,x
        inc big_count
        sta gl                          ; its eight bytes in the font
        lda #0
        sta gl+1
        txa
        asl
        asl
        adc #CH_BIG
        pha
        sta p
        lda #0
        sta p+1
        ldx #3
:       asl gl
        rol gl+1
        asl p
        rol p+1
        dex
        bne :-
        lda gl+1
        clc
        adc #>FONT
        sta gl+1
        lda p+1
        clc
        adc #>CHARSET
        sta p+1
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
        ldx q
        jsr corner
        sta r                           ; upper left
        lda tmp
        ldx q+1
        jsr corner
        jsr weave
        lda tmp+2
        ldx q
        jsr corner
        sta r
        lda tmp+2
        ldx q+1
        jsr corner
        jsr down                        ; the lower one of the two lines
        jsr weave
        jsr down
        lda tmp+1
        sta tmp
        ldy save
        iny
        cpy #8
        bcc row
        pla
        rts
corner: stx r+1                         ; A = above or below, X = beside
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
down:   inc p
        bne :+
        inc p+1
:       rts
weave:  sta r+1                         ; r = left halves of the dots, r+1 = right ones
        ldy #0
        jsr :+
        ldy #16
:       ldx #4
:       asl r
        rol
        asl r+1
        rol
        dex
        bne :-
        sta (p),y
        rts
.endproc

; tmp+3 = character of the font, ln, lt = its place in the table
.proc set_letter
        lda tmp+3
        jsr big_letter
        sta save
        ldx ln
        lda times_13,x
        clc
        adc lt
        tay
        lda save
        sta letter_ch,y
        jsr column                      ; A = column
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
.proc column                            ; of letter lt in line ln: A, Y
        ldx ln
        lda col_table,x
        clc
        adc lt
        tay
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
.proc own_colours                       ; ct, cb of letter lt in line X
        lda lt
        beq rest
        cmp #NAME + 1
        bcs rest
        lda name_top,x
        sta ct
        lda name_low,x
        sta cb
        rts
rest:   lda rest_top,x
        sta ct
        lda rest_low,x
        sta cb
        rts
.endproc

; ---------------------------------------------------------------------------
; Letters that nod: each has 2 x 4 characters of its own meanwhile, one row more above and below
; ---------------------------------------------------------------------------
; ln, lt = the letter, A = strength (0-4), Y = frames to wait, sy = $ff from above, else from below
.proc nod
        sta tmp
        sty tmp+1
        ldx ln
        cpx #OWN
        bne :+
        ldy lt
        beq :+
        cpy #NAME + 1
        bcs :+
        lda l_shown-1,y                 ; not at home
        ora l_away-1,y
        bne out
:       lda times_13,x
        clc
        adc lt
        tay
        lda letter_ch,y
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
:       lda hs_ready                    ; no time left: the others wait for one frame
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
        jmp skip
begin:  sta nd_off,x
        jsr nod_begin
        lda nd_off,x
        jsr nod_picture
        jsr nod_ink
        jmp skip
end:    jsr nod_end
        ldx save
        jmp skip
.endproc

.proc nod_begin                         ; X = which: put its characters on the screen
        inc nd_shown,x
        lda nd_lt,x
        sta lt
        ldy nd_line,x
        sty ln
        clc
        adc times_13,y
        tay
        lda #0                          ; where the letter comes from
        sta nd_from_hi,x
        lda letter_ch,y
        .repeat 3
        asl
        rol nd_from_hi,x
        .endrepeat
        sta nd_from_lo,x
        lda nd_from_hi,x
        adc #>CHARSET
        sta nd_from_hi,x
        jsr line_pointers
        jsr column                      ; the row above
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
        .repeat 8, i                    ; down the left column, then the right one
        ldy #(i & 3) * 40 + (i >> 2)
        sta (p),y
        .if i < 7
        adc #1                          ; carry is clear
        .endif
        .endrepeat
        rts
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
        lda #0                          ; its old picture may stick out by two lines (the letter's first two are empty)
        ldy #16
        sta (q),y
        iny
        sta (q),y
        ldy #48
        sta (q),y
        iny
        sta (q),y
        ldy #15
from2:  lda $ffff,y                     ; the right half: 16 bytes further there, 32 here
to2:    sta $ffff,y
from1:  lda $ffff,y
to1:    sta $ffff,y
        dey
        bpl from2
        rts
.endproc
.segment "HSDATA"
nod_lo:       .repeat NODS, i
              .byte <(NOD_DATA + i * 64)
              .endrepeat
nod_hi:       .repeat NODS, i
              .byte >(NOD_DATA + i * 64)
              .endrepeat
.segment "HISCORE"
.proc nod_ink                           ; X = which: the rows above and below follow the letter's colours
        lda nd_cl,x
        sta pc
        lda nd_ch,x
        eor #TO_COLOURS
        sta pc+1
        .repeat 2, i
        ldy #40 + i
        lda (pc),y
        ldy #0 + i
        sta (pc),y
        ldy #80 + i
        lda (pc),y
        ldy #120 + i
        sta (pc),y
        .endrepeat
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
        lda row_colour-1,y              ; stars again, above ...
        sta tmp
        lda row_colour+2,y              ; ... and below
        sta tmp+1
        lda #0
        tay
        sta (p),y
        iny
        sta (p),y
        ldy #120
        sta (p),y
        iny
        sta (p),y
        lda tmp+1
        sta (pc),y
        dey
        sta (pc),y
        lda tmp
        ldy #0
        sta (pc),y
        iny
        sta (pc),y
        jsr letter_show
out:    rts
.endproc

; the characters of letter lt in line ln
.proc letter_show
        ldx ln
        lda times_13,x
        clc
        adc lt
        tay
        lda letter_ch,y
.endproc
.proc letter_put                        ; A = first of its characters, or 0 to hide it
        sta tmp+3
        jsr line_pointers
        jsr column
        ldx #0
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
        clc
        adc #1
:       sta (p),y
        iny
        lda tmp+3
        beq :+
        clc
        adc #3
:       sta (p),y
        rts
.endproc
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
QUEUE = 4
.segment "HSBSS"
q_n:          .res 1
q_ln:         .res QUEUE
q_lt:         .res QUEUE
q_sy:         .res QUEUE
q_force:      .res QUEUE
.segment "HISCORE"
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
        lda q_lt+1,x
        sta q_lt,x
        lda q_sy+1,x
        sta q_sy,x
        lda q_force+1,x
        sta q_force,x
        inx
        cpx #QUEUE - 1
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
lit:    lda sy
        bne :+
        lda #1                          ; from the side: a full tremble
        sta sh_t,x
        lda force
        sta sh_soft,x
        jmp nods
:       lda sh_t,x
        bne nods
        lda #1
        sta sh_t,x
        sta sh_soft,x
nods:   lda lt                          ; the letter and its neighbours nod, one after the other
        pha
        lda force
        ldy #0
        jsr nod
        .repeat 2, i
        pla
        pha
        clc
        adc #i + 1
        ldx ln
        cmp letters_in,x
        bcs :+
        sta lt
        lda force
        adc #i + 1                      ; carry is clear
        cmp #5
        bcs :+
        ldy #2 * i + 2
        jsr nod
:       pla
        pha
        sec
        sbc #i + 1
        bcc :+
        sta lt
        lda force
        clc
        adc #i + 1
        cmp #5
        bcs :+
        ldy #2 * i + 2
        jsr nod
:
        .endrepeat
        pla
        sta lt
        rts
.endproc

; Trembling: the fine scroll of the next picture
.proc tremble
        ldx #LINES_ - 1
next:   lda #0
        ldy sh_t,x
        beq still
        inc sh_t,x
        lda sh_soft,x
        cmp #1                          ; carry: only half as much
        lda trembles-1,y
        bcc :+
        cmp #$80
        ror
:       cpy #TREMBLES
        bcc still
        pha
        lda #0
        sta sh_t,x
        pla
still:  clc
        adc #SCROLL + 8
        sta sh_next,x
        dex
        bpl next
        rts
.endproc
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
        cpx #OWN
        bne :+
        lda #13
:       sta ct
        lda name_low,x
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
        cmp #PER_LINE + 6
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
        bcc done
        sta tmp
        clc
        adc fl_c,x
        cmp letters_in,x
        bcs :+
        jsr one
        ldx ln
:       lda tmp
        beq done
        lda fl_c,x
        sec
        sbc tmp
        bcc done
one:    sta lt
        lda ct
        bpl :+
        ldx ln
        jsr own_colours
        jsr column
        jsr paint
        lda #$80
        sta ct
        rts
:       jsr column
        jmp paint
done:   rts
.endproc

; The first name in running gold
.proc gold_draw
        lda line_ready + 1
        beq out
        lda fl_r + 1                    ; the light of a blow goes first
        bne out
        lda frame
        lsr
        bcc out
        dec gold_at
        ldx #1
        stx ln
        jsr line_pointers
        ldy #7                          ; the name's columns
next:   lda map + 40,y
        beq skip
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
skip:   iny
        cpy #7 + 2 * NAME
        bcc next
out:    rts
.endproc
.segment "HSDATA"
gold_top:     .byte 7, 7, 7, 1, 1, 1, 7, 7, 7, 7, 8, 8, 8, 7, 7, 7
gold_low:     .byte 8, 8, 7, 7, 1, 7, 7, 8, 8, 8, 9, 9, 9, 8, 8, 8
.segment "HISCORE"

; ---------------------------------------------------------------------------
; Lines appear: burn_col goes along the line burn_line up to burn_to, and what it has passed cools down.
; ---------------------------------------------------------------------------
.proc burn_begin                        ; X = line, burn_left
        stx burn_line
        txa
        and #1
        tay
        txa
        sta heat_line,y
        lda #0
        sta heat_left,y
        sta heat_done,y
        lda #4
        ldx burn_left
        beq :+
        lda #35
:       sta burn_col
        rts
.endproc

.proc burn                              ; light all columns up to burn_to
        lda burn_line
        cmp #LINES_
        bcs out
        ldy burn_col
        lda burn_left
        bne left
        cpy #36
        bcs whole
        cpy burn_to
        bcs out
        inc burn_col
        jmp one
left:   cpy #4
        bcc whole
        cpy burn_to
        bcc out
        beq out
        dec burn_col
one:    sty save
        ldx burn_line
        tya
        clc
        adc times_40,x
        tax
        lda map,x
        beq burn
        lda burn_line
        and #1
        tax
        inc heat_left,x
        cmp #1
        lda save
        bcc :+
        adc #39
:       tax
        lda #1
        sta heat,x
        .if ::FIRE
        jsr ember
        .endif
        jmp burn
whole:  lda burn_line
        and #1
        tax
        lda #1
        sta heat_done,x
out:    rts
.endproc

.if FIRE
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
        sta sp_vy,x
        lda #31
        sta sp_t,x
out:    rts
smoke:  sbc #1
        sta sp_yh,x
        lda #$e0
        sta sp_yl,x
        lda #R_SMOKE
        sta sp_ramp,x
        lda #0
        sta sp_g,x
        lda #<-9
        sta sp_vy,x
        lda #31
        sta sp_t,x
        rts
.endproc
.endif

.proc heat_draw                         ; every column every third frame
        ldx heat_turn
        inx
        cpx #3
        bcc :+
        ldx #0
:       stx heat_turn
        ldx #0
        jsr half
        ldx #1
half:   lda heat_left,x
        beq empty
        stx save2
        lda heat_line,x
        sta ln
        jsr line_pointers
        ldy heat_turn
        ldx save2
        beq :+
        ldx #40
:       txa
        clc
        adc heat_turn
        tax
next:   lda heat,x
        beq cold
        jsr step
cold:   inx
        inx
        inx
        iny
        iny
        iny
        cpy #40
        bcc next
        ldx save2
empty:  lda heat_line,x                 ; cold from end to end?
        cmp #LINES_
        bcs :+
        lda heat_left,x
        bne :+
        lda heat_done,x
        beq :+
        ldy heat_line,x
        lda #1
        sta line_ready,y
        lda #LINES_
        sta heat_line,x
:       rts

step:   stx save                        ; A = how far this column has cooled
        sty tmp+2
        inc heat,x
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
        jsr cell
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
back:   ldy tmp+2
        ldx save
        rts
last:   lda #0
        sta heat,x
        ldx save2
        dec heat_left,x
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
cell:   ldx ln                          ; A = character in the upper row, column Y
        tya
        clc
        adc times_40,x
        tax
        lda map,x
        rts
.endproc

; ---------------------------------------------------------------------------
; Sparks
; ---------------------------------------------------------------------------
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

.proc sparks_draw                       ; each one has a character of its own
        ldx #NSP-1
next:   lda sp_t,x
        bne :+
skip:   dex
        bpl next
out:    rts
:       lda hs_ready                    ; no time left: the others wait for one frame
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
        lda sp_back,x
        sta (p),y
:       ldy sp_at,x
        lda #0
        sta SPARK_DATA,y
        sta SPARK_DATA+1,y
fresh:  dec sp_t,x
        beq gone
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
        bcs gone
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
gone:   lda #0
        sta sp_t,x
hidden: lda #0
        sta sp_ch,x
        jmp skip
on:     tay
        lda row_colour,y
        sta sp_back,x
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
        bcs hidden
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
        adc spark_byte,x                ; carry is clear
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
        bcs :+
        jmp skip
:       lda SPARK_DATA,y
        sta SPARK_DATA+1,y
        jmp skip
.endproc
.segment "HSDATA"
spark_byte:   .repeat NSP, i
              .byte i * 8
              .endrepeat
.segment "HISCORE"

; ---------------------------------------------------------------------------
; Rocks
; ---------------------------------------------------------------------------
.proc rock_new                          ; one more; X = its number, or carry set: there is no place
        ldx #NR-1
:       lda r_on,x
        beq :+
        dex
        bpl :-
        sec
        rts
:       inc r_on,x
        inc rock_count
        jsr random
        and #3
        sta r_kind,x
        jsr random
        and #7
        tay
        lda rock_ink,y
        sta d_col,x
        jsr random
        and #7
        sta r_frame,x
        ldy r_kind,x
        clc
        adc k_sprite,y
        sta d_ptr,x
        jsr random
        and #3
        clc
        adc #1
        sta r_step,x
        jsr random
        ora #1
        and #$81                        ; 1 or -1
        bpl :+
        lda #$ff
:       sta r_spin,x
        lda #0
        sta r_tick,x
        sta r_xl,x
        sta r_yl,x
        sta r_wait,x
        clc
        rts
.endproc

; X = rock: from the edge to the place (cx, tmp+3), which it would reach in 64 or 128 frames
.proc rock_aim
        lda tmp+3
        sec
        sbc r_yh,x
        jsr part
        sta r_vyh,x
        lda tmp
        sta r_vyl,x
        lda cx
        sec
        sbc r_xh,x
        jsr part
        sta r_vxh,x
        lda tmp
        sta r_vxl,x
        rts
part:   ldy #0                          ; A, tmp = difference / 64, or / 128
        sty tmp
        ror                             ; the carry is the sign
        eor #$80
        ror tmp
        cmp #$80
        ror
        ror tmp
        cmp #$80
        ror
        ror tmp
        cmp #$80
        ror
        ror tmp
        cmp #$80
        ror
        ror tmp
        cmp #$80
        ror
        ror tmp
        ldy far
        beq :+
        cmp #$80
        ror
        ror tmp
:       rts
.endproc
.segment "HSBSS"
far:          .res 1            ; 1 = a rock takes 128 frames to its goal, else 64
.segment "HISCORE"

.proc rock_spawn                        ; from any edge towards the table
        jsr rock_new
        bcs out
        jsr random
        sta tmp+1
        and #1
        sta far
        lda tmp+1
        and #6
        bne side
        jsr random                      ; from above
        and #127
        adc #24
        sta r_xh,x
        lda #26
        sta r_yh,x
        jsr random
        and #127
        adc #30
        sta cx
        lda #130
        sta tmp+3
        jmp rock_aim
side:   jsr side_in
        jsr random
        and #127
        adc #60
        sta tmp+3
        jmp rock_aim
out:    rts
.endproc
.proc side_in                           ; X = rock: tmp+1 bit 3 = from the right
        lda tmp+1
        and #8
        beq :+
        lda #X_RIGHT
        sta r_xh,x
        lda #148
        bne :++
:       lda #X_LEFT
        sta r_xh,x
        lda #38
:       sta cx
        jsr random
        lsr
        adc #55
        sta r_yh,x
        rts
.endproc
.proc rock_at_own                       ; straight to the own name
        jsr rock_new
        bcs out
        lda #0
        sta r_kind,x
        sta far
        jsr random
        sta tmp+1
        jsr side_in
        jsr random
        and #31
        adc #OWN_Y - 24
        sta r_yh,x
        lda #74
        sta cx
        lda #OWN_Y - 8
        sta tmp+3
        jmp rock_aim
out:    rts
.endproc
OWN_Y = 40 + 32 * OWN + 24              ; the lower edge of the own line, as a rock's y (40 + line of the picture)

.proc rocks_move
        ldx #NR-1
next:   lda r_on,x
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
        lda r_xl,x
        adc r_vxl,x
        sta r_xl,x
        lda r_xh,x
        adc r_vxh,x
        sta r_xh,x
        clc
        lda r_yl,x
        adc r_vyl,x
        sta r_yl,x
        lda r_yh,x
        adc r_vyh,x
        sta r_yh,x
        txa                             ; the rest for half of them now, for the others in the next frame
        eor frame
        lsr
        bcc shown
        lda r_xh,x
        cmp #X_LEFT
        bcc leave
        cmp #X_RIGHT + 1
        bcs leave
        lda r_yh,x
        cmp #Y_END
        bcs leave
        cmp #24
        bcs stays
leave:  lda #0
        sta r_on,x
        dec rock_count
        jmp none
stays:  dec r_tick,x                    ; it turns
        bpl :+
        lda r_step,x
        sta r_tick,x
        ldy r_kind,x
        lda r_frame,x
        clc
        adc r_spin,x
        bmi under
        cmp k_frames,y
        bcc store
        lda #0
        beq store
under:  sec
        lda k_frames,y
        sbc #1
store:  sta r_frame,x
        clc
        adc k_sprite,y
        sta d_ptr,x
:       lda r_wait,x
        beq :+
        dec r_wait,x
:
        .if ::BOUNCE
        jsr bounce
        .endif
shown:
        ldy r_kind,x
        lda r_yh,x
        clc
        adc k_middle,y
        sta d_y,x
place:  lda r_xl,x                      ; pixels: 2 * x - 12
        asl
        lda r_xh,x
        rol
        bcs :+
        sbc #11                         ; (carry is clear)
        sta d_x,x                       ; at the left edge it is never less than 0
        lda #FLAG_MULTI + (1 - ::BOUNCE) * FLAG_BEHIND
        bne :+++
:       sbc #12
        sta d_x,x
        lda #FLAG_MULTI + (1 - ::BOUNCE) * FLAG_BEHIND
        bcc :+                          ; (it was only just beyond 255)
        ora #1
:
:       sta d_flag,x
        dex
        bmi :+
        jmp next
:       rts
breaks: inc r_on,x                      ; the fire has got it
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
        lda r_yh,x
        sta d_y,x
        jmp place
.endproc

.proc turn_vx
        sec
        lda #0
        sbc r_vxl,x
        sta r_vxl,x
        lda #0
        sbc r_vxh,x
        sta r_vxh,x
        rts
.endproc
.proc turn_vy
        sec
        lda #0
        sbc r_vyl,x
        sta r_vyl,x
        lda #0
        sbc r_vyh,x
        sta r_vyh,x
        rts
.endproc

.if BOUNCE
; Rock X and the line it is at. The lines are boxes: the name with its place, and the score.
BOX_TOP = 9                             ; of the 32 lines from one entry to the next
BOX_END = 22
.proc bounce
        lda r_yh,x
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
        lda r_xh,x
        sta cx
        cpy #0
        bne entry
        lda #46                         ; the heading
        sta bx0
        lda #142
        bne have
no:     rts
entry:  cmp #90
        bcs score
        lda #30
        sta bx0
        lda name_end,y
        cpy #OWN
        bne have
        ldy nm_state
        cpy #2
        bcc have
        lda #37                         ; the name is out: only the number is there
        bne have
score:  lda #106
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
        ldy r_kind,x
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
        jmp :++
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
        eor r_vyh,x
        bpl away                        ; it is leaving already
        lda #0
        sta sx
        jsr speed_y
        jsr turn_vy
        lda r_vyh,x                     ; a little slower every time: so it does not rattle for ever between two lines
        cmp #$80
        ror
        sta tmp+1
        lda r_vyl,x
        ror
        lsr tmp+1
        ror
        lsr tmp+1
        ror
        sta tmp
        lda r_vyl,x
        sec
        sbc tmp
        sta r_vyl,x
        lda tmp+1
        ldy r_vyh,x
        bpl :+
        ora #$f0
:       sta tmp+1
        lda r_vyh,x
        sbc tmp+1
        sta r_vyh,x
        lda rad                         ; out of the line
        sec
        sbc dy
        ldy sy
        bpl :+
        eor #$ff
        clc
        adc #1
:       clc
        adc r_yh,x
        sta r_yh,x
        jmp touched
away:   rts

horizontal:
        lda sx
        eor r_vxh,x
        bpl away
        lda #0
        sta sy
        jsr speed_x
        jsr turn_vx
        jmp touched

inside: lda r_wait,x                    ; the name has come back and here is a rock in its place
        bne :+
        lda #6
        sta r_wait,x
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
        adc r_yh,x
        clc
        adc sy
        sta r_yh,x
        lda r_vyh,x
        eor sy
        bpl away
        jmp turn_vy

corner: lda sx                          ; does it come nearer? (both speeds in pixels)
        eor r_vxh,x
        bmi :+
        lda sy
        eor r_vyh,x
        bpl away
:       lda r_vxl,x                     ; the speeds change places: 2 * x and y
        asl
        sta tmp
        lda r_vxh,x
        rol
        sta tmp+1
        lda r_vyh,x
        cmp #$80
        ror
        sta r_vxh,x
        lda r_vyl,x
        ror
        sta r_vxl,x
        lda tmp
        sta r_vyl,x
        lda tmp+1
        sta r_vyh,x
        lda r_vxh,x                     ; and both lead away from the corner
        eor sx
        bpl :+
        jsr turn_vx
:       lda r_vyh,x
        eor sy
        bpl :+
        jsr turn_vy
:       lda #0
        sta force

touched:
        lda #0                          ; it turns the other way round
        sec
        sbc r_spin,x
        sta r_spin,x
        lda r_wait,x
        bne quiet
        lda force
        cmp #2
        bcs quiet                       ; only grazed
        lda #2
        sta r_wait,x
strike: ldy sx                          ; where they touch
        beq @y
        bmi :+
        lda bx1
        bne :++
:       lda bx0
:       sta cx
@y:     lda r_yh,x
        ldy sy
        beq @set
        bmi :+
        sbc rad
        jmp @set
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
        lda r_vyl,x
        sta tmp
        lda r_vyh,x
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
.proc speed_x
        lda r_vxl,x
        asl
        sta tmp
        lda r_vxh,x
        rol
        jmp speed_of
.endproc

.proc nearest                           ; lt = the letter of line ln that is nearest to cx
        lda cx
        sec
        sbc #14
        lsr
        lsr
        ldy ln
        bne :+
        sbc #8                          ; the heading begins at column 8
        bcs half
        lda #0
        beq set
half:   lsr
        cmp #12
        bcc set
        lda #11
set:    sta lt
        rts
:       cmp #7
        bcs :+
        lda #0
        beq set
:       cmp #21
        bcs :+
        sbc #6                          ; carry is clear: 7
        lsr
        adc #1
        cmp #7
        bcc set
        lda #6
        bne set
:       sbc #23
        bcs :+
        lda #0
:       lsr
        clc
        adc #7
        cmp #13
        bcc set
        lda #12
        bne set
.endproc

.proc own_hit                           ; may the name leave?
        lda ln
        cmp #OWN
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
:       lda d_y,x
        sec
        sbc #HOME_Y - 30
        cmp #60
        bcs :+
        dey
        bmi out
:       dex
        bpl :--
        jsr name_leaves
out:    rts
.endproc

; Two rocks that touch: neighbours in "order"
.proc rocks_meet
        lda frame
        lsr
        bcc go
        rts
go:     ldy #0
next:   ldx order,y
        lda d_y,x
        cmp #$ff
        beq out
        iny
        cpx #NR
        bcs next
        lda r_on,x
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
        lda r_on,y
        cmp #1
        bne out
        lda r_wait,x
        ora r_wait,y
        bne out
        lda r_yh,y                      ; how far?
        sec
        sbc r_yh,x
        sta dy
        bpl :+
        eor #$ff
        adc #1
:       cmp #13
        bcs out
        sta tmp
        lda r_xh,y
        sec
        sbc r_xh,x
        sta dx
        bcs :+
        eor #$ff
        adc #1
:       cmp #7
        bcs out
        asl
        cmp tmp
        bcc upright
        lda r_vxl,y                     ; side by side: do they come nearer?
        cmp r_vxl,x
        lda r_vxh,y
        sbc r_vxh,x
        bvc :+
        eor #$80
:       eor dx
        bpl out
        lda r_vxl,x
        pha
        lda r_vxl,y
        sta r_vxl,x
        pla
        sta r_vxl,y
        lda r_vxh,x
        pha
        lda r_vxh,y
        sta r_vxh,x
        pla
        sta r_vxh,y
        jmp clack
upright:
        lda r_vyl,y
        cmp r_vyl,x
        lda r_vyh,y
        sbc r_vyh,x
        bvc :+
        eor #$80
:       eor dy
        bpl far_
        lda r_vyl,x
        pha
        lda r_vyl,y
        sta r_vyl,x
        pla
        sta r_vyl,y
        lda r_vyh,x
        pha
        lda r_vyh,y
        sta r_vyh,x
        pla
        sta r_vyh,y
clack:  lda #4
        sta r_wait,x
        sta r_wait,y
        lda knock
        bne :+
        lda #1
        sta knock
:       lda r_xh,x                      ; sparks between them
        clc
        adc r_xh,y
        ror
        sta cx
        lda r_yh,x
        clc
        adc r_yh,y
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
.endproc
.endif

; ---------------------------------------------------------------------------
; The own name leaves its line and comes back
; ---------------------------------------------------------------------------
STEPS     = 48                          ; length of "ease"
.if SCATTER
OUT_TIME  = 95                          ; frames until the first letter turns back
BACK_STEP = 7                           ; and between two of them
LEAVE_STEP = 1
.else
OUT_TIME  = 180
BACK_STEP = 13
LEAVE_STEP = 6
.endif

; It is told to go: by a rock (cx, tmp+3 = where it has hit) or because it is time
.proc name_leaves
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
        lda cx
        sta nm_x
        lda tmp+3
        sta nm_y
        lda #WAVE_FROM
        sta wave_at
        rts
.endproc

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
        .repeat 7
        bcc :+
        clc
        adc mf
:       ror
        ror mq
        .endrepeat
        bcc :+
        clc
        adc mf
:       ror
        ror mq
        bit ms
        bpl :+
        pha
        lda #0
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
        inc wave_at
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
        jmp back
:       dey
        beq skip
        lda #STEPS
        sec
        sbc l_t,x
        tay
        lda ease,y
        jmp mixed_
skip:   dex
        bmi :+
        jmp next
:       lda nm_state                    ; are all at home again?
        cmp #2
        bne out
        ldx #NAME-1
:       lda l_way,x
        bne out
        dex
        bpl :-
        lda #0
        sta nm_state
        lda #REST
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
        rts

full:   jsr target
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
        .if ::SCATTER
        lda l_flash,x
        beq :+
        dec l_flash,x
        lda #1
        bne ink
:
        .endif
        txa                             ; a glimmer goes round while they fly
        asl
        asl
        adc wave_at
        and #31
        cmp #3
        lda #13
        bcs :+
        lda #7
:
ink:    sta d_col + O_LETTER,x
        jmp skip

back:   ldy l_t,x
        lda ease-1,y
mixed_: sta mf                          ; how far from home, 0-255
        jsr target                      ; its place out there: bx0, bx1 (fraction), rel = y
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
        sbc #HOME_Y
        jsr smul
        clc
        adc #HOME_Y
        sta d_y + O_LETTER,x
        jsr lean                        ; A = angle, 0-15
        clc
        adc letter_base,x
        sta d_ptr + O_LETTER,x
        ldy l_flash,x
        beq :+
        dec l_flash,x
        lda #1
        bne :++
:       lda #13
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
        .if ::SCATTER                   ; it is out there at once
        inc l_way,x
        lda l_out,x
        sta l_t,x
        .endif
        jmp takes_off
:       rts

takes_off:
        lda #1
        sta l_away,x
        lda #14
        sta l_flash,x
        lda #2
        sta nm_state
        .if ::SCATTER
        jsr thrown
        .endif
        rts

lands:  lda #0
        sta l_away,x
        lda #$ff
        sta d_y + O_LETTER,x
        stx save_x
        lda home_x,x
        clc
        adc #6
        sta cx
        lda #0
        sta sy
        lda #OWN_Y - 2
        sta tmp+3
        lda #4
        ldy #R_HOME
        jsr sparks
        lda #OWN
        sta ln
        lda save_x
        clc
        adc #1
        sta l_home                      ; hs_frame lets the letter nod when its characters are there
        ldx save_x
        rts
.endproc
WAVE_FROM = 92                          ; the place on the wave that is near the name
PAUSE = 6                               ; the line trembles, then they go
REST  = 50                              ; steps of 4 frames at home at least
WAIT  = 40                              ; then the director waits so long for a rock, before he sends one
.segment "HSBSS"
l_home:       .res 1
HOME_Y = 49 + (FIRST_ROW + 4 * (OWN - 1)) * 8
.segment "HSDATA"
l_first:      .repeat NAME, i
              .byte PAUSE + LEAVE_STEP * i
              .endrepeat
home_x:       .repeat NAME, i           ; as a sprite, in 2-pixel units
              .byte 4 * 7 + 11 + 8 * i
              .endrepeat
letter_base:  .repeat NAME, i
              .byte LETTER_PTR + 16 * i
              .endrepeat
l_out:        .repeat NAME, i           ; frames out there
              .byte OUT_TIME + (BACK_STEP - LEAVE_STEP) * i
              .endrepeat
.segment "HISCORE"

.if SCATTER
; Where the letters fly while they are away: each on its own ...
.segment "HSBSS"
o_xl:         .res NAME
o_xh:         .res NAME
o_yl:         .res NAME
o_yh:         .res NAME
.segment "HISCORE"
.segment "HSDATA"
spread:       .byte <-26, <-16, <-6, 6, 16, 26
.assert * - spread = NAME, error, "one for each letter"
.segment "HISCORE"
.proc thrown                            ; letter X: away from the place that was hit
        lda home_x,x
        sta o_xh,x
        sec
        sbc nm_x                        ; (the sprite's middle is 12 pixels = 6 further right, so is every place)
        bcs :+
        cmp #$e0                        ; not too fast
        bcs :++
        lda #$e0
        bne :++                         ; always
:       cmp #$20
        bcc :+
        lda #$1f
:       cmp #$80
        ror
        clc
        adc spread,x                    ; and away from each other
        sta l_vx,x
        jsr random
        and #15
        sec
        sbc #8
        clc
        adc l_vx,x
        sta l_vx,x
        lda #HOME_Y
        sta o_yh,x
        lda #0
        sta o_xl,x
        sta o_yl,x
        sta l_turn,x
        jsr random
        and #31
        adc #30
        sta tmp
        txa                             ; every other one goes up
        lsr
        lda tmp
        bcc :+
        eor #$ff
        adc #0
:       sta l_vy,x
        jsr random
        and #7
        adc #5
        ldy l_vx,x
        bpl :+
        eor #$ff
        adc #1
:       sta l_spin,x
        rts
.endproc
.proc target                            ; one step, then its place
        lda l_way,x
        cmp #3
        bne still
        clc
        lda l_turn,x
        adc l_spin,x
        sta l_turn,x
        lda l_vx,x
        jsr eighth
        adc o_xl,x
        sta o_xl,x
        lda tmp
        adc o_xh,x
        sta o_xh,x
        cmp #14                         ; off the edges of the picture
        bcc :+
        cmp #158
        bcc :++
:       eor l_vx,x                      ; (is it on its way out? bit 7 is set on the right, and below)
        bpl :+
        lda #0
        sec
        sbc l_vx,x
        sta l_vx,x
:       lda l_vy,x
        jsr eighth
        adc o_yl,x
        sta o_yl,x
        lda tmp
        adc o_yh,x
        sta o_yh,x
        cmp #54
        bcc :+
        cmp #224
        bcc still
:       eor l_vy,x
        bpl still
        lda #0
        sec
        sbc l_vy,x
        sta l_vy,x
still:  lda o_xh,x
        sta bx0
        lda o_xl,x
        sta bx1
        lda o_yh,x
        sta rel
        rts
eighth: ldy #0                          ; A / 32 -> tmp, A = fraction; carry is clear
        cmp #$80
        bcc :+
        dey
:       sty tmp
        asl
        rol tmp
        asl
        rol tmp
        asl
        rol tmp
        clc
        rts
.endproc
.proc lean                              ; as it has turned, and on the way home back again
        lda l_way,x
        cmp #4
        lda l_turn,x
        bcc :+
        jsr smul
:       clc
        adc #8
        lsr
        lsr
        lsr
        lsr
        rts
.endproc
.else
; ... or one after the other on the wave
.proc target
        lda wave_at
        sec
        sbc wave_lag,x
        sta path_at
        tay
        lda wave_x,y                    ; 128 = the middle; the sprite is 42 pixels further right
        clc
        adc #42
        ror
        sta bx0
        lda #0
        ror
        sta bx1
        tya
        and #127
        tay
        lda wave_y,y
        sta rel
        rts
.endproc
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
:       lda mf
        lsr
        lsr
        lsr
        lsr
        rts
.endproc
.segment "HSDATA"
wave_lag:     .byte 0, 11, 22, 33, 44, 55
.assert * - wave_lag = NAME, error, "one for each letter"
.segment "HISCORE"
.endif

; characters <-> sprites, at the moment at which the sprites of the last turn are shown
.proc letters_swap
        ldx #NAME-1
next:   lda l_away,x
        cmp #2
        beq skip
        cmp l_shown,x
        beq skip
        sta l_shown,x
        stx save_x
        ldy #OWN
        sty ln
        inx
        stx lt
        cmp #0
        beq comes
        jsr nod_stop
        lda #0
        jsr letter_put
        jmp :+
comes:  jsr letter_show
        ldx #OWN
        jsr own_colours
        jsr column
        jsr paint
:       ldx save_x
skip:   dex
        bpl next
        lda l_home                      ; one has just sat down: it nods, and so do its neighbours
        beq out
        sta lt
        lda #0
        sta l_home
        lda #OWN
        sta ln
        lda #$ff
        sta sy
        lda #1
        sta force
        jsr hit_later
out:    rts
.endproc

; ---------------------------------------------------------------------------
; The dragon that writes. Its x is D_BIAS more than other places, so that it can come from outside.
; ---------------------------------------------------------------------------
.if FIRE
D_BIAS   = 32
D_MAX    = $0340                        ; 6.5 pixels per frame
D_PUSH   = $30
D_WAY    = 28                           ; it needs so much to stop
D_RIGHT  = D_BIAS + 148                 ; it turns round here,
D_LEFT   = D_BIAS + 6                   ; and here
D_GONE   = D_BIAS + 178
TURNS    = 20                           ; frames for turning round
.segment "HSDATA"
turn_down:    .byte 0, 0, 1, 2, 3, 4, 6, 9, 11, 14, 16, 18, 21, 23, 26, 28, 29, 30, 31, 32
.assert * - turn_down = TURNS, error, "one for each frame"
turn_picture: .byte 0, 0, 0, 0, 0, 0, 2, 2, 2, 2, 2, 2, 2, 2, 4, 4, 4, 4, 4, 4
flap_pic:     .byte 0, 1, 2, 1
bob:          .byte 0, 1, 1, 2, 2, 1, 1, 0
fire_near:    .byte 7, 7, 1, 7
fire_far:     .byte 8, 7, 8, 10
swap_pairs:   .repeat 16, i
              .byte ((i & 3) << 2) | (i >> 2)
              .endrepeat
.segment "HISCORE"

.proc dragon_comes
        ldx #1
        stx dr_state
        stx burn_left
        dec burn_left
        jsr burn_begin
        lda #0
        sta dr_left
        sta dr_xl
        sta dr_vh
        lda #<D_MAX
        sta dr_vl
        lda #>D_MAX
        sta dr_vh
        lda #D_BIAS - 18
        sta dr_xh
        lda #LINE_Y + 32
        sta dr_y
        rts
.endproc
LINE_Y = 55                             ; its height is that + 32 * line

.proc dragon_move
        lda #$ff
        ldx #3
:       sta d_y + O_DRAGON,x
        dex
        bpl :-
        ldx dr_state
        bne :+
        stx roar
        rts
:       dex
        beq flies
        jmp turns

flies:  lda dr_left
        bne :+
        lda dr_xh
        cmp #D_RIGHT - D_WAY
        jmp :++
:       lda #D_LEFT + D_WAY
        cmp dr_xh
:       bcc faster
        lda burn_line
        cmp #LINES_ - 1                 ; the last line: it does not stop any more
        beq faster
        lda dr_vl
        sec
        sbc #D_PUSH
        sta dr_vl
        bcs :+
        dec dr_vh
        bpl :+
        lda #0                          ; it stands
        sta dr_vl
        sta dr_vh
        sta dr_t
        lda #2
        sta dr_state
        lda #12
        sta flip_at
:       jmp move
faster: lda dr_vl
        clc
        adc #D_PUSH
        tay
        lda dr_vh
        adc #0
        cmp #>D_MAX
        bcc :+
        cpy #<D_MAX
        bcs move
:       sta dr_vh
        sty dr_vl
move:   lda dr_left
        bne :+
        lda dr_xl
        clc
        adc dr_vl
        sta dr_xl
        lda dr_xh
        adc dr_vh
        sta dr_xh
        cmp #D_GONE
        bcc moved
        lda #0
        sta dr_state
        sta dr_fire
        sta roar
        rts
:       lda dr_xl
        sec
        sbc dr_vl
        sta dr_xl
        lda dr_xh
        sbc dr_vh
        sta dr_xh
moved:  lda heat_line                   ; is there anything left to burn?
        ldx burn_col
        lda dr_left
        beq :+
        cpx #4
        bcs burns
        bcc shut
:       cpx #36
        bcc burns
shut:   lda dr_fire                     ; the mouth shuts, and a cloud comes out
        beq shows
        lda #0
        sta dr_fire
        sta roar
        jsr puff_mouth
        jmp shows
burns:  lda dr_fire
        cmp #20
        bcs :+
        inc dr_fire
:       lda #1
        sta roar
        jsr reach                       ; how far the fire goes: which columns does it light?
        lda dr_left
        bne :+
        lda dr_xh                       ; (2 * x - 46 + reach) / 8
        clc
        adc tmp
        sec
        sbc #23
        bcc none
        lsr
        lsr
        bpl set                         ; always
none:   lda #0
set:    sta burn_to
        jmp burnt
:       lda dr_xh                       ; (2 * x - 98 - reach) / 8
        sec
        sbc #49
        bcc none
        sbc tmp
        bcc none
        lsr
        lsr
        sta burn_to
burnt:  jsr burn
        jsr rocks_burn
shows:  lda dr_xh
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
        lda dr_t                        ; the wings
        clc
        adc #1
        sta dr_t
        lsr
        lsr
        and #3
        tax
        lda flap_pic,x
        sta tmp+2
        ldx #0
        ldy #1
        lda dr_fire
        beq :+
        lda #1
:       sta tmp+1
        lda dr_left
        beq :+
        lda tmp+1
        clc
        adc #SPR_DRAGON + DR_HEAD_L
        jsr piece
        lda tmp+2
        clc
        adc #SPR_DRAGON + DR_TAIL_L
        jmp :++
:       lda tmp+2
        clc
        adc #SPR_DRAGON + DR_TAIL_R
        jsr piece
        lda tmp+1
        clc
        adc #SPR_DRAGON + DR_HEAD_R
:       ldx #1
        jsr piece
        ; --- the fire ---
        lda dr_fire
        beq done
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
        ldy #23                         ; near part: x + 46 or x - 22
        lda dr_left
        beq :+
        ldy #<-11
:       tya
        clc
        adc dr_xh
        sta cx
        lda tmp+1
        ldx #2
        jsr part
        ldy tmp+2
        lda fire_near,y
        sta d_col + O_DRAGON + 2
        lda dr_fire
        cmp #4
        bcc done
        ldy #35
        lda dr_left
        beq :+
        ldy #<-23
:       tya
        clc
        adc dr_xh
        sta cx
        ldy tmp+1
        iny
        tya
        ldx #3
        jsr part
        ldy tmp+2
        lda fire_far,y
        sta d_col + O_DRAGON + 3
done:   rts

turns:  jsr flip_fire
        ldx dr_t
        cpx #TURNS
        bcc :+
        lda dr_left                     ; the next line
        eor #1
        sta dr_left
        sta burn_left
        lda dr_y
        clc
        adc #32
        sta dr_y
        lda #1
        sta dr_state
        ldx burn_line
        inx
        jsr burn_begin
        jmp shows
:       lda dr_y
        clc
        adc turn_down,x
        sta tmp+3
        inc dr_t
        lda turn_picture,x
        ldy dr_left
        beq :+
        eor #$ff                        ; the other way round
        sec
        adc #4
:       clc
        adc #SPR_DRAGON + DR_TURN
        sta tmp+1
        lda dr_xh
        sta cx
        lda tmp+1
        ldx #0
        jsr piece
        ldy tmp+1
        iny
        tya
        ldx #1
piece:  pha                             ; X = 0, 1: left or right half; A = picture
        lda #5
        sta d_col + O_DRAGON,x
        pla
        cpx #0
        beq part
        pha
        lda cx
        clc
        adc #12
        sta cx
        pla
part:   sta d_ptr + O_DRAGON,x          ; at x = 2 * (cx - D_BIAS)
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
:       rts
.endproc

.proc reach                             ; tmp = length of the fire in 2-pixel units
        lda dr_fire
        asl
        cmp #19
        bcc :+
        lda #19
:       sta tmp
        rts
.endproc

.segment "HSDATA"
fire_left:    .byte 0                   ; how the fire is stored now
.segment "HISCORE"
.proc fire_right                        ; as it was in the file, whatever has happened to it
        jsr flip_fire
        lda flip_at
        bne fire_right
        lda fire_left
        beq :+
        lda #12
        sta flip_at
        bne fire_right                  ; always
:       rts
.endproc
.proc flip_fire                         ; half a picture in each frame while it turns
        ldx flip_at
        beq out
        dec flip_at
        bne :+
        lda fire_left
        eor #1
        sta fire_left
:       lda #0
        sta p
        txa                             ; picture (X - 1) / 2
        lsr
        ldy #30 - 3
        bcs :+
        ldy #60
:       sty tmp+1
        adc #0
        clc
        adc #SPR_FIRE - 1 - 128
        lsr
        ror p
        lsr
        ror p
        adc #>CHARSET + $20
        sta p+1
        ldy tmp+1
row:    lda (p),y
        jsr mirror
        pha
        iny
        lda (p),y
        jsr mirror
        sta (p),y
        iny
        lda (p),y
        jsr mirror
        dey
        dey
        sta (p),y
        iny
        iny
        pla
        sta (p),y
        dey
        dey
        dey
        dey
        dey
        bmi out
        cpy #27
        bne row
out:    rts
mirror: pha
        and #15
        tax
        lda swap_pairs,x
        asl
        asl
        asl
        asl
        sta tmp
        pla
        lsr
        lsr
        lsr
        lsr
        tax
        lda swap_pairs,x
        ora tmp
        rts
.endproc

.proc rocks_burn                        ; what flies through the fire, breaks
        jsr reach
        lda dr_xh
        ldy dr_left
        bne :+
        sbc #40                         ; (x of the mouth) - 9
        sta bx0
        clc
        adc tmp
        sta bx1
        jmp :++
:       sec
        sbc #D_BIAS + 31
        sta bx1
        sec
        sbc tmp
        sta bx0
:       ldx #NR-1
next:   lda r_on,x
        cmp #1
        bne no
        lda r_xh,x
        cmp bx0
        bcc no
        cmp bx1
        bcs no
        lda r_yh,x
        sec
        sbc dr_y
        clc
        adc #10
        cmp #28
        bcs no
        lda #4
        sta r_on,x
        ldy r_kind,x
        lda k_boom,y
        ora burst_
        sta burst_
        stx save_x
        lda r_xh,x
        sta cx
        lda r_yh,x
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
.segment "HSDATA"
k_boom:       .byte 1, 2, 2, 1
.segment "HISCORE"

; ---------------------------------------------------------------------------
; Clouds of smoke: the explosion of the game in grey
; ---------------------------------------------------------------------------
.proc puff_mouth
        ldx pf_next
        inx
        cpx #PUFFS
        bcc :+
        ldx #0
:       stx pf_next
        lda #1
        sta pf_t,x
        lda dr_xh
        ldy dr_left
        bne :+
        clc
        adc #19
        bne :++
:       sec
        sbc #7
:       sta pf_x,x
        lda dr_y
        sta pf_y,x
        rts
.endproc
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
.endif

; ---------------------------------------------------------------------------
; Who comes when
; ---------------------------------------------------------------------------
.segment "HSBSS"
act:          .res 1            ; 0 = the heading, 1 = the lines, 2 = the show goes on
act_t:        .res 1
.segment "HISCORE"
ROCKS_HOME = 8                          ; so many at once
.if SCATTER                             ; while the name is out: six sprites are its own
ROCKS_AWAY = 5
.else
ROCKS_AWAY = 6
.endif
.proc director
        inc act_t
        lda act
        bne lines
        lda act_t                       ; the heading, from the left
        cmp #12
        bcc out
        bne :+
        ldx #0
        stx burn_left
        jsr burn_begin
        lda #4
        sta burn_to
:       inc burn_to
        jsr burn
        lda burn_col
        cmp #36
        bcc out
        inc act
        lda #0
        sta act_t
        .if ::FIRE
        jmp dragon_comes
        .else
        ldx #1
        jmp burn_begin
        .endif
out:    rts

lines:  cmp #2
        bcs show
        .if ::FIRE
        lda dr_state                    ; the dragon does it
        beq :+
        lda rock_count                  ; and gets something to shoot at
        cmp #3
        bcs out
        lda act_t
        cmp #46
        bcc out
        lda #0
        sta act_t
        jmp rock_spawn
:
        .else
        lda act_t
        clc
        adc act_t
        adc #4
        sta burn_to
        jsr burn
        lda act_t
        cmp #22
        bcc out
        lda #0
        sta act_t
        ldx burn_line
        inx
        cpx #LINES_
        bcs :+
        jmp burn_begin
:
        .endif
        inc act
        ldx #O_DRAGON                   ; the dragon and its smoke are gone: fewer objects to sort
        stx objects
:       txa
        sta order,x
        dex
        bpl :-
        lda #1
        sta next_rock
        lda #FIRST_REST
        sta nm_rest
        lda #1
        sta nm_wait
        rts

show:   dec next_rock
        bne name
        jsr random
        .if ::BOUNCE
        and #15
        adc #12
        .else
        and #31
        adc #30
        .endif
        sta next_rock
        lda rock_count
        .if ::BOUNCE
        ldy nm_state                    ; (fewer already when it is time for the next departure)
        bne few
        ldy nm_rest
        bne :+
few:    cmp #ROCKS_AWAY
        bcs name
:       cmp #ROCKS_HOME
        .else
        cmp #4
        .endif
        bcs name
        jsr rock_spawn
name:   lda nm_state
        ora nm_rest
        bne enough
        lda job_ready
        beq enough
        lda frame
        and #3
        bne enough
        dec nm_wait
        bne enough
        .if ::BOUNCE
        lda #14                         ; a rock flies there; if that one misses it, another one
        sta nm_wait
        jmp rock_at_own
        .else
        lda #OWN                        ; it goes by itself
        sta ln
        lda #1
        sta lt
        sta sy
        sta force
        jsr hit_later
        jmp name_leaves
        .endif
enough: rts
.endproc
.if BOUNCE
FIRST_REST = 30
.else
FIRST_REST = 12
.endif

; ---------------------------------------------------------------------------
; The objects, sorted by height, become the list for the interrupts
; ---------------------------------------------------------------------------
GAP = 26                                ; lines from one picture of a sprite to its next: 21 and the time for the change
NEAR = 37                               ; so near they are kept apart already
.macro put_sprite                            ; Y = object, X = place in the buffer
        .local same, turn
        lda d_x,y
        sta m_x,x
        lda d_ptr,y
        sta m_ptr,x
        lda d_col,y
        sta m_col,x
        lda d_flag,y                    ; is it like what this sprite has shown before?
        ldy bit_
        cmp slot_flag,y
        beq same
        jsr other
same:   lda run_msb
        sta m_msb,x
        lda run_mc
        sta m_mc,x
        .if .not ::BOUNCE
        lda run_pri
        sta m_pri,x
        .endif
        iny
        cpy #8
        bcc turn
        ldy #0
turn:   sty bit_
.endmacro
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
        sta run_pri
        sta save2                       ; which object
        sta bit_                        ; which sprite
        ldy #7
:       sta slot_flag,y
        dey
        bpl :-
        lda hs_front
        eor #HALF
        tax
        clc
        adc #8
        sta save                        ; the first eight end here
first:  ldy save2
        lda order,y
        tay
        lda d_y,y
        sta m_y,x
        cmp #$ff
        bne :+
        jmp few
:
        put_sprite
        inc save2
        inx
        cpx save
        bcs :+
        jmp first
:
        jsr first_bits
        ldy save2
more:   lda order,y
        tay
        lda d_y,y
        cmp #$ff
        bne :+
        jmp end
:       sta m_y,x
        sec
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
        put_sprite
        inx
no_room:
        inc save2
        ldy save2
        cpy objects
        bcs end
        jmp more
end:    lda #$ff
        sta m_next,x
        rts
few:    lda #$ff
:       sta m_y,x
        inx
        cpx save
        bcc :-
        sta m_next,x
first_bits:
        ldy save
        lda run_msb
        sta f_msb-8,y
        lda run_mc
        sta f_mc-8,y
        lda run_pri
        sta f_pri-8,y
        rts

other:  sta slot_flag,y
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
        .if .not ::BOUNCE
        lsr tmp
        lda run_pri
        ora bits,y
        bcs :+
        eor bits,y
:       sta run_pri
        .endif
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
        bcs letter
        lda r_yh,x
        cmp #Y_END - 1
        bcs turn
        cmp #26
        bcc turn
        bit tmp                         ; one line further (carry is set)
        bmi :+
        adc #0
        bcc :++                         ; always
:       sbc #1
:       sta r_yh,x
turn:   lda r_vyh,x
        eor tmp
        bpl :+
        jmp turn_vy
letter:
        .if ::SCATTER
        txa
        sec
        sbc #O_LETTER
        cmp #NAME
        bcs :+
        tax
        lda l_way,x
        cmp #3
        bne :+
        lda l_vy,x
        eor tmp
        bpl :+
        lda #0
        sec
        sbc l_vy,x
        sta l_vy,x
        .endif
:       rts
.endproc

; ---------------------------------------------------------------------------
; Six letters in 16 angles, made from the large characters while there is time (hs_idle): four angles are calculated dot by
; dot, the others are the same a quarter further round. One call: one line of a picture, less than 2100 cycles.
; ---------------------------------------------------------------------------
.segment "HSDATA"
.define COSINE 256, 237, 181, 98         ; 0, 22.5, 45, 67.5 degrees
.define SINE   0, 98, 181, 237
cosine:       .word COSINE
sine:         .word SINE
; where the upper left dot of the sprite comes from: turned around (12, 10) in the sprite = (6, 9) in the letter
.macro corners c0, c1, c2, c3, s0, s1, s2, s3
u_first:      .word .loword($600 - (23 * c0 + 19 * s0) / 2), .loword($600 - (23 * c1 + 19 * s1) / 2)
              .word .loword($600 - (23 * c2 + 19 * s2) / 2), .loword($600 - (23 * c3 + 19 * s3) / 2)
v_first:      .word .loword($900 + (23 * s0 - 19 * c0) / 2), .loword($900 + (23 * s1 - 19 * c1) / 2)
              .word .loword($900 + (23 * s2 - 19 * c2) / 2), .loword($900 + (23 * s3 - 19 * c3) / 2)
.endmacro
              corners COSINE, SINE
.segment "HISCORE"
.proc hs_idle
        lda job_ready
        beq :+
        rts
:
        lda job_angle
        and #3
        asl
        tax                             ; the angle in its quarter
        lda job_letter
        asl
        asl
        asl
        asl
        ora job_angle
        tay                             ; jd = the picture to be made
        jsr sprite_at
        sta jd+1
        lda p
        sta jd
        lda job_row
        bne line
        ldy #63                         ; a new picture
:       sta (jd),y                      ; (A = 0)
        dey
        bpl :-
        jsr start
line:   lda job_angle
        cmp #4
        bcs quarter
        jmp dots_
; the picture before that a quarter further
quarter:
        lda job_letter
        asl
        asl
        asl
        asl
        ora job_angle
        sec
        sbc #4
        tay
        jsr sprite_at
        lda job_row                     ; its line j becomes column 21 - j
        sta tmp
        asl
        adc tmp
        tay
        .repeat 3, i
        lda (p),y
        sta jb+i
        iny
        .endrepeat
        lda #21
        sec
        sbc tmp
        tax
        and #7
        tay
        lda sample,y
        sta jm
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
        ora jm
        sta (jd),y
:       iny
        iny
        iny
        dex
        bne :--
        jmp row_done

dots_:  lda job_u
        sta wu
        lda job_u+1
        sta wu+1
        lda job_v
        sta wv
        lda job_v+1
        sta wv+1
        lda #0
        sta jm                          ; byte in this line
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
        and sample,x
        cmp #1
        bcs put                         ; (or carry clear: no dot)
        bcc put
right:  lda (gr),y
        and sample,x
        cmp #1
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
        bcc byte
        clc                             ; the next line
        lda job_u
        adc usin
        sta job_u
        lda job_u+1
        adc usin+1
        sta job_u+1
        clc
        lda job_v
        adc ucos
        sta job_v
        lda job_v+1
        adc ucos+1
        sta job_v+1
row_done:
        inc job_row
        lda job_row
        cmp #21
        bcs next_picture
        rts
next_picture:
        lda #0
        sta job_row
        inc job_angle
        lda job_angle
        cmp #16
        bcc :+
        lda #0
        sta job_angle
        inc job_letter
        lda job_letter
        cmp #NAME
        bcc :+
        inc job_ready
:       clc
        rts

start:  ldx job_angle                   ; a new picture
        cpx #4
        bcs :+
        txa
        asl
        tax
        lda cosine,x
        sta ucos
        lda cosine+1,x
        sta ucos+1
        lda sine,x
        sta usin
        lda sine+1,x
        sta usin+1
        lda u_first,x
        sta job_u
        lda u_first+1,x
        sta job_u+1
        lda v_first,x
        sta job_v
        lda v_first+1,x
        sta job_v+1
        ldx job_letter                  ; the letter: left half, right half
        lda letter_ch + OWN * PER_LINE + 1,x
        sta gl
        lda #0
        asl gl
        rol
        asl gl
        rol
        asl gl
        rol
        adc #>CHARSET
        sta gl+1
        sta gr+1
        lda gl
        clc
        adc #16
        sta gr
        bcc :+
        inc gr+1
:       rts

sprite_at:                              ; Y = number: p = its place, A = high byte
        lda #0
        sta p
        tya
        lsr
        ror p
        lsr
        ror p
        clc
        adc #>LETTER_SPRITES
        sta p+1
        rts
.endproc
.segment "HSBSS"
ucos:         .res 2
usin:         .res 2
.segment "HISCORE"

; ---------------------------------------------------------------------------
; Begin, and one picture
; ---------------------------------------------------------------------------
.proc hs_open                           ; interrupts are off, the screen is empty
        .if ::FIRE
        jsr fire_right                  ; (needed when it begins in the middle of the last show)
        .endif
        lda #<__HSBSS_RUN__
        sta p
        lda #>__HSBSS_RUN__
        sta p+1
        ldx #>(__HSBSS_SIZE__ + 255)
        ldy #0
        tya
:       sta (p),y
        iny
        bne :-
        inc p+1
        dex
        bne :-
        lda #$ff
        ldx #2 * HALF - 1
:       sta m_y,x
        sta m_next,x
        dex
        bpl :-
        ldx #NO-1
:       sta d_y,x
        pha
        txa
        sta order,x
        pla
        dex
        bpl :-
        ldx #NO
        stx objects
        ldx #NODS-1
:       sta nd_line,x
        dex
        bpl :-
        ldx #LINES_ - 1
        lda #SCROLL + 8
:       sta sh_now,x
        sta sh_next,x
        dex
        bpl :-
        lda #LINES_
        sta heat_line
        sta heat_line+1
        sta burn_line
        ldx #0                          ; characters: stars from the game, the others empty
        txa
:       sta CHARSET,x
        sta CHARSET+$100,x
        sta CHARSET+$200,x
        sta CHARSET+$300,x
        inx
        bne :-
        ldx #CH_STAR_END * 8 - 1
:       lda FONT,x
        sta CHARSET,x
        dex
        bne :-
        ldx #15
:       lda blaze,x
        sta CHARSET + CH_BLAZE * 8,x
        dex
        bpl :-

        ldx #0                          ; the heading
        stx ln
:       stx lt
        lda heading,x
        sta tmp+3
        jsr set_letter
        ldx lt
        inx
        cpx #12
        bcc :-
        lda #1                          ; the entries
entry:  sta ln
        ldy #0
        sty lt
        clc                             ; the place
        adc #CH_0
        jsr letter
        ldx ln
        lda times_9 - 1,x
        tax
:       lda entries,x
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
        jsr letter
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
        lda entries,x
        lsr
        lsr
        lsr
        lsr
        clc
        adc #CH_0
        jsr letter
        ldx save_x
        lda entries,x
        and #15
        clc
        adc #CH_0
        jsr letter
        dec save_x
        dec count
        bne :-
        lda ln
        clc
        adc #1
        cmp #LINES_
        bcc entry
        ldx #NAME-1                     ; blanks in the own name
:       lda letter_ch + OWN * PER_LINE + 1,x
        bne :+
        lda #2
        sta l_away,x
        sta l_shown,x
:       dex
        bpl :--
        rts
letter: sta tmp+3
        jsr set_letter
        inc lt
        rts
.endproc
.segment "HSDATA"
times_9:      .byte 0, 9, 18, 27, 36
blaze:        .byte %01000101, %10110110, %01111011, %11011110, %01111101, %11110110, %10111101, %01101010
              .byte %00100010, %01010100, %10101011, %01011010, %11010110, %00111001, %01010100, %00100100
.segment "HISCORE"

.proc hs_frame
        jsr letters_swap                ; belongs to the picture that has just begun
        jsr director                    ; the next one: first the sprites, they have to be ready in time
        jsr rocks_move
        .if ::BOUNCE
        lda $d012                       ; (not when time is short: in the next frame but one they still touch)
        cmp #90
        bcc :+
        cmp #251
        bcc :++
:       jsr rocks_meet
:
        .endif
        jsr letters_move
        .if ::FIRE
        jsr dragon_move
        jsr puffs_move
        .endif
        jsr tremble
        jsr hs_build
        lda $d011
        asl
        lda $d012
        ror
        sta busy
        inc hs_ready                    ; from here on only characters: they may take some of the next picture's time
        jsr hits
        jsr sparks_draw
        jsr flash_draw
        jsr nods_draw
        jsr heat_draw
        lda hs_ready
        beq :+
        jsr gold_draw
        jmp stars_update
:       rts
.endproc
