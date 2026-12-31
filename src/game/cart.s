; ---------------------------------------------------------------------------
; Cartridge version (CART, together with TAPE: no disk, one language in memory, the black hole there from the start).
;   cart_keys     F1: back to the language menu. F3: a short list of languages to choose from. F5: the next one of that list, F6 (with
;                 shift): the one before. In the menu, over the opening picture and over the table; called once in every frame
;   cart_fetch    a piece of the ROM into memory
;   save_game     the table and the settings into the cartridge's flash ROM
; What the ROM holds: tools/cart.js; the program that starts everything: src/cart.s; docs/CARTRIDGE.md
; ---------------------------------------------------------------------------
.include "unlang.inc"
.include "../cart.inc"
.import __UNLANG_RUN__
ITEM_UNLANG  = CL_ITEMS                 ; the pieces behind those of the languages, see tools/cart.js
ITEM_HOLE    = CL_ITEMS + 1
ITEM_BITMAP  = CL_ITEMS + 2             ; the opening picture as it is on the screen
ITEM_COLOURS = CL_ITEMS + 3
ITEM_SHOW1   = CL_ITEMS + 4             ; the show of the high scores (show.s), two parts
ITEM_SHOW2   = CL_ITEMS + 5
ITEM_FILM    = CL_ITEMS + 6             ; the film loader; the films follow the driver (src/film/kernel.s)
ITEM_ZONE    = CL_ITEMS + 7             ; the red zone (zone.s)
ITEM_SHAPES  = CL_ITEMS + 14            ; the three dragons (shapes.s); behind the films and the texts
ITEM_EAPI    = CL_ITEMS + 8
SLICE        = 64                       ; bytes that are copied without a pause
SLICE_LINES  = 19                       ; and the raster lines that this takes, badlines included
MESSAGE_TIME = 60                       ; frames
MESSAGE_ROW  = 12
EAPI         = $4c00                    ; its 768 bytes: they lie there only while something is saved
KEY_F1       = $10
KEY_F3       = $20
KEY_F5       = $40
MENU_VALUES  = set_shot - set_players
.assert REC_MENU + MENU_VALUES = REC_SAVED, error, "RECORD (src/cart.inc) has another number of places"
.assert REC_SAVED + SAVE_SIZE <= REC_SHOT && REC_SHOT < REC_SUM, error, "the saved file is too long for RECORD"

.segment "UNLANG"                       ; it runs in the copy of the still picture, which is drawn again afterwards
WINDOW_HOLE = 0
WINDOW_ZONE = 1
WINDOW_SHOW = 2
WINDOW_ELSE = 3
CL_WINDOW = $e000                       ; the hole's place: it has to come back afterwards
CL_MODEL  = $5400                       ; the hole's characters: not in use outside of a round
CL_STREAM = $5c00
.assert CL_MODEL_SIZE <= $400 && CL_STREAM_SIZE <= $400 && hole0_packed = CL_WINDOW, lderror, "unlang.s: these places have changed"
cl_fetch  = cart_fetch
CL_LETTERS = CHARSET + 65*8
.macro cl_put_row                       ; into all four character sets
        sta CHARSET + CH_SLOT*8,x
        sta CHARSET + $800 + CH_SLOT*8,x
        sta CHARSET + $1000 + CH_SLOT*8,x
        sta CHARSET + $1800 + CH_SLOT*8,x
.endmacro
.include "../unlang.s"

.segment "ZEROPAGE"
cart_from:    .res 2
cart_to:      .res 2
cart_left:    .res 1
cart_bank:    .res 1
.segment "PAGE1"                        ; (not cleared at the start)
fkeys:        .res 1                    ; those that are down
new_line:     .res 1                    ; in the short list
until:        .res 1

.macro rom_on                           ; bank cart_bank of the ROM at $8000-$bfff. The interrupts must not find it in place of
        php                             ; our memory; RESTORE has been made silent by nmi_block
        sei
        lda cart_bank
        sta CART_BANK
        lda #$37
        sta $01
.endmacro
.macro rom_off
        lda #$35
        sta $01
        plp
.endmacro

.segment "CODE2"
.proc cart_find                         ; where piece A begins in the ROM, and its length: from now on cart_slice brings it to X + 256 * Y
        stx cart_to
        sty cart_to+1
        ldx #0                          ; the directory: 4 bytes for each piece, from the first byte of the ROM on
        stx cart_bank
        stx cart_from+1
        asl
        rol cart_from+1
        asl
        rol cart_from+1
        sta cart_from
        lda cart_from+1
        ora #$80
        sta cart_from+1
        rom_on
        ldy #3
:       lda (cart_from),y
        pha
        dey
        bpl :-
        pla
        sta cart_from
        pla
        sta cart_from+1
        pla
        sta cart_bank
        pla
        sta cart_left                   ; slices
        rom_off
        rts
.endproc
.proc cart_fetch                        ; piece A to X + 256 * Y, in slices that fit between two interrupts: nothing on the
        jsr cart_find                   ; screen or in the music notices
next:   lda $d01a                       ; (at the start there are no interrupts yet)
        beq go
        ldx event
        lda ev_line,x                   ; is there time enough until the next one?
        sec
        sbc $d012
        cmp #SLICE_LINES
        bcc next
go:     jsr cart_slice
        bne next
        rts
.endproc
.proc cart_slice                        ; the next 64 bytes. Z: that was the last one. Keeps X
        rom_on
        ldy #0
:       .repeat 4
        lda (cart_from),y
        sta (cart_to),y                 ; (what lies below the ROM is written all the same)
        iny
        .endrepeat
        cpy #SLICE
        bne :-
        rom_off
        tya
        clc
        adc cart_to
        sta cart_to
        bcc :+
        inc cart_to+1
        clc
:       tya
        adc cart_from
        sta cart_from
        bcc :+
        inc cart_from+1
        lda cart_from+1
        cmp #>CART_END                  ; (no slice lies across the end of a bank, tools/cart.js sees to it)
        bne :+
        lda #$80
        sta cart_from+1
        inc cart_bank
:       dec cart_left
        rts
.endproc

; ---- the start --------------------------------------------------------------------------------------------------------------------
.segment "BOOT3"
.proc cart_saved                        ; what was saved to the place where the disk's loader leaves it; take_save comes next
        ldx #SAVE_SIZE-1
:       lda RECORD + REC_SAVED,x
        sta SAVED,x
        dex
        bpl :-
        rts
.endproc
.segment "BOOT2"                        ; (cart_language unpacks a language over it, so that has to be the end)
.proc cart_begin                        ; everything else has its first value; no interrupts yet
        lda #$ff
        sta fkeys
        lda RECORD + REC_MENU
        bmi no                          ; nothing saved
        ldx #MENU_VALUES-1
:       lda RECORD + REC_MENU,x
        sta set_players,x
        dex
        bpl :-
        lda RECORD + REC_SHOT           ; (an older version left anything there)
        and #1
        sta set_shot
no:     lda #0                          ; one interrupt of CIA 2 that nobody ever answers: RESTORE can cause no other
        sta $dd0e
        sta $dd05
        lda #8
        sta $dd04
        lda #$81
        sta $dd0d
        lda #$19
        sta $dd0e
        lda RECORD + REC_CHANGED        ; another language: it has to be there after switching off, too
        beq :+
        jsr save_new
:       lda RECORD + REC_LANGUAGE
        jmp cart_language
.endproc
.segment "CODE"
.proc cart_changed                      ; a setting: into the cartridge's RAM at once, so that a reset does not lose it; into the flash ROM as soon
        txa                             ; as a game begins, or after that reset (cart_begin). Keeps X
        pha
        lda #1
        sta unsaved
        sta RECORD + REC_CHANGED
        jsr cart_record
        pla
        tax
        rts
.endproc
.proc save_new                          ; save_game, whatever "unsaved" says
        inc unsaved
        jmp save_game
.endproc
.segment "CODE2"

.proc cart_language                     ; language A: its texts and letters
        pha
        lda #ITEM_UNLANG
        ldx #<__UNLANG_RUN__
        ldy #>__UNLANG_RUN__
        jsr cart_fetch
        pla
        jsr unlang::language_unpack
.endproc                                ; falls through: that was its place, too
.proc cart_hole                         ; the black hole
        lda #WINDOW_HOLE
        sta window_has
        lda #ITEM_HOLE
        ldx #<CL_WINDOW
        ldy #>CL_WINDOW
        jmp cart_fetch
.endproc
.proc cart_zone                         ; and in the place of its smaller sizes the red zone
        lda #WINDOW_ZONE
        sta window_has
        lda #ITEM_ZONE
        ldx #<CL_WINDOW
        ldy #>CL_WINDOW
        jmp cart_fetch
.endproc
.segment "PAGE1"                        ; (not cleared, but cart_hole comes first)
window_has:   .res 1
.segment "CODE"
.proc cart_show                         ; the show of the high scores: the part with which it begins, in the place of the character sets 1 to 3 (play_on repairs them). The
        lda #WINDOW_SHOW                ; menu brings it, so that F7 does not have to. The other part comes into the hole's place while the show goes on: late_ in show.s
        sta window_has
        lda #ITEM_SHOW2
        ldx #<SHOW_REST
        ldy #>SHOW_REST
        jmp cart_fetch
.endproc
.proc cart_picture                      ; the opening picture: bitmap and both kinds of colours
        lda #WINDOW_ELSE                ; (it lies over the second part of the show)
        sta window_has
        lda #ITEM_BITMAP
        ldx #<CHARSET
        ldy #>CHARSET
        jsr cart_fetch
        lda #ITEM_COLOURS
        ldx #<STILL
        ldy #>STILL
        jsr cart_fetch
        ldx #39                         ; variables lie right behind the colours: the last ones come behind the bitmap
:       lda CHARSET + 8000,x
        sta STILL_COLOURS + 960,x
        dex
        bpl :-
        rts
.endproc

.segment "CODE2"
; ---- the function keys ---------------------------------------------------------------------------------------------------------------
.proc cart_keys
        lda state
        beq look                        ; S_TITLE
        cmp #S_PICTURE
        beq look
        cmp #S_TABLE
        bne none
        lda naming
        bne none
look:   lda #$ff
        sta $dc00
        cmp $dc01                       ; joystick 1 looks like keys
        bne out
        lda #$fe
        jsr keys_down
        ldx #$ff
        stx $dc00
        and #KEY_F1 | KEY_F3 | KEY_F5
        tax
        eor fkeys
        stx fkeys
        and fkeys                       ; just gone down
        beq out
.ifdef FILM_KEYS                        ; a cartridge for looking at the films (make filmkeys): F1, F3, F5 in the menu
        ldx #0
        cmp #KEY_F3
        bcc :+
        inx
        cmp #KEY_F5
        bcc :+
        inx
:       stx lap
        lda #VORTEX
        sta stage
        jmp film_go
.else
        cmp #KEY_F1
        beq home
        cmp #KEY_F3
        bne :+
        jmp cart_list
:       jsr short_place
        lda #$fd                        ; F5, with a shift key: F6
        jsr keys_down
        bmi back
        lda #$bf
        jsr keys_down
        and #$10
        bne back
        inx
        cpx #SHORT_COUNT
        bcc :+
        tax
:       jmp cart_switch
back:   dex
        bmi last
        cpx #SHORT_COUNT
        bcc :-
last:   ldx #SHORT_COUNT-1
        bne :-
.endif
none:   lda #$ff                        ; (what is down when the menu opens does not count)
        sta fkeys
out:    rts
home:   jsr save_game                   ; to the language menu: as after the start, but RECORD stays
        jsr cart_record
        sei
        lda #0
        sta $d01a
        sta $d418
        sta $d015
        sta CART_BANK
        lda #$0b
        sta $d011
        lda #$37
        sta $01
        ldx #0
:       lda BOOT_ROM,x
        sta BOOT_COLD,x
        lda BOOT_ROM + $100,x
        sta BOOT_COLD + $100,x
        inx
        bne :-
        lda #$80
        sta BOOT_SEEN
        jmp BOOT_AGAIN
.endproc

.segment "CODE"
.proc short_place                       ; X = the language's line in the short list; $ff: it is not there, so the first or the last one is next
        ldx #SHORT_COUNT-1
        lda RECORD + REC_LANGUAGE
:       cmp short_language,x
        beq :+
        dex
        bpl :-
:       rts
.endproc
.segment "CODE2"

.proc cart_dark                         ; the screen dark and empty, with Latin letters; the state is that of the menu then
        lda state
        pha
        jsr blank
        pla
        cmp #S_PICTURE
        bne kept
        jsr letters_back                ; the picture lies where the letters belong
kept:   lda #S_TITLE                    ; (0)
        sta state
        sta page_slide
        sta hidden
        jsr latin_letters               ; (some languages have others in their place)
        lda #1
        jmp fill_screen
.endproc
.proc cart_light                        ; now it can be seen
        lda #$c8
        sta $d016
        lda set_bits
        sta charset_bits
        sta $d018
        lda #$1b
        sta screen_mode
        sta $d011
        rts
.endproc

.proc cart_switch                       ; to line X of the short list
        stx new_line
        lda state
        pha
        jsr cart_dark
        ldy new_line                    ; find the country, from X = 0 on (fill_screen leaves that)
        beq found
:       lda short_names,x
        inx
        asl
        bcc :-
        dey
        bne :-
found:  stx tmp
        ldy #MESSAGE_LEN                ; and count all letters
:       lda short_names,x
        inx
        iny
        asl
        bcc :-
        sty tmp+1
        lda #40
        sbc tmp+1                       ; carry is set
        lsr
        tay
        ldx #0
:       lda message,x
        jsr put
        cpx #MESSAGE_LEN
        bne :-
        ldx tmp
:       lda short_names,x
        pha
        jsr put
        pla
        bpl :-
        jsr cart_light
        lda frame
        sta until
        ldx new_line
        lda short_continent,x
        sta RECORD + REC_CONTINENT
        lda short_line,x
        sta RECORD + REC_LINE
        lda short_language,x
        sta RECORD + REC_LANGUAGE
        jsr cart_language
        jsr save_new
:       lda frame                       ; long enough to read it
        sec
        sbc until
        cmp #MESSAGE_TIME
        bcc :-
        pla
        cmp #S_PICTURE
        beq :+
        jsr menu_open
        beq on                          ; always (fade_start, the end of menu_open, leaves A = 0)
:       jsr picture_open
on:     jmp frame_done                  ; (cart_keys does not come back)
put:    and #$7f                        ; A to column Y; the letters have the numbers of ASCII
        cmp #' '
        bne :+
        lda #0
:       sta SCREEN + MESSAGE_ROW * 40,y
        inx
        iny
        rts
.endproc
.assert CH_0 = 'Z' + 1 && S_TITLE = 0, error, "the letters have other numbers now"
message: .byte "SWITCHING TO LANGUAGE OF "
MESSAGE_LEN = * - message
        short_list

.proc cart_input                        ; for the show of the high scores: one of these keys is as good as the button there
        jsr read_input
        lda #$fe
        jsr keys_down
        and #KEY_F1 | KEY_F3 | KEY_F5
        beq :+
        lda #16
        sta pressed
        sta input
:       rts
.endproc

; F3: the languages of the short list as they call themselves, and their countries. A digit, or the joystick and the button (space, return)
LIST_ROW  = 4
LIST_OWN  = 9
LIST_LAND = 20
.segment "CODE"
.segment "CODE2"
.proc cart_list
        jsr cart_dark
        ldx #OWN_LETTERS * 8 - 1
:       lda own_letters,x
        cl_put_row
        dex
        cpx #$ff
        bne :-
        inx                             ; X: into short_names, new_line: into own_names, Y: line
        stx new_line
        ldy #0
line:   sty until
        jsr row_of
        ldy #LIST_OWN - 3
        lda until
        clc
        adc #CH_0 + 1
        sta (p),y
        ldy #LIST_OWN
own:    stx tmp
        ldx new_line
        inc new_line
        lda own_names,x
        ldx tmp
        pha
        and #$7f
        sta (p),y
        iny
        pla
        bpl own
        ldy #LIST_LAND
land:   lda short_names,x
        inx
        pha
        and #$7f
        cmp #' '
        bne :+
        lda #0
:       sta (p),y
        iny
        pla
        bpl land
        ldy until
        iny
        cpy #SHORT_COUNT
        bne line
        jsr short_place
        inx
        beq :+
        dex
:       stx new_line
        jsr cart_light
paint:  ldy #SHORT_COUNT - 1            ; the line that is chosen is white
:       jsr row_of
        sty until
        lda #14
        cpy new_line
        bne :+
        lda #1
:       ldy #39
:       sta (r),y
        dey
        bpl :-
        ldy until
        dey
        bpl :---
wait:   lda frame
:       cmp frame
        beq :-
        jsr read_input
        lda stop_key
        bne leave
        lda input+1                     ; (joystick 1 looks like keys)
        bne sticks
        lda #$fe
        jsr keys_down
        and #KEY_F3
        tax
        eor fkeys
        stx fkeys
        and fkeys
        bne leave
        ldx #SHORT_COUNT - 1            ; digits: 1 3 5 7 9 are in the first row of a column, 2 4 6 8 in the fourth
:       lda digit_col,x
        jsr keys_down
        and digit_row,x
        bne chosen
        dex
        bpl :-
        lda space_hit                   ; (in the menu's state it is no button)
        bne this
sticks: lda pressed
        ora pressed+1
        lsr
        bcs up
        lsr
        bcs down
        and #4
        beq wait
this:   ldx new_line
chosen: jmp cart_switch
up:     dec new_line
        bpl paint
        lda #SHORT_COUNT - 1
        sta new_line
        bne paint                       ; always
down:   ldx new_line
        inx
        cpx #SHORT_COUNT
        bcc :+
        ldx #0
:       stx new_line
        jmp paint
leave:  lda RECORD + REC_LANGUAGE       ; as it was
        jsr cart_language
        jsr menu_open
        jmp frame_done                  ; (cart_keys does not come back)
row_of: tya                             ; p, r = the row of line Y. Keeps X, Y
        pha
        txa
        pha
        tya
        asl
        adc #LIST_ROW
        jsr row_a
        pla
        tax
        pla
        tay
        rts
digit_col: .byte $7f, $7f, $fd, $fd, $fb, $fb, $f7, $f7, $ef
digit_row: .byte $01, $08, $01, $08, $01, $08, $01, $08, $01
.endproc
.segment "CODE"
        own_list
.segment "CODE2"

; ---- saving --------------------------------------------------------------------------------------------------------------------------
.proc cart_record                       ; what is worth keeping to RECORD
        lda #'Z'
        sta RECORD
        lda #'S'
        sta RECORD+1
        ldx #MENU_VALUES-1              ; (the language and its place in the menu are there already)
:       lda set_players,x
        sta RECORD + REC_MENU,x
        dex
        bpl :-
        lda set_shot
        sta RECORD + REC_SHOT
        ldx #2                          ; as in the file SAVED, see save.s
:       lda save_magic,x
        sta RECORD + REC_SAVED,x
        lda high,x
        sta RECORD + REC_SAVED + 3,x
        dex
        bpl :-
        ldx #SETTINGS-1
:       lda custom,x
        sta RECORD + REC_SAVED + 6,x
        dex
        bpl :-
        ldx #TABLE_SIZE-1
:       lda table,x
        sta RECORD + REC_SAVED + SAVE_TABLE,x
        dex
        bpl :-
        lda #REC_SAVED
        ldx #REC_SAVED + SAVE_SUM1
        jsr sum
        lda #REC_SAVED
        ldx #REC_SAVED + SAVE_SIZE - 1
        jsr sum
        lda #0
        ldx #REC_SUM
sum:    sta from+1                      ; from byte A to X - 1; the result goes to X. As save_sum does it
        stx to+1
        lda #$a5
        clc
        php
:       dex
        plp
        eor RECORD,x
        rol
        php
from:   cpx #0
        bne :-
        plp
to:     ldx #0
        sta RECORD,x
        rts
.endproc

.proc save_game                         ; one record more in the flash ROM; the picture and the music wait for 1/20 s
        lda unsaved
        bne :+
        rts
:       lda #0
        sta unsaved
        sta RECORD + REC_CHANGED
        jsr cart_record
        lda #ITEM_EAPI                  ; the driver: some cartridges put their own one in place of ours in the ROM
        ldx #<EAPI
        ldy #>EAPI
        jsr cart_fetch
        lda #0
        sta $d015                       ; (while it writes, the VIC sees ROM in place of some sprites)
        rom_on
        jsr EAPI + 20
        bcs done                        ; another kind of memory: the record stays in the RAM only
        jsr first_bank
search: ldx #SAVE_RECORDS               ; the first place where nothing has been written yet
:       ldy #0
        lda (p),y
        cmp #$ff
        beq write
        lda p
        clc
        adc #REC_SIZE
        sta p
        bcc :+
        inc p+1
:       dex
        bne :--
        inc tmp
        jsr bank
        lda tmp
        cmp #SAVE_BANK + 8
        bne search
        beq wipe
write:  jsr record
        bcc done
wipe:   lda #0                          ; full, or not as empty as it looked: all 64 KB. Once in 800 times, it takes a second
        sta $d418
        lda #SAVE_BANK
        ldy #$80
        jsr EAPI_ERASE
        lda #$1f
        sta $d418
        bcs done
        jsr first_bank
        jsr record
done:   lda #$07
        sta CART_MODE
        rom_off
        rts
first_bank:
        lda #SAVE_BANK
        sta tmp
bank:   lda #0                          ; the beginning of bank tmp
        sta p
        lda #$80
        sta p+1
        lda tmp
        jmp EAPI_BANK
record: ldy #0
:       sty tmp+1
        lda RECORD,y
        sta tmp+2
        tya
        clc
        adc p
        tax
        lda p+1
        adc #0
        tay
        lda tmp+2
        jsr EAPI_WRITE
        ldy tmp+1
        bcs :+
        iny
        cpy #REC_SIZE
        bcc :-
        clc
:       rts
.endproc
