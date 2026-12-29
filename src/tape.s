; ---------------------------------------------------------------------------
; The first program on the tape. The KERNAL loads it, slowly, so it is short: it only brings the routine that loads the rest in
; a faster format (tools/tap.js; about 390 bytes a second, 8 times the KERNAL's speed). That is two more blocks:
;   1. src/tape2.s: the opening picture and one language. It puts the picture on the screen and calls the routine again
;   2. the game, while the picture stays there
; The bar in the lower border grows over both. The two pulse lengths differ by more than a bad line, so the screen stays on.
; ---------------------------------------------------------------------------
.include "tape.inc"
PULSE_LIMIT = 316               ; cycles; pulses are 224 and 408 long, see tools/tap.js
p       = $fb
start_  = $a7                   ; free now: BASIC's and the tape's variables. These six come from the tape
end_    = $a9                   ; (the address behind the last one)
rate    = $ab                   ; how much the bar grows for each page, in 1/256 steps
last    = $ac                   ; bit 7: this is the game
byte    = $ad
sum     = $ae
grown   = $af
bar     = $f7
.segment "LOADADDR"
        .word $0801
.segment "CODE"
        .word next, 2026
        .byte $9e, "2061", 0            ; SYS 2061
next:   .word 0
        sei
        ldx #0
        stx $d020
        stx $d021
        stx $d01c
        stx $d017
        stx $d01d
        stx grown
        lda #$7b                        ; a mode that does not exist: a black screen, whatever the memory holds
        sta $d011
:       lda routine,x
        sta LOADER,x
        lda #0
        sta SPRITES,x
        sta SPRITES+$100,x
        lda #$7b
        sta LINES,x
        inx
        bne :-
        lda #$73                        ; at the end of line 247 the VIC sees a high screen, at the end of 251 a low one: no border
        sta LINES+248
        sta LINES+249
        sta LINES+250
        sta LINES+251
        ldx #7
:       txa
        ora #<(SPRITES / 64)
        sta SCREEN+$3f8,x
        lda #15
        sta $d027,x
        dex
        bpl :-
        ldx #14                         ; 24 letters in the middle
        lda #0                          ; the last one begins at 256
:       sta $d000,x
        pha
        lda #253
        sta $d001,x
        pla
        sec
        sbc #24
        dex
        dex
        bpl :-
        lda #$80
        sta $d010
        asl
        sta $d01b
        lda #$ff
        sta $d015
        lda #<BAR
        sta bar
        lda #>BAR
        sta bar+1
        lda $dd00
        and #$fc
        sta $dd00
        lda #$38                        ; screen at $cc00, bitmap at $e000
        sta $d018
        jmp LOADER

routine: .org LOADER
        lda #$7f
        sta $dc0d                       ; no interrupts, only their flags
        sta $dd0d
        lda #0                          ; stop the timers of CIA 1: pulse looks at their flags as well
        sta $dc0e
        sta $dc0f
        lda #$2f
        sta 0
        lda #$05                        ; motor on; RAM instead of the ROMs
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
:       jsr get                         ; first address, address after the last, rate, last
        sta start_,x
        inx
        cpx #6
        bne :-
        ldy #0
        sty sum
load:   jsr get
        sta (start_),y
        eor sum
        sta sum
        inc start_
        bne same
        inc start_+1
        lda grown
        clc
        adc rate
        sta grown
        bcc same
        lda #$ff                        ; 8 pixels more, two lines
        sta (bar),y
        ldy #3
        sta (bar),y
        ldy #0
        inc bar
        lda bar
        and #$3f
        cmp #(<BAR & $3f) + 3
        bne same
        lda bar                         ; the next sprite
        adc #64 - 3 - 1                 ; carry is set
        sta bar
        bcc same
        inc bar+1
same:   .assert * = HOOK, error, "HOOK in tape.inc is wrong"
        bit $ffff                       ; (keeps A and the carry, Y = 0)
        lda start_
        cmp end_
        lda start_+1
        sbc end_+1
        bcc load
        jsr get
        cmp sum
        bne wrong
        bit last
        bpl :+
        lda #$0b                        ; dark: the game unpacks itself all over the memory
        sta $d011
        lda #$37                        ; motor off
        sta 1
:       .assert * = LEAVE, error, "LEAVE in tape.inc is wrong"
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
pulse:  ldy $d012                       ; next pulse; carry = the long one. Meanwhile the border is opened
        lda LINES,y
        sta $d011
        bit $dc0d                       ; (LINES: bit 4 is always set, bit 2, the alarm clock, never)
        beq pulse
        lda $dd0d                       ; has timer B run out in the meantime?
        ldy #$19                        ; start it again, once
        sty $dd0f
        lsr
        lsr
        rts
        .reloc
.assert * - routine <= 256, error, "the routine is copied as one page"
        .res 256 - (* - routine), 0
