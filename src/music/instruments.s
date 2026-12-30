; ---------------------------------------------------------------------------
; Sounds. One column per part of the song (see the section list in data.s):
;   0 start  1 field  2 zigzag  3 denser  4 black hole  5 horizon  6 silence  7 sad
;   8 victory  9 menu  10 vortex
;
; ADSR rule: attack, decay and release use the SAME digit within a voice. That
; way the SID's envelope bug (late notes) can never strike, without hard restarts.
; ---------------------------------------------------------------------------
.include "../config.inc"
.ifdef WS_GAME
.include "gamesounds.inc"
.endif
.export inst_wave, inst_ad, inst_sr, inst_vib, inst_pwspeed, inst_pwbase
.export filt_base, filt_env, prog_lo, prog_hi, prog_waves
.exportzp WAVES
.export premix_mask, fx_data
.export FX_MEDIUM, FX_BIG, FX_VACUUM
.importzp SECTION_KINDS
.segment "MUSIC"

; Tables are laid out as voice 1 (lead) row, voice 2 (arpeggio) row, voice 3 (bass) row.
; Waveforms: $10 triangle, $20 sawtooth, $40 pulse, $80 noise
;                    start field zig denser hole horizon silence sad victory menu vortex
.if .defined(WS_GAME) .and (.not .defined(WS_FILM))     ; the game: the same with the levels of music and chords that were chosen, tools/sounds/choose.py. (The films keep these here)
.include "gameinstruments.inc"
.else
inst_wave:    .byte $40,$40,$40,$40,$20,$20,$40,$10, $40,$40,$40
              .byte $40,$40,$40,$40,$40,$40,$40,$40, $40,$40,$40
              .byte $20,$20,$20,$20,$20,$40,$20,$20, $20,$20,$20
inst_ad:      .byte $22,$22,$11,$22,$22,$22,$22,$33, $22,$22,$22
              .byte $11,$11,$11,$11,$11,$11,$11,$11, $11,$11,$11
              .byte $11,$11,$11,$11,$11,$11,$11,$11, $11,$11,$11
inst_sr:      .byte $b2,$b2,$b1,$b2,$c2,$d2,$02,$e3, $c2,$b2,$c2
              .byte $51,$41,$41,$41,$51,$61,$01,$31, $71,$51,$51
              .byte $e1,$e1,$e1,$e1,$e1,$f1,$01,$c1, $e1,$e1,$e1
.ifndef WS_GAME
inst_vib:     .byte 1,1,1,1,2,3,0,2, 1,1,1      ; vibrato depth, 1 = about a quarter semitone; only the lead
.endif
inst_pwspeed: .byte 3,3,5,3,3,3,0,1, 2,3,4      ; pulse width sweep per call
              .byte 1,1,1,1,2,3,0,1, 1,1,2
              .byte 0,0,0,0,0,4,0,0, 0,0,0
inst_pwbase:  .byte 3,3,2,3,3,3,8,8, 3,3,2      ; narrowest pulse width (high nibble, $8 = square)
              .byte 1,1,1,1,1,1,8,4, 2,1,1
              .byte 8,8,8,8,8,4,8,8, 8,8,8
.endif
.ifdef WS_GAME
inst_vib:     .byte 1,1,1,1,2,3,0,2, 1,1,1      ; (as above, but behind the five that can change)
.endif

; Bass filter (6581): cutoff = base + envelope, the envelope restarts on every bass note.
filt_base:    .byte $38,$38,$3c,$40,$44,$50,$30,$38, $40,$38,$40
filt_env:     .byte $48,$50,$50,$58,$68,$60,$00,$20, $58,$48,$58
.assert filt_env - filt_base = 11, error, "one column per kind of section, please"
.assert SECTION_KINDS = 11, error, "FEELS in tools/song.js and the columns here do not match"

; ---------------------------------------------------------------------------
; Drums and effects: a waveform, then one pitch (high byte) for every 10 ms, until another waveform comes. 0 ends.
; They borrow a voice: drums from the bass, effects from the arpeggio.
; ---------------------------------------------------------------------------
WAVES = $fd                     ; no pitch is as high as that
TRI   = WAVES
PULSE = WAVES + 1
NOISE = WAVES + 2
prog_waves: .byte $10, $40, $80
prog_lo: .lobytes kick, snare, hat, zap, boom, blip, zap, zap2, zap12, crash, grease, shield, thud, clank, vacuum, second
prog_hi: .hibytes kick, snare, hat, zap, boom, blip, zap, zap2, zap12, crash, grease, shield, thud, clank, vacuum, second

kick:   .byte NOISE,$50,PULSE,$10,$0c,$09,$06,TRI,$05,$04,0
snare:  .byte PULSE,$12,NOISE,$58,$50,$48,$40,$38,$30,$2a,0
hat:    .byte NOISE,$f8,$d8,0
zap:    .byte PULSE,$b9,$96,$7a,$64,$53,$45,$39,$30,$29,$23,$1f,$1b,$18,$16,0
; For the game, not used by the song:
; the dragon is hurt: a crack, then a falling, trembling cry (loud, see P_HURT in player.s)
boom:   .byte NOISE,$60,PULSE,$50,$48,$50,$40,$38,$40,$30,$2a,$30,$24,$1e,$24,$1a,$16,0
blip:   .byte PULSE,$30,$30,$48,$48,0         ; a setting in the menu
; good news go up: D, A, D for a drop of grease, a glittering run for the shield
grease: .byte PULSE,$27,$27,$27,$3a,$3a,$3a,$4e,$4e,$4e,$4e,$4e,0
shield: .byte TRI,$4e,$75,$58,$84,$62,$94,$75,$b0,$84,$c5,$94,$eb,$b0,$eb,$eb,$eb,0
; bad news are short: a pebble's dull knock, a hard clank from a big rock that still holds
thud:   .byte NOISE,$10,PULSE,$0a,$08,$06,$05,0
clank:  .byte NOISE,$90,PULSE,$a0,$62,$a0,$62,$9c,$60,0

; one second of a countdown: a click and a short, high D
second: .byte PULSE,$9d,$4e,$4e,$4e,0

; The laser. CLASSIC: zap = player 1, zap2 = player 2, zap12 = both at the same moment.
.ifdef WS_GAME
.export zap                     ; (weapon-out.inc)
.import zap2, zap12             ; lasers.s: behind the song, whose patterns must stay where they are
.else
.include "lasers.inc"
.endif

; PREMIX: whose turn is it, one entry per 10 ms call: 1 = the shot, 0 = the arpeggio; then
; from the beginning. During the arpeggio's turns the shot slides on unheard, so it is as
; long and as fast as in CLASSIC.
.ifdef WS_GAME
premix_mask: .byte WS_MASK_0, WS_MASK_1, WS_MASK_2, WS_MASK_3
.else
premix_mask: .byte 1,1,1,0
.endif
PREMIX_LEN = * - premix_mask
.export PREMIX_LEN

; ---------------------------------------------------------------------------
; Exploding rocks: small, medium, big; EXPLOSIONS in config.inc chooses the set. How they get
; along with the music, the lasers and each other: "The explosions" in player.s. "crash" is the
; second voice at the beginning of a big one, written like the drums above.
;   ramp wave, pitch from, to, lines, filter from, to
; writes that many lines, going evenly from one value to the other. A line is 10 ms; with
; + FX_SHARE the music gets the next 10 ms, with + FX_HOLD the line lasts for 20. Pitch = high
; byte: noise turns from hiss ($60) into rumble ($06). Filter 0, 0 = none; $c0 bright, $40 dull.
; ---------------------------------------------------------------------------
.macro ramp wave, from, to, lines, cut0, cut1
        .local d
        .if lines > 1
        d = lines - 1
        .else
        d = 1
        .endif
        .repeat lines, i
        .byte wave, (from) + ((to) - (from)) * i / d
        .if cut0
        .byte (cut0) + ((cut1) - (cut0)) * i / d
        .else
        .byte 0
        .endif
        .endrepeat
.endmacro
.macro vacuum_first                     ; it runs on into the big one, which follows it
        ramp $80+FX_HOLD, $08,$70, 8, $30,$e0
        ramp $10+FX_HOLD, $01,$01, 1, 0,0
        ramp $10, $14,$05, 5, 0,0
.endmacro
fx_data: .byte 0                ; (place 0 means: nothing explodes)
fx_small:
.if EXPLOSIONS = 1              ; --- rumble: noise, from a crumb to a landslide
        ramp $80+FX_SHARE, $40,$20, 4, 0,0
        .byte 0
fx_medium:
        ramp $80, $58,$24, 10, 0,0
        ramp $80+FX_SHARE, $20,$14, 6, 0,0
        .byte 0
fx_vacuum:
        vacuum_first
fx_big:
        ramp $80, $28,$10, 4, 0,0
        .repeat 9, i            ; a deep blow under the noise
        ramp $40, $09 - i/2, 0, 1, 0,0
        ramp $80+FX_HOLD, $0c - i*2/3, 0, 1, $d0 - i*8, 0
        .endrepeat
        ramp $80+FX_SHARE, $06,$03, 22, $80,$38
        .byte 0
crash:  .byte NOISE,$3c,$34,$2e,$28,$24,$20,$1d,$1a,$18,$16,$14,$12
        .byte $10,$0f,$0e,$0d,$0c,$0b,$0a,$09,0
.elseif EXPLOSIONS = 2          ; --- drum: falling tones with a crack in front
        ramp $10+FX_SHARE, $68,$38, 3, 0,0
        .byte 0
fx_medium:
        ramp $80, $50,$38, 2, 0,0
        ramp $40, $20,$0e, 7, 0,0
        ramp $40+FX_SHARE, $0d,$09, 6, 0,0
        .byte 0
fx_vacuum:
        vacuum_first
fx_big:
        ramp $80, $28,$14, 5, 0,0
        .repeat 9, i
        ramp $40, $0c - i*2/3, 0, 1, 0,0
        ramp $80, $10 - i, 0, 1, $c0 - i*6, 0
        ramp $40, $0b - i*2/3, 0, 1, 0,0
        .endrepeat
        ramp $40+FX_SHARE, $05,$02, 16, $a0,$60
        .byte 0
crash:  .byte NOISE,$48,PULSE,$20,NOISE,$30,PULSE,$1a,NOISE,$20,PULSE,$16,$14,$12,$11,$10,$0f,$0e
        .byte $0d,$0c,$0b,$0a,$0a,$09,0
.else                           ; --- arcade: crackles in steps; the big one goes off twice and throws pieces
        ramp $10+FX_SHARE, $80,$c0, 3, 0,0
        .byte 0
fx_medium:
        .repeat 4, i
        ramp $80, $70 - i*14, $48 - i*8, 3, 0,0
        ramp $40+FX_SHARE, $18 - i*3, 0, 1, 0,0
        .endrepeat
        .byte 0
fx_vacuum:
        vacuum_first
fx_big:
        ramp $80, $1c,$0a, 5, 0,0
        ramp $40+FX_SHARE, $08,$05, 4, 0,0
        ramp $80, $24,$10, 4, 0,0
        .repeat 8, i
        ramp $40+FX_HOLD, $0a - i*3/4, 0, 1, 0,0
        ramp $80, $0e - i, 0, 1, $d0 - i*8, 0
        .endrepeat
        ramp $80+FX_SHARE, $06,$03, 14, $80,$40
        .byte 0
crash:  .byte TRI,$60,$48,$30,$70,$54,$38,$24,$58,$40,$2c,$1c,$44,$30,$20,$14,0
.endif
FX_VACUUM = fx_vacuum - fx_data
FX_MEDIUM = fx_medium - fx_data
FX_BIG    = fx_big - fx_data
.assert crash - fx_data <= 256, error, "fx_data is too long"
; The vacuum bomb: everything is sucked in, a moment of silence, then it goes on with the big one above it.
; Second voice: a whistle that rises and breaks off, then a falling roar.
vacuum: .byte PULSE,$08,$0a,$0c,$0f,$12,$16,$1b,$21,$28,$31,$3c,$4a,$5a,$6e,$86,$a4
        .byte TRI,$01,$01,$01
        .byte NOISE,$50,$38,$2a,$20,$1a,$16
        .repeat 60, i                   ; the roar dies away, slower and slower
        .byte $13 - i*48/60/3 + (i .mod 3 = 1)
        .endrepeat
        .byte 0
