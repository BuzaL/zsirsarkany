; ---------------------------------------------------------------------------
; When a round is over the stars, the dragons and the last rocks go on without a game. The hole gets darker until it has
; gone, then one of two pages comes: the question whether to go on (ask.s) or the table of the round (tally.s). After a
; round that was survived the picture dies like that of an old television, and the next round begins.
; ---------------------------------------------------------------------------
SCENE_FADE  = 0                 ; values of "scene"
SCENE_ASK   = 1
SCENE_TALLY = 2
DIM_ROWS    = 5                 ; rows for each frame
DIM_STEPS   = 4                 ; three times darker, then nothing
FIRE_REST   = 14                ; frames
DIM_WAIT    = 40                ; "rows" between two steps

.segment "CODE3"
.proc calm_start                        ; A = the page that comes
        sta scene_next
        lda #S_CALM
        sta state
        lda #SCENE_FADE
        sta scene
        sta dim_row
        sta dim_step
        sta calm_time
        sta no_fire
        rts
.endproc

.proc round_lost                        ; the falling bar is over, there was enough time to hear it
        lda set_players
        bne ask
        lda set_go_on                   ; alone, and he has chosen to go on by himself
        bne go_on
ask:    lda #SCENE_ASK                  ; (after a silent bar the sad tune begins by itself)
        bne calm_start                  ; always
.endproc

.proc go_on                             ; once more from the beginning of the part, with half of the points that have come since then
        lda #HP_NEXT_ROUND              ; play_on adds as much again: full
        sta hp
        sta hp+1
        jsr behind
        jsr half_score
        jsr front_again
        lda #1
        sta score_new
        sta back_part
        jmp play_on
.endproc

.proc calm_frame
        lda stop_key
        beq :+
        lda stop_wait                   ; still down since give_up?
        bne :++
        jmp to_menu
:       sta stop_wait
:       jsr ships_update
        jsr rocks_update
        jsr blast_update
        jsr stars_update
        inc calm_time
        bne :+
        dec calm_time
:       ldy no_fire                     ; a button counts when none has been down for a while: who still shoots, or has
        ldx #0                          ; autofire, does not answer anything
        lda input
        ora input+1
        and #16
        beq up
        cpy #FIRE_REST
        bcc :+
        inx
:       ldy #0
        beq down                        ; always
up:     iny
        bne down
        dey
down:   sty no_fire
        stx fired
        ldx scene
        beq fade_
        dex
        beq :+
        jmp tally_frame
:       jmp ask_frame
fade_:  jsr beams_update                ; what is still on its way
        jsr orbs_update
        jsr pebbles_update
        jsr behind
        jsr ask_leave
        jsr front_again
        lda fired                       ; enough fireworks?
        beq :+
        lda calm_time
        cmp #50
        bcc :+
        lda #0
        sta won
:       lda blast_step
        bne out
        lda dim_step
        cmp #DIM_STEPS
        bcs dark_
        lda stage                       ; the vortex stops, but not half drawn
        cmp #VORTEX
        bne :+
        lda vx_draw
        beq :+
        jmp vortex_draw::again          ; (it waits for "ready" itself, which never comes here: the page stood still for ever)
:       lda dim_step                    ; when the rows are wiped, nothing may draw into them any more
        cmp #DIM_STEPS - 1
        bcc :+
        jsr pebbles_clear
        jsr beams_clear
:       jsr hole_spin                   ; it keeps turning
        jsr hole_update
        jmp dim
dark_:  lda won                         ; the first bars of the victory tune are for the dance of the dragons, then
        beq page                        ; comes the result
        lda music_bar
        cmp #BAR_WIN_LOOP + 2
        bcs page
        jmp fireworks
page:   lda ship_mode                   ; still on its way out (ask_leave)
        cmp #M_DEMO
        beq out
        lda #0
        sta calm_time
        jsr hole_reset
        jsr more_letters                ; (their place was needed for the hole)
        lda scene_next
        sta scene
        lsr
        bcc :+
        jmp ask_open
:       jmp tally_open
out:    rts
.endproc

.proc dim                               ; some rows get darker
        lda #DIM_ROWS
        sta count
next:   ldx dim_row
        cpx #25
        bcs over
        lda dim_step
        cmp #DIM_STEPS-1
        bcc :+
        jsr clear_row
        bmi onward                      ; always (clear_row ends with dey, bpl)
:       jsr row_pointers
        ldy #39
cell:   lda (bk),y
        cmp #DYN                        ; only the hole
        bcc :+
        lda (bc),y
        and #15
        tax
        lda dark,x
        sta (bc),y
        sta (r),y
:       dey
        bpl cell
onward: inc dim_row
        dec count
        bne next
        rts
over:   inc dim_row                     ; look at it for a moment
        cpx #DIM_WAIT
        bcc :+
        lda #0
        sta dim_row
        inc dim_step
:       rts
.endproc

; --- the television goes off, the next round comes ---------------------------------------
.proc quiet_start                       ; black, one white line like a dying tube
        lda #S_QUIET
        sta state
        lda #1
        sta closed
        lda #0
        sta calm_time
        jsr hide_all
        lda #1
        jmp fill_screen
.endproc

.proc hide_all                          ; no sprites in the hidden half
        lda #M_HIDDEN
        sta ship_mode
        sta ship_mode+1
        jsr rocks_clear
        jsr beams_clear
        jsr hole_reset
        lda #0
        sta first_slot
        sta blast_step
        jsr pebbles_clear
        jsr ships_update
        jmp rocks_update
.endproc

.segment "EXTRA"
.proc quiet_frame
        jsr hide_all
        inc calm_time
        ldx calm_time                   ; the line gets shorter from both ends
        cpx #24
        bcs next
        cpx #20
        bcs out
        dex
        lda #0
        sta SCREEN + 12*40,x
        txa
        eor #$ff
        adc #40                         ; carry is clear
        tay
        lda #0
        sta SCREEN + 12*40,y
        txa
        bne out
        ldx #38
        lda #CH_LINE
:       sta SCREEN + 12*40,x
        dex
        bne :-
out:    rts
next:   inc round
        jmp play_start
.endproc

.segment "BEHIND2"
.proc half_score                        ; (score + score_from) / 2
        sed
        clc
        ldx #0
        ldy #3
:       lda score,x
        adc score_from,x
        sta score,x
        inx
        dey
        bne :-
        cld
        ldx #2                          ; the carry goes on into the highest digit
half:   lda score,x                     ; decimal digits: what comes from the higher one is worth 5, not 8
        ror
        php
        bpl :+
        sec
        sbc #$30
:       bit bit_3
        beq :+
        sec
        sbc #3
:       sta score,x
        plp
        dex
        bpl half
        lda score                       ; (always a multiple of 10)
        and #$f0
        sta score
        rts
bit_3:  .byte 8
.endproc
