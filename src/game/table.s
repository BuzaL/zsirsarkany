; ---------------------------------------------------------------------------
; The five best: a name of six letters and a score each. It comes when a game has got a place in
; it, and by itself when nobody touches the menu. Names are typed: delete erases, return is the end
; (or fire: the name as it stands there, at first the last one). Kept on the disk by save.s.
; This is the plain page. As soon as its program is there (disk.s, cart.s) it gives way to the show in show.s; from tape there
; is no such thing.
; ---------------------------------------------------------------------------
TABLE_LINES = 5
NAME_LENGTH = 6
ENTRY       = NAME_LENGTH + 3
TABLE_SIZE  = TABLE_LINES * ENTRY
TABLE_ROW   = 9
DOTS_ROW    = 20
CH_A        = CH_0 - 26
.assert score - last_name = NAME_LENGTH, error, "enter_score copies both at once"

.segment "POINTERS"                     ; (never cleared)
table:        .res TABLE_SIZE           ; the letters as characters, then the score, low byte first
high          = table + NAME_LENGTH     ; the one to beat
.segment "TITLES"
last_entry:   .res 1                    ; the last line that somebody has got since the start, as an offset; $ff: none
last_key:     .res 1                    ; the key that is down: its place, or $ff
; (moved here because BSS is full; the start clears them)
naming:       .res 1                    ; 1: somebody enters a name
lost:         .res 1                    ; frames that were not ready in time
shows:        .res 1                    ; counts what the menu has made room for
table_mode:   .res 1                    ; 0: it comes by itself, 1: F7 in the menu, 2: after a game
.segment "BOOT2"
.macro first_name name, thousands       ; at most 199
        .repeat NAME_LENGTH, i
        .if i < .strlen(name)
        .byte .strat(name, i) - 'A' + CH_A
        .else
        .byte 0
        .endif
        .endrepeat
        .byte 0, (thousands .mod 10) * 16, ((thousands / 10) .mod 10) + thousands / 100 * 16
.endmacro
first_names:                            ; the same as in tools/mentes.js
        first_name "BLZ", 100
        first_name "CLAUDE", 80
        first_name "LILLA", 60
        first_name "PETI", 50
        first_name "VILI", 40
.assert * - first_names = TABLE_SIZE, error, "first_names is not a whole table"
.segment "BEHIND3"                      ; (jsr behind first)
.proc find_place                        ; X = the place of "score" in the table, as an offset; TABLE_SIZE: none
        ldx #0
next:   lda table + NAME_LENGTH,x
        cmp score
        lda table + NAME_LENGTH + 1,x
        sbc score+1
        lda table + NAME_LENGTH + 2,x
        sbc score+2
        bcc found
        txa
        adc #ENTRY - 1                  ; carry is set
        tax
        cpx #TABLE_SIZE
        bne next
found:  rts
.endproc

.proc enter_score                       ; the score into the table, with the last name; X = as above
        jsr find_place
        cpx #TABLE_SIZE
        beq out
        stx table_place
        ldy #TABLE_SIZE - ENTRY - 1     ; the others move down
:       cpy table_place
        bcc put
        lda table,y
        sta table + ENTRY,y
        dey
        bpl :-
put:    ldy #0
:       lda last_name,y
        sta table,x
        inx
        iny
        cpy #ENTRY
        bne :-
        inc unsaved
        ldx table_place
out:    rts
.endproc
.segment "EXTRA"
.proc behind                            ; look_behind and look_front, shorter
        look_behind
        rts
.endproc
.segment "LATE"
.proc front_again
        look_front
        rts
.endproc
.segment "EXTRA"
.segment "CODE"
.proc place_of_score
        jsr behind
        jsr find_place
        jmp front_again
.endproc
.segment "EXTRA"
.proc score_entered
        jsr behind
        jsr enter_score
        jmp front_again
.endproc

.segment "CODE2"
.ifndef TAPE
table_wanted:                           ; the show is wanted now
        lda #FILE_TABLE
        sta disk_want
table_fetch:
        lda #FILE_TABLE + 1             ; (its second part comes first)
        jsr fast_fetch
        lda #FILE_TABLE
.proc fast_fetch                        ; A = file; only where the KERNAL needs no time
        ldx disk_fast
        beq :+
        jmp disk_fetch
:       rts
.endproc
.endif
.segment "EXTRA"
.segment "CODE2"
.proc table_open                        ; X = the line that gets a name, or $80; Y = table_mode
        stx table_place
        sty table_mode
        tya                             ; who has just seen it gets the picture next when nobody touches the menu
        beq :+
        lda #1
        ora shows
        sta shows
:
        lda #S_TABLE
        sta state
        jsr type_key                    ; whatever is still down (space, or return: that would have ended it at once) is not typed: last_key
        jsr latin_letters
        ldx #0
        lda table_place
        bmi :+
        inx
:       stx naming
        lda #1
        sta closed
        lda #0
        sta fade_picture                ; (it stays as long as the menu)
        sta table_at
        sta typed
        sta $d021
        jmp fill_screen
.endproc
.segment "EXTRA"

.ifndef CART
.ifdef TAPE
.segment "SPARE"
.else
.segment "LATE"
.endif
.proc table_cell                        ; for table_draw: a figure or a character, and its colour. Keeps X
digit:  clc
        adc #CH_0
cell:   sta (p),y
        tya                             ; the light: white in the middle, yellow or orange on both sides
        sec
        sbc tmp+3
        cmp #3
        bcs plain
        lsr                             ; (0, 1, 2: carry only for 1)
        bcc edge
        lda #1
        bne put                         ; always
edge:   lda tmp+1                       ; yellow; orange on the yellow and the silver line (7 and 15), where it would hardly be seen
        and #7
        cmp #7
        lda #7
        adc #0
        bne put                         ; always
plain:  lda tmp+1
put:    sta (r),y
        iny
        rts
.endproc
.segment "EXTRA"
.endif
place_colour: .byte 7, 15, 8, 13, 5     ; gold, silver, bronze, light green, dark green, as in the show (show.s)
.proc table_draw                        ; every frame
        lda #<best_text
        sta q
        lda #>best_text
        sta q+1
        lda #7
        ldx #TABLE_ROW - 4
        ldy #8
        jsr print_at
        lda table_place                 ; the letter that blinks
        clc
        adc table_at
        sta tmp+2
        ldx #TABLE_LINES-1
row_:   stx count
.ifndef CART                            ; (there the show comes at once)
        lda frame                       ; a light runs along the lines, leaning: the column where it begins. Once in 128 frames
        lsr
        sec
        sbc count
        and #63
        sta tmp+3
.endif
        txa
        asl
        adc #TABLE_ROW
        jsr row_a
        ldx count
        lda place_colour,x
        sta tmp+1
        ldy #10
        txa
        inc count
        clc
        adc #1
        jsr digit
        iny
        lda times_9,x
        tax
        lda #NAME_LENGTH
        sta tmp
name:   lda frame
        cpx tmp+2
        bne :+
        and #16
        beq :+
        lda #CH_BLOCK
        bne :++
:       lda table,x
:       jsr cell
        inx
        dec tmp
        bne name
        iny
        iny
        inx
        inx
        lda #3
        sta tmp
points: lda table,x
        pha
        lsr
        lsr
        lsr
        lsr
        jsr digit
        pla
        and #15
        jsr digit
        dex
        dec tmp
        bne points
        ldx count
        dex
        dex
        bpl row_
        rts
.ifdef CART
digit:  clc
        adc #CH_0
cell:   sta (p),y
        lda tmp+1
        sta (r),y
        iny
        rts
.else
digit   = table_cell::digit
cell    = table_cell::cell
.endif
times_9: .byte 0, 9, 18, 27, 36
.endproc

.proc table_frame
        jsr hide_all
.ifdef CART
        lda table_place                 ; the show comes at once: until it has been copied the screen stays black, not this table
        bpl :+
        lda #0
        sta $d015
        beq show_it                     ; always
:       jsr table_draw
        jmp edit
show_it:
.else
        jsr table_draw
        lda table_place
        bpl edit
.endif
.ifdef WITH_PICTURE
        lda f7_hit                      ; not after all? The show would not notice it any more
        bne leave
.endif
.ifdef CART
        jsr take_shape                  ; another dragon (after the last film, with easy or hard) comes by way of CL_STREAM, where the show lies: first
        lda window_has                  ; it is there since the menu has begun
        cmp #WINDOW_SHOW
        beq :+
        jsr cart_show
:       lda table_mode
        jsr show_table
        jmp leave                       ; (and there it comes again)
.elseif .not .defined(TAPE)
        lda table_half                  ; is the show there, the part that begins?
        and #1
        eor #1
        ora disk_save                   ; (show_irq cannot write)
        bne :+
        lda table_mode
        jsr show_table
        jmp leave                       ; (it is there for the next time)
:       ldx #2                          ; on its way: three dots below
:       lda disk_state
        beq :+
        lda disk_missing
        bne :+
        lda #CH_DOT
        sta SCREEN + DOTS_ROW*40 + 18,x
        lda #14
        sta COLOURS + DOTS_ROW*40 + 18,x
        dex
        bpl :-
:
.endif
        lda table_mode
        bne waits
        jsr anybody
        bne :+
        jsr idle_long
        bcc out
:       jmp menu_open
out:    rts
waits:  jsr fire_hit                    ; it stays until a button is pressed, F7 or RUN/STOP
        ora f7_hit
        ora stop_key
        bne leave
.if .not (.defined(CART) || .defined(TAPE))
        lda table_mode                  ; after a game: only as long as there is something to wait for
        and #1
        ora disk_alive
        bne out
.else
        beq out                         ; always
.endif
leave:  lda table_mode
        beq :-
        jmp to_menu
edit:   jsr fire_hit                    ; a joystick can only say yes
        bne done
        lda table_at                    ; X = which letter, Y = its place in the table
        tax
        clc
        adc table_place
        tay
        lda typed
        beq out
        cmp #TYPE_DELETE + 1
        beq erase
        bcs done                        ; return, RUN/STOP
        cmp #TYPE_SPACE + 1
        bne :+
        lda #<(1 - CH_A)
        clc
:       adc #CH_A - 1                   ; carry is clear
        sta table,y
        cpx #NAME_LENGTH - 1            ; the last one may be typed again
        bcs used
        inx
at:     stx table_at
used:   lda #0
        sta typed
        beq out
erase:  lda table,y                     ; this letter, or the one before
        bne :+
        dex
        bmi used
        dey
:       lda #0
        sta table,y
        beq at
done:   lda #0
        sta naming
        ldx table_place
        stx last_entry
        tay                             ; the next time the name is there already
:       lda table,x
        sta last_name,y
        inx
        iny
        cpy #NAME_LENGTH
        bne :-
.ifdef WITH_PICTURE
        lda #$80 + 16
        sta table_place
        sta old_input                   ; (16: the key that has said so may still be down, and is a button from now on)
        lda typed                       ; with RUN/STOP straight to the menu, as from everywhere
        cmp #TYPE_STOP + 1
        bne :+
        jmp to_menu
:
.ifndef TAPE
        jsr save_game
        jmp table_wanted
.else
        jmp save_game
.endif
.else
        jmp to_menu
.endif
.endproc

; Which key is down? typed = its place in type_keys + 1, once. Called by read_input, when no joystick is in the way.
.segment "CODE2"
.proc type_key
        lda #$fe
        sta tmp
        ldx #0                          ; 8 * column + row
col:    lda tmp
        jsr keys_down
        sta tmp+1
row:    lsr tmp+1
        bcc no
        jsr behind
        txa
        ldy #TYPE_STOP
:       cmp type_keys,y
        beq found
        dey
        bpl :-
        jsr front_again
no:     inx
        txa
        and #7
        bne row
        sec
        rol tmp
        bcs col
        ldy #$ff                        ; none
found:  jsr front_again
        cpy last_key
        beq same
        sty last_key
        iny
        sty typed
same:   rts
.endproc
.segment "BEHIND3"                      ; (jsr behind first)
type_keys: .byte $0a, $1c, $14, $12, $0e, $15, $1a, $1d, $21, $22, $25, $2a, $24, $27, $26, $29 ; A-P
        .byte $3e, $11, $0d, $16, $1e, $1f, $09, $17, $19, $0c                  ; Q-Z
        .byte $23, $38, $3b, $08, $0b, $10, $13, $18, $1b, $20                  ; 0-9
        .byte $3c, $00, $01, $3f                                               ; space, delete, return, RUN/STOP
TYPE_SPACE  = 36
TYPE_DELETE = 37
TYPE_RETURN = 38
TYPE_STOP   = 39
