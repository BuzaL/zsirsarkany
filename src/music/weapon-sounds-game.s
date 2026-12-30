; ---------------------------------------------------------------------------
; The sounds of the weapons as the game has them: weapon-sounds.s written again for size, with everything fixed. What a piece of a sound
; is, and what the WS_ settings do, is told there; both write the same into the SID (compared call by call: 24 settings and choices, 600000 calls).
; The settings and the sounds: tools/sounds/valasztas.json, from which tools/sounds/choose.py makes build/gamesounds.inc and build/gamesoundtab.inc.
;
;   weapon_shot  PREMIX: A = number of the sound (1 to 14, SOUND_...), + $80 for the second dragon. Just before music_play
;                CLASSIC: A = 1, 2 or 3, the first dragon, the second one or both: the laser of old for every weapon, as music_shot in player.s does it
;   ws_play      from the player, by way of WS_ENTRY: the films keep the game's player byte by byte, on disk and cartridge, so
;                it cannot know where this lies. There something else lies in this place, but no film begins a shot
; ---------------------------------------------------------------------------
.include "../config.inc"
.include "gamesounds.inc"
.include "weapon-vars.inc"
.export weapon_shot
.import ws_left, ws_note, sfx_play
.import shot_mode, shot_mix, prog, gate, ins, acc, rate, cur_lo, cur_hi, fx_pos
.import inst_ad, inst_sr, premix_mask, PREMIX_LEN
.import ws_out, ws_lower, ws_three_quarters
SID = $d400
P_HURT = 4                      ; as in player.s
P_ZAP = 6
P_GREASE = 10
P_SHIELD = 11

.segment "SOUNDJUMP"
        jmp ws_play

.segment "SOUND"
.proc weapon_shot
        ldy prog+1                      ; the dragon's cry and the good news are more important
        cpy #P_HURT+1
        beq out
        cpy #P_GREASE+1
        beq out
        cpy #P_SHIELD+1
        beq out
        ldx shot_mode
        beq classic
        sta ws_low
        asl
        tay
        lda ws_table-2,y
        sta ws_at
        lda ws_table-1,y
        sta ws_at+1
        ldx #0
        stx prog+1
        stx ws_wave
        .if ::WS_GRID
        stx ws_go
        .endif
        inx
        stx ws_left                     ; the first piece begins with the next call
        lda shot_mode                   ; (SHOT_CLASSIC = 0, SHOT_PREMIX = 1)
        sta shot_mix
out:    rts
classic:
        and #3                          ; (the setting may have changed since the shot)
        clc
        adc #P_ZAP - 1
        jmp sfx_play                    ; (this ends a sound of ours, too)
.endproc

.proc ws_play                           ; carry clear: the arpeggio's turn
        ldx shot_mix
        beq ours
        ldy gate+1
        beq ours                        ; (no note to mix with)
        .if ::WS_FIRST
        ldy ws_note
        beq ours
        dec ws_note
        .else
        ldy premix_mask-1,x
        inx
        cpx #<PREMIX_LEN+1
        bcc :+
        ldx #1
:       stx shot_mix
        tya
        bne ours
        .endif
        jsr ws_move                     ; it goes on unheard
        clc
        rts
ours:   jsr ws_move
        bcc out                         ; it is over
        lda ws_wave
        clc
        beq out                         ; not begun yet
        lda ws_loud
        .if ::WS_LEVEL < 15
        lsr
        lsr
        lsr
        lsr
        tax
        lda ws_map,x
        .else
        adc #$40
        bcc :+
        lda #$f0
:
        .endif
        ldx shot_mix
        beq :+
        ldy ins+1                       ; never softer than the arpeggio, which is heard through the same envelope
        cmp inst_sr,y
        bcs :+
        lda inst_sr,y
:       ora #1
        sta SID+7+6
        jmp ws_out                      ; (in the player)
out:    rts
.endproc

.proc ws_move                           ; one call further; carry clear: it is over
        dec ws_left
        beq piece
        clc
        lda ws_pl
        adc ws_dl
        sta ws_pl
        lda ws_ph
        adc ws_dh
        sta ws_ph
        clc
        lda ws_pwl
        adc ws_sweep
        sta ws_pwl
        bcc :+
        inc ws_pwh
:       lda ws_piece+7
        and #$0f
        beq on                          ; it stays as loud as it is
        dec ws_wait
        bne on
        sta ws_wait
        lda ws_loud
        beq on
        sec
        sbc #$10
        sta ws_loud
on:     sec
        rts
piece:  lda acc+1                       ; not in the same call as a step of the notes, that would take too long. (They never come in two
        cmp rate+1                      ; calls one after the other. After an overflow the sum is less than what was added)
        .if ::WS_GRID
        bcs :+
        inc ws_go
        bne later                       ; always
:       lda ws_wave                     ; only the first piece waits for that step
        ora ws_go
        bne load
        lda rate+1
        beq load                        ; (the music stands still)
        .else
        bcs load
        .endif
later:  inc ws_left
        bne on                          ; always
load:
        .if ::WS_DUCK
        lda ws_wave                     ; the bass goes back, but not an explosion
        ora fx_pos
        ora fx_pos+1
        bne :+
        ldy ins+2
        lda inst_sr,y
        and #$7f
        sta SID+14+6
:
        .endif
        lda ws_wave                     ; a strike that nobody has heard yet is for the next piece
        and #8
        sta ws_tmp
        lda ws_at
        sta ZP_PTR
        ldx ws_at+1
        stx ZP_PTR+1
        clc
        adc #8
        sta ws_at
        bcc :+
        inc ws_at+1
:       ldy #7
:       lda (ZP_PTR),y
        sta ws_piece,y
        and #$0f
        sta ws_digit,y
        eor ws_piece,y
        sta ws_high,y
        dey
        bpl :-
        lda ws_wave
        beq over
        ora ws_tmp
        sta ws_wave
        lda ws_piece+1
        sta ws_left
        lda ws_piece+2
        beq pitched                     ; it goes on from where it is
        .if ::WS_TUNED
        ldx ws_wave
        bmi as_it_is                    ; noise
        ldx cur_hi+1
        beq as_it_is                    ; (nothing has been played yet)
        bit ws_low                      ; on the note of the arpeggio, so many octaves away that it is at least 3/4 of A and less than 3/2
        bpl :+
        lsr                             ; the second dragon: an octave lower
:       jsr ws_three_quarters
        sta ws_tmp
        lda cur_lo+1
        sta ws_pl
        lda cur_hi+1
:       cmp ws_tmp
        bcs down
        asl ws_pl
        rol
        bpl :-
down:   sta ws_ph
        lsr
        cmp ws_tmp
        bcc pitched
        lsr ws_ph
        ror ws_pl
        jmp down
as_it_is:
        .endif
        jsr ws_lower
        sta ws_ph
        lda #0
        sta ws_pl
pitched:
        lda ws_dh                       ; a signed digit
        cmp #8
        bcc :+
        ora #$f0
        sta ws_dh
:       lda ws_alt
        beq alt
        .if ::WS_TUNED
        ldx ws_wave
        bmi :+
        lda ws_ph                       ; a fifth
        lsr
        bpl alt                         ; always
:
        .endif
        jsr ws_lower
alt:    sta ws_alt
        sec
        rts
over:   sta shot_mix                    ; the arpeggio gets its envelope back
        ldy ins+1
        lda inst_ad,y
        sta SID+7+5
        lda inst_sr,y
        sta SID+7+6
        clc
        rts
.endproc
.include "gamesoundtab.inc"
.if WS_LEVEL < 15
.segment "LATE2"
ws_map: .repeat 16, i                   ; loudness -> sustain
        .if i < 11
        .byte ((i + 4) * WS_LEVEL + 14) / 15 * $10
        .else
        .byte WS_LEVEL * $10
        .endif
        .endrepeat
.endif
