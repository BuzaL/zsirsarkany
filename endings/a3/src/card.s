; ---------------------------------------------------------------------------
; The cards between the scenes, as in an old cartoon: two lines of big letters. Behind them the next scene is unpacked.
; ---------------------------------------------------------------------------
.include "a3.inc"
.importzp fire, frames
.import look_at_fire, music_step, sid_out, leave, text_lo, text_hi, row40_lo, row40_hi
.import sfx
.export card, card_off, card_wait, card_ticks
SCREEN = $0400
.segment "ZEROPAGE": zeropage
c:      .res 2
e:      .res 2
g:      .res 1
.segment "BSS"
card_time: .res 1
card_col: .res 1
card_ticks: .res 1                      ; <> 0: a clock, for the time that passes
.segment "CARDCODE"
.proc card                              ; X, Y = the two texts
        stx c
        tya
        pha
        jsr card_off
        sta $d015
        ldx #0
        lda #0
:       .repeat 4, i
        sta SCREEN + i*256,x
        .endrepeat
        inx
        bne :-
        ldx c
        ldy #8
        lda #7
        jsr line
        pla
        tax
        ldy #13
        lda #1
        jsr line
        lda $dd00
        ora #3
        sta $dd00
        lda #$1e                        ; screen $0400, characters $3800
        sta $d018
        lda #8
        sta $d016
        lda #0
        sta card_time
        next_irq 240, irq_b
        lda #1
        sta $d01a
        sta $d019
        lda #$1b
        sta $d011
        cli
        rts
.endproc
.proc line                              ; text X in the middle of row Y, colour A
        sta card_col
        lda text_lo,x
        sta e
        lda text_hi,x
        sta e+1
        sty g
        ldy #$ff
:       iny
        lda (e),y
        bne :-
        sty c
        lda #20                         ; two characters for each letter
        sec
        sbc c
        ldy g
        clc
        adc row40_lo,y
        sta c
        lda row40_hi,y
        adc #>SCREEN
        sta c+1
        ldy #0
next:   lda (e),y
        beq done
        sec                             ; letter n: characters 1 + 4 * (n - 1) and so on
        sbc #1
        asl
        asl
        sta g
        inc g
        tya
        pha
        ldy #0
        jsr put
        iny
        jsr put
        ldy #40
        jsr put
        iny
        jsr put
        lda c
        clc
        adc #2
        sta c
        bcc :+
        inc c+1
:       pla
        tay
        iny
        bne next
done:   rts
put:    lda g
        inc g
        sta (c),y
        lda c+1
        pha
        ora #$d8                        ; its colour
        and #$db
        sta c+1
        lda card_col
        sta (c),y
        pla
        sta c+1
        rts
.endproc
.proc irq_a
        enter_irq
        ldx #0
        jsr sid_out
        next_irq 240, irq_b
        lda #1
        sta $d019
        cli
        ldx #32
        jsr music_step
        jmp leave
.endproc
.proc irq_b
        enter_irq
        ldx #32
        jsr sid_out
        jsr look_at_fire
        inc card_time
        bne :+
        dec card_time
:       lda card_ticks
        beq quiet
        dec card_ticks
        and #15
        bne quiet
        lda card_ticks
        and #16
        beq :+
        lda #SFX_TICK ^ SFX_TOCK
:       eor #SFX_TOCK
        jsr sfx
quiet:  next_irq 84, irq_a
        lda #1
        sta $d019
        cli
        ldx #0
        jsr music_step
        jmp leave
.endproc
.proc card_wait                         ; until it has been there for A frames, or fire
:       cmp card_time
        bcc :+
        ldx fire
        beq :-
:       rts
.endproc
.proc card_off
        sei                             ; (below the picture, or the rest of it would be garbage)
:       lda $d011
        bpl :-
        lda #0
        sta $d011
        rts
.endproc
