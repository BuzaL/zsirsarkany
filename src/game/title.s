; ---------------------------------------------------------------------------
; Title screen and menu: part of the song goes round until somebody presses fire.
; Up and down choose a line, left and right change it.
; ---------------------------------------------------------------------------
MENU_ROW    = 12                ; first line, the others follow every second row
MENU_COLUMN = 9
VALUE       = MENU_COLUMN + 13
COLOUR_COUNT = 12

.segment "RODATA"
; the dragons' colours, in the order of colour0, colour1... in texts.txt; any of the 16 will do
dragon_colours: .byte 5, 2, 6, 7, 1, 4, 8, 3, 10, 13, 14, 15
name_lo: .lobytes t_colour0, t_colour1, t_colour2, t_colour3, t_colour4, t_colour5
         .lobytes t_colour6, t_colour7, t_colour8, t_colour9, t_colour10, t_colour11
name_hi: .hibytes t_colour0, t_colour1, t_colour2, t_colour3, t_colour4, t_colour5
         .hibytes t_colour6, t_colour7, t_colour8, t_colour9, t_colour10, t_colour11
mode_lo: .lobytes t_mode0, t_mode1, t_mode2
mode_hi: .hibytes t_mode0, t_mode1, t_mode2
shot_lo: .lobytes t_shot0, t_shot1
shot_hi: .hibytes t_shot0, t_shot1
; menu lines
item_lo: .lobytes t_players, t_dragon1, t_dragon2, t_mode, t_shot
item_hi: .hibytes t_players, t_dragon1, t_dragon2, t_mode, t_shot
item_count: .byte 2, COLOUR_COUNT, COLOUR_COUNT, 3, 2
item_value: .byte set_players - set_players, set_colour - set_players, set_colour + 1 - set_players, set_level - set_players, set_shot - set_players
ITEMS = 5
SHOT_LINE = 4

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
        jsr pebbles_clear
        jsr beams_clear
        jsr stars_init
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
        print t_author, 8, (40 - LEN_AUTHOR) / 2, 15
        jsr menu_draw
        jsr hud_colour_reset
        lda #<t_toptitle
        ldx #>t_toptitle
        jsr print_from
        ldx #0
        jsr hud_text
        lda #<t_lowtitle
        ldx #>t_lowtitle
        jsr print_from
        ldx #24
        jsr hud_text
        lda #16
        sta until_rock
        rts
.endproc

.proc title_ships                       ; show who will play, in their colours
        jsr ships_reset
        ldx #1
:       lda ship_mode,x
        cmp #M_HIDDEN
        beq :+
        lda #M_DEMO
        sta ship_mode,x
:       lda #0
        sta safe,x
        lda #118
        sta ship_y,x
        lda first_slot
        beq :+
        lda place,x
        bne :++
:       lda #74
:       sta ship_xh,x
        dex
        bpl :----
        rts
place:  .byte 50, 102
.endproc

.proc menu_draw
        jsr title_ships
        ldx #ITEMS-1
next:   stx count
        lda item_lo,x
        sta q
        lda item_hi,x
        sta q+1
        jsr line_colour
        pha
        lda count
        asl
        adc #MENU_ROW
        tax
        ldy #MENU_COLUMN
        pla
        jsr print_at
        jsr show_value
        ldx count
        dex
        bpl next
        lda first_slot                  ; who uses which joystick
        bne :+
        ldx #24
        jmp clear_row
:       print t_control2, 24, 2, 14
        rts
.endproc

.proc line_colour                       ; A = colour of line "count"
        lda #14
        ldx count
        cpx #2
        bne :+
        ldy set_players                 ; no second dragon
        bne :+
        lda #11
:       cpx menu_line
        bne :+
        lda #1
:       rts
.endproc

.proc show_value                        ; the setting of line "count"
        ldx count
        ldy item_value,x
        lda set_players,y
        tay
        cpx #0
        beq number
        cpx #3
        beq mode
        cpx #4
        beq shot
        lda name_lo,y
        sta q
        lda name_hi,y
        sta q+1
        lda dragon_colours,y
        cpx #2
        bne show
        ldx set_players
        bne show
        lda #11
        bne show
mode:   lda mode_lo,y
        sta q
        lda mode_hi,y
        sta q+1
        jsr line_colour
        jmp show
shot:   lda shot_lo,y
        sta q
        lda shot_hi,y
        sta q+1
        jsr line_colour
show:   pha
        lda count
        asl
        adc #MENU_ROW
        tax
        ldy #VALUE
        pla
        jmp print_at
number: tya
        clc
        adc #CH_0 + 1
        sta SCREEN + MENU_ROW*40 + VALUE
        jsr line_colour
        sta COLOURS + MENU_ROW*40 + VALUE
        rts
.endproc

.proc menu_input
        lda pressed
        ora pressed+1
        sta tmp
        lsr
        bcc no_up
        dec menu_line
        jsr skip_line
no_up:  lsr tmp
        lsr tmp
        bcc no_down
        inc menu_line
        jsr skip_line
no_down:
        ldx menu_line
        ldy item_value,x
        lda set_players,y
        lsr tmp
        bcc no_left
        sec
        sbc #1
        bcs set
        lda item_count,x
        sbc #0                          ; carry is clear: - 1
set:    sta set_players,y
        lda set_shot                    ; the shot is heard at once in the chosen way
        sta shot_mode
        lda #5
        cpx #SHOT_LINE
        bne :+
        lda #1
        sta shots
        lda #$ff
:       sta sound
        jmp menu_draw
no_left:
        lsr tmp
        bcc none
        adc #0                          ; carry is set: + 1
        cmp item_count,x
        bcc set
        lda #0
        beq set
none:   rts
skip_line:                              ; wrap around; no second dragon for one player
        lda menu_line
        bpl :+
        lda #ITEMS-1
:       cmp #ITEMS
        bcc :+
        lda #0
:       sta menu_line
        cmp #2
        bne :+
        lda set_players
        bne :+
        lda pressed
        ora pressed+1
        lsr
        lda #3
        bcc :++
        lda #1
        bcs :++
:       lda menu_line
:       sta menu_line
        jmp menu_draw
.endproc

.proc title_frame
        lda music_tick
        cmp last_tick
        beq move
        sta last_tick
        and #15
        bne :+
        print t_start, 22, (40 - LEN_START) / 2, 7
:       lda last_tick
        and #15
        cmp #11
        bne :+
        ldx #22
        jsr clear_row
:       jsr rocks_spawn
move:   jsr menu_input
        jsr ships_update
        jsr rocks_update
        jsr stars_update
        lda pressed
        ora pressed+1
        and #16
        beq :+
        lda #0
        sta round
        sta hp
        sta hp+1
        jsr new_score
        jsr play_start
:       jmp frame_done
.endproc

.proc new_score
        lda #0
        ldx #2
:       sta score,x
        dex
        bpl :-
        rts
.endproc
