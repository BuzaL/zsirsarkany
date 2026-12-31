; ---------------------------------------------------------------------------
; Ending A2: the black hole of the arrival (../arrive) again. It comes over the desert, spits both dragons out, one at the top, one at the bottom, and
; stays far away in the sky: until then the one in the picture is not to be seen (story2.py: when and where).
; Its sprites and the small dragons lie behind the chips at HANDOVER, where the arrival has left them: this film's file does not have them.
; The ground stands still when it comes, so sprites 4-7 are free: three with its light, used twice under each other, and one with the black, twice as
; large. The first row comes from the frame's interrupt, do_stray makes the second one of it.
; ---------------------------------------------------------------------------
.include "gen/stray.inc"
HANDOVER   = $d000
STRAY_AT   = $6300                      ; behind the letters, in front of the awards' ones (LETTERS); they clear that before they come
SMALL_AT   = $5280                      ; the small dragons: where INIT was
STRAY_HOLE = STRAY_PHASES * 6 + 1       ; its sprites, and theirs
STRAY_SMALL = STRAY_SPRITES - STRAY_HOLE
STRAY_PIC  = (STRAY_AT - $4000) / 64
STRAY_IRQ  = IQ_MORE + 4
SETTLE_AT  = 9 * 40 + 30                ; the cells of the picture's own hole count from here
        .assert (SMALL_AT - $4000) / 64 = SMALL_FIRST, error, "story2.py: SMALL_FIRST"
        .assert STRAY_AT + STRAY_HOLE * 64 <= LETTERS, error, "the stray hole's sprites"
        .assert SMALL_AT >= behind_sprites && SMALL_AT + STRAY_SMALL * 64 <= behind_init && STRAY_SMALL > 8, lderror, "the small dragons"
.segment "ZEROPAGE"
st_on:        .res 1                    ; 0, 1 = there, 2 = for the last time
st_t:         .res 1                    ; pictures
st_part:      .res 1                    ; <> 0: beyond 256
st_ink:       .res 1                    ; 0: its own colours, else all of it has this one
st_y:         .res 1                    ; the first row's place, now (0: it is not to be seen) and in the next picture
st_y2:        .res 1
st_p:         .res 1                    ; the second row's first picture, the same way
st_p2:        .res 1
.segment "BSS"
settle_old:   .res SETTLE_CELLS

.segment "INIT"
.proc stray_first                       ; (without interrupts) its pictures to where the chip sees them; the hole far away goes out
        lda #$34
        sta $01
        ldx #0
:       .repeat (::STRAY_HOLE * 64 + 255) / 256, i
        lda HANDOVER + i * 256,x
        sta STRAY_AT + i * 256,x
        .endrepeat
        inx
        bne :-
        lda #$35
        sta $01
        ldx #SETTLE_CELLS - 1
:       ldy settle_cells,x
        lda SCREEN + SETTLE_AT,y
        sta settle_old,x
        lda #0
        sta SCREEN + SETTLE_AT,y
        sta $d800 + SETTLE_AT,y
        dex
        bpl :-
        rts
.endproc

.segment "CODE"
.proc stray_small                       ; (without interrupts, when INIT is done)
        lda #$34
        sta $01
        ldx #0
:       lda HANDOVER + STRAY_HOLE * 64,x
        sta SMALL_AT,x
        lda HANDOVER + STRAY_HOLE * 64 + 256,x
        sta SMALL_AT + 256,x
        lda HANDOVER + STRAY_SPRITES * 64 - 256,x
        sta SMALL_AT + STRAY_SMALL * 64 - 256,x
        inx
        bne :-
        lda #$35
        sta $01
        rts
.endproc
ev_stray: lda #1
        sta st_on
        lda #$0f                        ; (sprites 4-7 are off now) single dots
        sta $d01c
        lda #$80
        sta $d017
        sta $d01d
        rts
ev_ink: sta st_ink
        rts
ev_settle: inc st_on                    ; it is one picture more to be seen, and covers what appears below it
        ldx #SETTLE_CELLS - 1
:       ldy settle_cells,x
        lda settle_old,x
        sta SCREEN + SETTLE_AT,y
        lda first_colour + SETTLE_AT - 9 * 40,y
        sta $d800 + SETTLE_AT,y
        dex
        bpl :-
        rts

.proc stray                             ; once a picture, below it. What was prepared the last time is in the registers now
        lda st_on
        bne :+
        rts
:       lda st_y2
        sta st_y
        lda st_p2
        sta st_p
        jsr stray_lines
        lda st_on
        lsr
        bcs :+
        jmp last
:
        lda st_part
        lsr
        lda st_t
        ror
        tay                             ; one place for every two pictures
        sty l_t+1
        inc st_t
        bne :+
        inc st_part
:       lda st_path_y,y
        sta st_y2
        ldx #3                          ; sprites 7-4
:       lda st_path_x,y
        clc
        adc offsets,x
        asl
        pha
        rol l_t
        txa
        asl
        tay
        pla
        sta s_xy + 8,y
        lda st_y2
        sta s_xy + 9,y
        lda st_ink
        bne :+
        lda colours,x
:       sta s_col + 4,x
        ldy l_t+1
        dex
        bpl :--
        lda #0
        sta s_col + 7
        lda l_t
        asl
        asl
        asl
        asl
        sta l_t
        lda s_msb
        and #$0f
        ora l_t
        sta s_msb
        lda s_en
        ora #$f0
        sta s_en
        tya                             ; its pictures, eight frames each
        lsr
        lsr
:       cmp #STRAY_PHASES
        bcc :+
        sbc #STRAY_PHASES
        bcs :-
:       asl                             ; six sprites each
        sta l_t
        asl
        adc l_t
        adc #STRAY_PIC
        ldx #0
:       sta s_pic + 4,x
        adc #1
        inx
        cpx #3
        bne :-
        sta st_p2
        lda #STRAY_PIC + STRAY_PHASES * 6
        sta s_pic + 7
        rts
last:   lda st_y2                       ; it has been seen for the last time, or will be
        beq gone
        lda #0
        sta st_y2
        lda s_en
        and #$0f
        sta s_en
        rts
gone:   sta st_on                       ; from now on all sprites have three colours again
        sta $d017
        sta $d01d
        lda s_msb
        and #$0f
        sta s_msb
        lda #$ff
        sta $d01c
        rts
offsets: .byte 0, 12, 24, 6             ; halves of a dot
colours: .byte STRAY_LEFT, STRAY_MID, STRAY_RIGHT
.endproc

.proc stray_lines                       ; the list of interrupts: the change between its rows and that from letters to the picture (line 115-122)
        ldy #3
        lda st_y
        beq alone_
        iny
        cmp #94                         ; whose turn is it first? (story2.py: 98-101 do not occur)
        bcs near
        ldx #115                        ; (it is over in line 115)
first:  adc #16
        sta iq_lo+2
        stx iq_lo+3
        lda #STRAY_IRQ
        ldx #IQ_MORE + 1
        bne set                         ; always
near:   cmp #102
        bcs :+
        adc #24                         ; just behind it
        tax
        lda st_y
        bne first                       ; always; (carry is clear)
:       adc #15                         ; (and the carry)
        sta iq_lo+3
        lda #115
        sta iq_lo+2
        lda #IQ_MORE + 1
        ldx #STRAY_IRQ
set:    sta iq_do+2
        stx iq_do+3
        lda #0
        sta iq_hi+3
        beq :+
alone_: lda #115
        sta iq_lo+2
        lda #IQ_MORE + 1
        sta iq_do+2
:       sty iq_end
        rts
.endproc

do_stray:                               ; the second row
        lda st_y
        clc
        adc #21
        sta $d009                       ; while the first one is being shown: the chip looks at it in the last line
        sta $d00b
        sta $d00d
        ldy st_p
:       cmp LINE                        ; its last line; then its dots have been fetched
        beq :+
        bcs :-
:       nop
        nop
        sty SCREEN + $3fc
        iny
        sty SCREEN + $3fd
        iny
        sty SCREEN + $3fe
        lda st_ink
        bne :+
        lda #STRAY_LOW
:       sta $d02c
        jmp iq_hard
.segment "CODE2"
settle_cells: .byte SETTLE_LIST
        .assert * - settle_cells = SETTLE_CELLS, error, "SETTLE_CELLS"
.segment "DATA"
st_path_x: .incbin "gen/stray-x.bin"
.segment "FLOOR"
st_path_y: .incbin "gen/stray-y.bin"
.ifdef ALONE
.segment "HANDOVER"
handed_over:                            ; (a2.s, alone: moves it)
        .incbin "../arrive/gen/handover.bin"
.endif
