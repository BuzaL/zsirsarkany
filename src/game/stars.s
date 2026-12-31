; ---------------------------------------------------------------------------
; Stars: one character each, moved by pixels through eight pictures of a dot.
; A star never leaves its row, so every star has its own piece of code with the row's
; address and the star's own place in it: about 43 bytes and 31 cycles each. NUM_STARS may be anything.
; ---------------------------------------------------------------------------
.segment "BSS"

.macro star n, row                      ; the row's layer is known, only its speed may change
        .local cell, hidden, line, layer, frac, col
line  = SCREEN + (row) * 40
layer = .strat(ROW_LAYERS, row) - '0'
frac:   lda #<((n) * 96)                ; where it is: 1/256 characters, and the column. (Any beginning will do that looks like none)
        adc star_speed + layer          ; carry is clear, except behind a hidden star: no harm
        sta frac + 1
        tax
col:    ldy #((n) * (n) * 12 + (n) * 13 + 5) .mod 251 .mod 40
        bcc cell
        lda line,y                      ; leave the old character
        cmp #CH_STAR_END
        bcs :+
        lda #0
        sta line,y
:       dey
        bpl :+
        ldy #39
:       sty col + 1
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
.ifndef CART                            ; (that is not TAPE: a cartridge has both)
.if .definedmacro(move_pages)           ; (not in the other programs that have these stars)
        move_pages __SPARE_LOAD__, __SPARE_RUN__, 1     ; (before the table: more than there is)
.endif
.endif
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
