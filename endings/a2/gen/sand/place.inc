SAND_MORE = 53
SAND_UP = 124
SAND_DOWN = 78
SAND_TOP = 17
RINGS = 12
; made by place.py sand
STAR_X = 160
STAR_Y = 128
LAST_ROW = 23
LETTERS_UP = 7
LETTERS_DOWN = 10
.macro piece_table
        piece piece_stage + 0, 13, 10, 13, 13
        piece piece_stage + 1690, 13, 10, 13, 13
        piece piece_stage + 3380, 13, 10, 13, 13
        piece piece_fire + 0, 14, 9, 12, 10
        piece piece_fire + 1200, 14, 9, 12, 10
        piece piece_eyes + 0, 9, 10, 7, 6
        piece piece_eyes + 420, 24, 11, 7, 5
        piece piece_eyes + 770, 15, 17, 3, 3
        piece piece_eyes + 860, 22, 17, 3, 3
        piece piece_floor + 0, 0, 23, 14, 2
        piece piece_floor + 280, 14, 23, 13, 2
        piece piece_floor + 540, 27, 23, 13, 2
.endmacro
PIECES = 12
STAGES = 0
FIRES = 3
EYES = 5
FLOOR = 9
.define SKY_ROWS 44, 13, 144, 115, 161, 29
.define SKY_FAR 33, 54, 43
