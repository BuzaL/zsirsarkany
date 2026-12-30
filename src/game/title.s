; ---------------------------------------------------------------------------
; Title screen and menu: part of the song goes round until somebody presses fire.
; Up and down choose a line, left and right change it.
; ---------------------------------------------------------------------------
ARRIVE_FROM = 114               ; how far left of its place a dragon starts (2-pixel units)
MENU_COLUMN = 3                 ; names of the lines
VALUE       = 19                ; what they are set to, up to the end of the line
WEAPON_BELOW = 1                ; so many rows below its colour stands a dragon's weapon
START_LINE  = 19
OPEN_LINE   = 21
CONTROL_LINE = 24
COLOUR_COUNT = 12

.segment "CODE"
; the dragons' colours, in the order of colour0, colour1... in texts.txt; any of the 16 will do
dragon_colours: .byte 5, 2, 6, 7, 1, 4, 8, 3, 10, 13, 14, 15
.segment "RODATA"
; What can be chosen: the lines of the menu, then those on top of the page of settings (settings.s)
item_text:    .byte t_players, t_dragon1, t_dragon2, t_mode, t_go_on, t_stage, 0, t_shot          ; 0: the word over the name of a stage
value_text:   .byte 0, t_colour0, t_colour0, t_mode0, t_go_on0, t_stage0, 0, t_shot0            ; + value; 0: a number
item_count:   .byte 2, COLOUR_COUNT, COLOUR_COUNT, 4, 2, STAGES, LAPS, 2
.assert set_shot - set_players = 7 && set_go_on - set_players = 4, error, "vars.s: the same order, please"
item_row:     .byte 8, 10, 13, 16, 13, 2, 3, 4
value_column: .byte VALUE, VALUE, VALUE, VALUE, VALUE, 15, 28, 28
ITEMS       = 4                 ; lines of the menu
DRAGON_2    = 2                 ; this one gives way to
GO_ON       = 4                 ; if there is none
PAGE_ITEM   = 5                 ; the first one on the page of settings
PAGE_ITEMS  = 3
STAGE_ITEM  = 5
SHOT_ITEM   = 7
.segment "CODE"
; the three easiest weapons (1) and the three hardest (2): two bits for each mode, the lowest ones for easy. Measured by test/weapons.py
.define ARROWS(easy, normal, hard) easy | normal << 2 | hard << 4
weapon_arrow: .byte ARROWS 2,2,0                ; fire
              .byte ARROWS 0,1,1                ; cone
              .byte ARROWS 2,2,0                ; ice
              .byte ARROWS 0,0,2                ; gun
              .byte ARROWS 2,2,0                ; laser
              .byte ARROWS 0,0,0                ; wave
              .byte ARROWS 1,0,0                ; rocket
              .byte ARROWS 0,0,1                ; plasma
              .byte ARROWS 1,1,1                ; shot
              .byte ARROWS 1,1,2                ; seek
              .byte ARROWS 0,0,0                ; charge
              .byte ARROWS 0,0,2                ; mine

.segment "CODE"
.ifndef TAPE
SWAPS = 2                       ; so many times nobody has touched the menu: the show and the picture have been loaded and seen once. From then on the
                                ; drive has its rest: the picture stays in memory and takes turns with the plain table (a power of 2)
.segment "CODE2"
.segment "EXTRA"
.proc wish                              ; what will be there next if nobody touches the menu, show or picture? It takes its time
        lda disk_want                   ; the show was wanted and nobody has seen it yet: what has come of it is not thrown away
        cmp #FILE_TABLE
        beq out
        ldx #0
        stx disk_pause                  ; the disk may be there again
        .assert FILE_LOGO = 0, error, "FILE_LOGO"
        lda shows
        .assert SWAPS = 2, error, "SWAPS"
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
        lda #$ff
        sta $d01b                       ; rocks pass behind the letters
        lda #0
        sta state
        sta part
        sta bar
        sta blast_step
        sta $d020
        sta $d021
        jsr fill_screen
        jsr clear_field
        jsr hole_reset
        jsr rocks_clear
        jsr pebbles_clear
        jsr beams_clear
        lda #1
        jsr stars_speed
        lda #PLANET_GONE
        sta planet_at
        jsr choose_weapons              ; (leaves A = 0)
        .assert <(CHARSET + DYN*8) = 0, error, "logo_draw wants the address in A, X"
        ldx #>(CHARSET + DYN*8)
        jsr logo_draw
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

LOGO_BYTES = LOGO_CHARS*8 + 2*LOGO_W*LOGO_H
LOGO_ASIDE = $4f00 - LOGO_BYTES         ; in the second character set, which the menu does not show; in front of the show's second half
.proc logo_draw                         ; the game's name unpacked to A + 256 * X, where its characters belong or anywhere else, and put on the screen
        sta lz_dst
        stx lz_dst+1
        clc                             ; behind the characters comes the map, then its colours
        adc #<(LOGO_CHARS*8)
        sta q
        txa
        adc #>(LOGO_CHARS*8)
        sta q+1
        lda q
        adc #<(LOGO_W*LOGO_H)
        sta u
        lda q+1
        adc #>(LOGO_W*LOGO_H)
        sta u+1
        lda #<logo_packed
        sta lz_src
        lda #>logo_packed
        sta lz_src+1
        jsr behind
:       jsr lz_token
        bcc :-
        jsr front_again
        lda #LOGO_W
        sta tmp
        lda #LOGO_H
        sta tmp+1
        ldx #1
        ldy #(40 - LOGO_W) / 2
        jmp draw_map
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
.segment "CODE3"
place:  .byte 50, 102
.segment "CODE"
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
next:   stx height
        lda #14
        cpx menu_line
        bne :+
        lda #1
:       jsr item_of
        jsr draw_item
        ldx height
        dex
        bpl next
        jsr cpu_warning
        print t_open, OPEN_LINE, 0, 14
        ldx #CONTROL_LINE
        jsr clear_row
        lda first_slot                  ; who uses which joystick and which key for bombs
        bne two
        ldx #14                         ; the second dragon's weapon
        jsr clear_row
        print_last t_control1, CONTROL_LINE, 0, 14
two:    print_last t_control2, CONTROL_LINE, 0, 14
.endproc

.segment "EXTRA"
.proc cpu_warning                       ; two dragons and a rocket: the computer has too much to do now and then
        ldx set_players                 ; behind the number of players
        beq out
look:   ldy set_colour,x
        lda colour_weapon,y
        cmp #W_ROCKET
        beq hit
        dex
        bpl look
out:    rts
hit:    print_last t_cpu, 8, VALUE + 4, 2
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
.proc item_of                           ; line X of the menu -> its place in the tables; keeps A
        cpx #DRAGON_2
        bne :+
        ldy set_players
        bne :+
        ldx #GO_ON
:       rts
.endproc
.segment "CODE"

.proc draw_item                         ; X = its place in the tables, A = colour
        stx count
        sta offset
        ldy item_text,x
        beq @round
        tya
        tax
        jsr text_from
        jmp @label
@round: lda #<round_word
        sta q
        lda #>round_word
        sta q+1
@label: ldx count
        cpx #PAGE_ITEM
        lda #MENU_COLUMN
        adc #0                          ; (one column further on the page of settings)
        tay
        lda item_row,x
        tax
        lda offset
        jsr print_at
        ldx #VALUE - MENU_COLUMN        ; the line may have had another meaning (item_of)
        jsr blanks_to
        ldx count                       ; --- the value ---
        lda set_players,x
        sta shift
        ldy value_text,x
        beq @number
        clc
        adc value_text,x
        tax
        jsr text_from
        jmp @value
@number: adc #CH_0 | $80                ; + 1 (carry is set: blanks_to)
        sta digit_text
        lda #<digit_text
        sta q
        lda #>digit_text
        sta q+1
@value: ldy count
        ldx item_row,y
        lda offset
        cpy #STAGE_ITEM                 ; the first stage is there only in the first round: else it is grey, and who begins there
        bne :+                          ; begins with the second one (play_start)
        ldy shift
        bne :+
        ldy set_lap
        beq :+
        lda #11
:       ldy count
        cpy #1
        beq @dye
        cpy #DRAGON_2
        beq @dye
        jmp put_value
@dye:   ldy shift
        lda dragon_colours,y
        jsr put_value
        ldy shift                       ; --- the weapon that belongs to this colour, below it ---
        lda colour_weapon,y
        sta shift
        clc
        adc #t_weapon0
        tax
        jsr text_from
        ldy count
        ldx item_row,y
        inx
        lda offset
        cmp #14
        bne :+
        lda #12
:       jsr put_value
        ldx set_level                   ; --- and an arrow, if it is one of the easiest or hardest ---
        cpx #CUSTOM
        bne :+
        ldx #1
:       sty along
        ldy shift
        lda weapon_arrow,y
:       dex
        bmi :+
        lsr
        lsr
        bpl :-                          ; always
:       and #3
        beq out
        tax
        ldy along
        iny
        iny
        lda arrow_colour - 1,x
        sta plain
        txa
        clc
        adc #CH_ARROW - 1
        jsr put_both
out:    rts
.endproc
.segment "EXTRA"
.proc put_value                         ; A = colour, X = row, q = text: the value of what is at "count", and blanks up to the end of the line. Y = its last letter
        pha
        ldy count
        lda value_column,y
        sta along
        tay
        pla
        jsr print_at
        tya
        pha
        lda #40
        sec
        sbc along
        tax
        jsr blanks_to
        pla
        tay
        rts
.endproc
.segment "RODATA"
round_word:   .byte CH_R, CH_O, CH_U, CH_N, CH_D | $80
.segment "EXTRA"
arrow_colour: .byte 5, 2
digit_text:   .byte 0
.segment "CODE"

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
stick_line:   .res 1            ; it has gone up or down; STICK_WAITS: it is still held from before the menu came
STICK_WAITS = $80              ; (the others: 1 or 2)
moved:        .res 1            ; the direction menu_input is working on
.segment "CODE"
.proc menu_stick                        ; A = the direction that counts now, or 0
        lda input
        ora input+1
        and #15
        bne :+
        sta stick_line
:       tax
        ldy stick_line
        cpy #STICK_WAITS
        beq none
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

        roomy_segment "LATE"
.proc menu_input
        jsr menu_stick
        sta moved
        lsr
        bcs up
        lsr
        bcs down
        beq none
        ldx menu_line
        jsr item_of
        jsr change_item
        lda set_players                 ; two dragons of the same colour: one further
        beq :+
        lda set_colour
        cmp set_colour+1
        bne :+
        cpx #1                          ; the line that was changed goes on in the same direction;
        beq again
        ldx #DRAGON_2                   ; after a change in another line the second dragon gives way
again:  jsr change_item
:       txa                             ; another colour: the dragon shows its weapon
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
none:   rts
up:     dec menu_line
        bpl tick
        lda #ITEMS-1
        bne :+                          ; always
down:   ldx menu_line
        inx
        txa
        and #ITEMS-1
        .assert ITEMS = 4, error, "it goes round by and"
:       sta menu_line
tick:   lda #SFX_THUD                   ; a soft tick for every step
        sta sound
        jmp menu_draw
.endproc

.proc change_item                       ; X = its place in the tables: one further to the side "moved". Keeps X
        lda moved
        and #8
        bne right
        dec set_players,x
        bpl set
        ldy item_count,x
        dey
        tya
        bpl put                         ; always
right:  inc set_players,x
        lda set_players,x
        cmp item_count,x
        bcc set
        lda #0
put:    sta set_players,x
set:
        lda set_shot                    ; the shot is heard at once in the chosen way
        sta shot_mode
        lda #SFX_MENU
        cpx #SHOT_ITEM
        bne :+
        ldy #0
        lda weapon
        clc
        adc #1
        jsr shot_sound
        ldx #SHOT_ITEM
        lda #$ff
:       sta sound
        rts
.endproc

.segment "CODE"
show_something:                         ; in turns: the table and the picture
        inc shows
        lda shows
        lsr
.ifdef CART
        bcs :+
        jmp picture_open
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
        sta disk_want                   ; (A = 0: if the show has been wanted in vain, nothing may begin to come now)
        jmp picture_open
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
        jmp table_open
.proc title_frame
        jsr take_shape
        jsr f7_note
        lda fade
        beq steady
        jsr fade_step
        lda fade_out
        bne leaving
        lda fade                        ; the score lines get their light in the middle
        cmp #FADE_FRAMES / 2
        bne move
        jsr hud_colour_reset
        bmi move                        ; always (hud_colour_reset ends with dex, bpl)
leaving:
        jsr anybody
        beq :+
        jmp menu_open                   ; somebody is back
:       lda fade
        beq show_something
        and #15
        bne :+
        jsr hud_darken
:       bne float                       ; always (or hud_darken: dex, bpl)
steady: jsr anybody
        bne :+
        jsr idle_long
        bcc :+
        ldx #1                          ; nobody there: the picture again
        jsr fade_start
        jsr dragons_away                ; the dragons fly away
        bmi float                       ; always (dragons_away ends with dex, bpl)
:       lda #t_start
        ldx #START_LINE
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
        lda f7_wish
        beq :+
        lda #0
        sta f7_wish
        jmp f7_table
:       lda space_hit
        beq :+
        jmp settings_open
:       jsr fire_hit
        beq out
        bne new_game                    ; always
out:    rts
.endproc

.segment "EXTRA"
.proc f7_note                           ; F7 is not lost while something fades, or over the opening picture: the menu comes, then the table
        lda f7_hit
        beq :+
        sta f7_wish
:       rts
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
        lda set_lap                     ; times STAGES
        asl
        asl
        .assert STAGES = 5, error, "times 5"
        adc set_lap                     ; (carry is clear)
        adc set_stage
        sta round
.endproc                                ; falls through
.proc same_round                        ; again from the start of this round, without points
        lda #HP_MAX                     ; full, in whatever round it begins
        sta hp
        sta hp+1
        jsr new_score                   ; (A = 0)
        sta bombs
        sta bombs+1
        sta shows
        ldx #4                          ; what a film may want to know (film.s)
:       sta lap_rocks,x
        dex
        bpl :-
        jmp play_start
.endproc

.proc dragons_away                      ; those that hover in the menu leave it
        ldx #1
:       lda ship_mode,x
        cmp #M_DEMO
        bne :+
        lda #M_ESCAPE
        sta ship_mode,x
        lda #0
        sta ship_time,x
:       dex
        bpl :--
        rts
.endproc

.proc new_score
        lda #0
        ldx #2
:       sta score,x
        dex
        bpl :-
        rts
.endproc
