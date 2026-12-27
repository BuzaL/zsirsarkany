; ---------------------------------------------------------------------------
; The first program on the tape (loaded by the KERNAL): shows the title and loads the game,
; which follows in a faster format, see tools/tap.js. About 400 bytes a second, 8 times the
; KERNAL's speed. The picture stays on: the two pulse lengths differ by more than a bad line.
; ---------------------------------------------------------------------------
.include "loader.inc"
SCREEN  = $c000                 ; above everything the game covers while it loads
FONT    = $c800
COLOURS = $d800
RUN     = $c400                 ; the loading routine
CH_BAR  = 64
PULSE_LIMIT = 290               ; cycles; pulses are 224 and 384 long, see tools/tap.js
ENTRY   = $080d
p       = $fb
start_  = $a7                   ; free now: BASIC's and the tape's variables
end_    = $a9
byte    = $ab
sum     = $ac
step    = $ad                   ; bytes until the bar grows
.segment "LOADADDR"
        .word $0801
.segment "CODE"
        .word next, 2026
        .byte $9e, "2061", 0            ; SYS 2061
next:   .word 0
        sei
        lda #0
        sta $d020
        sta $d021
        tax
:       lda #0
        sta SCREEN,x
        sta SCREEN+$100,x
        sta SCREEN+$200,x
        sta SCREEN+$2e8,x
        lda font,x
        sta FONT,x
        lda font+$100,x
        sta FONT+$100,x
        lda routine,x
        sta RUN,x
        inx
        bne :-
        lda #$ff                        ; a character for the bar
        ldx #3
:       sta FONT + CH_BAR*8 + 2,x
        dex
        bpl :-
        ldx #0
:       lda t_title,x
        cmp #$ff
        beq :+
        sta SCREEN + 10*40 + (40 - LEN_TITLE) / 2,x
        lda #5
        sta COLOURS + 10*40 + (40 - LEN_TITLE) / 2,x
        inx
        bne :-
:       lda $dd00                       ; the VIC looks at $c000-$ffff
        and #$fc
        sta $dd00
        lda #$02
        sta $d018
        jmp RUN

routine: .org RUN
        lda #$7f
        sta $dc0d                       ; no interrupts, only their flags
        sta $dd0d
        lda $dd0d
        lda #$2f
        sta 0
        lda #$07                        ; motor on
        sta 1
        lda #<PULSE_LIMIT
        sta $dd06
        lda #>PULSE_LIMIT
        sta $dd07
find:   jsr pulse                       ; search for the pilot tone: bytes of 2
        rol byte
        lda byte
        cmp #2
        bne find
pilot:  jsr get
        cmp #2
        beq pilot
        ldx #9                          ; then 9, 8, 7 ... 1
        bne :++
:       jsr get
:       stx sum
        cmp sum
        bne find
        dex
        bne :--
:       jsr get                         ; first address, address after the last
        sta start_,x
        inx
        cpx #4
        bne :-
        lda end_+1                      ; pages for one step of the bar: 32 steps at most
        sec
        sbc start_+1
        lsr
        lsr
        lsr
        lsr
        lsr
        tax
        inx
        stx pages+1
        stx step
        ldy #0
        sty sum
        sty p
load:   jsr get
        sta (start_),y
        eor sum
        sta sum
        inc start_
        bne same
        inc start_+1
        dec step
        bne same
pages:  lda #0
        sta step
        ldx p
        inc p
        lda #CH_BAR
        sta SCREEN + 13*40 + 7,x
        lda #14
        sta COLOURS + 13*40 + 7,x
same:   lda start_
        cmp end_
        lda start_+1
        sbc end_+1
        bcc load
        jsr get
        cmp sum
        bne wrong
        lda #$37                        ; motor off
        sta 1
        jmp ENTRY
wrong:  lda #$37
        sta 1
        lda #2                          ; red border: the tape could not be read
        sta $d020
        jmp *

get:    sty keep+1                      ; next byte; keeps X and Y
        lda #1
        sta byte
:       jsr pulse
        rol byte
        bcc :-
keep:   ldy #0
        lda byte
        rts
pulse:  lda #$10                        ; next pulse; carry = the long one
:       bit $dc0d
        beq :-
        lda $dd0d                       ; has timer B run out in the meantime?
        ldy #$19                        ; start it again, once
        sty $dd0f
        lsr
        lsr
        rts
        .reloc
.assert * - routine <= 256, error, "the routine is copied as one page"
        loader_texts
font:   .incbin "loaderfont.bin"
        .res 512 - (* - font), 0
