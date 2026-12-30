; ---------------------------------------------------------------------------
; The sounds of the twelve weapons. Engine and table are a module of their own, src/music/weapon-sounds-game.s, behind everything else in HIGH and LOW. Not there while
; a film is shown (it brings its own program), but the player goes on: it only calls the engine while a sound lasts, and no film begins one.
; ---------------------------------------------------------------------------
SOUND_VARS    = 28                      ; not cleared at the start: start-up code lay there. Nobody minds, see weapon-vars.inc
.segment "OLDVARS"
sound_vars:   .res SOUND_VARS
        .assert sound_vars = WS_VARS && ws_turn - WS_VARS = SOUND_VARS - 1, lderror, "sound.s: the variables are not where the player looks for them (weapon-vars.inc)"
        .assert * <= $09b0, lderror, "sound.s: the variables"
; Sound number A for dragon Y (tools/sounds/choose.py): 1 to 12 = its weapon + 1, 11 being the tap of the charged one; 13 = its big ball,
; 14 = it charges. There is one voice: when both shoot at the same moment they take turns in being heard. Keeps Y
.segment "CODE2"
.proc shot_sound
        cpy #1
        bcc :+
        ora #$80
:       ldx shots
        beq :+
        pha
        lda ws_turn
        eor #1
        sta ws_turn
        lsr
        pla
        bcs out
:       sta shots
out:    rts
.endproc
.segment "CODE"
