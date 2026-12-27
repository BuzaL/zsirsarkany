; ---------------------------------------------------------------------------
; Zsirsarkany SID player. Call music_play at a steady 100 Hz (twice a frame).
;
;   music_init  A = first bar       start playing there
;   music_play                      one step; changes A, X, Y
;   sfx_play    A = program number  sound effect on the arpeggio voice
;   music_loop_end / music_loop_to  bars; on reaching the end, jump back
;   music_bar, music_tick, music_section, music_note   read these to sync the game
;
; Tempo is a 16-bit fraction added on every call; each overflow is one tick (a
; 32nd note). So any speed works, and it may change on every beat.
; ---------------------------------------------------------------------------
.include "../config.inc"
.export music_init, music_play, sfx_play
.export music_bar, music_tick, music_section, music_note, music_loop_end, music_loop_to, music_busy
.import inst_wave, inst_ad, inst_sr, inst_vib, inst_pwspeed, inst_pwbase, inst_cut
.import filt_base, filt_env, prog_lo, prog_hi
.import freq_lo, freq_hi, speed_lo, speed_hi, bar_section, bar_fall, order_lo, order_hi, order_row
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
tmp:            .res 2

.segment "MUSIC"
; Fixed entry points at $1000, $1003, $1006
        jmp music_init
        jmp music_play
        jmp sfx_play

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
        bcc :+
        jsr tick
:       ldx #2
:       jsr voice
        dex
        bpl :-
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
        lda music_tick          ; a new beat: look up its speed
        lsr
        lsr
        lsr
        sta tmp
        lda music_bar
        asl
        asl
        ora tmp
        tay
        lda speed_lo,y
        sta speed
        lda speed_hi,y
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
        lda tmp+1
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
        bne :+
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
        sta SID+6,y
        ldx tmp+1
:       pla
        sta SID+1,y
        lda #0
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
        ldy sid_ofs,x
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
