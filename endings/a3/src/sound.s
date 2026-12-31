; ---------------------------------------------------------------------------
; Music and sound effects.
;
; The game's player (src/music) is used as it is; only its "SID = $D400" becomes "SID = $0380" when it is built (Makefile).
; So it writes into memory, "music_step" adds the sound effect (it takes the arpeggio's voice) and puts all into one of
; two buffers, and "sid_out" sends a buffer to the chip at a fixed moment: the picture leaves no time for the player at
; the right place, but enough for sid_out.
; A new note needs the gate to go off and on within one step. In memory that would be lost; it is seen from the
; attack/decay register, which the player writes with every new note and never otherwise.
; ---------------------------------------------------------------------------
.include "a3.inc"
.import music_init, music_play, music_part, shot_mode
.export sound_init, music_step, sid_out, sfx, tune, music_on, rnd
.segment "SHADOW"
        .res 32
.segment "BSS"
buffers:  .res 64               ; two times: 25 registers, then for each voice: strike the envelope again
music_on: .res 1
fade:     .res 1                ; <> 0: the music fades out, steps to go
fx_on:    .res 1
fx_left:  .res 1                ; steps left of this line
fx_new:   .res 1                ; strike
fx_reg:   .res 7                ; its registers
fx_step:  .res 2
fx_rasp:  .res 1
fx_back:  .res 1                ; the arpeggio gets its voice back
.segment "ZEROPAGE": zeropage
fx_ptr:   .res 2
snd:      .res 2
seed:     .res 1
noise:    .res 1
.segment "SOUNDCODE"
.proc sound_init
        lda #0
        ldx #$1f
:       sta SHADOW,x
        dex
        bpl :-
        ldx #63
:       sta buffers,x
        dex
        bpl :-
        sta music_on
        sta fade
        sta fx_on
        sta fx_back
        sta shot_mode
        ldx #$18
:       sta SID,x
        dex
        bpl :-
        lda #$1f
        sta SHADOW+$18
        lda #$5d
        sta seed
        sta noise
        rts
.endproc

FADE_STEP  = 5                  ; steps (there are 100 a second) for each of the 15 levels of loudness
FADE_AFTER = 4                  ; and then until the volume is up again, for the effects
.proc tune                              ; A = MUSIC_... or $ff: it fades out, within 0.8 s. Call with interrupts off or from them
        cmp #$ff
        beq quiet
        jsr music_part
        lda #1
        sta music_on
        lda #0
        sta fade
        rts
quiet:  lda #15 * FADE_STEP + FADE_AFTER
        sta fade
        rts
.endproc
.proc fading                            ; one step of that; X = the buffer. Effects before its end get softer, too
        dec fade
        lda fade
        sec
        sbc #FADE_AFTER
        bcs :+
        lda #0
:       ldy #$10
div:    cmp #FADE_STEP
        bcc :+
        sbc #FADE_STEP
        iny
        bne div                         ; always
:       tya
        sta buffers+24,x
        cpy #$10
        bne out
        lda #0                          ; silence: the voices go out at once
        sta music_on
        ldy #14
:       sta SHADOW+4,y
        sta SHADOW+6,y
        tya
        sec
        sbc #7
        tay
        lda #0
        bcs :-
out:    rts
.endproc

.proc rnd
        lda seed
        asl
        bcc :+
        eor #$1d
:       sta seed
        rts
.endproc

.proc sfx                               ; A = SFX_...
        php
        sei
        stx snd
        tax
        lda fx_lo,x
        sta fx_ptr
        lda fx_hi,x
        sta fx_ptr+1
        ldx #1
        stx fx_on
        dex
        stx fx_left
        ldx snd
        plp
        rts
.endproc

.proc music_step                        ; X = 0 or 32: which buffer. Changes everything
        stx snd+1
        lda #$ff
        sta SHADOW+5
        sta SHADOW+12
        sta SHADOW+19
        lda music_on
        beq :+
        jsr music_play
:       ldx snd+1
        ldy #0
:       lda SHADOW,y                    ; copy
        sta buffers,x
        inx
        iny
        cpy #25
        bne :-
        ldx snd+1
        lda fade
        beq :+
        jsr fading
:
        .repeat 3, v
        lda SHADOW+5+7*v                ; a new note?
        cmp #$ff
        beq :+
        sta kept+v
        lda #1
        bne :++
:       lda kept+v
        sta buffers+5+7*v,x
        lda #0
:       sta buffers+25+v,x
        .endrepeat
        lda fx_on
        bne effect
        lda fx_back
        beq out
        lda #0
        sta fx_back
        lda #1                          ; the arpeggio goes on with its own envelope
        sta buffers+26,x
out:    rts
effect: lda fx_left
        bne run
        ldy #0                          ; next line of the effect
        lda (fx_ptr),y
        bne :+
        sta fx_on
        lda #1
        sta fx_back
        lda #0
        sta buffers+11,x
        rts
:       sta fx_reg+4
        iny
        lda (fx_ptr),y
        sta fx_new
        beq :+                          ; 0: goes on without a new stroke
        sta fx_reg+5
:       iny
        lda (fx_ptr),y
        sta fx_reg+6
        iny
        lda (fx_ptr),y
        sta fx_reg+3
        iny
        lda (fx_ptr),y
        beq :+                          ; 0: the pitch goes on from where it is
        sta fx_reg+1
        lda #0
        sta fx_reg
:       iny
        lda (fx_ptr),y
        sta fx_step
        iny
        lda (fx_ptr),y
        sta fx_step+1
        iny
        lda (fx_ptr),y
        sta fx_left
        iny
        lda (fx_ptr),y
        sta fx_rasp
        lda fx_ptr
        clc
        adc #9
        sta fx_ptr
        bcc run
        inc fx_ptr+1
run:    dec fx_left
        ldx snd+1
        ldy #0
:       lda fx_reg,y
        sta buffers+7,x
        inx
        iny
        cpy #7
        bne :-
        ldx snd+1
        lda noise                       ; (its own dice: otherwise the pictures would depend on which of the two comes first)
        asl
        bcc :+
        eor #$1d
:       sta noise
        and fx_rasp
        eor buffers+8,x
        sta buffers+8,x
        lda fx_new
        sta buffers+26,x
        lda #0
        sta fx_new
        clc
        lda fx_reg
        adc fx_step
        sta fx_reg
        lda fx_reg+1
        adc fx_step+1
        sta fx_reg+1
        rts
.segment "BSS"
kept:   .res 3
.segment "SOUNDCODE"
.endproc

.proc sid_out                           ; X = 0 or 32
        .repeat 3, v
        lda buffers+25+v,x
        beq :+
        lda buffers+4+7*v,x             ; gate off, the new envelope, and on again below
        and #$fe
        sta SID+4+7*v
        lda buffers+6+7*v,x
        sta SID+6+7*v
        lda buffers+5+7*v,x
        sta SID+5+7*v
:       lda buffers+7*v,x
        sta SID+7*v
        lda buffers+1+7*v,x
        sta SID+1+7*v
        lda buffers+2+7*v,x
        sta SID+2+7*v
        lda buffers+3+7*v,x
        sta SID+3+7*v
        lda buffers+4+7*v,x
        sta SID+4+7*v
        lda buffers+6+7*v,x
        sta SID+6+7*v
        .endrepeat
        lda buffers+$16,x
        sta SID+$16
        lda buffers+$17,x
        sta SID+$17
        lda buffers+$18,x
        sta SID+$18
        rts
.endproc

; One line: waveform + gate, attack/decay (0 = no new stroke), sustain/release, pulse width, pitch (0 = go on), change of the
; pitch per step (10 ms), steps, rasp (random bits in the pitch). 0 = the end.
.macro line wave, ad, sr, pw, pitch, change, steps, rasp
        .byte wave, ad, sr, pw, pitch, <(change), >(change), steps, rasp
.endmacro
.segment "RODATA"
fx_lo:  .lobytes what, aha, chomp, chew, gulp, swell, pop, rumble, burp, slurp, whoosh, twinkle, tick, bonk, hiccup, tock, belch
fx_hi:  .hibytes what, aha, chomp, chew, gulp, swell, pop, rumble, burp, slurp, whoosh, twinkle, tick, bonk, hiccup, tock, belch
what:   line $41, $11, $a6, 6, $0c, $00c0, 12, 0
        line $41, 0, $a6, 6, 0, $0220, 9, 0
        line $40, 0, $08, 6, 0, 0, 8, 0
        .byte 0
aha:    line $41, $11, $b4, 4, $22, 0, 7, 0
        line $41, $11, $b8, 4, $44, $0020, 16, 0
        line $40, 0, $09, 4, 0, 0, 14, 0
        .byte 0
chomp:  line $81, $11, $f2, 8, $50, <(-$0800) | $f800, 3, $0f
        line $21, $11, $f3, 8, $12, $fe80, 6, 3
        line $81, 0, $f3, 8, $18, $fd00, 5, 7
        line $80, 0, $04, 8, $0a, 0, 6, 0
        .byte 0
chew:   line $41, $11, $93, 3, $07, $0140, 7, 1
        line $81, 0, $93, 3, $14, $fe00, 3, 3
        line $40, 0, $04, 3, $08, 0, 4, 0
        .byte 0
gulp:   line $11, $11, $f4, 8, $16, $feb0, 11, 0
        line $11, 0, $f4, 8, $05, $0200, 9, 0
        line $10, 0, $05, 8, 0, $0200, 5, 0
        .byte 0
swell:  line $41, $11, $a4, 2, $06, $0040, 60, 0
        line $41, 0, $a4, 3, 0, $00c0, 34, 4
        line $40, 0, $03, 3, 0, 0, 2, 0
        .byte 0
pop:    line $81, $11, $f4, 8, $a0, $f000, 4, 0
        line $11, $11, $f6, 8, $30, $fc80, 12, 0
        line $10, 0, $06, 8, 0, $ff00, 10, 0
        .byte 0
rumble: line $21, $33, $a8, 8, $03, $0004, 34, 1
        line $21, 0, $a8, 8, $04, $fff0, 30, 3
        line $20, 0, $08, 8, 0, 0, 12, 0
        .byte 0
burp:   line $21, $11, $f8, 8, $07, $ffc0, 6, 1        ; it starts high...
        line $21, 0, $f8, 8, $05, $fffa, 44, 3         ; ...rolls in the throat...
        line $21, 0, $f8, 8, $04, $0008, 26, 7
        line $81, 0, $f8, 8, $08, $ffe0, 10, 7         ; ...and ends wet
        line $20, 0, $09, 8, $03, 0, 20, 1
        .byte 0
belch:  line $21, $11, $f8, 8, $09, $ffb8, 9, 3        ; the big one: twice as long
        line $21, 0, $f8, 8, $05, $fffc, 60, 7
        line $21, 0, $f8, 8, $04, $0006, 64, 15
        line $21, 0, $f8, 8, $05, $fff8, 40, 7
        line $81, 0, $f8, 8, $0a, $ffe0, 16, 15
        line $20, 0, $0a, 8, $03, 0, 30, 1
        .byte 0
slurp:  line $81, $22, $a6, 8, $10, $0060, 50, $11
        line $11, 0, $f6, 8, $20, $0280, 26, 4
        line $10, 0, $06, 8, 0, 0, 6, 0
        .byte 0
whoosh: line $81, $33, $75, 8, $08, $0200, 12, 3
        line $80, 0, $07, 8, 0, $fe00, 12, 3
        .byte 0
twinkle:line $11, $11, $93, 8, $65, 0, 4, 0
        line $11, $11, $96, 8, $87, 0, 5, 0
        line $10, 0, $07, 8, 0, 0, 10, 0
        .byte 0
tick:   line $41, $11, $82, 2, $30, $f800, 3, 0
        line $40, 0, $02, 2, 0, 0, 2, 0
        .byte 0
tock:   line $41, $11, $82, 2, $1c, $fa00, 3, 0
        line $40, 0, $02, 2, 0, 0, 2, 0
        .byte 0
bonk:   line $11, $11, $f5, 8, $0e, $ff40, 12, 0
        line $10, 0, $05, 8, 0, 0, 6, 0
        .byte 0
hiccup: line $11, $11, $f3, 8, $0a, $0400, 8, 0
        line $10, 0, $02, 8, 0, 0, 3, 0
        .byte 0
