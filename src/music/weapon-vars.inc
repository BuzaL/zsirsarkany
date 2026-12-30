; ---------------------------------------------------------------------------
; The variables of the weapons' sounds in the game (weapon-sounds-game.s), at fixed addresses: a part of the engine is in the player, and
; that has to be the same, byte by byte, in the game on disk, on the cartridge and in the films. cfg/game.cfg keeps the place free.
; Not cleared at the start: weapon_shot and every piece of a sound write what they need.
; ---------------------------------------------------------------------------
WS_VARS   = $0983               ; 28 bytes
ws_piece  = WS_VARS             ; the piece being played, 8 bytes, ...
ws_high   = WS_VARS + 8         ; ... the high digits of its bytes ...
ws_digit  = WS_VARS + 16        ; ... and the low ones: some of them go on changing
ws_at     = WS_VARS + 24        ; the next piece
ws_low    = WS_VARS + 26        ; bit 7: the second dragon
ws_turn   = WS_VARS + 27        ; both dragons shoot at the same moment: whose turn it is (shot_sound in game/weapons.s)
ws_go     = ws_digit            ; a step of the notes has gone by. (Only until the first piece is there; the digit of the waveform is of no use)
ws_wave   = ws_piece            ; 0 = not begun yet
ws_dl     = ws_high + 3
ws_dh     = ws_digit + 3
ws_alt    = ws_piece + 4
ws_mask   = ws_piece + 5
ws_sweep  = ws_high + 6
ws_pwl    = ws_high + 5         ; (the mask has no high digit, so it begins at 0)
ws_pwh    = ws_digit + 6
ws_loud   = ws_high + 7
ws_wait   = ws_digit + 7
ws_pl     = ZP_PTR + 2          ; $fd-$ff: nobody else has them
ws_ph     = ZP_PTR + 3
ws_tmp    = ZP_PTR + 4
