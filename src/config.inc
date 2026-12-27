; ---------------------------------------------------------------------------
; Everything worth tweaking lives here or in src/music/instruments.s
; ---------------------------------------------------------------------------
ZP_PTR          = $fb           ; the player's only zero page use (2 bytes)
PLAY_LINE_A     = 32            ; the player is called twice a frame,
PLAY_LINE_B     = PLAY_LINE_A + 156 ; exactly half a PAL frame (312 lines) apart
CIA_HALF_FRAME  = 63 * 156 - 1  ; the same rate as a CIA timer value, for the .sid file
VIB_DELAY       = 16            ; calls (10 ms each) before vibrato starts
SLIDE_CALLS     = 8             ; length of a slide between touching notes (must stay 8)
GATE_CUT        = $90           ; how far into a note's last tick the gate closes
FALL_SHIFT      = 6             ; swallowing bar: pitch loses 1/64 per call
