; ---------------------------------------------------------------------------
; When a round is over the stars, the dragons and the last rocks go on without a game. The hole gets darker until it has
; gone, then one of two pages comes: the question whether to go on (ask.s) or the table of the round (tally.s). After a
; round that was survived the picture dies like that of an old television, and the next round begins.
; ---------------------------------------------------------------------------
MUSIC_SAD = MUSIC_MENU ; XXX
SFX_TICK = SFX_MENU ; XXX
SCENE_FADE  = 0                 ; values of "scene"
SCENE_ASK   = 1
SCENE_TALLY = 2
DIM_ROWS    = 5                 ; rows for each frame
DIM_STEPS   = 4                 ; three times darker, then nothing
FIRE_REST   = 14                ; frames
DIM_WAIT    = 40                ; "rows" between two steps

.segment "RODATA"
part_bars:  .byte BAR_START, BAR_FIELD, 20, 28, BAR_HOLE, BAR_HOLE ; XXX where the parts of the song begin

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
ask:    lda #MUSIC_SAD
        sei
        jsr music_part
        cli
        lda #SCENE_ASK
        jmp calm_start
.endproc

.proc go_on                             ; once more from the beginning of the part, with half of the points
        ldx #2
        clc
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
        lda #1
        sta score_new
        jmp play_on
bit_3:  .byte 8
.endproc

.proc calm_frame
        lda stop_key
        beq :+
        jmp to_menu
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
        jsr tally_frame
        jmp frame_done
:       jsr ask_frame
        jmp frame_done
fade_:  lda blast_step                  ; the last of the fireworks
        bne out
        jsr hole_update                 ; it keeps turning
        jsr dim
        lda dim_step
        cmp #DIM_STEPS
        bcc out
        lda #0
        sta calm_time
        jsr hole_reset
        jsr more_letters                ; (their place was needed for the hole)
        lda scene_next
        sta scene
        lsr
        bcc :+
        jsr ask_open
        jmp frame_done
:       jsr tally_open
out:    jmp frame_done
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
        jmp onward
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
        clc
        adc #40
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
out:    jmp frame_done
next:   inc round
        jsr play_start
        jmp frame_done
.endproc
