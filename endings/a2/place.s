; ---------------------------------------------------------------------------
; Ending A2, the picture part: the picture seen from space, the place where they land, and everything that moves in them by itself.
; For another place exchange this file and place.py; a2.s and story2.py stay. What a2.s expects:
;   place_first     before the film begins: the first picture's colours (dots and screen are loaded to where they are shown)
;   place_change    main program, once, when they have arrived in the first picture: make it dark, "inc cue" (from then on the rows of the
;                   picture are kept below the window), two pictures later the second one may be written there
;   place_live      main program, again and again while the second picture is there; anything that moves in it
;   rain_ground, rain_left, rain_drops      where grease falls: the ground's line and the left edge of the three columns, the first places
; What it may use: PICTURE (rows 9-24, dots), SCREEN, $d800, "pictures" (counts them, 0-255), p_t (12 bytes of its own), and for places
; where the grease does something (a fire that grows):
;   drops_down      how many drops have arrived on the ground until now
;   drop_x          the last one's place (sprite coordinate; of the right column the low byte only)
; ---------------------------------------------------------------------------
PLACE_CELLS = 16 * 40
; ($ff: tools/film.js leaves out long rows of zeros, so nothing may begin or end with them; these bytes are not to be seen)
.segment "PICTURE1"
        .incbin "gen/home-dots.bin"
        .byte $ff
.segment "SCREEN1"
        .byte $ff
        .incbin "gen/home-screen.bin"
.segment "PLACE"
        .byte $ff
home_colour:  .incbin "gen/home-colour.bin"
place_screen: .incbin "gen/place-screen.bin"
place_colour: .incbin "gen/place-colour.bin"
        .byte $ff
place_dots:   .incbin "gen/place-dots.bin"
rain_ground: .byte RAIN_GROUND
rain_left:   .byte RAIN_LEFT
rain_drops:  .byte 41, 214, 60,  94, 170, 22,  67, 228, 75,  36, 196, 40
fade_to: .byte 0, 15, 9, 14, 6, 11, 0, 10, 9, 0, 2, 0, 11, 5, 4, 12
; not above $CFFF, and pieces of 16 rows
.macro COPY from, to, len
        .local l
        ldx #<(len)
        beq l
        .if <(len)
:       lda from + (len / 256) * 256 - 1,x
        sta to + (len / 256) * 256 - 1,x
        dex
        bne :-
        .endif
l:      .repeat (len) / 256, i
        lda from + i * 256,x
        sta to + i * 256,x
        .endrepeat
        inx
        bne l
.endmacro

.segment "CODE2"
.proc place_first
        .if ::HOME_EMPTY >= 256
        lda #0
        tax
:       .repeat ::HOME_EMPTY / 256, i
        sta PICTURE + i * 256,x
        .endrepeat
        sta PICTURE + ::HOME_EMPTY - 256,x
        inx
        bne :-
        .endif
        COPY home_colour, $d800 + 9 * 40, ::PLACE_CELLS
        rts
.endproc

.proc place_change
        ldx #5                  ; the dragons are down there: the planet goes dark
        stx p_t
:       jsr darker
        dec p_t
        bne :-
        inc cue
        lda pictures
        clc
        adc #3
:       cmp pictures
        bne :-
        lda #<place_dots
        sta p_t
        lda #>place_dots
        sta p_t+1
        lda #<PICTURE
        sta p_t+2
        lda #>PICTURE
        sta p_t+3
        ldx #16 * 320 / 256
        ldy #0
:       lda (p_t),y
        sta (p_t+2),y
        iny
        bne :-
        inc p_t+1
        inc p_t+3
        dex
        bne :-
        .assert (16 * 320) .mod 256 = 0, error
        COPY place_screen, SCREEN + 9 * 40, ::PLACE_CELLS
        COPY place_colour, $d800 + 9 * 40, ::PLACE_CELLS
        rts
.endproc

.proc place_live                ; the sun on the lake: some lines of its way are pushed on by a dot
WATER = PICTURE + 8 * 320 + 10 * 8
        lda pictures
        cmp p_t
        bmi out
        clc
        adc #5
        sta p_t
        inc p_t+1
        lda p_t+1
        and #3
        tax
        lda order,x
        tax
        .repeat 2, r
        .scope
:       lda WATER + r * 320,x
        asl
        adc #0
        asl
        adc #0
        sta WATER + r * 320,x
        txa
        clc
        adc #4
        tax
        cpx #13 * 8
        bcc :-
        txa
        and #3
        tax
        .endscope
        .endrepeat
out:    rts
order:  .byte 0, 2, 1, 3
.endproc

.proc darker                    ; one step for all colours of the picture
        lda pictures            ; not faster than every fourth picture
        clc
        adc #4
        sta p_t+1
        ldx #0
:       .repeat 4, i
        lda SCREEN + 9 * 40 + i * 160,x
        beq :+
        jsr both
        sta SCREEN + 9 * 40 + i * 160,x
:       lda $d800 + 9 * 40 + i * 160,x
        and #15                 ; (the upper half is anything)
        tay
        lda fade_to,y
        sta $d800 + 9 * 40 + i * 160,x
        .endrepeat
        inx
        cpx #160
        beq :+
        jmp :-----
:       lda pictures
        cmp p_t+1
        bmi :-
        rts
both:   sta p_t+2
        and #15
        tay
        lda fade_to,y
        sta p_t+3
        lda p_t+2
        lsr
        lsr
        lsr
        lsr
        tay
        lda fade_to,y
        asl
        asl
        asl
        asl
        ora p_t+3
        rts
.endproc
