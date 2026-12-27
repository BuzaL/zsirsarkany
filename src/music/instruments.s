; ---------------------------------------------------------------------------
; Sounds. One column per part of the song (see the section list in data.s):
;   0 start  1 field  2 zigzag  3 denser  4 black hole  5 horizon  6 silence  7 game over
;   8 victory  9 menu: these two depend on the tune chosen in config.inc, their numbers are in "sound" below
;
; ADSR rule: attack, decay and release use the SAME digit within a voice. That
; way the SID's envelope bug (late notes) can never strike, without hard restarts.
; ---------------------------------------------------------------------------
.include "../config.inc"
.export inst_wave, inst_ad, inst_sr, inst_vib, inst_pwspeed, inst_pwbase, inst_cut
.export filt_base, filt_env, prog_lo, prog_hi
.export premix_mask, fx_data
.export FX_MEDIUM, FX_BIG, FX_VACUUM
.importzp SECTION_KINDS
.segment "MUSIC"

; The sounds of victory and menu: waveforms of the three voices; attack+decay and sustain+release of the lead, the
; same of the arpeggio and the bass (their attack+decay is $11); vibrato; pulse width of lead and arpeggio: sweep, narrowest;
; ticks by which lead and bass are cut short; filter base and envelope.
.macro sound kind, w1, w2, w3, ad1, sr1, sr2, sr3, vib, ps1, pb1, ps2, pb2, cut1, cut3, fbase, fenv
        .ident(.concat(kind, "_w1")) = w1
        .ident(.concat(kind, "_w2")) = w2
        .ident(.concat(kind, "_w3")) = w3
        .ident(.concat(kind, "_ad1")) = ad1
        .ident(.concat(kind, "_sr1")) = sr1
        .ident(.concat(kind, "_sr2")) = sr2
        .ident(.concat(kind, "_sr3")) = sr3
        .ident(.concat(kind, "_vib")) = vib
        .ident(.concat(kind, "_ps1")) = ps1
        .ident(.concat(kind, "_pb1")) = pb1
        .ident(.concat(kind, "_ps2")) = ps2
        .ident(.concat(kind, "_pb2")) = pb2
        .ident(.concat(kind, "_cut1")) = cut1
        .ident(.concat(kind, "_cut3")) = cut3
        .ident(.concat(kind, "_fbase")) = fbase
        .ident(.concat(kind, "_fenv")) = fenv
.endmacro
.if WIN_TUNE = 1                ; fanfare: broad lead, second voice nearly as strong
        sound "win", $40,$40,$20, $22,$c2,$71,$e1, 1, 2,3, 1,2, 0,0, $40,$58
.elseif WIN_TUNE = 2            ; dance: thin, short notes
        sound "win", $40,$40,$20, $11,$e1,$71,$f1, 1, 5,2, 2,1, 1,1, $44,$58
.else                           ; homecoming: hollow lead, round bass
        sound "win", $40,$40,$10, $22,$d2,$61,$f1, 2, 1,6, 1,3, 0,0, $50,$30
.endif
.if MENU_TUNE = 1               ; starry road: the same as the lead-in
        sound "menu", $40,$40,$20, $22,$b2,$51,$e1, 1, 3,3, 1,1, 0,0, $38,$48
.elseif MENU_TUNE = 2           ; on tiptoe: thin and short, dark bass
        sound "menu", $40,$40,$20, $11,$e1,$71,$f1, 1, 4,2, 2,1, 1,1, $30,$40
.else                           ; musical box: only triangles
        sound "menu", $10,$10,$10, $22,$f2,$b1,$f1, 1, 0,8, 0,8, 0,0, $60,$10
.endif

; Tables are laid out as voice 1 (lead) row, voice 2 (arpeggio) row, voice 3 (bass) row.
; Waveforms: $10 triangle, $20 sawtooth, $40 pulse, $80 noise
inst_wave:    .byte $40,$40,$40,$40,$20,$20,$40,$40, win_w1, menu_w1
              .byte $40,$40,$40,$40,$40,$40,$40,$40, win_w2, menu_w2
              .byte $20,$20,$20,$20,$20,$40,$20,$40, win_w3, menu_w3
inst_ad:      .byte $22,$22,$11,$22,$22,$22,$22,$22, win_ad1, menu_ad1
              .byte $11,$11,$11,$11,$11,$11,$11,$11, $11, $11
              .byte $11,$11,$11,$11,$11,$11,$11,$11, $11, $11
inst_sr:      .byte $b2,$b2,$b1,$b2,$c2,$d2,$02,$92, win_sr1, menu_sr1
              .byte $51,$41,$41,$41,$51,$61,$01,$01, win_sr2, menu_sr2
              .byte $e1,$e1,$e1,$e1,$e1,$f1,$01,$b1, win_sr3, menu_sr3
inst_vib:     .byte 1,1,1,1,2,3,0,0, win_vib, menu_vib  ; vibrato depth, 1 = about a quarter semitone
              .byte 0,0,0,0,0,0,0,0, 0, 0
              .byte 0,0,0,0,0,0,0,0, 0, 0
inst_pwspeed: .byte 3,3,5,3,3,3,0,0, win_ps1, menu_ps1  ; pulse width sweep per call
              .byte 1,1,1,1,2,3,0,0, win_ps2, menu_ps2
              .byte 0,0,0,0,0,4,0,0, 0, 0
inst_pwbase:  .byte 3,3,2,3,3,3,8,8, win_pb1, menu_pb1  ; narrowest pulse width (high nibble, $8 = square)
              .byte 1,1,1,1,1,1,8,8, win_pb2, menu_pb2
              .byte 8,8,8,8,8,4,8,8, 8, 8
inst_cut:     .byte 0,0,0,0,0,0,0,2, win_cut1, menu_cut1 ; close the gate this many ticks early
              .byte 0,0,0,0,0,0,0,0, 0, 0
              .byte 0,0,0,0,0,0,0,2, win_cut3, menu_cut3

; Bass filter (6581): cutoff = base + envelope, the envelope restarts on every bass note.
filt_base:    .byte $38,$38,$3c,$40,$44,$50,$30,$40, win_fbase, menu_fbase
filt_env:     .byte $48,$50,$50,$58,$68,$60,$00,$40, win_fenv, menu_fenv
.assert filt_env - filt_base = 10, error, "one column per kind of section, please"
.assert SECTION_KINDS = 10, error, "FEELS in tools/song.js and the columns here do not match"

; ---------------------------------------------------------------------------
; Drums and effects: one line per 10 ms: waveform, pitch (high byte). 0 ends.
; They borrow a voice: drums from the bass, effects from the arpeggio.
; ---------------------------------------------------------------------------
prog_lo: .lobytes kick, snare, hat, zap, boom, blip, zap, zap2, zap12, crash, grease, shield, thud, clank, vacuum
prog_hi: .hibytes kick, snare, hat, zap, boom, blip, zap, zap2, zap12, crash, grease, shield, thud, clank, vacuum

kick:   .byte $80,$50, $40,$10, $40,$0c, $40,$09, $40,$06, $10,$05, $10,$04, 0
snare:  .byte $40,$12, $80,$58, $80,$50, $80,$48, $80,$40, $80,$38, $80,$30, $80,$2a, 0
hat:    .byte $80,$f8, $80,$d8, 0
zap:    .byte $40,$b9, $40,$96, $40,$7a, $40,$64, $40,$53, $40,$45, $40,$39, $40,$30, $40,$29, $40,$23, $40,$1f, $40,$1b, $40,$18, $40,$16, 0
; For the game, not used by the song:
; the dragon is hurt: a crack, then a falling, trembling cry (loud, see P_HURT in player.s)
boom:   .byte $80,$60, $40,$50, $40,$48, $40,$50, $40,$40, $40,$38, $40,$40, $40,$30, $40,$2a, $40,$30, $40,$24, $40,$1e, $40,$24, $40,$1a, $40,$16, 0
blip:   .byte $40,$30, $40,$30, $40,$48, $40,$48, 0         ; a setting in the menu
; good news go up: D, A, D for a drop of grease, a glittering run for the shield
grease: .byte $40,$27, $40,$27, $40,$27, $40,$3a, $40,$3a, $40,$3a, $40,$4e, $40,$4e, $40,$4e, $40,$4e, $40,$4e, 0
shield: .byte $10,$4e, $10,$75, $10,$58, $10,$84, $10,$62, $10,$94, $10,$75, $10,$b0, $10,$84, $10,$c5, $10,$94, $10,$eb, $10,$b0, $10,$eb, $10,$eb, $10,$eb, 0
; bad news are short: a pebble's dull knock, a hard clank from a big rock that still holds
thud:   .byte $80,$10, $40,$0a, $40,$08, $40,$06, $40,$05, 0
clank:  .byte $80,$90, $40,$a0, $40,$62, $40,$a0, $40,$62, $40,$9c, $40,$60, 0

; The laser. CLASSIC: zap = player 1, zap2 = player 2, zap12 = both at the same moment.
zap2:   .byte $40,$5c, $40,$4b, $40,$3d, $40,$32, $40,$29, $40,$22, $40,$1c, $40,$18, $40,$14, $40,$11, $40,$0f, $40,$0d, $40,$0c, $40,$0b, 0
zap12:  .byte $40,$b9, $40,$4b, $40,$7a, $40,$32, $40,$53, $40,$22, $40,$39, $40,$18, $40,$29, $40,$11, $40,$1f, $40,$0d, $40,$18, $40,$0b, 0

; PREMIX: whose turn is it, one entry per 10 ms call: 1 = the shot, 0 = the arpeggio; then
; from the beginning. During the arpeggio's turns the shot slides on unheard, so it is as
; long and as fast as in CLASSIC.
premix_mask: .byte 1,1,1,0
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
crash:  .byte $80,$3c, $80,$34, $80,$2e, $80,$28, $80,$24, $80,$20, $80,$1d, $80,$1a, $80,$18, $80,$16, $80,$14, $80,$12
        .byte $80,$10, $80,$0f, $80,$0e, $80,$0d, $80,$0c, $80,$0b, $80,$0a, $80,$09, 0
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
crash:  .byte $80,$48, $40,$20, $80,$30, $40,$1a, $80,$20, $40,$16, $40,$14, $40,$12, $40,$11, $40,$10, $40,$0f, $40,$0e
        .byte $40,$0d, $40,$0c, $40,$0b, $40,$0a, $40,$0a, $40,$09, 0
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
crash:  .byte $10,$60, $10,$48, $10,$30, $10,$70, $10,$54, $10,$38, $10,$24, $10,$58, $10,$40, $10,$2c, $10,$1c, $10,$44, $10,$30, $10,$20, $10,$14, 0
.endif
FX_VACUUM = fx_vacuum - fx_data
FX_MEDIUM = fx_medium - fx_data
FX_BIG    = fx_big - fx_data
.assert crash - fx_data <= 256, error, "fx_data is too long"
; The vacuum bomb: everything is sucked in, a moment of silence, then it goes on with the big one above it.
; Second voice: a whistle that rises and breaks off, then a falling roar.
vacuum: .byte $40,$08, $40,$0a, $40,$0c, $40,$0f, $40,$12, $40,$16, $40,$1b, $40,$21, $40,$28, $40,$31, $40,$3c, $40,$4a, $40,$5a, $40,$6e, $40,$86, $40,$a4
        .byte $10,$01, $10,$01, $10,$01
        .byte $80,$50, $80,$38, $80,$2a, $80,$20, $80,$1a, $80,$16, $80,$13, $80,$11, $80,$10, $80,$0f, $80,$0e, $80,$0d, $80,$0c, $80,$0b, $80,$0a, $80,$0a, $80,$09, $80,$09, $80,$08, $80,$08
        .byte $80,$07, $80,$07, $80,$06, $80,$06, $80,$05, $80,$05, $80,$04, $80,$04, $80,$03, $80,$03, 0
