; ---------------------------------------------------------------------------
; Title screen: the first four bars go round until somebody presses fire
; ---------------------------------------------------------------------------
.segment "CODE"
.proc title_start
        lda #0
        sta state
        sta part
        sta bar
        sta $d020
        sta $d021
        lda #$ff
        sta $d01b                       ; rocks pass behind the letters
        lda #0
        jsr fill_screen
        jsr clear_field
        jsr hole_reset
        jsr rocks_clear
        jsr beams_clear
        jsr stars_init
        jsr ship_reset
        lda #M_DEMO
        sta ship_mode
        lda #74
        sta ship_xh
        lda #144
        sta ship_y
        lda #0
        sta safe
        lda #<logo_data
        ldx #>logo_data
        jsr print_from
        lda #LOGO_CHARS
        jsr load_picture_chars
        lda #<logo_map
        sta q
        lda #>logo_map
        sta q+1
        lda #<logo_col
        sta u
        lda #>logo_col
        sta u+1
        lda #LOGO_W
        sta tmp
        lda #LOGO_H
        sta tmp+1
        ldx #3
        ldy #(40 - LOGO_W) / 2
        jsr draw_map
        print t_workshop, 8, (40 - LEN_WORKSHOP) / 2, 15
        print t_control, 20, (40 - LEN_CONTROL) / 2, 14
        print t_control2, 22, (40 - LEN_CONTROL2) / 2, 14
        lda #0
        jsr music_init
        lda #4
        sta music_loop_end
        lda #16
        sta until_rock
        rts
.endproc

.proc title_frame
        lda music_tick
        cmp last_tick
        beq :+
        sta last_tick
        and #15
        bne spawn
        print t_start, 17, (40 - LEN_START) / 2, 7
        jmp spawn
:       jmp move
spawn:  lda last_tick
        and #15
        cmp #11
        bne :+
        ldx #17
        jsr clear_row
:       jsr rocks_spawn
move:   jsr ship_update
        jsr rocks_update
        jsr stars_update
        lda pressed
        and #16
        beq :+
        lda #0
        sta round
        sta grease
        jsr new_score
        jsr play_start
:       jmp show
.endproc

.proc new_score
        lda #0
        ldx #2
:       sta score,x
        dex
        bpl :-
        rts
.endproc
