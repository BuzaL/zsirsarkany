; ---------------------------------------------------------------------------
; Memory: hardware names, zero page, arrays
; ---------------------------------------------------------------------------
SCREEN   = $6000
STILL    = $c000                ; what is behind beams and the front: characters
STILL_COLOURS = $c400           ; and colours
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
BAND_TOP = 55                   ; raster line of the first band
BAND_H   = 31
FIRST_Y  = 6                    ; lines the interrupt needs before a sprite may start
; A sprite is 21 lines tall. The next band's data arrives about 4 lines after the band
; begins, so FIRST_Y + wobble + 21 must stay below BAND_H + 3: wobble is at most 6.
FRAME_LINE = 245                ; below the playfield: a new frame begins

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
lost:         .res 1            ; frames that were not ready in time
sound:        .res 1            ; effect wanted, $ff = none
charset_bits: .res 1
border:       .res 1
input:        .res 2            ; both players: up 1, down 2, left 4, right 8, fire 16; 1 = pressed
pressed:      .res 2            ; went down in this frame
old_input:    .res 2
state:        .res 1
msb:          .res 1
count:        .res 1
save_x:       .res 1
column:       .res 1
path_at:      .res 1
height:       .res 1
last_row:     .res 1
pebble_turn:  .res 1            ; which half moves
pebble_waits: .res 1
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
grease:       .res 2
beam_pause:   .res 2
players:      .res 1            ; 1 or 2
first_slot:   .res 1            ; 0, or 1 when the second dragon needs a slot in every band
flying:       .res 1            ; dragons still under control
player:       .res 1            ; the one being worked on
ship_msb:     .res 1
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
busy:         .res 2            ; raster line on which the last frame was finished

.segment "BSS"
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
live_shown:   .res 4            ; for both halves of both dragons: which of the two sprites
live_id:      .res 4            ; and the picture in it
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
big_hp:       .res 3
big_flash:    .res 3
big_col:      .res 3
; beams: two for each player
NUM_BEAMS = 4
bm_on:        .res NUM_BEAMS    ; steps left, 0 = free
bm_dir:       .res NUM_BEAMS    ; 1 or $ff
bm_head:      .res NUM_BEAMS    ; column of the tip, may be outside the screen
bm_tip:       .res NUM_BEAMS    ; 0 = the tip has gone, the rest follows
bm_yl:        .res NUM_BEAMS    ; height of the tip in pixels from the top of the picture
bm_yh:        .res NUM_BEAMS
bm_vl:        .res NUM_BEAMS    ; pixels per column, up is negative
bm_vh:        .res NUM_BEAMS
bm_path:      .res NUM_BEAMS*40 ; height in every column, 0 = no beam there
; stars
st_row:       .res NUM_STARS
st_col:       .res NUM_STARS
st_frac:      .res NUM_STARS
st_speed:     .res NUM_STARS
st_char:      .res NUM_STARS
; pebbles
pb_on:        .res NUM_PEBBLES
pb_x:         .res NUM_PEBBLES  ; 2 pixels
pb_y:         .res NUM_PEBBLES  ; 4 pixels
pb_dx:        .res NUM_PEBBLES
pb_dy:        .res NUM_PEBBLES
pb_wait:      .res NUM_PEBBLES  ; steps until the next one up or down
pb_col:       .res NUM_PEBBLES
pb_sky:       .res NUM_PEBBLES  ; colour of the stars in its row
pb_lo:        .res NUM_PEBBLES  ; its upper left character
pb_hi:        .res NUM_PEBBLES
; score and clock
score:        .res 3            ; BCD, low byte first
high:         .res 3
round:        .res 1
clock_frac:   .res 1
clock:        .res 4            ; tenths, seconds, tens of seconds, minutes
eaten_count:  .res 1            ; how it ended
crash_count:  .res 1
saved_count:  .res 1
; menu
menu_line:    .res 1
set_players:  .res 1            ; 0 or 1: one or two
set_colour:   .res 2            ; numbers in the colour list
set_shot:     .res 1
ship_colour:  .res 2
; hole
hole_shown:   .res 1            ; size on screen, $ff = none
hole_next:    .res 1
hole_to:      .res 1
load_step:    .res 1            ; 0 = idle, 1.. = charsets being filled
load_pages:   .res 1
hole_mid:     .res 1            ; column of its middle
planet_at:    .res 1            ; first of its ten columns, signed; $80 = gone
planet_line:  .res 1
planet_step:  .res 1
front_on:     .res 1
front_x:      .res 1            ; 2-pixel units
front_xl:     .res 1
front_col:    .res 1
; game over screen
line_no:      .res 1
line_pos:     .res 1
over_time:    .res 2
digits:       .res 7
end_of_bss:
