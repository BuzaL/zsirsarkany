; ---------------------------------------------------------------------------
; Sounds. One column per part of the song (see the section list in data.s):
;   0 start  1 field  2 zigzag  3 denser  4 black hole  5 horizon  6 silence  7 game over
;
; ADSR rule: attack, decay and release use the SAME digit within a voice. That
; way the SID's envelope bug (late notes) can never strike, without hard restarts.
; ---------------------------------------------------------------------------
.include "../config.inc"
.export inst_wave, inst_ad, inst_sr, inst_vib, inst_pwspeed, inst_pwbase, inst_cut
.export filt_base, filt_env, prog_lo, prog_hi, shot_mask, slice_lo, slice_hi
.segment "MUSIC"

; Tables are laid out as voice 1 (lead) row, voice 2 (arpeggio) row, voice 3 (bass) row.
; Waveforms: $10 triangle, $20 sawtooth, $40 pulse, $80 noise
inst_wave:    .byte $40,$40,$40,$40,$20,$20,$40,$40
              .byte $40,$40,$40,$40,$40,$40,$40,$40
              .byte $20,$20,$20,$20,$20,$40,$20,$40
inst_ad:      .byte $22,$22,$11,$22,$22,$22,$22,$22
              .byte $11,$11,$11,$11,$11,$11,$11,$11
              .byte $11,$11,$11,$11,$11,$11,$11,$11
inst_sr:      .byte $b2,$b2,$b1,$b2,$c2,$d2,$02,$92
              .byte $51,$41,$41,$41,$51,$61,$01,$01
              .byte $e1,$e1,$e1,$e1,$e1,$f1,$01,$b1
inst_vib:     .byte 1,1,1,1,2,3,0,0             ; vibrato depth, 1 = about a quarter semitone
              .byte 0,0,0,0,0,0,0,0
              .byte 0,0,0,0,0,0,0,0
inst_pwspeed: .byte 3,3,5,3,3,3,0,0             ; pulse width sweep per call
              .byte 1,1,1,1,2,3,0,0
              .byte 0,0,0,0,0,4,0,0
inst_pwbase:  .byte 3,3,2,3,3,3,8,8             ; narrowest pulse width (high nibble, $8 = square)
              .byte 1,1,1,1,1,1,8,8
              .byte 8,8,8,8,8,4,8,8
inst_cut:     .byte 0,0,0,0,0,0,0,2             ; close the gate this many ticks early
              .byte 0,0,0,0,0,0,0,0
              .byte 0,0,0,0,0,0,0,2

; Bass filter (6581): cutoff = base + envelope, the envelope restarts on every bass note.
filt_base:    .byte $38,$38,$3c,$40,$44,$50,$30,$40
filt_env:     .byte $48,$50,$50,$58,$68,$60,$00,$40

; ---------------------------------------------------------------------------
; Drums and effects: one line per 10 ms: waveform, pitch (high byte). 0 ends.
; They borrow a voice: drums from the bass, effects from the arpeggio.
; ---------------------------------------------------------------------------
prog_lo: .lobytes kick, snare, hat, zap, boom, blip
prog_hi: .hibytes kick, snare, hat, zap, boom, blip

kick:   .byte $80,$50, $40,$10, $40,$0c, $40,$09, $40,$06, $10,$05, $10,$04, 0
snare:  .byte $40,$12, $80,$58, $80,$50, $80,$48, $80,$40, $80,$38, $80,$30, $80,$2a, 0
hat:    .byte $80,$f8, $80,$d8, 0
zap:    .byte $40,$b9, $40,$96, $40,$7a, $40,$64, $40,$53, $40,$45, $40,$39, $40,$30, $40,$29, $40,$23, $40,$1f, $40,$1b, $40,$18, $40,$16, 0
; For the game, not used by the song:
boom:   .byte $80,$40, $80,$30, $80,$28, $80,$22, $80,$1c, $80,$18, $80,$14, $80,$11, $80,$0f, $80,$0d, $80,$0b, $80,$09, $80,$08, $80,$07, $80,$06, 0
blip:   .byte $40,$30, $40,$30, $40,$48, $40,$48, 0

; ---------------------------------------------------------------------------
; PREMIX shots: what each tick (32nd note) after the trigger plays: a slice of the
; shot, or 0 = the music. $ff ends; after that the next shot may start.
; An arpeggio note is two ticks long.
; ---------------------------------------------------------------------------
shot_mask: .byte 1, 2, 0, 3, $ff

; Slices, one line per 10 ms: waveform, semitones above the arpeggio note of that
; moment. 0 ends, the last line is held. Ending on 0, 12, 24 keeps it in tune.
slice_lo: .lobytes slice1, slice2, slice3
slice_hi: .hibytes slice1, slice2, slice3
slice1: .byte $40,31, $40,27, $40,24, 0
slice2: .byte $40,19, $40,15, $40,12, 0
slice3: .byte $40,12, $40,7,  $40,0, 0
