; ---------------------------------------------------------------------------
; What comes when. The game follows the song, so one column here is one kind of section
; of the song (FEELS in tools/song.js). From the silence on nobody flies any more: only lv_stars has columns for that.
; ---------------------------------------------------------------------------
NORMAL_CLOCK = 51               ; the dragon's own time; near the hole see hole_clock
.segment "LEVEL"
;                    start  field  dodge  dense  hole  horizon silence end     victory menu   vortex
lv_step:        .byte 24 , 12 , 8  , 6  , 10 , 9     ; 32nd notes between new rocks, 0 = none
lv_big:         .byte 0  , 38 , 44 , 30 , 0  , 0     ; chance of a big rock (of 256)
lv_small:       .byte 128, 90 , 110, 140, 200, 220     ; chance of a small one, the rest is medium
lv_aim:         .byte 0  , 60 , 90 , 70 , 40 , 40     ; chance to come at the dragon's height
lv_speed_lo:    .byte $b0, $b0, $d0, $e0, $20, $30     ; slowest rock (2 pixels / 256)
lv_speed_rand:  .byte $3f, $7f, $7f, $9f, $3f, $3f     ; random extra, and-mask
lv_pebbles:     .byte 18 , 10 , 7  , 4  , 0  , 0     ; 32nd notes between new pebbles, 0 = none: near the hole there is enough to do
lv_stars:       .byte 1,     1,     2,     2,     3,    4,      0,      0,      3,      0,     3   ; star speed
lv_end:
.assert lv_end - lv_stars = SECTION_KINDS && lv_big - lv_step = S_VOID, error, "one column per kind of section, please"

; The settings, five steps each. The modes are three of them: easy is step 1 everywhere, normal 2, hard 3;
; with the player's own settings (settings.s) every line may be on another step. mode_settings copies the
; chosen ones to m_... when a game begins (same order as in vars.s), so nothing has to look up the mode
; while it runs.
MODE_STEPS      = 5
.segment "BEHIND2"
.macro front_ends s0, s1, s2, s3, s4
        .byte 160 - 160 * s0 / 100, 160 - 160 * s1 / 100, 160 - 160 * s2 / 100, 160 - 160 * s3 / 100, 160 - 160 * s4 / 100
.endmacro
;                           easy normal hard
modes:
df_step:        .byte 10,   5,    0,    <-2,  <-4   ; added to lv_step: more is fewer rocks
df_pebbles:     .byte 10,   5,    0,    <-1,  <-3   ; the same for pebbles
df_speed:       .byte $1f,  $3f,  $ff,  $ff,  $ff   ; and-mask on the random part of the speed
df_extra:       .byte 0,    0,    0,    $20,  $40   ; and what is added to it
df_fast:        .byte 0,    6,    18,   36,   72    ; chance of a very fast rock (of 256)
df_cross:       .byte 0,    24,   64,   96,   160   ; chance of a small rock flying at an angle
df_hunter:      .byte 0,    0,    0,    22,   8     ; every n to n + 47 32nd notes one aims at a dragon, 0 = never
df_heal:        .byte 30,   20,   12,   6,    3     ; what a drop of grease is worth, of HP_MAX
df_low:         .byte 20,   16,   10,   5,    2     ; below this the next rock you shoot holds a drop, if there is none on screen
df_drop:        .byte 40,   24,   16,   9,    4     ; chance of a drop in any other rock (of 256)
df_shield:      .byte 20,   10,   6,    0,    0     ; chance of a shield
df_bomb:        .byte 60,   40,   28,   18,   8     ; chance of a vacuum bomb, see BOMB_HP
df_damage:      .byte DAMAGE_SMALL, DAMAGE_MEDIUM, DAMAGE_BIG   ; three lines
df_front:       front_ends FRONT_PERCENT        ; where the red front stops (2-pixel units from the left)
df_tempo:       .byte TEMPO_PUSH
MODE_ROWS       = (* - modes) / MODE_STEPS
.segment "LEVEL"
; which setting moves which line; the numbers are those of the texts set0, set1...
row_setting:    .byte 0, 1, 2, 2, 3, 4, 4, 7, 6, 6, 8, 9, 5, 5, 5, 10, 11
SETTINGS        = 12
.assert * - row_setting = MODE_ROWS, error, "one entry per line, please"

; From this part of the song on, rocks fall towards the hole (left to right).
HOLE_PART       = 4
; These bars come from the song (tools/song/), so it may be made longer or shorter.
HOLE_BAR        = BAR_HOLE      ; first bar of the tables below
SWALLOW_BAR     = BAR_SWALLOW   ; nobody escapes this one
SILENT_BAR      = BAR_SILENT
OVER_BAR        = BAR_OVER
; One column per bar, from HOLE_BAR to the bar before SWALLOW_BAR
.segment "HOLECODE"                     ; (nobody asks for them before the pictures of the hole are there)
hole_size:      .byte 0,  0,  1,  1,  2,  2,  2,  3,  3,  3,  3,  3,  3,  3
hole_column:    .byte 35, 34, 32, 31, 29, 28, 27, 26, 25, 24, 23, 22, 21, 20
hole_clock:     .byte 44, 38, 33, 28, 24, 20, 17, 14, 11, 9,  7,  5,  3,  2   ; time slows down
.segment "LEVEL"
hole_pull:      .byte 0,  $0c,$18,$24,$30,$40,$50,$60,$74,$88,$98,$a8,$b4,$bc ; pull on the dragon, two of these are one of SHIP_SPEED_X: flying
                        ; backwards is enough for the first half only, and at the end even flying ahead only just is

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
K_SHIELD = 11
K_BOMB   = 12
F_HURTS  = $80
F_SHOT   = $40
F_ITEM   = $01
;                    -  small med1 med2 big quarters              copy boom grease shield bomb
k_base:         .byte 0, SPR_SMALL, SPR_MEDIUM1, SPR_MEDIUM2, 0,0,0,0, 0, SPR_EXPLOSION, SPR_GREASE, SPR_SHIELD, SPR_BOMB
k_wobble:       .byte 0, 32,   0,   0,   0,0,0,0,                  0,   0,   32, 32, 32  ; what keeps its height has r_wob = r_wobv = 0
; hit boxes: left edge and width in 2-pixel units, top and height in lines
k_left:         .byte 0, 3,    2,   2,   4, 0, 4, 0,                0,   0,   2, 2, 2
k_width:        .byte 0, 6,    8,   8,   8, 8, 8, 8,                0,   0,   9, 9, 9
k_top:          .byte 0, 1,    2,   2,   5, 5, 0, 0,                0,   0,   0, 0, 0
k_height:       .byte 0, 10,   15,  15,  16,16,16,16,              0,   0,   14, 13, 14
        .assert (>SCORE_SMALL) + (>SCORE_MEDIUM) + (<SCORE_ITEM) = 0 && >SCORE_ITEM = 1, error, "the next three tables share their zeros"
k_score_lo:     .byte 0, <SCORE_SMALL, <SCORE_MEDIUM, <SCORE_MEDIUM     ; and nine zeros
k_score_hi:     .byte 0, 0, 0, 0                                        ; and six zeros, then 1, 1, 1 for the items
setting_kind:   .byte 0,0,0,0,0,0, 1,1,1,1, 0,0           ; 1: helps the player, so a high step means little of it (settings.s)
k_damage:       .byte 0, 0,    1,   1,   2, 2, 2, 2,                0,   0,   0, 0, 0 ; line of df_damage
.segment "LATE2"
; Every part of the song takes eight neighbours of these: grey and brown, blue and violet, green, red.
; Not 9 or 11: darker than the shared grey. 3 and 7 are frozen rocks and grease.
rock_colours:   .byte 12, 8, 15, 14, 12, 10, 8, 15, 14, 4, 15, 14, 12, 4, 13, 5, 15, 12, 5, 8, 10, 2, 8
.assert * - rock_colours = 16 + 7, error, "rock_tint is 0 to 15"
