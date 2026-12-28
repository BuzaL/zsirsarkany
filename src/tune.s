; ---------------------------------------------------------------------------
; The tune of the language menu, "Útlevél": three voices, one byte for a note. Notes and instruments: tools/globe.js.
;   $00 rest, $01-$5f note (1 = C-0)     $60-$6f instrument     $70-$7f chord     $80-$fe length in pictures of the next notes
;   $ff from the beginning
; tune_play is called once a picture. Every continent has its own instrument for the melody (tune_lead). tune_hush: silence,
; while the globe turns or the KERNAL loads; afterwards it goes on where it was.
; ---------------------------------------------------------------------------
SID = $d400
tune_init:
        ldx #2
:       lda #1
        sta t_left,x
        lda #0
        sta t_chord,x
        sta t_instr,x
        jsr t_begin
        dex
        bpl :-
        lda #15
        sta SID+24
        rts
tune_lead:                              ; the melody's instrument for continent X
        lda lead_instrument,x
        sta t_instr+2
        rts
tune_hush:
        lda #0
        sta SID+4
        sta SID+11
        sta SID+18
        rts
t_begin:
        lda voice_lo,x
        sta t_at_lo,x
        lda voice_hi,x
        sta t_at_hi,x
        rts

tune_play:
        inc t_clock
        ldx #2
t_voice:
        dec t_left,x
        beq @next
        lda t_left,x
        cmp #3                          ; the key is let go a little earlier
        bne @to_sound
@rest:  lda t_wave,x
        and #$fe
        sta t_wave,x
@to_sound:
        jmp t_sound
@again: jsr t_begin
@next:  lda t_at_lo,x
        sta tp
        lda t_at_hi,x
        sta tp+1
        inc t_at_lo,x
        bne :+
        inc t_at_hi,x
:       ldy #0
        lda (tp),y
        cmp #$60
        bcc @note
        cmp #$ff
        beq @again
        cmp #$80
        bcc @what
        and #$7f                        ; the length of the next notes
        sta t_length,x
        bne @next
@what:  cmp #$70
        and #$0f
        bcs :+
        sta t_instr,x
        bcc @next
:       sta t_chord,x
        bcs @next
@note:  pha
        lda t_length,x
        sta t_left,x
        lda #0
        sta t_age,x
        pla
        beq @rest
        sta t_note,x
        ldy t_instr,x                   ; a new note: envelope, pulse width, gate
        lda i_wave,y
        sta t_wave,x
        lda i_attack,y
        pha
        lda i_sustain,y
        pha
        lda i_pulse,y
        ldy sid_at,x
        sta SID+3,y
        pla
        sta SID+6,y
        pla
        sta SID+5,y
        lda #8                          ; (test bit: it starts at once)
        sta SID+4,y

t_sound:
        lda t_chord,x
        beq @plain
        asl
        asl
        sta t_tmp
        lda t_age,x                     ; broken chord: another note every other picture
        lsr
        and #3
        clc
        adc t_tmp
        tay
        lda arps,y
@plain: clc
        adc t_note,x
        ldy t_instr,x
        clc
        adc i_octave,y
        ldy #0
:       cmp #13
        bcc :+
        sbc #12
        iny
        bne :-
:       sty t_tmp                       ; octave
        tay
        lda freq_lo-1,y
        sta t_freq
        lda freq_hi-1,y
        ldy t_tmp
        beq @done
:       asl t_freq
        rol
        dey
        bne :-
@done:  sta t_freq+1
        lda t_age,x                     ; long notes begin to sway
        cmp #14
        bcc @still
        lda t_chord,x
        bne @still
        lda t_clock
        lsr
        and #7
        tay
        lda sway,y
        clc
        adc t_freq
        sta t_freq
        bcc @still
        inc t_freq+1
@still: inc t_age,x
        ldy sid_at,x
        lda t_freq
        sta SID,y
        lda t_freq+1
        sta SID+1,y
        lda t_wave,x
        sta SID+4,y
        dex
        bmi :+
        jmp t_voice
:       rts
sid_at: .byte 0, 7, 14
sway:   .byte 0, 14, 24, 30, 24, 14, 4, 0
freq_lo: .byte $16,$27,$39,$4b,$5f,$74,$8a,$a1,$ba,$d4,$f0,$0e  ; PAL, octave 0
freq_hi: .byte $01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$01,$02
