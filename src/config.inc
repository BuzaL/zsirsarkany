; ---------------------------------------------------------------------------
; Everything worth tweaking lives here or in src/music/instruments.s
; ---------------------------------------------------------------------------
ZP_PTR          = $fb           ; the player's only zero page use (2 bytes)
PLAY_LINE_A     = 36            ; the player is called twice a frame,
PLAY_LINE_B     = PLAY_LINE_A + 156 ; exactly half a PAL frame (312 lines) apart
CIA_HALF_FRAME  = 63 * 156 - 1  ; the same rate as a CIA timer value, for the .sid file
VIB_DELAY       = 16            ; calls (10 ms each) before vibrato starts
SLIDE_CALLS     = 8             ; length of a slide between touching notes (must stay 8)
GATE_CUT        = $90           ; how far into a note's last tick the gate closes
FALL_SHIFT      = 6             ; swallowing bar: pitch loses 1/64 per call

; --- the laser's three sounds: values of shot_mode (see "Shots" in player.s) ---
SHOT_CLASSIC    = 0             ; at once, silences the arpeggio until it is over
SHOT_PREMIX     = 1             ; in slices between the arpeggio notes, on the beat and in tune
SHOT_INMIX      = 2             ; waits for a gap, never cuts a note
SHOT_EFFECT     = 3             ; the effect heard in CLASSIC and INMIX (3 = zap)
; premix (the pattern and the pitches are in src/music/instruments.s)
SHOT_LATE       = $c0           ; fired in the last quarter of a tick: wait for the next one ($100 = a tick)
SHOT_SUSTAIN    = $80           ; loudness of the slices, $10-$f0
SHOT_TOP        = 52            ; slices of higher arpeggio notes go an octave down (note 95 is the highest)
SHOT_REST_NOTE  = 39            ; their note while the arpeggio is silent (39 = D)
; inmix, in ticks (one is about 40 ms)
INMIX_WAIT      = 4             ; a rest of the lead this near is worth waiting for; without one the shot
                                ; takes the place of the next arpeggio note
INMIX_ROOM      = 3             ; shortest rest worth using
INMIX_LEAD      = $50           ; loudness on the lead's voice
