; ---------------------------------------------------------------------------
; The fourth mode: every setting by itself. Fire on the menu's mode line opens this page; it
; slides in from the right. It shows the settings of the mode on that line, and as soon as one
; is changed they are the player's own (set_level = CUSTOM), kept by save.s.
; Each setting has up to five steps, the columns of "modes" in level.s.
; ---------------------------------------------------------------------------
CUSTOM      = 3
SET_TOP     = 7                 ; rows of the screen that slide: from here on
SET_POINTS  = 23
SET_COLUMN  = 6
SET_VALUE   = 28
SET_LINES   = SETTINGS + 2      ; start, the settings, back
SLIDE_STEP  = 4                 ; columns
SLIDES      = 40 / SLIDE_STEP
DAMAGE_SETTING = 5              ; line of row_setting

.segment "BSS"
custom:       .res SETTINGS     ; the player's own, 0-4 each
edit:         .res SETTINGS     ; what the page shows
set_line:     .res 1
page_slide:   .res 1            ; steps to do + 1, 0 = nothing slides
slide_way:    .res 1            ; 0 = to the left
.segment "RODATA"
setting_max:  .byte 4,4,4,4,4,4,4,4, 3, 4,4,4
setting_kind: .byte 0,0,0,0,0,0, 1,1,1,1, 0,0           ; 1: helps the player, so a high step means little of it
.assert setting_kind - setting_max = SETTINGS && * - setting_kind = SETTINGS, error, "one entry per setting, please"
set_rows:     .byte 7,  9,10,11,12,13,14,  16,17,18,19,  21,22,  24    ; start; rocks, help, the rest; back
.assert * - set_rows = SET_LINES, error, "one row per line, please"
step_colour:  .byte 5, 13, 7, 8, 10

.segment "CODE2"
.proc setting_step                      ; A = step of setting Y in the chosen mode; keeps X, Y
        lda set_level
        cmp #CUSTOM
        beq :+
        adc #1                          ; carry is clear
        rts
:       lda custom,y
        rts
.endproc

.proc mode_settings                     ; the chosen steps to m_..., see level.s
        ldx #0
        stx tempo_push
        stx tmp
next:   ldy row_setting,x
        jsr setting_step
        clc
        adc tmp
        tay
        lda modes,y
        sta m_step,x
        lda tmp
        clc
        adc #MODE_STEPS
        sta tmp
        inx
        cpx #MODE_ROWS
        bne next
        ldy #SETTINGS-1                 ; points: what each step is worth, all together
        lda #2 + 4                      ; (at least 1, and rounded)
        sta tmp
:       jsr setting_step
        sta tmp+1
        tya                             ; Y * 5 + the step
        asl
        asl
        adc tmp+1
        sty tmp+1
        adc tmp+1
        tax
        lda step_points,x
        clc
        adc tmp
        sta tmp
        dey
        bpl :-
        lsr
        lsr
        iny                             ; 0: to two decimal digits
:       cmp #10
        bcc :+
        sbc #10
        iny
        bne :-
:       sta tmp
        tya
        asl
        asl
        asl
        asl
        ora tmp
        sta m_factor
        rts
.endproc
.segment "RODATA"
; What a rock is worth: the points of all settings, in quarters, make a number from 1 to 50: easy 10, normal 20, hard 40.
; How much a setting counts was measured with robots (rocks and damage most, bombs least).
step_points:
                .byte   0,   7,  15,  31,  39   ; rocks
                .byte   0,   1,   3,   6,   8   ; pebbles
                .byte   0,   4,   8,  16,  20   ; speed
                .byte   0,   2,   4,   9,  12   ; very fast rocks
                .byte   0,   3,   6,  13,  16   ; rocks at an angle
                .byte   0,   5,  11,  22,  28   ; damage
                .byte   0,   4,   8,  16,  20   ; chance of grease
                .byte   0,   3,   6,  12,  15   ; strength of grease
                .byte   0,   2,   4,   8,   8   ; shields
                .byte   0,   1,   2,   4,   5   ; bombs
                .byte   0,   3,   6,  13,  17   ; way of the red front
                .byte   0,   1,   3,   6,   8   ; tempo
.assert * - step_points = SETTINGS * 5, error, "five numbers for each setting, please"
.segment "CODE2"
.assert m_tempo - m_step = MODE_ROWS - 1, error, "level.s and vars.s must have the same settings"

; --- drawing --------------------------------------------------------------------------
.proc settings_draw
        ldx #SET_LINES-1
next:   stx count
        lda #t_set_go                   ; the text and its colour: every second line another one
        ldy #7
        cpx #0
        beq place
        lda #t_set_back
        ldy #14
        cpx #SET_LINES-1
        beq place
        txa
        lsr
        bcs :+
        ldy #3
:       txa
        clc
        adc #t_set0 - 1
place:  cpx set_line
        bne :+
        ldy #1
:       tax
        jsr text_from
        tya
        ldy count
        ldx set_rows,y
        ldy #SET_COLUMN
        jsr print_at
        ldx count
        beq skip
        cpx #SET_LINES-1
        beq skip
        jsr step_boxes
skip:   ldx count
        dex
        bpl next
        ldx #t_set_points
        jsr text_from
        lda #11
        ldx #SET_POINTS
        ldy #SET_COLUMN
        jsr print_at
        lda set_level                   ; what counts is on the page
        pha
        jsr mode_settings
        pla
        ldx #SET_POINTS
        jsr set_row
        jsr other_pointers
        ldy #SET_VALUE
        lda m_factor
        lsr
        lsr
        lsr
        lsr
        jsr digit
        lda m_factor
        and #15
digit:  clc
        adc #CH_0
        sta (p),y
        sta (bk),y
        lda #15
        sta (r),y
        sta (bc),y
        iny
        rts
.endproc

.proc step_boxes                        ; line X: as many full boxes as there is of it
        lda set_rows,x
        tax
        jsr set_row
        jsr other_pointers
        ldx count
        dex
        lda edit,x
        sta tmp+1
        jsr amount
        sta tmp                         ; full ones
        lda setting_max,x
        sta tmp+2
        ldy tmp+1
        lda step_colour,y
        sta tmp+3
        cpx #DAMAGE_SETTING             ; none at all: no full box
        bne :+
        tya
        bne :+
        lda #$ff
        sta tmp
:
        ldx #0
        ldy #SET_VALUE
box:    lda #CH_BOX + 1
        bit tmp
        bmi put
        cpx tmp
        beq full
        bcs put
full:   lda #CH_BOX
put:    sta (p),y
        sta (bk),y
        lda tmp+3
        sta (r),y
        sta (bc),y
        iny
        inx
        cpx tmp+2
        bcc box
        beq box
        rts
.endproc

.proc amount                            ; setting X, A = step -> how much, and back again; keeps X
        ldy setting_kind,x
        beq :+
        eor #$ff
        sec
        adc setting_max,x
:       rts
.endproc

; --- in and out --------------------------------------------------------------------------
.proc settings_open
        ldy #SETTINGS-1
:       jsr setting_step
        sta edit,y
        dey
        bpl :-
        lda #S_SETTINGS
        sta state
        lda #0
        sta set_line
        ldx #1                          ; the dragons make room
:       lda ship_mode,x
        cmp #M_HIDDEN
        beq :+
        lda #M_ESCAPE
        sta ship_mode,x
        lda #0
        sta ship_time,x
:       dex
        bpl :--
        jsr beams_clear                 ; (a shot from the menu may still be flying)
        lda #0
        sta blast_step
        jsr page_hidden
        jsr settings_draw
        lda #0
        beq slide_in
.endproc
.proc settings_close
        lda #0
        sta state
        lda #ARRIVE_FROM                ; and they come back
        sta arrive
        jsr page_hidden
        print t_author, 8, 0, 15
        jsr menu_draw
        lda #1
.endproc                                ; falls through
slide_in:                               ; the page that has been drawn comes in: A = 0 from the right
        sta slide_way
        lda #0
        sta hidden
        lda #SLIDES + 1
        sta page_slide
        rts
page_hidden:                            ; from now on only the still picture is drawn, an empty page
        lda #1
        sta hidden
        ldx #24
:       jsr clear_row
        dex
        cpx #SET_TOP
        bcs :-
        rts

.proc slide_step                        ; four columns further
        dec page_slide
        ldx #24
row:    stx save_x
        jsr set_row
        jsr other_pointers
        lda page_slide
        beq clean
        asl
        asl
        sta tmp                         ; columns still to come: 40, 36 ... 4
        lda slide_way
        bne right
        lda p                           ; --- to the left ---
        ora #0
        clc
        adc #SLIDE_STEP
        sta q
        lda p+1
        adc #0
        sta q+1
        jsr far
        ldy #0
:       lda (q),y
        sta (p),y
        lda (u),y
        sta (r),y
        iny
        cpy #40 - SLIDE_STEP
        bne :-
        lda #<(40 - 40 + SLIDE_STEP)    ; screen column 36 shows the new page's column 40 - tmp
        sec
        sbc tmp
        jsr new_from
        ldy #40 - SLIDE_STEP
:       jsr one
        iny
        cpy #40
        bne :-
        beq next
right:  lda p                           ; --- to the right ---
        sec
        sbc #SLIDE_STEP
        sta q
        lda p+1
        sbc #0
        sta q+1
        jsr far
        ldy #39
:       lda (q),y
        sta (p),y
        lda (u),y
        sta (r),y
        dey
        cpy #SLIDE_STEP - 1
        bne :-
        lda tmp                         ; screen column 0 shows the new page's column tmp - 4
        sec
        sbc #SLIDE_STEP
        jsr new_from
        ldy #SLIDE_STEP - 1
:       jsr one
        dey
        bpl :-
        bmi next
clean:  ldy #39                         ; the last step: no lost stars
:       jsr one
        dey
        bpl :-
next:   ldx save_x
        dex
        cpx #SET_TOP
        bcc :+
        jmp row
:       rts
one:    lda (bk),y
        sta (p),y
        lda (bc),y
        sta (r),y
        rts
far:    lda q                           ; u = the colours at q
        sta u
        lda q+1
        clc
        adc #>(COLOURS - SCREEN)
        sta u+1
        rts
new_from:                               ; the still picture's pointers move by A (signed)
        tax
        ldy #0
        cpx #$80
        bcc :+
        dey
:       clc
        adc bk
        sta bk
        sta bc
        tya
        adc bk+1
        sta bk+1
        clc
        adc #>(STILL_COLOURS - STILL)
        sta bc+1
        rts
.endproc

; --- every frame --------------------------------------------------------------------------
.proc settings_frame
        lda page_slide
        beq :+
        jsr slide_step
others:  jsr ships_update
        jsr rocks_update
        jsr stars_update
        jmp frame_done
:       lda stop_key
        bne back
        lda pressed
        ora pressed+1
        and #16
        beq no_fire
        lda set_line
        bne :+
        jsr new_game
        jmp frame_done
:       cmp #SET_LINES-1
        bne no_fire
back:   jsr save_game
        jsr settings_close
        jmp move
no_fire:
        jsr menu_stick
        lsr
        bcs up
        lsr
        bcs down
        beq move
        sta tmp                         ; 1 = left, 2 = right
        ldx set_line
        beq move
        dex
        cpx #SETTINGS
        bcs move
        lda edit,x
        jsr amount
        lsr tmp
        bcs less
        cmp setting_max,x
        beq move
        adc #1                          ; carry is clear
        bne set
less:   sbc #1                          ; carry is set
        bmi move
set:    jsr amount
        sta edit,x
        ldx #SETTINGS-1                 ; from now on they are the player's own
:       lda edit,x
        sta custom,x
        dex
        bpl :-
        lda #CUSTOM
        sta set_level
        sta unsaved
        lda #SFX_MENU
        bne redraw
up:     dec set_line
        bpl tick
        lda #SET_LINES-1
        bne :+
down:   ldx set_line
        inx
        txa
        cmp #SET_LINES
        bcc :+
        lda #0
:       sta set_line
tick:   lda #SFX_THUD
redraw: sta sound
        jsr settings_draw
move:   jmp others
.endproc
