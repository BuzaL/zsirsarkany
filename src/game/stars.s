; ---------------------------------------------------------------------------
; Stars: one character each, moved by pixels through eight pictures of a dot.
; A star never leaves its row, so every star has its own piece of code with the row's
; address in it: about 45 bytes and 35 cycles each. NUM_STARS may be anything.
; ---------------------------------------------------------------------------
.segment "BSS"
star_speed:   .res 3            ; of the three layers
near_char:    .res 1            ; added to the pictures of near stars: 0 or CH_STREAK - CH_STAR

.segment "RODATA"
star_char:    .repeat 256, i    ; st_frac (grows to the left) -> picture
              .byte CH_STAR + 7 - i / 32
              .endrepeat

.macro star n, row                      ; the row's layer is known, only its speed may change
        .local cell, hidden, line, layer
line  = SCREEN + (row) * 40
layer = .strat(ROW_LAYERS, row) - '0'
        lda st_frac + n
        adc star_speed + layer          ; carry is clear, except behind a hidden star: no harm
        sta st_frac + n
        tax
        ldy st_col + n
        bcc cell
        lda line,y                      ; leave the old character
        cmp #CH_STAR_END
        bcs :+
        lda #0
        sta line,y
:       dey
        bpl :+
        ldy #39
:       sty st_col + n
cell:   lda line,y                      ; only empty space may show a star
        cmp #CH_STAR_END
        bcs hidden
        lda star_char,x
        .if layer = 2
        adc near_char
        .endif
        sta line,y
hidden:
.endmacro

.segment "CODE"
.proc stars_init
        ldx #NUM_STARS-1
next:   jsr random
        eor #$ff
        sta st_frac,x
        jsr random
        and #31
        sta tmp+1
        jsr random
        and #7
        clc
        adc tmp+1
        sta st_col,x
        dex
        bpl next
        lda #1
.endproc
.proc stars_speed                       ; A = 0..4
        tay
        ldx #2
next:   lda #0
        cpy #0
        beq done
        sty count
        clc
:       adc layer_speed,x
        dec count
        bne :-
done:   sta star_speed,x
        dex
        bpl next
        lda #0
        cpy #2
        bcc :+
        lda #CH_STREAK - CH_STAR        ; near stars get a tail when we are fast
:       sta near_char
        rts
layer_speed: .byte 10, 24, 56           ; 32 = 1 pixel per frame
.endproc

.segment "CODE2"
.proc stars_update
        clc
        .repeat ::NUM_STARS, n
        star ::NUM_STARS - 1 - n, (n * 7) .mod 25  ; spread over the 25 rows
        .endrepeat
        rts
.endproc
.segment "CODE"
