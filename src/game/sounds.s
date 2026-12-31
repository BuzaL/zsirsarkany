; ---------------------------------------------------------------------------
; One step of the sound, 100 times a second: what the main program has asked for in "shots" (bit 0: the first dragon, 1: the
; second one; in the game the number of a sound, see shot_sound in weapons.s), "booms" (bits as music_boom wants them) and "sound" (a number for sfx_play, $ff = none), then the music.
; In the middle of the interrupt (irq.s). The music program (src/main.s) uses these very lines, too.
; ---------------------------------------------------------------------------
        lda shots                       ; a shot has its own ways of getting into the music
        beq no_shot
        .ifdef SOUND_CHARGING           ; the game: every weapon has its own sound (weapons.s)
        jsr weapon_shot
        .else
        lsr shots
        bcc :+
        lda #0                          ; the first dragon's
        jsr music_shot
:       lsr shots
        bcc :+
        lda #1
        jsr music_shot
:
        .endif
        lda #0
        sta shots
no_shot:
        lda booms
        beq :+
        jsr music_boom
        lda #0
        sta booms
:       lda sound
        bmi silent
        jsr sfx_play
        lda #$ff
        sta sound
silent: jsr music_play
