; ---------------------------------------------------------------------------
; Zsirsarkany SID player. Call music_play at a steady 100 Hz (twice a frame).
;
;   music_init  A = first bar       start playing there
;   music_play                      one step; changes A, X, Y
;   sfx_play    A = program number  sound effect on the arpeggio voice, at once
;   music_shot                      the laser; how it sounds depends on shot_mode
;   music_part  A = 0..3            play one part of the song in a loop
;   music_loop_end / music_loop_to  bars; on reaching the end, jump back
;   shot_mode                       SHOT_CLASSIC, SHOT_PREMIX or SHOT_INMIX. Set it once at
;                                   the start: it is not cleared here, not even by music_init
;   music_bar, music_tick, music_section, music_note   read these to sync the game
;
; Tempo is a 16-bit fraction added on every call; each overflow is one tick (a
; 32nd note). So any speed works, and it may change on every beat.
; ---------------------------------------------------------------------------
.include "../config.inc"
.export music_init, music_play, sfx_play, music_shot, music_part, shot_mode
.export music_bar, music_tick, music_section, music_note, music_loop_end, music_loop_to, music_busy
.import inst_wave, inst_ad, inst_sr, inst_vib, inst_pwspeed, inst_pwbase, inst_cut
.import filt_base, filt_env, prog_lo, prog_hi
.import shot_mask, slice_lo, slice_hi
.import freq_lo, freq_hi, speeds, bar_section, bar_fall, order_lo, order_hi, order_row, part_bar
.importzp SONG_BARS

SID = $d400

.segment "MUSICVAR"
music_bar:      .res 1          ; bar being played
music_tick:     .res 1          ; 0..31 inside the bar (next tick)
music_section:  .res 1          ; 0..7
music_note:     .res 3          ; note number of each voice, 0 = rest
music_loop_end: .res 1
music_loop_to:  .res 1
music_busy:     .res 1
next_bar:       .res 1
fall:           .res 1
acc:            .res 2
speed:          .res 2
ins:            .res 3          ; index into the instrument tables
pat_lo:         .res 3
pat_hi:         .res 3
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
env:            .res 1          ; filter envelope
shot_mode:      .res 1
shot_wait:      .res 1          ; a shot waits to start: its mode or SEAM, 0 = none
shot_pos:       .res 1          ; premix: next place in shot_mask, 0 = no shot
shot_slice:     .res 1          ; premix: slice sounding now, 0 = the music
shot_step:      .res 1          ; premix: place inside the slice
seam:           .res 1          ; 1 = this call begins a new arpeggio note
tmp:            .res 2

.segment "MUSIC"
; Fixed entry points at $1000, $1003, $1006, $1009, $100c
        jmp music_init
        jmp music_play
        jmp sfx_play
        jmp music_shot
        jmp music_part

sid_ofs: .byte 0, 7, 14

.proc music_init
        sta next_bar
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
        sta ins,x
        dex
        bpl :-
        sta music_tick
        sta music_loop_to
        sta env
        sta shot_wait
        sta shot_pos
        sta shot_slice
        lda #<SONG_BARS
        sta music_loop_end
        lda #$ff                ; the first call is a tick
        sta acc
        sta acc+1
        sta music_busy
        lda #0
        sta speed+1
        lda #1
        sta speed
        lda #$1f                ; low-pass, full volume
        sta SID+$18
        rts
.endproc

.proc music_part
        pha
        tax
        lda part_bar,x
        jsr music_init
        pla
        tax
        lda part_bar,x
        sta music_loop_to
        lda part_bar+1,x
        sta music_loop_end
        rts
.endproc

.proc sfx_play
        ldx #1
        jmp start_prog
.endproc

.proc start_prog                ; A = program, X = voice
        clc
        adc #1
        sta prog,x
        lda #0
        sta prog_pos,x
        rts
.endproc

.proc music_play
        lda music_busy
        bne :+
        rts
:       clc
        lda acc
        adc speed
        sta acc
        lda acc+1
        adc speed+1
        sta acc+1
        bcc no_tick
        lda count+1             ; was this the old note's last tick?
        sta seam
        jsr tick
        lda shot_pos
        beq shots
        jsr shot_next
        jmp shots
no_tick:
        lda #0
        sta seam
shots:  lda shot_wait
        beq :+
        jsr shot_start
:       ldx #2
:       jsr voice
        dex
        bpl :-
        rts
.endproc

; ---------------------------------------------------------------------------
; Shots
;   CLASSIC  the effect borrows the arpeggio voice at once.
;   PREMIX   sounds as if a second arpeggio track, with shots already mixed into it,
;            were faded in while firing. The mix is made live: at every tick shot_mask
;            tells whether the voice plays a slice of the shot or the music. The music
;            goes on counting underneath, so it always comes back in place.
;   INMIX    the effect waits for a rest of the arpeggio or the lead; if none is near,
;            it takes the place of the next arpeggio note. The lead is never cut.
; ---------------------------------------------------------------------------
.proc music_shot
        lda shot_mode
        beq classic
        ldx shot_wait           ; one is waiting already: the two become one
        bne :+
        sta shot_wait
:       rts
classic:
        lda #SHOT_EFFECT
        jmp sfx_play
.endproc

SEAM = $80                      ; shot_wait: INMIX found no rest and waits for the next note

.proc shot_start                ; every call while a shot is waiting; A = its mode
        cmp #SHOT_PREMIX
        bne inmix
        lda prog+1              ; let another effect finish
        ora shot_pos            ; a new shot does not break the running one's rhythm
        bne wait
        lda acc+1
        cmp #SHOT_LATE
        bcs wait
        lda #0
        sta shot_wait
        jmp shot_next

inmix:  ldx #1                  ; does the arpeggio rest?
        cmp #SEAM
        beq at_seam
        lda prog+1
        bne lead
        lda gate+1
        bne lead
        lda count+1
        cmp #INMIX_ROOM
        bcs fire
lead:   dex                     ; does the lead?
        lda prog
        bne wait
        lda count
        ldy gate
        bne coming
        cmp #INMIX_ROOM
        bcs fire
        bcc no_rest             ; its next note is too near
coming: cmp #INMIX_WAIT+1       ; is a rest coming soon?
        bcs no_rest
        adc music_tick          ; (the next tick) only this bar is searched
        and #31
        cmp #1
        beq no_rest
        lda pat_lo
        sta ZP_PTR
        lda pat_hi
        sta ZP_PTR+1
        ldy #0
        lda (ZP_PTR),y
        bne no_rest
        iny
        lda (ZP_PTR),y
        and #$3f
        cmp #INMIX_ROOM-1
        bcs wait
no_rest:
        inx                     ; no: then at the next seam between arpeggio notes
        lda #SEAM
        sta shot_wait
at_seam:
        lda prog+1
        bne wait
        lda seam
        cmp #1
        bne wait
fire:   lda #0
        sta shot_wait
        lda #SHOT_EFFECT
        jmp start_prog
wait:   rts
.endproc

; --- premix: the next entry of shot_mask -------------------------------------
.proc shot_next
        lda #0
        sta shot_step
        ldx shot_slice          ; the slice before
        ldy shot_pos
        lda shot_mask,y
        iny
        cmp #$ff
        bne :+
        lda #0
        tay
:       sty shot_pos
        sta shot_slice
        ldy prog+1              ; another effect is sounding: leave the voice alone
        bne done
        ldy ins+1
        cmp #0
        bne slice
        cpx #0
        beq done                ; music after music
        lda inst_sr,y           ; back to the music: strike its note again
        bne strike
slice:  lda inst_sr,y
        and #$0f
        ora #SHOT_SUSTAIN
strike: sta SID+7+6
        lda inst_ad,y
        sta SID+7+5
        lda inst_wave,y         ; gate off, the voice switches it on again
        sta SID+7+4
done:   rts
.endproc

; --- premix: one call of the arpeggio voice while a slice sounds --------------
.proc shot_voice
        tay                     ; slice number, X = 1
        lda slice_lo-1,y
        sta ZP_PTR
        lda slice_hi-1,y
        sta ZP_PTR+1
        ldy shot_step
        lda (ZP_PTR),y
        ora #1
        sta tmp
        iny
        lda (ZP_PTR),y
        sta tmp+1
        iny
        lda (ZP_PTR),y
        beq :+                  ; hold the last line
        sty shot_step
:       lda music_note,x
        bne :+
        lda #SHOT_REST_NOTE
:       cmp #SHOT_TOP+1
        bcc :+
        sbc #12
:       clc
        adc tmp+1
        tay
        lda freq_lo,y
        sta SID+7
        lda freq_hi,y
        sta SID+7+1
        lda music_note,x
        bne :+
        lda freq_lo,y           ; no arpeggio: do not end on its old note
        sta cur_lo,x
        lda freq_hi,y
        sta cur_hi,x
:       lda #0                  ; square wave
        sta SID+7+2
        lda #8
        sta SID+7+3
        lda tmp
        sta SID+7+4
        ldy ins,x               ; the music's pulse sweep goes on
        lda pw_phase,x
        clc
        adc inst_pwspeed,y
        sta pw_phase,x
        rts
.endproc

; --- one 32nd note forward -------------------------------------------------
.proc tick
        lda music_tick
        bne same_bar
        lda next_bar
        cmp music_loop_end
        bcc :+
        lda music_loop_to
        sta next_bar
:       tay
        sty music_bar
        iny
        sty next_bar
        dey
        lda bar_fall,y
        sta fall
        lda bar_section,y
        sta music_section
        sta ins
        clc
        adc #8
        sta ins+1
        adc #8
        sta ins+2
        ldx #2
rows:   lda order_row,x         ; pattern number = order[voice][bar]
        clc
        adc #<order_row
        sta ZP_PTR
        lda order_row+3,x
        adc #>order_row
        sta ZP_PTR+1
        ldy music_bar
        lda (ZP_PTR),y
        tay
        lda order_lo,y
        sta pat_lo,x
        lda order_hi,y
        sta pat_hi,x
        lda #1
        sta count,x
        dex
        bpl rows
same_bar:
        lda music_tick
        and #7
        bne no_beat
        lda #0                  ; a new beat: look up its speed, 2 bytes a beat, 8 a bar
        sta ZP_PTR+1
        lda music_bar
        .repeat 3
        asl
        rol ZP_PTR+1
        .endrepeat
        clc
        adc #<speeds
        sta ZP_PTR
        lda ZP_PTR+1
        adc #>speeds
        sta ZP_PTR+1
        lda music_tick
        lsr
        lsr
        tay
        lda (ZP_PTR),y
        sta speed
        iny
        lda (ZP_PTR),y
        sta speed+1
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

; --- read one event: note (+$80: drum follows), length-1 (+$80 slide, +$40 tie) ---
.proc event
        lda pat_lo,x
        sta ZP_PTR
        lda pat_hi,x
        sta ZP_PTR+1
        ldy #1
        lda (ZP_PTR),y
        sta tmp+1
        and #$3f
        clc
        adc #1
        sta count,x
        dey
        lda (ZP_PTR),y
        sta tmp
        bpl no_drum
        ldy #2
        lda (ZP_PTR),y
        jsr start_prog
        lda #3
        bne :+
no_drum:
        lda #2
:       clc
        adc pat_lo,x
        sta pat_lo,x
        bcc :+
        inc pat_hi,x
:       bit tmp+1
        bvs done                ; tie: the old note goes on under the drum
        lda tmp
        and #$7f
        tay
        lda music_note,x
        sta tmp                 ; the note before
        tya
        sta music_note,x
        bne note_on
        sta gate,x
done:   rts
note_on:
        lda freq_lo,y
        sta goal_lo,x
        lda freq_hi,y
        sta goal_hi,x
        lda #0
        sta slide,x
        sta age,x
        sta vib_lo,x
        sta vib_hi,x
        cpx #0
        bne :+
        sta prog                ; the lead ends a shot that borrowed its rest
:       lda tmp+1
        bpl jump
        lda tmp
        beq jump
        lda #SLIDE_CALLS        ; step = (goal - current) / 8
        sta slide,x
        sec
        lda goal_lo,x
        sbc cur_lo,x
        sta step_lo,x
        lda goal_hi,x
        sbc cur_hi,x
        ldy #3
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
:       ldy ins,x
        lda inst_wave,y
        pha
        lda inst_ad,y
        pha
        lda inst_sr,y
        ldy sid_ofs,x
        sta SID+6,y
        pla
        sta SID+5,y
        pla
        sta SID+4,y             ; gate off here, voice switches it on again
        rts
.endproc

; --- the sound of one voice, every call --------------------------------------
.proc voice
        lda prog,x
        beq tone
        tay                     ; a drum or effect has borrowed the voice
        lda prog_lo-1,y
        sta ZP_PTR
        lda prog_hi-1,y
        sta ZP_PTR+1
        ldy prog_pos,x
        lda (ZP_PTR),y
        bne running
        sta prog,x
        beq tone
running:
        ora #1
        sta tmp
        iny
        lda (ZP_PTR),y
        iny
        pha
        tya
        sta prog_pos,x
        ldy sid_ofs,x
        cmp #2                  ; first step: strike the envelope again
        bne pitch
        lda tmp
        and #$fe
        sta SID+4,y
        stx tmp+1
        lda ins,x
        tax
        lda inst_ad,x
        sta SID+5,y
        lda inst_sr,x
        ora #$40                ; audible even where the voice itself is silent
        cpy #0
        bne :+
        and #$0f
        ora #INMIX_LEAD
:       sta SID+6,y
        ldx tmp+1
pitch:  pla
        sta SID+1,y
        cpx #0
        bne :+
        sta cur_hi              ; the lead's release must not bring back its old pitch
:       lda #0
        sta SID,y
        sta SID+2,y
        lda #8
        sta SID+3,y
        lda tmp
        sta SID+4,y
        cpx #2
        bne :+
        lda #$f0                ; drums bypass the filter
        sta SID+$17
:       rts

tone:   lda slide,x
        beq no_slide
        dec slide,x
        bne :+
        lda goal_lo,x
        sta cur_lo,x
        lda goal_hi,x
        sta cur_hi,x
        jmp no_slide
:       clc
        lda cur_lo,x
        adc step_lo,x
        sta cur_lo,x
        lda cur_hi,x
        adc step_hi,x
        sta cur_hi,x
no_slide:
        lda fall
        beq no_fall
        cpx #1                  ; the arpeggio has its falling notes written out
        beq no_fall
        lda cur_hi,x            ; pitch -= pitch / 64
        sta tmp+1
        lda cur_lo,x
        ldy #FALL_SHIFT
:       lsr tmp+1
        ror
        dey
        bne :-
        sta tmp
        sec
        lda cur_lo,x
        sbc tmp
        sta cur_lo,x
        lda cur_hi,x
        sbc tmp+1
        sta cur_hi,x
no_fall:
        ldy ins,x
        lda inst_vib,y
        beq no_vib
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
no_vib:
        cpx #1
        bne :+
        lda shot_slice
        beq :+
        jmp shot_voice
:       ldy sid_ofs,x
        clc
        lda cur_lo,x
        adc vib_lo,x
        sta SID,y
        lda cur_hi,x
        adc vib_hi,x
        sta SID+1,y

        ldy ins,x               ; pulse width: a slow triangle above the base
        lda pw_phase,x
        clc
        adc inst_pwspeed,y
        sta pw_phase,x
        bpl :+
        eor #$ff
:       asl                     ; 0..254 -> times 8 -> added to the base
        sta tmp
        lda #0
        sta tmp+1
        lda inst_pwspeed,y
        beq fixed
        lda tmp
        ldy #3
:       asl
        rol tmp+1
        dey
        bne :-
        .byte $2c
fixed:  lda #0
        ldy sid_ofs,x
        sta SID+2,y
        ldy ins,x
        lda tmp+1
        clc
        adc inst_pwbase,y
        pha
        lda inst_cut,y
        sta tmp
        lda inst_wave,y
        ora gate,x
        sta tmp+1
        lda count,x             ; time to let go of the note?
        cmp tmp
        bcc close
        beq close
        cpx #0                  ; the lead breathes between notes
        bne keep
        cmp #1
        bne keep
        lda acc+1
        cmp #GATE_CUT
        bcc keep
close:  lda tmp+1
        and #$fe
        sta tmp+1
keep:   ldy sid_ofs,x
        pla
        sta SID+3,y
        lda tmp+1
        sta SID+4,y

        cpx #2
        bne done
        ldy music_section       ; bass filter
        clc
        lda env
        adc filt_base,y
        sta SID+$16
        lda env
        lsr
        lsr
        lsr
        eor #$ff
        sec
        adc env
        sta env
        lda #$f4                ; full resonance, only the bass goes through
        sta SID+$17
done:   rts
.endproc
