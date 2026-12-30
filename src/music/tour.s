; ---------------------------------------------------------------------------
; All tunes of the game, each the way the game plays it, for the .sid files (sidheader.s) and the music program (../main.s).
;
;   tune_start  A = TUNE_...        from the beginning. tune_level is the setting that the third stage's speed depends on:
;                                   1 easy, 2 normal, 3 hard; set it before
;   tune_fall                       the hole swallows everybody: everything falls, silence, then TUNE_SAD
;   tune_step                       one step, 100 times a second: carry set = a round of it is over. The songs of the stages
;                                   (up to TUNE_HOLE) must be left then, all others go round by themselves
;   tune_after                      only what comes behind music_play, for those who call that themselves; not for TUNE_LANGUAGE
;
; The player goes on from the fall to the sad tune, and that one goes round until the game starts something else. Here "a round
; is over" is known by the last step of its last bar.
; ---------------------------------------------------------------------------
.include "../config.inc"
.include "song.inc"
.import music_init, music_play, music_part
.import music_bar, music_tick, music_section, music_scale, music_again
.export tune_start, tune_fall, tune_step, tune_after
.export tune, tune_level, t_note, t_wave
.exportzp TUNE_STAGE3, TUNE_HOLE, TUNE_SAD, TUNE_WIN, TUNE_MENU, TUNE_LANGUAGE

TUNE_STAGE3   = 2               ; 0 to 4: the stages
TUNE_HOLE     = 5               ; the last part of a stage, as the first film uses it
TUNE_SAD      = 6
TUNE_WIN      = 7
TUNE_MENU     = 8
TUNE_LANGUAGE = 9               ; the language menu has a small player of its own (../tune.s), called once a picture
CONTINENTS    = 6
EUROPE        = 2               ; (FIRST_CONTINENT in build/globe.inc)

.segment "ZEROPAGE": zeropage
tp:     .res 2                  ; for ../tune.s
.segment "TOURVAR"
tune:       .res 1
tune_level: .res 1
stage:      .res 1              ; for faster.s
bar:        .res 1
last_tick:  .res 1
half:       .res 1
continent:  .res 1
t_left:     .res 3              ; for ../tune.s, as in ../globe.s
t_length:   .res 3
t_note:     .res 3
t_chord:    .res 3
t_instr:    .res 3
t_wave:     .res 3
t_age:      .res 3
t_at_lo:    .res 3
t_at_hi:    .res 3
t_freq:     .res 2
t_tmp:      .res 1
t_clock:    .res 1

.segment "TOUR"
.proc tune_start
        sta tune
        sta stage                       ; (the others are no stages for faster.s either)
        tax
        ldy #$18
        lda #0
:       sta $d400,y
        dey
        bpl :-
        sta last_tick
        sta bar
        sta half
        cpx #TUNE_LANGUAGE
        beq language
        cpx #TUNE_HOLE
        beq hole
        lda parts,x
        jsr music_part
        jsr stage_scale
        beq out
        lda #1                          ; as in stage_music (../game/stages.s)
        sta music_again
out:    rts
hole:   lda #MUSIC_STAGE1
        jsr music_part
        lda #BAR_HOLE
        jmp music_init
language:
        sta t_clock
        ldx #2
:       sta t_note,x
        sta t_wave,x
        sta t_length,x
        sta t_age,x
        dex
        bpl :-
        jsr tune_init
        ldx #EUROPE
        stx continent
        jmp tune_lead
.endproc

.proc tune_fall
        lda #TUNE_SAD
        sta tune
        sta stage
        lda #0
        sta last_tick
        lda #BAR_SWALLOW
        jmp music_init
.endproc

.proc tune_step
        lda tune
        cmp #TUNE_LANGUAGE
        beq language
        jsr music_play
::tune_after:
        lda music_bar                   ; a new bar: the third stage gets faster (new_bar in ../game/game.s)
        cmp bar
        beq :+
        sta bar
        jsr faster_bar
:       lda music_tick
        cmp last_tick
        beq goes_on
        sta last_tick
        cmp #0                          ; the bar's last step has been played
        bne goes_on
        ldx tune
        lda music_bar
        cmp last_bars,x
        bne goes_on
        lda music_section               ; (the bars of the vortex have the same numbers)
        cmp #KIND_VORTEX
        beq goes_on
over:   sec
        rts
language:
        lda half
        eor #1
        sta half
        beq goes_on
        jsr tune_play
        lda t_left+2                    ; the melody is the longest voice: is the mark at its end next?
        cmp #1
        bne goes_on
        lda t_at_lo+2
        sta tp
        lda t_at_hi+2
        sta tp+1
        ldy #0
        lda (tp),y
        cmp #$ff
        bne goes_on
        ldx continent                   ; then with the instrument of the next continent
        inx
        cpx #CONTINENTS
        bcc :+
        ldx #0
:       stx continent
        jsr tune_lead
        jmp over
goes_on: clc
        rts
.endproc
parts:     .byte MUSIC_STAGE1, MUSIC_STAGE2, MUSIC_STAGE3, MUSIC_STAGE4, MUSIC_VORTEX, 0, MUSIC_SAD, MUSIC_WIN, MUSIC_MENU
last_bars: .byte BAR_SILENT, BAR_SILENT, BAR_SILENT, BAR_SILENT, BAR_SILENT, BAR_SILENT, BAR_OVER_END - 1, BAR_WIN_END - 1, BAR_MENU_END - 1

setting_step:                           ; (here there is only one setting)
        lda tune_level
        rts
.segment "CODE2"
.include "../game/faster.s"
.segment "TOUR"
.include "../tune.s"
.include "tune.inc"
.assert * - lead_instrument = CONTINENTS, error, "one instrument for each continent"
