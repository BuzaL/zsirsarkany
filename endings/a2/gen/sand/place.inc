SAND_MORE = 100
SAND_UP = 124
SAND_DOWN = 65
SAND_TOP = 17
RINGS = 12
; made by place.py sand
STAR_X = 160
STAR_Y = 128
LAST_ROW = 23
.macro piece_table
        piece piece_stage + 0, 13, 10, 13, 13
        piece piece_stage + 1690, 13, 10, 13, 13
        piece piece_stage + 3380, 13, 10, 13, 13
        piece piece_fire + 0, 14, 9, 12, 10
        piece piece_fire + 1200, 14, 9, 12, 10
        piece piece_eyes + 0, 9, 12, 3, 3
        piece piece_eyes + 90, 28, 12, 3, 3
        piece piece_eyes + 180, 14, 18, 2, 2
        piece piece_eyes + 220, 24, 18, 2, 2
.endmacro
PIECES = 9
STAGES = 0
FIRES = 3
EYES = 5
.define SKY_ROWS 44, 13, 144, 115, 161, 29
.define SKY_FAR 33, 54, 43
