; ---------------------------------------------------------------------------
; Ending A2, the picture part (its other half is place.py, which makes gen/rock and gen/sand): the first picture, how the star grows with every
; drop of grease, the small ones who blink, the family around it, the fire and the eyes. What a2.s expects:
;   place_first     before the film begins: the first picture's colours (dots and screen are loaded to where they are shown)
;   place_live      main program, for ever. drops_down says how many drops have reached the star; when "cue" gets 1 the star flares up and nothing
;                   is to be seen: bring the second picture, then "inc cue"
; What it may use: PICTURE (rows 9-24, dots), SCREEN, $d800, "pictures" (counts them, 0-255), p_t (20 bytes of its own)
; ---------------------------------------------------------------------------
PLACE_CELLS = 16 * 40
MOVED = $f300                   ; what is loaded to the letters' place goes there
; ($ff: tools/film.js leaves out long rows of zeros, so nothing may begin or end with them; these bytes are not to be seen)
.segment "PICTURE1"
        .byte $ff
        .incbin "first-dots.bin"
        .byte $ff
.segment "SCREEN1"
        .byte $ff
        .incbin "first-screen.bin"
.segment "FIRE"
        .incbin "fire.bin"
FIRE_LEN = 2400
        .assert * - CHARS = FIRE_LEN, error, "FIRE_LEN"
piece_fire = MOVED
.segment "SPRITES"
first_colour: .incbin "first-colour.bin"
piece_eyes:   .incbin "eyes.bin"
        .byte $ff
behind_sprites:
.segment "FLOOR"
behind_init:
glow_up:      .incbin "glow-up.bin"     ; places, then rings (+ 16 where the sand is red)
        .byte $ff
.segment "PLACE"
        .byte $ff
camp_screen:  .incbin "camp-screen.bin"
camp_colour:  .incbin "camp-colour.bin"
camp_dots:    .incbin "camp-dots.bin"
piece_stage:  .incbin "stage.bin"
; the pieces: where their bytes are (dots, screen, colours), their place in the picture (as bytes of dots and as cells), their size in cells (at
; most 16 wide)
.macro piece src, column, row, w, h
        .word src, src + w * h * 8, src + w * h * 9
        .word (row - 9) * 320 + column * 8, (row - 9) * 40 + column
        .byte w, h
.endmacro
pieces: piece_table

.macro COPY from, to, len
        .local l
        ldx #<(len)
        beq l
:       lda from + (len / 256) * 256 - 1,x
        sta to + (len / 256) * 256 - 1,x
        dex
        bne :-
l:      .repeat (len) / 256, i
        lda from + i * 256,x
        sta to + i * 256,x
        .endrepeat
        inx
        bne l
.endmacro
from  = p_t                     ; (piece) dots, screen, colours
to    = p_t + 6                 ; the same
high  = p_t + 12
last8 = p_t + 13                ; bytes of dots in a row, and cells, less one
last1 = p_t + 14
step  = p_t + 15                ; from row to row of the source
state = p_t + 18
seen  = p_t + 19

.segment "INIT"
.proc place_first
        ldx #0
:       .repeat 12, i           ; (the fire, and a part of the awards)
        lda CHARS + i * 256,x
        sta MOVED + i * 256,x
        .endrepeat
        inx
        bne :-
        COPY first_colour, $d800 + 9 * 40, ::PLACE_CELLS
        rts
.endproc

.segment "CODE2"
.proc place_live
        lda #60
        sta g_wave
wait:   jsr sand_glow
        lda cue
        bne flares
        lda still
        beq :+
        lda pictures            ; when the ground stands: now and then the small ones blink, first one, then the other
        and #$7f
        ldx #EYES + 2
        cmp #20
        beq blink
        inx
        cmp #90
        bne :+
blink:  stx g_who
        txa
        ldy #0
        jsr piece
        lda #6
        jsr pause
        lda g_who
        ldy #1                  ; (their open eyes are the same in the big picture: place.py)
        jsr piece
:
        lda drops_down          ; a drop: the star flickers, every fourth one lets it grow
        cmp seen
        beq wait
        sta seen
        lda #0                  ; light runs over the sand
        sta g_wave
        lda seen
        clc
        adc #3
        lsr
        lsr
        tax                     ; 1-3: its size now
        stx state
        lda bigger-1,x
        ldy #0
        jsr piece
        lda #5
        jsr pause
        lda state
        sec
        sbc #1 - STAGES
        ldy #0
        jsr piece
        jmp wait
bigger: .byte STAGES + 1, STAGES + 2, STAGES + 1

flares: lda #<camp_dots         ; the family
        sta from
        lda #>camp_dots
        sta from+1
        lda #<PICTURE
        sta to
        lda #>PICTURE
        sta to+1
        ldx #16 * 320 / 256
        ldy #0
:       lda (from),y
        sta (to),y
        iny
        bne :-
        inc from+1
        inc to+1
        dex
        bne :-
        .assert (16 * 320) .mod 256 = 0, error
        COPY camp_screen, SCREEN + 9 * 40, ::PLACE_CELLS
        COPY camp_colour, $d800 + 9 * 40, ::PLACE_CELLS
        lda #0
        sta g_wave
        lda #SAND_MORE          ; (where the big ones sit now the sand is not to be seen any more)
        sta g_low
        jsr award_place
        inc cue
        lda #0                  ; the fire: three moments of it in turn, from time to time somebody blinks
        sta state
        lda #$ff
        sta seen
burn:   lda #6
        jsr pause
        jsr award_dots
        ldx seen                ; open the eyes again
        bmi :+
        txa
        ldy #1
        jsr piece
        lda #$ff
        sta seen
:       inc state
        lda state
        and #3
        tax
        lda moment,x
        ldy other,x
        jsr piece
        lda state
        and #7
        bne burn
        jsr random
        lsr
        lsr
        and #3
        clc
        adc #EYES
        sta seen
        ldy #0
        jsr piece
        jmp burn
moment: .byte FIRES, FIRES, FIRES, FIRES + 1
other:  .byte 1, 0, 1, 0
.endproc

.proc pause                     ; A pictures; not when the star flares up
        clc
        adc pictures
        sta high
:       jsr sand_glow
        lda cue
        cmp #1
        beq out
        lda pictures
        cmp high
        bne :-
out:    rts
.endproc

; --- the sand glows -------------------------------------------------------------------------------
; Some of its dots, short dashes, have a number of their own (3, colour in $d800), so the light can change without a dot being moved.
; g_wave: steps since light has begun to run outwards from the fire, one ring in every step. Under the burning star it does so again and again,
; and the red sand around it flickers like embers; before that only when a drop has fallen in.
.segment "BSS"
g_col:        .res 32           ; colours of the rings: sand, and red sand
g_wave:       .res 1
g_low:        .res 1            ; the first places are not used when the family is there
g_last:       .res 1
g_who:        .res 1
g_t:          .res 1
.segment "CODE2"
WAVE_LEN = 6
WAVE_NEXT = 26                  ; steps from one wave to the next, 1.6 s
.proc sand_glow
        lda pictures            ; a step takes three pictures
        sec
        sbc g_last
        cmp #3
        bcc out
        lda pictures
        sta g_last
        ldx g_wave
        inx
        lda g_low
        beq :+
        cpx #WAVE_NEXT
        bcc go
        ldx #0
        beq go
:       cpx #RINGS + WAVE_LEN + 1
        bcc go
out:    rts
go:     stx g_wave
        ldx #RINGS - 1
ring:   stx g_t
        lda g_wave
        sec
        sbc g_t
        ldy #0
        cmp #WAVE_LEN
        bcs :+
        tay
        lda bump,y
        tay
:       lda g_low
        bne burning
        lda dim,y
        bne :+
        lda #4                  ; at rest: violet specks, near the fire they were never to be seen
        cpx #5
        bcc :+
        lda #14
:       sta g_col,x
        sta g_col+16,x
        bne next                ; always
burning: lda cool,y
        sta g_col,x
        sty g_t
        jsr random
        and #3
        cpx #5                  ; farther away it is steadier
        bcc :+
        lsr
:       clc
        adc g_t
        tay
        lda warm,y
        sta g_col+16,x
next:   dex
        bpl ring
        ldx #SAND_UP
:       ldy glow_up + SAND_UP - 1,x
        lda g_col,y
        ldy glow_up - 1,x
        sta $d800 + SAND_TOP * 40,y
        dex
        cpx g_low
        bne :-
        ldx #SAND_DOWN
:       ldy glow_down + SAND_DOWN - 1,x
        lda g_col,y
        ldy glow_down - 1,x
        sta $d800 + LAST_ROW * 40,y
        dex
        bne :-
        rts
.endproc
bump:   .byte 1, 3, 4, 3, 2, 1
dim:    .byte 0, 4, 8, 10, 7
cool:   .byte 4, 4, 8, 10, 7
warm:   .byte 8, 10, 10, 7, 10, 7, 7, 1
glow_down: .incbin "glow-down.bin"

.proc piece                     ; A = number; Y = 1: what the big picture has there. Row by row, so that no row is ever seen half done
        sty step+2
        sta step
        asl
        clc
        adc step
        asl
        asl
        tax                     ; * 12
        ldy #0
:       lda pieces,x            ; where from
        sta from,y
        inx
        iny
        cpy #6
        bcc :-
        ldy #0                  ; where to: dots
        clc
        lda pieces,x
        adc #<PICTURE
        sta to
        lda pieces+1,x
        adc #>PICTURE
        sta to+1
        lda pieces+2,x          ; screen, colours
        adc #<(SCREEN + 9 * 40)
        sta to+2
        sta to+4
        lda pieces+3,x
        adc #>(SCREEN + 9 * 40)
        sta to+3
        adc #>($d800 - SCREEN)
        sta to+5
        .assert <SCREEN = 0, error
        lda pieces+5,x
        sta high
        lda pieces+4,x
        sta step+1              ; from row to row: cells ...
        tay
        dey
        sty last1
        asl
        asl
        asl
        sta step                ; ... and dots
        tay
        dey
        sty last8
        ldy step+2
        beq row
        lda pieces,x            ; out of the big picture
        clc
        adc #<camp_dots
        sta from
        lda pieces+1,x
        adc #>camp_dots
        sta from+1
        lda pieces+2,x
        adc #<camp_screen
        sta from+2
        lda pieces+3,x
        adc #>camp_screen
        sta from+3
        lda pieces+2,x
        adc #<camp_colour
        sta from+4
        lda pieces+3,x
        adc #>camp_colour
        sta from+5
        lda #<320
        sta step
        lda #40
        sta step+1
row:    ldy last8
:       lda (from),y
        sta (to),y
        dey
        bpl :-
        ldy last1
:       lda (from+2),y
        sta (to+2),y
        lda (from+4),y
        sta (to+4),y
        dey
        bpl :-
        lda from                ; the next row
        clc
        adc step
        sta from
        lda from+1
        adc step+2              ; (1 for the big picture: 320)
        sta from+1
        ldx #2
:       lda from+2,x
        clc
        adc step+1
        sta from+2,x
        bcc :+
        inc from+3,x
:       lda to+2,x
        clc
        adc #40
        sta to+2,x
        bcc :+
        inc to+3,x
:       dex
        dex
        bpl :---
        lda to
        clc
        adc #<320
        sta to
        lda to+1
        adc #>320
        sta to+1
        dec high
        bne row
        rts
.endproc
