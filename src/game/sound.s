; ---------------------------------------------------------------------------
; The room for the sounds of the twelve weapons: one piece for the engine, one for its table, some variables. Always visible. Empty until the
; engine comes; the asserts see to it that nobody else grows into it.
; Not there while a film is shown (it brings its own program), but the player goes on: whatever the player calls here needs a switch in MUSICVAR.
; ---------------------------------------------------------------------------
SOUND_ROOM    = 430                     ; the end of HIGH
SOUNDTAB_ROOM = 300                     ; the end of LOW; on the cartridge behind the engine
SOUND_VARS    = 20                      ; not cleared at the start: start-up code lay there

.segment "SOUND"
sound_begin:
.segment "SOUNDTAB"
soundtab_begin:
.segment "OLDVARS"
sound_vars:   .res SOUND_VARS
        .assert * <= $09b0, lderror, "sound.s: the variables"
.segment "CODE"
.ifdef CART
        .assert sound_begin + SOUND_ROOM + SOUNDTAB_ROOM <= $c000, lderror, "sound.s: something has grown into the room for the sounds"
.else
        .assert sound_begin + SOUND_ROOM <= $c000, lderror, "sound.s: something has grown into the room for the engine"
        .assert soundtab_begin + SOUNDTAB_ROOM <= $4000, lderror, "sound.s: something has grown into the room for the table"
.endif
