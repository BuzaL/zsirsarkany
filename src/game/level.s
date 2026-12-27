; ---------------------------------------------------------------------------
; What comes when. The song has 8 parts; the game follows it, so one column here
; is one part of the song.
; ---------------------------------------------------------------------------
.segment "LEVEL"
;                    start  field  dodge  dense  hole  horizon silence end
lv_step:        .byte 32,    12,    8,     6,     10,   9,      0,      0   ; 32nd notes between new rocks, 0 = none
lv_big:         .byte 0,     38,    44,    30,    0,    0,      0,      0   ; chance of a big rock (of 256)
lv_small:       .byte 128,   90,    110,   140,   200,  220,    0,      0   ; chance of a small one, the rest is medium
lv_aim:         .byte 0,     60,    90,    70,    40,   40,     0,      0   ; chance to come at the dragon's height
lv_speed_lo:    .byte $b0,   $b0,   $d0,   $e0,   $20,  $30,    0,      0   ; slowest rock (2 pixels / 256)
lv_speed_hi:    .byte 0,     0,     0,     0,     0,    0,      0,      0
lv_speed_rand:  .byte $3f,   $7f,   $7f,   $9f,   $3f,  $3f,    0,      0   ; random extra, and-mask
lv_pebbles:     .byte 0,     10,    7,     4,     5,    5,      0,      0   ; 32nd notes between new pebbles, 0 = none
lv_stars:       .byte 1,     1,     2,     2,     3,    4,      0,      0   ; star speed
lv_clock:       .byte 51,    51,    51,    51,    0,    0,      0,      0   ; own time: 51 = normal, 0 = see hole_clock

; From this part of the song on, rocks fall towards the hole (left to right).
HOLE_PART       = 4
; These bars come from the song (tools/song/), so it may be made longer or shorter.
HOLE_BAR        = BAR_HOLE      ; first bar of the tables below
SWALLOW_BAR     = BAR_SWALLOW   ; nobody escapes this one
SILENT_BAR      = BAR_SILENT
OVER_BAR        = BAR_OVER
; One column per bar, from HOLE_BAR to the bar before SWALLOW_BAR
hole_size:      .byte 0,  0,  1,  1,  2,  2,  2,  3,  3,  3,  3,  3,  3,  3
hole_column:    .byte 35, 34, 32, 31, 29, 28, 27, 26, 25, 24, 23, 22, 21, 20
hole_pull:      .byte 0,  $18,$28,$38,$48,$58,$68,$78,$88,$98,$a8,$b8,$d0,$f0 ; pull on the dragon, same unit as SHIP_SPEED_X
hole_clock:     .byte 44, 38, 33, 28, 24, 20, 17, 14, 11, 9,  7,  5,  3,  2   ; time slows down

.assert hole_column - hole_size = SWALLOW_BAR - HOLE_BAR, error, "the hole tables need one column per bar of the song"

; Rock kinds. The first three may appear in lv_* choices above.
K_FREE   = 0
K_SMALL  = 1
K_MED1   = 2
K_MED2   = 3
K_BIG    = 4                    ; 4 = upper left, 5 = upper right, 6, 7 = lower quarters
K_COPY   = 8                    ; second band's copy of a big rock's quarter
K_BOOM   = 9
K_GREASE = 10
F_HURTS  = $80
F_SHOT   = $40
F_GREASE = $01
;                    -  small med1 med2 big quarters              copy boom grease
k_flags:        .byte 0, $c0,  $c0, $c0, $c0,$c0,$c0,$c0,          0,   0,   F_GREASE
k_base:         .byte 0, SPR_SMALL, SPR_MEDIUM1, SPR_MEDIUM2, 0,0,0,0, 0, SPR_EXPLOSION, SPR_GREASE
k_span:         .byte 1, SMALL_FRAMES, MEDIUM1_FRAMES, MEDIUM2_FRAMES, 0,0,0,0, 0, EXPLOSION_FRAMES, 1
k_wobble:       .byte 0, 64,   32,  32,  0,0,0,0,                  0,   0,   64
; hit boxes: left edge and width in 2-pixel units, top and height in lines
k_left:         .byte 0, 3,    2,   2,   4, 0, 4, 0,                0,   0,   2
k_width:        .byte 0, 6,    8,   8,   8, 8, 8, 8,                0,   0,   9
k_top:          .byte 0, 1,    2,   2,   5, 5, 0, 0,                0,   0,   0
k_height:       .byte 0, 10,   15,  15,  16,16,16,16,              0,   0,   14
k_score_lo:     .byte 0, <SCORE_SMALL, <SCORE_MEDIUM, <SCORE_MEDIUM, 0,0,0,0, 0, 0, <SCORE_GREASE
k_score_hi:     .byte 0, >SCORE_SMALL, >SCORE_MEDIUM, >SCORE_MEDIUM, 0,0,0,0, 0, 0, >SCORE_GREASE
rock_colours:   .byte 12, 8, 4, 14, 10, 12, 8, 15
