; ---------------------------------------------------------------------------
; Memory: hardware names, zero page, arrays
; ---------------------------------------------------------------------------
SCREEN   = $6000
STILL    = $c800                ; what is behind beams and the front: characters
STILL_COLOURS = $cc00           ; and colours
COLOURS  = $d800
CHARSET  = $4000
SPR_X    = $d000
SPR_MSB  = $d010
SPR_COL  = $d027
SPR_PTR  = SCREEN + $3f8

; The playfield is cut into horizontal bands. In each band five sprites are free for
; rocks; the raster interrupt at the band's first line gives them new places. A rock
; never leaves its band, so nothing has to be sorted. Sprites 0-2 are the dragon.
BANDS    = 6
SLOTS    = 5
ROCKS    = BANDS * SLOTS
BAND_TOP = 50                   ; raster line of the first band
BAND_H   = 33
FIRST_Y  = 6                    ; lines the interrupt needs before a sprite may start
; A sprite is 21 lines tall. The next band's data arrives about 4 lines after the band
; begins, so FIRST_Y + wobble + 21 must stay below BAND_H + 3: wobble is at most 8.
FRAME_LINE = 249                ; open the lower border, show the lower score line, begin a new frame

; The disk version has room behind the KERNAL since the last stage is a file of its own (vortex.s), the others have it in CODE
.macro roomy_segment name
.ifdef TAPE
.segment "CODE"
.else
.segment name
.endif
.endmacro

; sound effects, numbers of programs in music/instruments.s
SFX_HURT   = 4
SFX_MENU   = 5
SFX_GREASE = 10
SFX_SHIELD = 11
SFX_THUD   = 12
SFX_CLANK  = 13
SFX_TICK   = 15                 ; a second of a countdown
; bits of "booms"
BOOM_VACUUM = 8

; the planet, see planet.s
PLANET_ROWS  = 5
PLANET_COLUMNS = 10             ; 9 for the picture, 1 to move into
PLANET_GONE  = $80
; the grease bars in the upper score line, see hud.s
HP_BAR     = 7                  ; ten positions wide: two pixels for one unit of grease
BAR_CELLS  = HP_MAX / 4
BAR_SPRITE = HP_BAR / 3         ; the sprites the bars lie in
BAR_SPRITES = (HP_BAR + BAR_CELLS - 1) / 3 - BAR_SPRITE + 1

; tally: for each dragon eight numbers of two bytes: bumped into (pebbles, small, medium, big), shot (the same); then how
; often each has fallen
SHOT_AT     = 8
DRAGON_AT   = 16
FALLS       = 32
TALLY_SIZE  = 34

; pictures in the RAM behind the I/O chips: only between these two
.macro look_behind
        lda #<irq_behind                ; (irq.s)
        sta $fffe
        lda #$34
        sta main_bank
        sta $01
.endmacro
.macro look_front
        lda #$35                        ; (in this order: an interrupt may come behind each of these instructions)
        sta main_bank
        sta $01
        lda #<irq
        sta $fffe
.endmacro

; Behind "inc ready" in play_frame: on to "target" if there is no time left. There is as long as the sprites that are ready are
; not on the screen yet (the interrupt at FRAME_LINE clears "ready"). What has begun may go on behind that line. (Until 2026-12-30
; things could also begin there until line 8: then half as many frames again were late, and the pebbles moved no more often)
.macro no_time_then target
        lda ready
        beq target
.endmacro

.macro move_pages from, to, pages
        ldy #pages
        .local loop, source, target
loop:
source: lda from,x
target: sta to,x
        inx
        bne loop
        inc source+2
        inc target+2
        dey
        bne loop
.endmacro

.segment "ZEROPAGE": zeropage
p:            .res 2            ; pointers for the main program
q:            .res 2
r:            .res 2
u:            .res 2
bk:           .res 2            ; the still picture behind p
bc:           .res 2            ; and its colours
tmp:          .res 4
event:        .res 1            ; interrupts: next raster event
front:        .res 1            ; which half of the sprite buffers is on screen, 0 or 32
back:         .res 1
ready:        .res 1            ; a finished frame waits for its turn
frame:        .res 1
sound:        .res 1            ; effect wanted, $ff = none
shots:        .res 1            ; number of the sound of a shot, + $80 for the second dragon; 0 = none
booms:        .res 1            ; rocks that broke: 1 = small, 2 = medium, 4 = big, 8 = a vacuum bomb
won:          .res 1            ; 1 = somebody has got away, the victory tune plays
charset_bits: .res 1
sprites_low: .res 1             ; $d015 from the lower border on
sprites_top: .res 1             ; and from the upper one
border:       .res 1
screen_mode:  .res 1            ; for $d011: $1b characters, $3b bitmap
score_new:    .res 1
waited:       .res 1
closed:       .res 1            ; 1 = leave the borders closed
input:        .res 2            ; both players: up 1, down 2, left 4, right 8, fire 16; 1 = pressed
pressed:      .res 2            ; went down in this frame
stop_key:     .res 1            ; not 0: RUN/STOP is down
state:        .res 1
msb:          .res 1
count:        .res 1
save_x:       .res 1
column:       .res 1
path_at:      .res 1
height:       .res 1
last_row:     .res 1
mixed:        .res 1            ; beam_on_planet: its characters
offset:       .res 1
shift:        .res 1
plain:        .res 1
along:        .res 1
along_from:   .res 1
m_factor:     .res 1            ; points, two decimal digits (not in the table)
hidden:       .res 1            ; 1 = only the still picture is drawn, not the screen
tempo_push:   .res 1            ; rocks are that much faster now, because the song is
bomb_hit:     .res 2            ; went down in this frame
turn_hit:     .res 2            ; (behind bomb_hit)
by_stick:     .res 1            ; 1 = the first player uses the joystick: the space bar is free
pebble_last:  .res 1
hunter_in:    .res 1            ; 32nd notes until the next hunter
magnet:       .res 1            ; slot of the thing that flies to a dragon, $ff = none
pending:      .res 1            ; slot of a rock that wants to change bands, $ff = none
rnd:          .res 4
; the dragons: two of everything
ship_xl:      .res 2
ship_xh:      .res 2
ship_yl:      .res 2
ship_y:       .res 2
speed_lo:     .res 4            ; x of both, then y of both
speed_hi:     .res 4
ship_mode:    .res 2
ship_time:    .res 2            ; frames since the mode changed
safe:         .res 2
face:         .res 2            ; 0 = looks right, 1 = left
turning:      .res 2            ; frames left of a turn
flick_time:   .res 2            ; frames left for the push to the other side
flicked:      .res 2            ; both done: frames left to press fire
hp:           .res 2            ; 0 = out of the game
heat:         .res 2            ; of the weapon (directly behind hp, see hud.s)
hot:          .res 2            ; 1 = too hot to shoot
charge:       .res 2            ; frames that fire has been held, for W_CHARGE
weapon:       .res 2            ; W_...
cooling:      .res 1
bomb_wait:    .res 2            ; 1 = goes off as soon as the ring of a weapon has gone
shot_weapon:  .res 1            ; what has hit a rock
shot_beam:    .res 1
laser_rock:   .res 1
laser_at:     .res 1            ; column of the rock that the laser hits
beam_len:     .res 1            ; of the beam being moved
beam_ink:     .res 1            ; its first colour in beam_colour
ink_end:      .res 1
shield:       .res 2            ; time left, in steps of 2 frames
beam_pause:   .res 2
players:      .res 1            ; 1 or 2
first_slot:   .res 1            ; 0, or 1 when the second dragon needs a slot in every band
flying:       .res 1            ; dragons still under control
player:       .res 1            ; the one being worked on
ship_msb:     .res 1
copied:       .res 1            ; pictures copied in this frame
pic_y:       .res 1
flap:         .res 1
flap_step:    .res 1
part:         .res 1            ; part of the song, 0-7
bar:          .res 1
last_tick:    .res 1
until_rock:   .res 1
until_pebble: .res 1
big_wanted:   .res 1            ; pair of bands waiting for a big rock, $ff = none
new_kind:     .res 1
band:         .res 1

; --- used in many places: here an instruction with one of them is a byte shorter and a cycle faster ---
blast_step:   .res 1            ; 0 = none
hole_x:    .res 1                       ; its middle in 2-pixel units
hole_shown:   .res 1            ; size on screen, $ff = none
hole_to:      .res 1
menu_line:    .res 1
planet_at:    .res 1            ; first of its ten columns, signed; $80 = gone
blast_turn:   .res 1            ; which rows this frame
blast_breaks: .res 1            ; 0 = only fireworks, 1 = the bomb, 2 = a weapon
blast_side:   .res 1            ; 0 = all around, 1 = a cone to the right, 2 = to the left
round:        .res 1
hole_wait:    .res 1            ; stage 3: 1 = it is on its way, 0 = it does not move yet, or it has gone
blast_column: .res 1
table_place:  .res 1                    ; the line that gets a name, as an offset; bit 7: only to look at
saved_count:  .res 1
dim_row:      .res 1            ; calm.s: the next row that gets darker
blast_row:    .res 1
load_step:    .res 1            ; 0 = idle, 1.. = charsets being filled
calm_time:    .res 1            ; frames of a scene, stops at 255
scene:        .res 1            ; see calm.s
pick:         .res 1            ; the answer that is chosen: 0 = no, 1 = yes
star_speed:   .res 3            ; of the three layers
blast_size:   .res 1            ; radius at the end
blast_from:   .res 1            ; rows it can touch at all
set_line:     .res 1
page_slide:   .res 1            ; steps to do + 1, 0 = nothing slides
arrive:       .res 1            ; menu: how far the dragons still have to fly to their places
hole_mid:     .res 1            ; column of its middle
front_x:      .res 1            ; 2-pixel units
hole_rows:    .res 1            ; rows that are ready at its next place
front_on:     .res 1
front_col:    .res 1
blast_turns:  .res 1            ; frames for one step
blast_reach:  .res 1            ; rows from the middle that this step touches
blast_colour: .res 1            ; of the glow behind the white front
shooter:      .res 1            ; the dragon whose shot it is
planet_step:  .res 1
scene_next:   .res 1
dim_step:     .res 1
near_char:    .res 1            ; added to the pictures of near stars: 0 or CH_STREAK - CH_STAR
wave_at:      .res 1            ; place in "waves"
blast_to:     .res 1
table_at:     .res 1                    ; the letter it is at
typed:        .res 1                    ; a key that has just gone down: its place in type_keys + 1
tally_row:    .res 1            ; lines of the table that are there
; beams: two for each player
NUM_BEAMS = 4
bm_on:        .res NUM_BEAMS    ; steps left, 0 = free
bm_head:      .res NUM_BEAMS    ; column of the tip, may be outside the screen
bm_dir:       .res NUM_BEAMS    ; 1 or $ff

.segment "PAGE2"                        ; cleared at the start, when the saved settings have been read. Not for save.s: it puts these pages aside
              .res 1            ; free
; two halves of 32: one shown by the interrupts, one being written
b_x:          .res 64
b_y:          .res 64
b_ptr:        .res 64
b_col:        .res 64
b_msb:        .res 64           ; only every fifth byte is used
; The dragons' sprites. One player: flame, tail, head. Two players: tail, head, tail, head;
; the fourth one is shown by the bands, as if it were a rock in their first slot.
so_x:         .res 4
so_msb:       .res 4
so_y:         .res 4
so_ptr:       .res 4
so_col:       .res 4
la_x:         .res 3            ; the first three as they are shown now
la_y:         .res 3
la_ptr:       .res 3
la_col:       .res 3
live_shown:   .res 4            ; for both halves of both dragons: which of the two sprites
live_id:      .res 4            ; and the picture in it
.segment "BSS"
; --- used in few places ---
old_input:    .res 2
bomb_key:     .res 4            ; not 0 = down, for both players: bombs, turning round
.segment "NEAR"                         ; cleared by take_save
ship_l:       .res 2            ; hit boxes of the dragons: a rock touches one if its
ship_t:       .res 2
ship_b:       .res 2
flick_way:    .res 2            ; the last push to the side: 4 left, 8 right
busy:         .res 2            ; raster line on which the last frame was finished
.segment "BSS"
; the settings of the chosen mode, see level.s (same order there)
.segment "GAP2"                        ; between the two parts of the still picture: mode_settings fills them for the menu and for every round
m_step:       .res 1
m_pebbles:    .res 1
m_speed:      .res 1
m_extra:      .res 1
m_fast:       .res 1
m_cross:      .res 1
m_hunter:     .res 1
m_heal:       .res 1
m_low:        .res 1
m_drop:       .res 1
m_shield:     .res 1
m_bomb:       .res 1
m_damage:     .res 3            ; small, medium, big
m_front:      .res 1
m_tempo:      .res 1
; and what the round makes of it (lap_settings)
hard_lap:     .res 1            ; 0, 1, 2: the first round, the second, all later ones
pebble_end:   .res 1            ; the column where pebbles end that fly to the right: 40, or that of the red front (zone.s)
m_steep:      .res 1            ; slowest way up or down of a rock at an angle
.segment "BSS"
; rocks
r_kind:       .res ROCKS
r_xl:         .res ROCKS
r_xh:         .res ROCKS
r_vl:         .res ROCKS        ; speed to the left
r_vh:         .res ROCKS
r_y:          .res ROCKS
r_cy:         .res ROCKS        ; y with the wobble
r_wob:        .res ROCKS
r_wobv:       .res ROCKS
r_amp:        .res ROCKS
r_spin:       .res ROCKS
r_spinv:      .res ROCKS
r_frame:      .res ROCKS
r_step:       .res ROCKS
r_span:       .res ROCKS
r_base:       .res ROCKS
r_ptr:        .res ROCKS
r_col:        .res ROCKS
r_dir:        .res ROCKS        ; 0 = stays in its band, 1 = down, $ff = up
r_link:       .res ROCKS        ; 1 = between two bands, both hold it
.segment "PAGE1"                        ; below the stack; not cleared at the start
main_bank:    .res 1            ; what the main program has in $01: $35, or $34 when it reads behind the I/O chips (for irq_behind)
big_hp:       .res 3
big_flash:    .res 3
big_col:      .res 3
; beams: two for each player
bm_tip:       .res NUM_BEAMS    ; 0 = the tip has gone, the rest follows
bm_yl:        .res NUM_BEAMS    ; height of the tip in pixels from the top of the picture
bm_yh:        .res NUM_BEAMS
bm_y0:        .res NUM_BEAMS    ; the dragon's height when it left the mouth
bm_vl:        .res NUM_BEAMS    ; pixels per column, up is negative
bm_vh:        .res NUM_BEAMS
bm_weapon:    .res NUM_BEAMS
bm_under:     .res NUM_BEAMS          ; which pebbles it shoots: lines below its top ...
bm_wide:      .res NUM_BEAMS          ; ... and how many in all
bm_phase:     .res NUM_BEAMS    ; of the wave
bm_hit:       .res NUM_BEAMS    ; ice: slot of the rock it has frozen
.segment "OLDVARS"                      ; not cleared at the start
bm_path:      .res NUM_BEAMS*40 ; height in every column, 0 = no beam there
live_old:     .res 4            ; the picture in the other one of the two sprites, see live_shown
              .res 2 * NUM_STARS - 6    ; free (two of them are "bombs", blast.s). (The places of the stars are in the code now)
; pebbles
pb_on:        .res NUM_PEBBLES  ; 1 = flies left, $81 = right (pebbles_clear is their beginning)
pb_at:        .res NUM_PEBBLES  ; column
pb_frac:      .res NUM_PEBBLES  ; 32 = one pixel
pb_v:         .res NUM_PEBBLES
pb_y:         .res NUM_PEBBLES  ; in sprite lines
pb_col:       .res NUM_PEBBLES
pb_sky:       .res NUM_PEBBLES  ; colour of the stars in its row
.segment "POINTERS"
pb_lo:        .res NUM_PEBBLES  ; its row on the screen
pb_hi:        .res NUM_PEBBLES
.segment "BSS"
; score and clock
last_name:    .res 6            ; as somebody entered it into the table, see table.s
score:        .res 3            ; BCD, low byte first (directly behind the name)
clock:        .res 4            ; tenths, seconds, tens of seconds, minutes
; menu
set_players:  .res 1            ; 0 or 1: one or two. This and the next ones: in the order of the tables in title.s
set_colour:   .res 2            ; numbers in the colour list
set_level:    .res 1
set_go_on:    .res 1            ; 1 = who falls goes on by himself
set_stage:    .res 1            ; the stage that a game from the menu begins with,
set_lap:      .res 1            ; and the round, 0 to 2
set_shot:     .res 1
; hole
.segment "NEAR"
hole_next:    .res 1
planet_line:  .res 1
planet_row:   .res 1            ; its upper row
planet_top:   .res 1            ; the first height of a shot that touches it
planet_wait:  .res 1            ; until the next one comes, in steps of 8 frames
planet_ink:   .res 1            ; where its colours begin in planet_palette
rock_tint:    .res 1            ; where the rocks' colours begin in rock_colours
front_xl:     .res 1
f7_wish:      .res 1            ; <> 0: F7 has gone down in the menu or over the opening picture; the table comes as soon as the menu stands
.segment "BSS"
.segment "PAGE2"
hud_shown:    .res 48           ; characters in the score lines, two of 24
tally:        .res TALLY_SIZE   ; what has happened in this round, see tally.s
.segment "GAP"                          ; (not cleared at the start)
hud_colour:   .res 16           ; of the 16 sprites
back_part:    .res 1            ; 1 = not from the beginning of the round: from that of the part in which the last dragon fell
ready_bar:    .res 1            ; the first bar of this go
ask_digit:    .res 1
blast_owner:  .res 1            ; the dragon whose ring or bomb it is
no_fire:      .res 1            ; frames without a button
fired:        .res 1            ; <> 0: a button has gone down, and not by autofire
lap:          .res 1            ; how often all the stages have been played, from 0
stop_wait:    .res 1            ; RUN/STOP has ended the game and is still down
.segment "PAGE1"                        ; (not cleared at the start)
split_colour: .res 1            ; of the second dragon's bar, $ff = none
hp_shown:     .res 4            ; the bars follow the grease step by step
ship_colour:  .res 2
clock_frac:   .res 1

.segment "TITLES"                       ; (there is some room behind the titles; not cleared at the start)
hole_y:       .res 1            ; the middle of the hole: lines from the top of the picture,
hole_high:    .res 1            ; ship_y of a dragon at that height,
hole_line:    .res 1            ; row of characters
.segment "TOP"                          ; tables made at the start, in the last page of the RAM
star_char:    .res 256          ; fraction of the place (grows to the left) -> picture
.segment "BSS"
