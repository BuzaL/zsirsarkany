; ---------------------------------------------------------------------------
; Everything worth tweaking lives here or in src/music/instruments.s
; ---------------------------------------------------------------------------

; --- which explosions are built in? Change the number, then "make" (to hear them all: out/robbanas.sid) ---
; (keep the form NAME = number, at the start of the line: tools/variants.py reads it)
.ifndef EXPLOSIONS
EXPLOSIONS      = 1             ; rocks: 1 rumble, 2 drum, 3 arcade
.endif

ZP_PTR          = $fb           ; the player's only zero page use (2 bytes)
PLAY_LINE_A     = 36            ; the player is called twice a frame,
PLAY_LINE_B     = PLAY_LINE_A + 156 ; exactly half a PAL frame (312 lines) apart
CIA_HALF_FRAME  = 63 * 156 - 1  ; the same rate as a CIA timer value, for the .sid file
VIB_DELAY       = 16            ; calls (10 ms each) before vibrato starts
SLIDE_CALLS     = 8             ; length of a slide between touching notes (must stay 8)
GATE_CUT        = $90           ; how far into a note's last tick the gate closes
FALL_SHIFT      = 6             ; swallowing bar: pitch loses 1/64 per call

; --- the laser's two sounds: values of shot_mode (see "The laser" in player.s) ---
SHOT_CLASSIC    = 0             ; at once, silences the arpeggio until it is over
SHOT_PREMIX     = 1             ; the same sound mixed with the arpeggio, see premix_mask in instruments.s
SHOT_LOUD       = $f0           ; classic: loudness of the zap, $40 = as soft as the song's own zaps
PREMIX_LOUD     = $90           ; premix: loudness of the mix; about as loud on average as CLASSIC

; --- explosions ---
.ifndef FX_VOICE
FX_VOICE        = 2             ; 2 = the bass's voice. (0 = the lead's: tried and measured, it tears the melody apart)
.endif
FX_RELEASE      = 2 - FX_VOICE / 2 ; attack, decay and release of that voice, see the rule in instruments.s
FX_SHARE        = $02           ; added to a line's waveform in fx_data: the next call belongs to the music
FX_HOLD         = $04           ; or: the line lasts for two calls
