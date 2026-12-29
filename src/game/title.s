; ---------------------------------------------------------------------------
; Title screen and menu: part of the song goes round until somebody presses fire.
; Up and down choose a line, left and right change it.
; ---------------------------------------------------------------------------
ARRIVE_FROM = 114               ; how far left of its place a dragon starts (2-pixel units)
MENU_ROW    = 8                 ; first line, the others follow every second row
MENU_COLUMN = 2
VALUE       = MENU_COLUMN + 13
WEAPON      = VALUE + 10        ; the name of the weapon that belongs to a colour
COLOUR_COUNT = 12

.segment "CODE"                 ; (RODATA is full)
; the dragons' colours, in the order of colour0, colour1... in texts.txt; any of the 16 will do
dragon_colours: .byte 5, 2, 6, 7, 1, 4, 8, 3, 10, 13, 14, 15
; menu lines
item_text:  .byte t_players, t_dragon1, t_dragon2, t_stage, t_mode, t_shot, t_go_on
value_text: .byte 0, t_colour0, t_colour0, t_stage0, t_mode0, t_shot0, t_go_on0 ; + value
item_count: .byte 2, COLOUR_COUNT, COLOUR_COUNT, STAGES, 4, 2, 2
item_value: .byte set_players - set_players, set_colour - set_players, set_colour + 1 - set_players, set_stage - set_players, set_level - set_players, set_shot - set_players, set_go_on - set_players
ITEMS = 6                       ; lines; the last entry takes the place of the second dragon when there is none
GO_ON = 6
STAGE_LINE = 3
STAGE_LONG = 25                 ; the room for a round's name with its number: up to the end of the line
MODE_LINE = 4
SHOT_LINE = 5

.segment "CODE"
.ifndef TAPE
SWAPS = 8                       ; so many times nobody has touched the menu: from then on the drive has its rest (a power of 2)
.segment "CODE2"
.segment "EXTRA"
.proc wish                              ; what will be there next if nobody touches the menu, show or picture? It takes its time
        lda disk_want                   ; the show was wanted and nobody has seen it yet: what has come of it is not thrown away
        cmp #FILE_TABLE
        beq out
        ldx #FILE_LOGO
        lda shows
        and #<~(SWAPS - 2)              ; even and less than that?
        bne :+
        ldx #FILE_TABLE
:       stx disk_want
out:    rts
.endproc
.segment "CODE2"
.segment "CODE"
.endif
.proc title_start
        jsr mode_settings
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
        lda #PLANET_GONE
        sta planet_at
        lda #0
        sta blast_step
        jsr choose_weapons
        lda #<logo_packed
        sta lz_src
        lda #>logo_packed
        sta lz_src+1
        lda #<(CHARSET + DYN*8)
        sta lz_dst
        lda #>(CHARSET + DYN*8)
        sta lz_dst+1
        jsr behind
:       jsr lz_token
        bcc :-
        jsr front_again
LOGO_MAP = CHARSET + DYN*8 + LOGO_CHARS*8
        lda #<LOGO_MAP
        sta q
        lda #>LOGO_MAP
        sta q+1
        lda #<(LOGO_MAP + LOGO_W*LOGO_H)
        sta u
        lda #>(LOGO_MAP + LOGO_W*LOGO_H)
        sta u+1
        lda #LOGO_W
        sta tmp
        lda #LOGO_H
        sta tmp+1
        ldx #1
        ldy #(40 - LOGO_W) / 2
        jsr draw_map
        jsr more_letters                ; over the map, which is no longer needed
        jsr menu_draw
        jsr hud_colour_reset
        ldx #t_toptitle
        jsr text_from
        ldx #0
        jsr hud_text
        ldx #t_lowtitle
        jsr text_from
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
        lda #92
        sta ship_y,x
        dex
        bpl :--
.endproc                                ; falls through
.proc title_places                      ; where they are now
        ldx #1
:       lda first_slot
        beq :+
        lda place,x
        bne :++
:       lda #74
:       sec
        sbc arrive                      ; below 0: still left of the screen, see place_sprite
        sta ship_xh,x
        dex
        bpl :---
        rts
place:  .byte 50, 102
.endproc

.proc blanks_to                         ; blanks behind what print_at has just written, up to column X of it
        stx tmp
:       iny
        cpy tmp
        bcs :+
        lda #0
        sta (p),y
        sta (bk),y
        beq :-
:       rts
.endproc

.proc menu_draw
        jsr title_ships
        ldx #ITEMS-1
next:   stx count
        jsr item_of
        lda item_text,x
        tax
        jsr text_from
        jsr line_colour
        pha
        lda count
        asl
        adc #MENU_ROW
        tax
        ldy #MENU_COLUMN
        pla
        jsr print_at
        ldx #VALUE - MENU_COLUMN        ; the line may have had another meaning (item_of)
        jsr blanks_to
        jsr show_value
        ldx count
        dex
        bpl next
        jsr cpu_warning
        print t_open, 22, 0, 14
        ldx #24
        jsr clear_row
        lda first_slot                  ; who uses which joystick and which key for bombs
        bne two
        print t_control1, 24, 0, 14
        rts
two:    print t_control2, 24, 0, 14
        rts
.endproc

.proc cpu_warning                       ; two dragons and a rocket: the computer has too much to do now and then
        ldx #1                          ; behind the number of players; 0 = not there
        lda set_players
        beq show
look:   ldy set_colour,x
        lda colour_weapon,y
        cmp #W_ROCKET
        beq hit
        dex
        bpl look
        lda #0
        beq show
hit:    lda #2
show:   pha
        ldx #t_cpu
        jsr text_from
        pla
        pha
        ldx #MENU_ROW
        ldy #WEAPON
        jsr print_at
        pla
        bne :++
:       sta (p),y                       ; not now: blanks, or something would shine through behind black letters
        sta (bk),y
        dey
        bpl :-
:       rts
.endproc

.segment "CODE"
.proc blinks                            ; text A in row X blinks with the music. Z: nothing new, else a 32nd note has begun
        sta tmp+2
        stx tmp+3
        lda music_tick
        cmp last_tick
        beq out
        sta last_tick
        and #15
        bne :+
        ldx tmp+2
        jsr text_from
        lda #7
        ldx tmp+3
        ldy #0
        jsr print_at
:       lda last_tick
        and #15
        cmp #11
        bne :+
        ldx tmp+3
        jsr clear_row
:       lda #1
out:    rts
.endproc
.segment "CODE3"
.segment "EXTRA"
.proc item_of                           ; line X -> its place in these tables
        cpx #2
        bne :+
        lda set_players
        bne :+
        ldx #GO_ON
:       rts
.endproc
.segment "CODE3"
.segment "CODE2"
.proc line_colour                       ; A = colour of line "count"
        lda #14
        ldx count
        cpx menu_line
        bne :+
        lda #1
:       rts
.endproc
.segment "CODE"

.proc show_value                        ; the setting of line "count"
        ldx count
        jsr item_of
        ldy item_value,x
        lda set_players,y
        tay
        cpx #0
        bne :+
        jmp number
:       sty tmp                         ; the value's text
        clc
        adc value_text,x
        tax
        jsr text_from
        jsr line_colour
        ldx count
        cpx #1
        beq dye
        cpx #2
        bne show
        ldy set_players
        beq show                        ; no second dragon
dye:    ldy tmp
        lda dragon_colours,y
show:   jsr put_value
        ldx count                       ; and its weapon
        jsr item_of
        dex
        cpx #2
        bcs :+
        lda set_colour,x
        tay
        lda colour_weapon,y
        clc
        adc #t_weapon0
        tax
        jsr text_from
        jsr line_colour
        cmp #14
        bne :++
        lda #12
        bne :++
:       rts
:       ldy #WEAPON
        bne put_at
put_value:
        ldy #VALUE
put_at: pha
        sty column
        lda count
        asl
        adc #MENU_ROW
        tax
        ldy column
        pla
        jsr print_at
        ldx #WEAPON - VALUE             ; blanks over the rest of what was there before
        lda column
        cmp #WEAPON
        beq long
        lda count
        cmp #STAGE_LINE
        beq @long
        cmp #2                          ; (no weapon behind it)
        bne :+
        lda set_players
        bne :+
@long:  ldx #STAGE_LONG
        .byte $2c                       ; skips the next instruction
long:   ldx #15
:       jmp blanks_to
number: tya
        clc
        adc #CH_0 + 1
        sta STILL + MENU_ROW*40 + VALUE
        ldy hidden
        bne :+
        sta SCREEN + MENU_ROW*40 + VALUE
:       jsr line_colour
        sta STILL_COLOURS + MENU_ROW*40 + VALUE
        ldy hidden
        bne :+
        sta COLOURS + MENU_ROW*40 + VALUE
:       rts
.endproc

; A touch stick is never quite straight, so in the menu one direction counts at a time: up and
; down win over left and right, which must be held a little (a short tap counts when it ends),
; and after up or down the stick has to go back to the middle before left or right works.
.segment "RODATA"
HOLD_LINE  = 2                  ; frames
HOLD_VALUE = 7
REPEAT     = 28                 ; held longer: again and again
REPEAT_GAP = 9
.segment "ZEROPAGE"
stick:        .res 1            ; direction being held
stick_time:   .res 1
stick_line:   .res 1            ; it has gone up or down
moved:        .res 1            ; the direction menu_input is working on
.segment "CODE"
.proc menu_stick                        ; A = the direction that counts now, or 0
        lda input
        ora input+1
        and #15
        bne :+
        sta stick_line
:       tax
        and #3
        beq :+
        sta stick_line
        bne now
:       ldy stick_line
        bne now                         ; A = 0
        txa
now:    cmp stick
        beq held
        ldx stick                       ; a new direction; was there a short tap to the side?
        ldy stick_time
        sta stick
        cmp #0
        bne no
        cpx #4
        bcc no
        cpy #HOLD_VALUE
        bcs no
        txa
        ldy #0
        sty stick_time
        rts
no:     lda #0
        sta stick_time
        rts
held:   tax
        beq no
        inc stick_time
        ldy #HOLD_LINE
        cmp #4
        bcc :+
        ldy #HOLD_VALUE
:       cpy stick_time
        beq yes
        ldy stick_time
        cpy #REPEAT
        bne none
        ldy #REPEAT - REPEAT_GAP
        sty stick_time
yes:    txa
        rts
none:   lda #0
        rts
.endproc

.proc menu_input
        jsr menu_stick
        sta moved
        lsr
        bcc no_up
        dec menu_line
        jmp skip_line
no_up:  lsr
        bcc no_down
        inc menu_line
        jmp skip_line
no_down:
        beq none
        ldx menu_line
        jsr item_of
        ldy item_value,x
        lda moved
        and #8
        bne right
        lda set_players,y
        sec
        sbc #1
        bcs set
        lda item_count,x
        sbc #0                          ; carry is clear: - 1
set:    sta set_players,y
        lda set_players                 ; two dragons of the same colour: one further
        beq :+
        lda set_colour
        cmp set_colour+1
        bne :+
        jsr next_colour
:
        lda set_shot                    ; the shot is heard at once in the chosen way
        sta shot_mode
        lda #SFX_MENU
        cpx #SHOT_LINE
        bne :+
        lda #1
        sta shots
        lda #$ff
:       sta sound
        txa                             ; another colour: the dragon shows its weapon
        pha
        jsr orbs_end                    ; (nothing of the last one stays, a mine would wait)
        jsr menu_draw
        jsr choose_weapons
        pla
        tay
        dey
        cpy #2
        bcs none
        lda blast_step
        bne none
        jmp weapon_fire
right:  lda set_players,y
        clc
        adc #1
        cmp item_count,x
        bcc set
        lda #0
        beq set
none:   rts
next_colour:                            ; the line that was changed goes on in the same direction;
        ldx menu_line                   ; after a change in another line the second dragon gives way
        cpx #1
        beq :+
        ldx #2
:       ldy item_value,x
        lda moved
        and #4
        beq up
        lda set_players,y
        bne :+
        lda #COLOUR_COUNT
:       sec
        sbc #1
        jmp store
up:     lda set_players,y
        clc
        adc #1
        cmp #COLOUR_COUNT
        bcc store
        lda #0
store:  sta set_players,y
        ldx menu_line
        rts
skip_line:                              ; wrap around
        lda menu_line
        bpl :+
        lda #ITEMS-1
:       cmp #ITEMS
        bcc :+
        lda #0
:       sta menu_line
        lda #SFX_THUD                   ; a soft tick for every step
        sta sound
        jmp menu_draw
.endproc

show_something:                         ; in turns: the table and the picture
        inc shows
        lda shows
        lsr
.ifdef CART
        bcs :+
        jsr picture_open
        jmp frame_done
.endif
.ifndef TAPE
        bcs @table
        lda #FILE_LOGO
        jsr fast_fetch
        lda disk_have                   ; the picture is not back yet: the table once more, the picture next
        ora disk_state                  ; and unpacking it needs the same bytes in zero page as the disk
        ora disk_save
        .assert FILE_LOGO = 0, error, "FILE_LOGO"
        bne @later
        jsr picture_open
        jmp frame_done
@later: dec shows
        bcc :+                          ; always
@table: jsr table_fetch                 ; (else it has been on its way since the menu came)
.endif
.ifdef WITH_PICTURE
:
.endif
        ldy #0
open_table:
        ldx #$80
        jsr table_open
        jmp frame_done
.proc title_frame
        lda fade
        beq steady
        jsr fade_step
        lda fade_out
        bne leaving
        lda fade                        ; the score lines get their light in the middle
        cmp #FADE_FRAMES / 2
        bne move
        jsr hud_colour_reset
        jmp move
leaving:
        jsr anybody
        beq :+
        jsr menu_open                   ; somebody is back
        jmp frame_done
:       lda fade
        beq show_something
        and #15
        bne :+
        jsr hud_darken
:       jmp float
steady: jsr anybody
        bne :+
        jsr idle_long
        bcc :+
        ldx #1                          ; nobody there: the picture again
        jsr fade_start
        ldx #1                          ; the dragons fly away
@away:  lda ship_mode,x
        cmp #M_DEMO
        bne @next
        lda #M_ESCAPE
        sta ship_mode,x
        lda #0
        sta ship_time,x
@next:  dex
        bpl @away
        jmp float
:       lda #t_start
        ldx #20
        jsr blinks
        beq move
        jsr rocks_spawn
move:   lda page_slide                       ; the settings page is leaving
        beq :+
        jsr slide_step
:       lda arrive                      ; the way still to go: fast at first, then gently
        beq :+
        lsr
        lsr
        lsr
        lsr
        clc
        adc #1
        eor #$ff
        sec
        adc arrive
        sta arrive
        jsr title_places
:       lda page_slide
        bne float
        jsr menu_input
float:  jsr beams_update
        jsr orbs_update
        jsr blast_update
        jsr ships_update
        jsr rocks_update
        jsr stars_update
        lda fade                        ; the menu must have been seen
        ora page_slide
        bne out
        lda space_hit
        beq :+
        jsr settings_open
        jmp frame_done
:       lda f7_hit
        beq :+
        jmp f7_table
:       lda pressed
        ora pressed+1
        and #16
        beq out
        jsr new_game
out:    jmp frame_done
.endproc

.segment "CODE2"
f7_table:                               ; somebody wants to see the table
.ifndef TAPE
        jsr table_wanted
.endif
        ldy #1
        jmp open_table
.segment "CODE"
.proc new_game                          ; from the menu
        lda set_stage
        sta round
.endproc                                ; falls through
.proc same_round                        ; again from the start of this round, without points
        lda #0
        sta hp
        sta hp+1
        sta bombs
        sta bombs+1
        sta shows
        jsr new_score
        ldx #4                          ; what a film may want to know (film.s)
:       sta lap_rocks,x
        dex
        bpl :-
        jmp play_start
.endproc

.proc new_score
        lda #0
        ldx #2
:       sta score,x
        dex
        bpl :-
        rts
.endproc
