; ---------------------------------------------------------------------------
; Zsirsarkany SID player. Call music_play at a steady 100 Hz (twice a frame).
;
;   music_init  A = first bar       start playing there
;   music_play                      one step; changes A, X, Y
;   sfx_play    A = program number  sound effect on the arpeggio voice, at once
;   music_shot  A = player 0/1      the laser; how it sounds depends on shot_mode. Call it just
;                                   before music_play, player 0 first; changes A, X, Y
;   music_part  A = 0..3            play one part of the song in a loop
;   music_loop_end / music_loop_to  bars; on reaching the end, jump back
;   shot_mode                       SHOT_CLASSIC or SHOT_PREMIX. Set it once at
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
.import premix_mask
.import freq_lo, freq_hi, speeds, bar_section, bar_fall, order_v1, order_v2, order_v3, pattern_lo, pattern_hi, part_bar
.importzp SONG_BARS
.import PREMIX_LEN, PREMIX_LEN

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
shot_mix:       .res 1          ; premix: 1 + place in premix_mask while a shot sounds, else 0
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
        sta shot_mix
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
        cpx #1
        bne :+
        sta shot_mix            ; not mixed, unless music_shot says so
:       rts
.endproc

; --- the sound of one voice, every call --------------------------------------
; Written out for each voice, because it takes most of the player's time.
.macro voice v
        .local mine, tone, fixed, close, control, done
        lda prog + v
        beq tone
        .if v = 1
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
tone:   lda slide + v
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

        lda count + v           ; time to let go of the note?
        cmp inst_cut,y
        beq close
        bcc close
        .if v = 0               ; the lead breathes between notes
        cmp #1
        bne :+
        lda acc+1
        cmp #GATE_CUT
        bcs close
:
        .endif
        lda inst_wave,y
        ora gate + v
        bne control             ; always
close:  lda inst_wave,y
        ora gate + v
        and #$fe
control:
        sta SID + 7*v + 4

        .if v = 2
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
        .endif
done:
.endmacro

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
P_ZAP  = 6                      ; effect numbers in instruments.s
P_ZAP2 = 7
P_BOTH = 8

.proc music_shot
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
:       rts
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
        .repeat 3, i            ; the pattern of every voice
        ldy music_bar
        ldx .ident(.sprintf("order_v%d", i+1)),y
        lda pattern_lo,x
        sta pat_lo+i
        lda pattern_hi,x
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
:       cpx #1
        bne :+
        lda shot_mix            ; a mixed shot keeps its own envelope
        bne quiet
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
quiet:  rts
.endproc

; --- the sound of one voice, every call: the rare parts, X = voice ------------
.proc borrowed                  ; A = program number + 1; carry clear = it is over
        tay                     ; a drum or effect has borrowed the voice
        lda prog_lo-1,y
        sta ZP_PTR
        lda prog_hi-1,y
        sta ZP_PTR+1
        ldy prog_pos,x
        lda (ZP_PTR),y
        bne running
        sta prog,x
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
:       clc
        rts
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
        ldx tmp+1
        pha
        lda prog,x
        cmp #P_ZAP+1
        pla
        bcc :+                  ; one of the song's own sounds
        and #$0f
        ora #SHOT_LOUD
        ldx shot_mix            ; (only the arpeggio's voice has shots)
        beq :+
        and #$0f
        ora #PREMIX_LOUD
:       ldx tmp+1
        sta SID+6,y
pitch:  pla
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
:       sec
        rts

.endproc

.proc unheard                   ; premix: the shot goes on, but this line of it is not played
        ldy prog+1
        cpy #P_BOTH+1           ; two shots in turns: skipping would always hit the same one
        beq out
        lda prog_lo-1,y
        sta ZP_PTR
        lda prog_hi-1,y
        sta ZP_PTR+1
        ldy prog_pos+1
        lda (ZP_PTR),y
        beq out                 ; its end: the next turn finds it
        inc prog_pos+1
        inc prog_pos+1
out:    rts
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
