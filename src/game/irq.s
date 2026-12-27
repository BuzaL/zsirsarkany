; ---------------------------------------------------------------------------
; Raster interrupts: six bands of sprites, two music calls, one frame change.
; ---------------------------------------------------------------------------
.segment "RODATA"
EV_MUSIC = $80
EV_FRAME = $c0
ev_line: .byte PLAY_LINE_A
         .repeat 5, i
         .byte BAND_TOP + i * BAND_H
         .endrepeat
         .byte PLAY_LINE_B, BAND_TOP + 5 * BAND_H, FRAME_LINE
ev_what: .byte EV_MUSIC, 0, 5, 10, 15, 20, EV_MUSIC, 25, EV_FRAME
EVENTS = * - ev_what
.assert BAND_TOP + 4 * BAND_H + 7 < PLAY_LINE_B, error, "band and music interrupts are too close"

.segment "CODE"
.macro next_event
        ldx event
        inx
        cpx #EVENTS
        bcc :+
        ldx #0
:       stx event
        lda ev_line,x
        sta $d012
        lda #1
        sta $d019
.endmacro

irq:    pha
        txa
        pha
        ldx event
        lda ev_what,x
        bpl bands
        jmp special
bands:  ora front
        tax
        .repeat SLOTS, i                ; heights first: they are needed first
        lda b_y+i,x
        sta SPR_X + 7 + i*2
        .endrepeat
        .repeat SLOTS, i
        lda b_x+i,x
        sta SPR_X + 6 + i*2
        .endrepeat
        lda b_msb,x
        sta SPR_MSB
        .repeat SLOTS, i
        lda b_ptr+i,x
        sta SPR_PTR + 3 + i
        .endrepeat
        .repeat SLOTS, i
        lda b_col+i,x
        sta SPR_COL + 3 + i
        .endrepeat
        next_event
        pla
        tax
        pla
nmi:    rti

special:
        asl                             ; $80 -> 0, $c0 -> $80
        bmi new_frame
        next_event
        tya
        pha
        cli                             ; bands may interrupt the music
        lda sound
        bmi silent
        cmp #3                          ; a shot has its own ways of getting into the music
        bne :+
        jsr music_shot
        jmp :++
:       jsr sfx_play
:       lda #$ff
        sta sound
silent: jsr music_play
        pla
        tay
        pla
        tax
        pla
        rti

new_frame:
        lda ready
        beq late
        lda front                       ; show the other half
        eor #32
        sta front
        ldx #2
:       lda so_ptr,x
        sta SPR_PTR,x
        lda so_col,x
        sta SPR_COL,x
        dex
        bpl :-
        lda so_x
        sta SPR_X
        lda so_y
        sta SPR_X+1
        lda so_x+1
        sta SPR_X+2
        lda so_y+1
        sta SPR_X+3
        lda so_x+2
        sta SPR_X+4
        lda so_y+2
        sta SPR_X+5
        lda charset_bits
        sta $d018
        lda border
        sta $d020
        lda #0
        sta ready
        beq :+
late:   inc lost
:       inc frame
        next_event
        pla
        tax
        pla
        rti
