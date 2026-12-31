; ---------------------------------------------------------------------------
; Zsirsarkany SID player. Call music_play at a steady 100 Hz (twice a frame).
;
;   music_part  A = MUSIC_...       start a tune (numbers in build/song.inc): MUSIC_STAGE1 + stage (0-4) the song of a stage;
;                                   MUSIC_SAD, MUSIC_WIN (its first bars only once), MUSIC_MENU go round for ever.
;                                   Speed 100 %, field once. For something else, set these right after it:
;     music_scale                   everything is faster: 0 = 100 %, 64 = 150 %, 96 = 175 %, 128 = 200 % (+ 1/128 each).
;                                   May change at any time, it counts from the next beat on
;     music_again                   how many more times the field (BAR_FIELD to the hole) is played before the hole comes
;   music_continue  A = the stage   the same song once more, but from the first bar of the section that was played last
;                                   (lead-in, field, dodging, denser, hole; a third of the vortex), with the rest of music_again.
;                                   Other tunes may have been played meanwhile. music_scale is 0 again: set it as above
;   music_init  A = first bar       the main line from there, first bar of a section: BAR_SWALLOW when nobody flies any
;                                   more (everything falls, silence, the sad tune), BAR_HOLE ... Leaves music_scale alone
;   music_play                      one step; changes A, X, Y
;   sfx_play    A = program number  sound effect on the arpeggio voice, at once
;   music_shot  A = player 0/1      the laser; how it sounds depends on shot_mode. Call it just
;                                   before music_play, player 0 first; changes A, X, Y
;   music_boom  A = 1 small + 2 medium + 4 big + 8 vacuum bomb    rocks explode, several at once if need be. Call it
;                                   just before music_play; changes A, X, Y. See "The explosions"
;   shot_mode                       SHOT_CLASSIC or SHOT_PREMIX. Set it once at
;                                   the start: it is not cleared here, not even by music_init
;   music_bar, music_tick, music_section, music_note   read these to sync the game
;   music_speed                     speed of the song without music_scale, 16 bits: beats per minute = music_speed * 2.9375 / 256
;   (music_part, music_continue and music_init with the interrupt off, please: sei ... cli)
;
; music_bar: every stage begins with bar 0, but the lead-ins differ in length; from BAR_FIELD on the numbers mean the same in
; every stage (a shorter lead-in leaves some out). The vortex counts from 0 to BAR_VORTEX_END - 1 and goes on with BAR_SWALLOW.
; BAR_SWALLOW, BAR_SILENT, BAR_OVER (the sad tune) follow in any case, if the game does not start anything else.
;
; sfx_play numbers: 0-3 the song's drums, 4 boom, 5 blip, 6-8 lasers (better: music_shot), 10-13 see instruments.s,
; 15 a second of the countdown, 16 small, 17 medium, 18 big rock (the same as music_boom)
;
; Tempo is a 16-bit fraction added on every call; each overflow is one tick (a
; 32nd note). So any speed works, and it may change on every beat. Notes, gates, broken chords and the rhythm of the drums are
; counted in ticks and follow music_scale by themselves. What is counted in calls stays as it is (vibrato, sweeps, envelopes,
; lasers, explosions), except for the two things that would not fit between two notes any more: the song's own drums take
; half as many calls and slides are twice as fast, from FAST on.
; ---------------------------------------------------------------------------
.include "../config.inc"
.ifdef WS_GAME
.include "gamesounds.inc"
.include "weapon-vars.inc"
.endif
.export music_init, music_play, sfx_play, music_part, music_continue, music_boom, shot_mode
.export music_bar, music_tick, music_section, music_note, music_scale, music_again, music_speed, rate, loop_end, loop_to, next_bar, part_now
.import inst_wave, inst_ad, inst_sr, inst_vib, inst_pwspeed, inst_pwbase
.import filt_base, filt_env, prog_lo, prog_hi, prog_waves
.importzp WAVES
.import premix_mask
.import freq_lo, freq_hi, run_bar, run_kind, run_lo, run_hi, rise_lo, rise_hi, fall_lo, fall_hi, bar_lo1, bar_lo2, bar_lo3, bar_hi1, bar_hi2, bar_hi3
.import patterns, plain_len, event_note, event_len, part_bar, part_loop, part_end
.import fx_data
.import FX_MEDIUM, FX_BIG, FX_VACUUM
.importzp SONG_BARS, SECTION_KINDS, FIRST_SPECIAL, GOTO, LOWEST, RUNS, RISES, RISE_FROM, STAGE_SONGS, STAGE_BARS, FIELD, HOLE, HORIZON, SAD
.importzp HALF_SONG, HALF_BACK
.import HALF_SPEED
.importzp FOLD_1, FOLD_2, BACK_1, BACK_2, FOLD_UP
.import PREMIX_LEN

SID = $d400
.ifdef WS_GAME
LASER = 0                       ; (PREMIX: a weapon that keeps its old sound gets it from the new engine, weapon-out.inc)
.else
LASER = 1
.export music_shot
.endif
.ifdef WS_LIVE                  ; registers that the chip does not have: they tell the demo's emulator whose sound voice 2 and 3 play (webc64/core/sid.c, SID_PARTS)
PART2 = $d41d
PART3 = $d41e
.endif
.ifdef WEAPON_SOUNDS            ; how shots and music get along, see weapon-sounds.s
.ifdef WS_GAME                  ; the game: the settings are fixed, the old laser is gone, and the sounds lie outside (weapon-sounds-game.s)
.export ws_lower, ws_three_quarters, ws_left, ws_note, shot_mix, prog, gate, ins, acc, cur_lo, cur_hi, fx_pos
ws_play = WS_ENTRY
.endif
.ifdef WS_LIVE                  ; everything can be switched on and off
WS_LEVEL = 15
WS_FIRST = 1
WS_DUCK = 1
WS_TUNED = 1
WS_GRID = 1
.endif
.ifndef WS_LEVEL                ; what they mean: weapon-sounds.s
WS_LEVEL = 15
.endif
.ifndef WS_FIRST
WS_FIRST = 0
.endif
.ifndef WS_DUCK
WS_DUCK = 0
.endif
.ifndef WS_TUNED
WS_TUNED = 0
.endif
.ifndef WS_GRID
WS_GRID = 0
.endif
.endif
FAST = 32                       ; music_scale from which on drums and slides are short: 125 %

.segment "MUSICVAR"
music_bar:      .res 1          ; bar being played
music_tick:     .res 1          ; 0..31 inside the bar (next tick)
music_section:  .res 1          ; 0..SECTION_KINDS-1
music_note:     .res 3          ; note number of each voice, 0 = rest
music_scale:    .res 1
music_again:    .res 1
loop_end:       .res 1          ; on reaching this bar go on with the other one
loop_to:        .res 1
next_bar:       .res 1          ; its place in the tables; music_bar = this - bar_base
bar_base:       .res 1
run:            .res 1          ; the run of bars being played, see data.s
fall:           .res 1
acc:            .res 2
speed_part:     .res 1          ; 1/256 of the speed, while it rises (directly in front of it)
music_speed:    .res 2
rate:           .res 2          ; music_speed with music_scale: added on every call
ins:            .res 3          ; index into the instrument tables
pat_lo:         .res 3
pat_hi:         .res 3
shift:          .res 3          ; transposition of this bar
count:          .res 3          ; ticks left of the current event
cur_lo:         .res 3          ; current pitch
cur_hi:         .res 3
goal_lo:        .res 3
goal_hi:        .res 3
step_lo:        .res 3
step_hi:        .res 3
slide:          .res 3
age:            .res 3
vib_lo:         .res 3
vib_hi:         .res 3
pw_phase:       .res 3
gate:           .res 3
prog:           .res 3          ; running drum/effect + 1, 0 = none
prog_pos:       .res 3
prog_wave:      .res 3
env:            .res 1          ; filter envelope
shot_mode:      .res 1
shot_mix:       .res 1          ; premix: 1 + place in premix_mask while a shot sounds, else 0
tmp:            .res 2
; explosions: [0] a small or medium one, [1] a big one
fx_pos:         .res 2          ; place in fx_data, 0 = none
fx_turn:        .res 2          ; second half of a line that lasts two calls
fx_music:       .res 2          ; <> 0: this call belongs to the music
fx_line:        .res 2          ; the line of this call
fx_strike:      .res 1          ; <> 0: start the envelope again
fx_flip:        .res 1          ; whose turn it is when two explode

.segment "MUSICENTRY"           ; (the game does not load these: they are for the .sid and its tests)
; Fixed entry points at $1000, $1003, $1006, $1009, $100c, $100f, $1012
        jmp music_init
        jmp music_play
        jmp sfx_play
        .ifdef WS_GAME
        jmp music_init          ; (there is no laser)
        .else
        jmp music_shot
        .endif
        jmp music_part
        jmp music_boom
        jmp music_continue

.segment "MUSIC"
sid_ofs: .byte 0, 7, 14
.ifdef WS_GAME                  ; (here, because MUSICVAR is full. The films do not count the first page when they compare the player)
ws_left:  .byte 0               ; calls left of this piece of a weapon's sound, 0 = no sound
ws_note:  .byte 0               ; calls that still belong to a new note of the arpeggio
.endif

.proc music_init
        pha
        lda #0
        ldx #$18
:       sta SID,x
        dex
        bpl :-
        ldx #2
:       sta music_note,x
        sta gate,x
        sta prog,x
        sta slide,x
        sta pw_phase,x
        sta vib_lo,x
        sta vib_hi,x
        sta cur_lo,x
        sta cur_hi,x
        dex
        bpl :-
        sta music_tick
        sta music_again
        sta env
        sta shot_mix
        .ifdef WEAPON_SOUNDS
        sta ws_left
        .endif
        sta fx_pos
        sta fx_pos+1
        sta fx_strike
        sta fx_flip
        sta rate+1
        lda #$ff                ; the first call is a tick
        sta acc
        sta acc+1
        lda #1
        sta rate
        lda #$1f                ; low-pass, full volume
        sta SID+$18
        pla
        jsr main_line
begin:  sta next_bar            ; (also from music_continue)
        sec
        sbc bar_base
        sta music_bar
        ldy next_bar
        tya
        jmp run_at              ; the game may want to know the speed at once
.endproc

.proc main_line                 ; the song goes on in the main line; keeps A
        ldx #<SONG_BARS
        stx loop_end
        ldx #<SAD
        stx loop_to
        ldx #0
        stx bar_base
        rts
.endproc

.proc music_part
        sta part_now
        pha
        tax
        lda part_bar,x
        jsr music_init
        pla
        tax
        lda part_loop,x
        sta loop_to
        lda part_end,x
        sta loop_end
        lda #0
        sta music_scale
        cpx #<STAGE_SONGS
        bcs :+
        sta music_bar           ; the bars of a stage count from 0
        lda part_bar,x
        sta bar_base
:       rts
.endproc

.proc music_continue
        tax
        lda #0                  ; written by run_at. (On the stack, because music_part itself comes to a new section)
check_bar = * - 1
        pha
        lda #0
check_again = * - 1
        pha
        txa
        jsr music_part
        pla
        sta music_again
        pla
        cmp #<SONG_BARS         ; past the lead-in?
        bcs :+
        jsr main_line
:       jmp music_init::begin
.endproc

.proc sfx_play
        cmp #SFX_ROCKS
        bcc :+
        tax                             ; 16, 17, 18 -> 1, 2, 4
        lda rock_bit-SFX_ROCKS,x
        jmp music_boom
:       ldx #1
        jmp start_prog
.endproc

.proc start_prog                ; A = program, X = voice
        .ifdef WEAPON_SOUNDS
        cpx #1
        bne own
        pha
        cmp #P_HURT             ; the song's own drums do not cut a weapon's sound, everything else does. (Y stays)
        bcs :+
        lda ws_left
        beq :+
        pla
        rts
:       lda #0
        sta ws_left
        pla
own:
        .endif
        clc
        adc #1
        sta prog,x
        lda #0
        sta prog_pos,x
        cpx #1
        bne :+
        sta shot_mix            ; not mixed, unless music_shot says so
:       rts
.endproc

; --- the sound of one voice, every call --------------------------------------
; Written out for each voice, because it takes most of the player's time.
.macro voice v
        .local mine, tone, fixed, open, control, done
        .if v = ::FX_VOICE
        lda fx_pos              ; is something exploding?
        ora fx_pos+1
        beq :+
        jsr explosions
        .ifdef WS_LIVE
        lda #3                  ; for the demo's meters: the shot's part
        bcs *+4
        lda #0
        sta PART3
        .endif
        bcc :+                  ; the music's turn
        jmp done
:
        .endif
        .if v = 1 .and .defined(WEAPON_SOUNDS)
        lda ws_left             ; a weapon's own sound: weapon-sounds.s
        beq :+
        jsr ws_play
        bcc tone
        jmp done
:
        .endif
        lda prog + v
        beq tone
        .if v = 1 .and ::LASER
        ldx shot_mix            ; premix: whose turn is it?
        beq mine
        ldy gate + v
        beq mine                ; (no note to mix with)
        ldy premix_mask-1,x
        inx
        cpx #<PREMIX_LEN+1
        bcc :+
        ldx #1                  ; start over
:       stx shot_mix
        tya
        bne :+
        ldx #v
        jsr unheard             ; the arpeggio's turn
        jmp tone
:       lda prog + v
mine:
        .endif
        ldx #v                  ; a drum or effect has borrowed the voice
        jsr borrowed
        bcc :+
        jmp done
:
tone:
        .if v = 1 .and .defined(WS_LIVE)
        lda #0
        sta PART2
        .endif
        lda slide + v
        beq :+
        ldx #v
        jsr sliding
:
        .if v <> 1              ; the arpeggio has its falling notes written out
        lda fall
        beq :+
        ldx #v
        jsr falling
:
        .endif
        ldy ins + v
        .if v = 0               ; only the lead has vibrato
        lda inst_vib,y
        beq :+
        ldx #v
        jsr vibrato
        ldy ins + v
:
        clc
        lda cur_lo + v
        adc vib_lo + v
        sta SID + 7*v
        lda cur_hi + v
        adc vib_hi + v
        sta SID + 7*v + 1
        .else
        lda cur_lo + v
        sta SID + 7*v
        lda cur_hi + v
        sta SID + 7*v + 1
        .endif

        lda inst_pwspeed,y      ; pulse width: a slow triangle above the base
        bne :+
        sta SID + 7*v + 2       ; it stands still
        beq fixed
:       clc
        adc pw_phase + v
        sta pw_phase + v
        bpl :+
        eor #$ff
:       tax                     ; 0..127, times 16, added to the base
        asl
        asl
        asl
        asl
        sta SID + 7*v + 2
        txa
        lsr
        lsr
        lsr
        lsr
fixed:  clc
        adc inst_pwbase,y
        sta SID + 7*v + 3

        .if v = 0               ; the lead breathes between notes
        lda count + v
        cmp #1
        bne open
        lda acc+1
        cmp #GATE_CUT
        bcc open
        lda inst_wave,y         ; time to let go of the note
        bcs control             ; always
open:
        .endif
        lda inst_wave,y
        ora gate + v
control:
        .ifdef WS_LIVE
        and ws_on + v           ; level 0: no gate, no waveform
        .endif
        sta SID + 7*v + 4

        .if v = 2
        ldy music_section       ; bass filter
        clc
        lda env
        adc filt_base,y
        .if .defined(WEAPON_SOUNDS)
        .if ::WS_DUCK
        ldx ws_left             ; the bass goes back for a shot
        beq :+
        .ifdef WS_LIVE
        ldx ws_duck
        beq :+
        .endif
        lsr                     ; a quarter of the cutoff
        lsr
:
        .endif
        .endif
        .ifdef WS_LIVE          ; level 0: the filter stays still and nothing goes through, or it would be heard
        ldx ws_on+2
        beq :+
        .endif
        sta SID+$16
        .ifdef WS_LIVE
:
        .endif
        lda env
        lsr
        lsr
        lsr
        eor #$ff
        sec
        adc env
        sta env
        .ifdef WS_LIVE
        lda ws_on+2
        and #4
        ora #$f0
        .else
        lda #$f4                ; full resonance, only the bass goes through
        .endif
        sta SID+$17
        .endif
done:
.endmacro

.proc music_play                ; (not before the first music_init)
        clc
        lda acc
        adc rate
        sta acc
        lda acc+1
        adc rate+1
        sta acc+1
        bcc :+
        jsr tick
:       voice 2
        voice 1
        voice 0
        rts
.endproc

; ---------------------------------------------------------------------------
; The laser. Both ways play the same effect on the arpeggio's voice, at once.
;   CLASSIC  the voice belongs to the effect until it is over.
;   PREMIX   shot and arpeggio are mixed: premix_mask tells call by call which of the two
;            sounds. The gate stays on all the time, so the slices do not click, and the
;            arpeggio goes on counting underneath, so it comes back in place.
; Two shots at the same moment become one effect that plays both.
; ---------------------------------------------------------------------------
P_HURT = 4                      ; the first one that is not the song's. Effect numbers in instruments.s
P_ZAP  = 6
P_ZAP2 = 7
P_BOTH = 8
P_CRASH = 9                     ; second voice of a big rock
P_VACUUM = 14                   ; the vacuum bomb: the same for the bomb
P_GREASE = 10                   ; for the game: 10 grease, 11 shield, 12 pebble, 13 big rock hit
P_SHIELD = 11

.ifndef WS_GAME
.proc music_shot
        ldx prog+1              ; "ouch" and good news are more important
        cpx #P_HURT+1
        beq out
        cpx #P_GREASE+1
        beq out
        cpx #P_SHIELD+1
        beq out
        tax
        lda #P_ZAP
        dex
        bne :+                  ; player 1
        lda #P_ZAP2
        ldx prog+1              ; did player 1 fire at the same moment?
        cpx #P_ZAP+1
        bne :+
        ldx prog_pos+1
        bne :+
        lda #P_BOTH
:       jsr sfx_play
        lda shot_mode
        beq :+
        lda #1
        sta shot_mix
:
out:    rts
.endproc
.endif

; --- one 32nd note forward -------------------------------------------------
.proc tick
        lda music_tick
        beq :+
        jmp same_bar
:       lda next_bar
        cmp loop_end
        bcc :+
        lda loop_to
        cmp #<SONG_BARS
        bcs :+
        jsr main_line           ; a lead-in is over, or the vortex
:       cmp #<HOLE              ; the field: once more?
        bne :+
        ldx music_again
        beq :+
        dec music_again
        lda #<FIELD
:       tay
        sec
        sbc bar_base
        sta music_bar
        iny
        sty next_bar
        dey
        tya
        jsr run_at
which_part: lda #0              ; the third stage?
::part_now = * - 1              ; what music_part has started last
        cmp #<HALF_SONG
        bne others
        cpy #<HORIZON
        bcs others
        lda #<HALF_SPEED        ; its speed: nothing but music_scale
        sta music_speed
        lda #>HALF_SPEED
        sta music_speed+1
        cpy #<HOLE
        bcs others
        tya                     ; its field: the half speed bars of the vortex
        sbc #<FIELD - 1         ; (carry is clear)
        bcc others
        adc #<(FIELD + HALF_BACK - 1)
        tay
others: ldx #0                  ; the last bars of the vortex are earlier ones once more
        cpy #<FOLD_1
        bcc stored
        ldx #<FOLD_UP
        tya
        sbc #<BACK_1            ; (carry is set)
        cpy #<FOLD_2
        bcc :+
        ldx #0
        tya
        sbc #<BACK_2
:       tay
stored: stx tmp                 ; how much higher
        .repeat 3, i            ; the pattern of every voice
        lda .ident(.sprintf("bar_lo%d", i+1)),y
        sta pat_lo+i
        lda .ident(.sprintf("bar_hi%d", i+1)),y
        lsr
        lsr
        clc
        adc tmp
        sta shift+i
        lda .ident(.sprintf("bar_hi%d", i+1)),y
        and #3
        clc
        adc #>patterns
        sta pat_hi+i
        .endrepeat
        lda #1
        sta count
        sta count+1
        sta count+2
same_bar:
        lda music_tick
        and #7
        bne no_beat
        lda fall                ; a new beat; most of the time the speed stays as it is
        beq :+
        lda music_tick
        lsr
        lsr
        lsr
        tax
        lda fall_lo,x
        sta music_speed
        lda fall_hi,x
        sta music_speed+1
:       ldx run
        cpx #<RISES
        bcs :+
        lda speed_part
        adc rise_lo,x           ; (carry is clear)
        sta speed_part
        lda music_speed
        adc rise_hi,x
        sta music_speed
        bcc :+
        inc music_speed+1
:       lda music_speed         ; rate = music_speed * (1 + music_scale / 128)
        sta rate
        sta tmp
        lda music_speed+1
        sta rate+1
        sta tmp+1
        lda music_scale
        beq no_beat
bit7:   asl                     ; its first bit: as much again, the next one: half of that ...
        bcc :+
        tay
        clc
        lda rate
        adc tmp
        sta rate
        lda rate+1
        adc tmp+1
        sta rate+1
        tya
:       lsr tmp+1
        ror tmp
        tay
        bne bit7
no_beat:
        ldx #2
next:   dec count,x
        bne :+
        jsr event
:       dex
        bpl next
        inc music_tick
        lda music_tick
        cmp #32
        bcc :+
        lda #0
        sta music_tick
:       rts
.endproc

.proc run_at                    ; A, Y = a bar: does a run of bars begin here? (one of them begins with every jump of the song.) Keeps Y
        ldx #<RUNS
:       dex
        bmi out
        cmp run_bar,x
        bne :-
        stx run
        lda run_lo,x
        sta music_speed
        lda run_hi,x
        sta music_speed+1
        lda #<RISE_FROM
        sta speed_part
        lda run_kind,x
        and #$80
        sta fall
        beq :+
        asl                     ; 0
        sta music_scale         ; whatever comes after that is as fast as it is written
        lda #$80
:       eor run_kind,x
        sta music_section
        sta ins
        clc
        adc #<SECTION_KINDS
        sta ins+1
        adc #<SECTION_KINDS
        sta ins+2
        cpy #<HORIZON           ; here a game can go on later: not in the last bars, and not in the other tunes
        bcc :+
        cpy #<STAGE_BARS
        bcc out
:       sty music_continue::check_bar
        lda music_again
        sta music_continue::check_again
out:    rts
.endproc

; --- read one event, see tools/song2sid.js: tmp = note, tmp+1 = length-1 (+$80 slide, +$40 tie, +$20 drum) ---
.proc event
        lda pat_lo,x
        sta ZP_PTR
        lda pat_hi,x
        sta ZP_PTR+1
        inc pat_lo,x
        bne :+
        inc pat_hi,x
:       ldy #0
        lda (ZP_PTR),y
        cmp #<FIRST_SPECIAL
        bcs special
        pha                     ; 8 * note + number of the length
        and #7
        tay
        lda plain_len,y
        sta tmp+1
        pla
        lsr
        lsr
        lsr
        bpl plain               ; always
special:
        cmp #<GOTO
        bcc :+
        sbc #<(GOTO - >patterns)  ; go on somewhere else
        sta pat_hi,x
        iny
        lda (ZP_PTR),y
        sta pat_lo,x
        jmp event
:       tay
        lda event_len-FIRST_SPECIAL,y
        sta tmp+1
        and #$20
        beq :+
        lda event_note-FIRST_SPECIAL,y  ; the drum's number: bits 6, 7
        asl
        rol
        rol
        and #3
        jsr start_prog
:       lda event_note-FIRST_SPECIAL,y
        and #$3f
plain:  sta tmp
        lda tmp+1
        and #$1f
        sta count,x
        inc count,x
        bit tmp+1
        bvs done                ; tie: the old note goes on under the drum
        lda tmp
        beq :+
        clc
        adc shift,x
:       tay
        lda music_note,x
        sta tmp                 ; the note before
        tya
        sta music_note,x
        bne note_on
        sta gate,x
done:   rts
note_on:
        lda freq_lo-LOWEST,y
        sta goal_lo,x
        lda freq_hi-LOWEST,y
        sta goal_hi,x
        lda #0
        sta slide,x
        sta age,x
        sta vib_lo,x
        sta vib_hi,x
        lda tmp+1
        bpl jump
        lda tmp
        beq jump
        ldy #3                  ; step = (goal - current) / 8
        lda music_scale
        cmp #FAST
        lda #SLIDE_CALLS
        bcc :+
        dey                     ; or / 4
        lsr
:       sta slide,x
        sec
        lda goal_lo,x
        sbc cur_lo,x
        sta step_lo,x
        lda goal_hi,x
        sbc cur_hi,x
:       cmp #$80
        ror
        ror step_lo,x
        dey
        bne :-
        sta step_hi,x
        jmp trigger
jump:   lda goal_lo,x
        sta cur_lo,x
        lda goal_hi,x
        sta cur_hi,x
trigger:
        lda #1
        sta gate,x
        cpx #2
        bne :+
        ldy music_section
        lda filt_env,y
        sta env
:       cpx #1
        bne :+
        .if ::LASER
        lda shot_mix            ; a mixed shot keeps its own envelope
        .endif
        .ifdef WEAPON_SOUNDS
        .if ::LASER
        ora ws_left
        .else
        lda ws_left             ; so does a weapon's sound
        .endif
        .if ::WS_FIRST
        beq :+
        lda #2                  ; a new note, for WS_FIRST
        sta ws_note
        bne quiet
        .endif
        .endif
        bne quiet
:       ldy ins,x
        lda inst_wave,y
        pha
        lda inst_ad,y
        pha
        lda inst_sr,y
        .if .defined(WEAPON_SOUNDS)
        .if ::WS_DUCK
        cpx #2
        bne :+
        .ifdef WS_LIVE
        ldy ws_duck
        beq :+
        .endif
        ldy ws_left
        beq :+
        and #$7f
:
        .endif
        .endif
        ldy sid_ofs,x
        sta SID+6,y
        pla
        sta SID+5,y
        pla
        sta SID+4,y             ; gate off here, voice switches it on again
quiet:  rts
.endproc

; --- the sound of one voice, every call: the rare parts, X = voice ------------
.proc next_line                 ; the next line of voice X's program: A = its pitch, or 0 (and Z) at the end
        ldy prog,x
        lda prog_lo-1,y
        sta ZP_PTR
        lda prog_hi-1,y
        sta ZP_PTR+1
        ldy prog_pos,x
        lda (ZP_PTR),y
        beq out
        cmp #<WAVES
        bcc :+
        tay                     ; another waveform from here on
        lda prog_waves-WAVES,y
        sta prog_wave,x
        inc prog_pos,x
        ldy prog_pos,x
        lda (ZP_PTR),y
:       inc prog_pos,x          ; (never 0)
out:    rts
.endproc

.proc borrowed                  ; a drum or effect has borrowed the voice; carry clear = it is over
        jsr next_line
        bne running
        sta prog,x
        .if ::LASER
        cpx #1
        bne :+
        lda shot_mix
        beq :+
        lda #0                  ; a mixed shot gives the envelope back
        sta shot_mix
        ldy ins+1
        lda inst_ad,y
        sta SID+7+5
        lda inst_sr,y
        sta SID+7+6
:
        .endif
        clc
        rts
running:
        pha
        ldy sid_ofs,x
        lda prog_pos,x
        cmp #2                  ; first line (behind its waveform): strike the envelope again
        bne pitch
        lda prog_wave,x
        sta SID+4,y
        stx tmp+1
        lda ins,x
        tax
        lda inst_ad,x
        sta SID+5,y
        lda inst_sr,x
        .ifdef WS_LIVE
        ora ws_drum
        .else
        .ifdef WS_GAME
        .ifdef WS_FILM
        ora #$40                ; (the films have the levels as they were composed)
        .else
        ora #WS_DRUM
        .endif
drum_least := * - 1             ; tools/film.js
        .else
        ora #$40                ; audible even where the voice itself is silent
        .endif
        .endif
        ldx tmp+1
        pha
        lda prog,x
        cmp #P_HURT+1           ; loud as well: the dragon is hurt
        beq :+
        cmp #P_ZAP+1
:       pla
        bcc :+                  ; one of the song's own sounds
        and #$0f
        ora #SHOT_LOUD
        .if ::LASER
        ldx shot_mix            ; (only the arpeggio's voice has shots)
        beq :+
        and #$0f
        .ifdef WS_LIVE
        ora ws_old
        .else
        ora #PREMIX_LOUD
        .endif
        .endif
:       ldx tmp+1
        sta SID+6,y
pitch:  pla
        sta SID+1,y
        lda #0
        sta SID,y
        sta SID+2,y
        lda #8
        sta SID+3,y
        lda prog_wave,x
        ora #1
        .ifdef WS_LIVE
        jsr whose
        .endif
        sta SID+4,y
        cpx #2
        bne :+
        lda #$f0                ; drums bypass the filter
        sta SID+$17
:       lda music_scale         ; in a fast song its drums skip every other line, but not the first two
        cmp #FAST
        bcc no_skip
        lda prog,x
        cmp #P_HURT+1
        bcs no_skip
        lda prog_pos,x
        cmp #3
        bcc no_skip
        jsr next_line
no_skip:
        sec
        rts
        .ifdef WS_LIVE
whose:  pha                     ; the song's drums belong to the bass's part, everything else to the shot
        lda prog,x
        cmp #P_HURT+1
        bcs :++
        cpx #1
        bne :+
        lda #2
        sta PART2
:       pla
        and ws_on+2
        rts
:       lda #3
        sta PART2
        pla
        rts
        .endif
.endproc

.proc unheard                   ; the effect of voice X goes on, but this line of it is not played
        ldy prog,x
        beq out
        .ifndef WS_GAME
        cpy #P_BOTH+1           ; two shots in turns: skipping would always hit the same one
        beq out
        .endif
        jmp next_line
out:    rts
.endproc

; ---------------------------------------------------------------------------
; The explosions of rocks borrow the bass's voice (FX_VOICE), because the lasers use the
; arpeggio's. They are written line by line in fx_data (instruments.s); a line may share its
; time with the music, 10 ms each in turns. The music goes on counting underneath, drums too,
; so everything is in its place afterwards.
; Who gives way: a big one is never cut short by anything but the next big one; while it lasts, a
; medium or small one gets every other call. A small one never cuts a medium one (it is left
; out then). Lasers never touch any of them, nor do they touch the lasers: the crash with which a
; big one begins also uses the arpeggio's voice, but only until a laser wants it.
; ---------------------------------------------------------------------------
SFX_ROCKS = 16
rock_bit: .byte 1, 2, 4

.proc music_boom
        lsr
        bcc no_small
        ldx fx_pos
        cpx #<FX_MEDIUM         ; (the small one comes first in fx_data)
        bcs no_small
        ldx #1
        stx fx_pos
        ldx gate+FX_VOICE       ; in a pause of the bass it needs a push of its own
        bne :+
        inc fx_strike
:       ldx #0
        stx fx_turn
no_small:
        lsr
        bcc no_medium
        ldx #<FX_MEDIUM
        stx fx_pos
        ldx #0
        stx fx_turn
        inc fx_strike
no_medium:
        tax                     ; 1 = big, 2 or 3 = the bomb
        beq out
        lsr
        beq big
        ldy #P_VACUUM
        ldx #<FX_VACUUM
        bne start
big:    ldy fx_pos+1            ; a big rock does not cut the bomb short
        beq :+
        cpy #<FX_BIG
        bcc out
:       ldy #P_CRASH
        ldx #<FX_BIG
start:  stx fx_pos+1
        ldx #0
        stx fx_turn+1
        inc fx_strike
        .ifdef WS_GAME
        cpy #P_VACUUM           ; the crash itself on the arpeggio's voice too, if no weapon is using it. (The bomb silences weapons)
        beq :+
        lda ws_left
        bne out
        lda prog+1
        beq :+
        .else
        lda prog+1              ; the crash itself on the arpeggio's voice too, if no laser is using it
        beq :+
        cpy #P_VACUUM           ; (the bomb silences lasers too)
        beq :+
        .endif
        cmp #P_CRASH+1
        bne out
:       tya
        jmp sfx_play
out:    rts
.endproc

.proc explosions                ; carry set: this call was theirs
        ldx #1
next:   lda #0
        sta fx_music,x
        ldy fx_pos,x            ; first find the line of each of the two
        beq store
        lda fx_turn,x
        bne second
        lda fx_data,y
        bne :+
        sta fx_pos,x            ; it is over
        tay
        beq store
:       and #FX_SHARE + FX_HOLD
        sta fx_turn,x
        bne store               ; one more call for this line
        beq advance
second: and #FX_SHARE
        sta fx_music,x
        lda #0
        sta fx_turn,x
advance:
        inc fx_pos,x
        inc fx_pos,x
        inc fx_pos,x
store:  tya
        sta fx_line,x
        dex
        bpl next
        inx                     ; then choose: X = 0
        lda fx_line+1
        beq small
        lda fx_line
        beq big
        lda fx_flip             ; both: in turns, the music waits
        eor #1
        sta fx_flip
        tax
        bpl sound
big:    inx
        bne :+
small:  lda fx_line
        beq over
:       lda fx_music,x
        beq sound
        lda gate+FX_VOICE       ; the music's turn, if it has something to play
        ora prog+FX_VOICE
        beq sound
        clc
        rts
over:   sta fx_strike
        ldy ins+FX_VOICE        ; give the envelope back
        lda inst_sr,y
        sta SID+7*FX_VOICE+6
        clc
        rts
sound:  ldy fx_line,x
        lda fx_strike
        beq :+
        lda #0
        sta fx_strike
        lda #$f0 + FX_RELEASE
        sta SID+7*FX_VOICE+6
        lda #FX_RELEASE * $11
        sta SID+7*FX_VOICE+5
        lda fx_data,y
        and #$f0                ; gate off, and on again below
        sta SID+7*FX_VOICE+4
:       lda #0
        sta SID+7*FX_VOICE
        sta SID+7*FX_VOICE+2
        lda #8
        sta SID+7*FX_VOICE+3
        lda fx_data+1,y
        sta SID+7*FX_VOICE+1
        lda fx_data+2,y         ; filter: 0 = past it
        .if ::FX_VOICE = 2
        beq :+
        sta SID+$16
        lda #$04
:       ora #$f0
        sta SID+$17
        .endif
        lda fx_data,y
        and #$f0
        ora #1
        sta SID+7*FX_VOICE+4
        ldx #FX_VOICE
        jsr unheard             ; a drum underneath goes on
        sec
        rts
.endproc

.proc sliding
        dec slide,x
        bne :+
        lda goal_lo,x
        sta cur_lo,x
        lda goal_hi,x
        sta cur_hi,x
        rts
:       clc
        lda cur_lo,x
        adc step_lo,x
        sta cur_lo,x
        lda cur_hi,x
        adc step_hi,x
        sta cur_hi,x
        rts
.endproc

.proc falling
        lda #0                  ; pitch -= pitch / 64
        sta tmp+1
        lda cur_hi,x
        sta tmp
        lda cur_lo,x
        .repeat 8-::FALL_SHIFT
        asl
        rol tmp
        rol tmp+1
        .endrepeat
        sec
        lda cur_lo,x
        sbc tmp
        sta cur_lo,x
        lda cur_hi,x
        sbc tmp+1
        sta cur_hi,x
        rts
.endproc

.proc vibrato                   ; A = depth
        sta tmp+1
        lda age,x
        cmp #VIB_DELAY
        bcs :+
        inc age,x
        bne no_vib
:       lda cur_hi,x            ; a triangle: 4 steps up, 8 down, 4 up
        sta tmp
        ldy tmp+1
        lda #0
:       clc
        adc tmp
        dey
        bne :-
        sta tmp
        inc age,x
        lda age,x
        cmp #VIB_DELAY+16
        bcc :+
        lda #VIB_DELAY
        sta age,x
:       sec
        sbc #VIB_DELAY+4
        cmp #8
        bcc down
        clc
        lda vib_lo,x
        adc tmp
        sta vib_lo,x
        bcc no_vib
        inc vib_hi,x
        jmp no_vib
down:   sec
        lda vib_lo,x
        sbc tmp
        sta vib_lo,x
        bcs no_vib
        dec vib_hi,x
no_vib: rts
.endproc
.ifdef WS_GAME
.elseif .defined(WEAPON_SOUNDS)
.include "weapon-sounds.s"
.endif
.ifdef WS_GAME
; Two parts of weapon-sounds-game.s that need nothing from outside. They are here because the patterns (data.s) have to begin in the first quarter
; of a page, and the laser that is gone has left a hole in front of them
.export ws_out
.import zap
.include "weapon-out.inc"
.proc ws_lower
        bit ws_low              ; a fourth lower for the second dragon
        bpl out
::ws_three_quarters = *
        sta ws_tmp
        lsr
        lsr
        eor #$ff
        sec
        adc ws_tmp
out:    rts
.endproc
.endif
