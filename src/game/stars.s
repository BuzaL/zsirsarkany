; ---------------------------------------------------------------------------
; Stars: one character each, moved by pixels through eight pictures of a dot.
; A star never leaves its row, so every star has its own piece of code with the row's
; address in it: about 45 bytes and 35 cycles each. NUM_STARS may be anything.
; ---------------------------------------------------------------------------
.segment "BSS"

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

; the stars of one layer, every other one of them, spread over the 25 rows
.macro stars_of layer, half
        .repeat ::NUM_STARS, n
        .if .strat(ROW_LAYERS, (n * 7) .mod 25) - '0' = layer .and (n & 1) = half
        star ::NUM_STARS - 1 - n, (n * 7) .mod 25
        .endif
        .endrepeat
.endmacro

; Pictures by the fraction of the place, for the pebbles as well
.segment "BOOT3"
.proc star_table
        ldx #0
:       txa
        lsr
        lsr
        lsr
        lsr
        lsr
        eor #7
        clc
        adc #CH_STAR
        sta star_char,x
        inx
        bne :-
        jmp make_touched
.endproc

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
.segment "CODE3"
layer_speed: .byte 20, 24, 56           ; 32 = 1 pixel per frame; the first one per two frames
.segment "CODE"
.endproc

.segment "CODE2"
.proc stars_update
        clc
        lda frame                       ; the far ones move so little that every other frame is
        and #1                          ; enough: half of them now, twice as far
        beq :+
        jmp odd
:       stars_of 0, 0
        jmp near
odd:    stars_of 0, 1
near:   stars_of 1, 0
        stars_of 2, 0
        lda first_slot                  ; two players: fewer stars, there is enough to see and to do
        lsr
        bcc :+
        rts
:       stars_of 1, 1
        stars_of 2, 1
        rts
.endproc
.segment "CODE"
