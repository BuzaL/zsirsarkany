; ---------------------------------------------------------------------------
; Memory: hardware names, zero page, arrays
; ---------------------------------------------------------------------------
SCREEN   = $6000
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
input:        .res 1            ; up 1, down 2, left 4, right 8, fire 16; 1 = pressed
pressed:      .res 1            ; went down in this frame
old_input:    .res 1
state:        .res 1
msb:          .res 1
count:        .res 1
save_x:       .res 1
rnd:          .res 4
ship_xl:      .res 1
ship_xh:      .res 1
ship_yl:      .res 1
ship_y:       .res 1
ship_vx:      .res 2
ship_vy:      .res 2
ship_mode:    .res 1
ship_msb:     .res 1
ship_time:    .res 1            ; frames since the mode changed
flap:         .res 1
flap_step:    .res 1
safe:         .res 1
grease:       .res 1
beam_pause:   .res 1
part:         .res 1            ; part of the song, 0-7
bar:          .res 1
last_tick:    .res 1
until_rock:   .res 1
big_wanted:   .res 1            ; pair of bands waiting for a big rock, $ff = none
new_kind:     .res 1
band:         .res 1

.segment "BSS"
; two halves of 32: one shown by the interrupts, one being written
b_x:          .res 64
b_y:          .res 64
b_ptr:        .res 64
b_col:        .res 64
b_msb:        .res 64           ; only every fifth byte is used
so_x:         .res 3            ; the dragon's three sprites
so_y:         .res 3
so_ptr:       .res 3
so_col:       .res 3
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
; beams
bm_on:        .res 2
bm_row:       .res 2
bm_off:       .res 2
bm_start:     .res 2
bm_head:      .res 2
bm_tail:      .res 2
bm_end:       .res 2
bm_y:         .res 2
bm_l:         .res 2
bm_r:         .res 2
; stars
st_row:       .res NUM_STARS
st_col:       .res NUM_STARS
st_frac:      .res NUM_STARS
st_speed:     .res NUM_STARS
st_char:      .res NUM_STARS
; score and clock
score:        .res 3            ; BCD, low byte first
high:         .res 3
round:        .res 1
clock_frac:   .res 1
clock:        .res 4            ; tenths, seconds, tens of seconds, minutes
crashed:      .res 1            ; how it ended
; hole
hole_shown:   .res 1            ; size on screen, $ff = none
hole_col:     .res 1            ; beams end here, 40 = no hole
hole_next:    .res 1
hole_to:      .res 1
load_step:    .res 1            ; 0 = idle, 1.. = charsets being filled
load_pages:   .res 1
planet_at:    .res 1
; game over screen
line_no:      .res 1
line_pos:     .res 1
over_time:    .res 2
digits:       .res 7
end_of_bss:
