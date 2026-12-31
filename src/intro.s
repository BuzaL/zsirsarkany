; ---------------------------------------------------------------------------
; The introduction: four pages about the story, the controls, the weapons and what one meets, to be read while the game is loading. The
; language menu's loader brings this file behind the language and starts it. It builds what stays in memory (src/introdef.inc), shows the
; first page and lets the loader go on with the game; the packed game unpacks itself below, and then waits until the reader is through.
; tools/intro.js draws the pages and packs them: for each one its own characters, the screen, the colours. Every page has its own characters
; behind those that all pages share; the letters of all pages stay, from LETTERS_TO downwards.
; On tape (TAPE) it comes with the opening picture, is started behind the first part of the game (src/tape2.s) and goes back there; the pages change
; by themselves between the parts, until all is loaded. In the cartridge (CART) it runs between the language menu and the game (src/cart.s).
; ---------------------------------------------------------------------------
.include "introdef.inc"
.if .defined(TAPE) || .defined(CART)
ALONE = 1                               ; without the disk's loader
.include "langfile.inc"
.ifdef CART
.include "cart.inc"
.include "unlang.inc"
ITEM_LANGUAGES = CL_ITEMS + 9 + 4       ; where the languages' files are listed, see tools/cart.js
.endif
.else
.include "core.inc"
.include "langcore.inc"
.include "ready.inc"
.include "langfile.inc"
.endif
LONG_BITS  = 3
SHORT_BITS = 3
.include "decrunch.inc"
.include "intro.inc"
COLOURS    = $d800
.ifdef TAPE
map        = $5c00
.else
map        = $c400              ; code of a letter -> its character; free here
.endif
TEXTS      = $0400              ; the language's texts and letters, see src/langload.s and src/game/texts.s
TEXT_BYTES = 1020
LETTER_ROWS = TEXTS + TEXT_BYTES - 1
OWN_FRONT  = $0375
OWN_REST   = $0304
SAVED      = $0334
DOTS       = 24 * 40 + 16
ARROW_LEFT = 24 * 40 + 13
ARROW_RIGHT = 24 * 40 + 25
.import __RESIDENT_LOAD__, __RESIDENT_RUN__, __RESIDENT_SIZE__
.ifndef TAPE
.include "tune-fix.inc"
.endif

.segment "ZP" : zeropage        ; BASIC's, free for everybody here
src:    .res 2
dst:    .res 2
bitbuf: .res 1
from:   .res 2
len:    .res 2
offs:   .res 2
class:  .res 1
row:    .res 1
t:      .res 2                  ; where the texts are written or read
page:   .res 1                  ; from here on: what stays from one call to the next. No loader and no unpacker uses these bytes
held:   .res 1
through: .res 1                 ; 1 = the game may begin
frame:  .res 1
keep_get: .res 1
keep_adv: .res 1
letters_n: .res 1
.ifdef ALONE
place_z: .res 2                 ; for src/langtake.inc
take_zp: .res 12
.endif
p = src
q = dst
char    = offs
n       = class

.ifdef ALONE
.segment "TAKE"
.scope taking
langs_number: .byte 0
place = place_z
.include "langplace.inc"
.include "langtake.inc"
.endscope
.endif
.segment "LOADADDR"
        .import __MAIN_START__
        .word __MAIN_START__
.segment "CODE"
.ifdef TAPE                             ; A = the language, its file lies at LANG_AT. ($01 stays: the motor)
        sta taking::langs_number
        jsr taking::take
.else
        .word @next, 2026
        .byte $9e, "2061", 0            ; SYS 2061
@next:  .word 0
        sei
        lda #$0b                        ; dark meanwhile
        sta $d011
.ifdef CART
        jsr from_rom
        jsr taking::take
.endif
        lda #$35
        sta $01
.endif
.ifndef TAPE
; --- the tune of the language menu, for the time from the unpacking of the game until the reader goes on: the packed game leaves these three pages
; free (src/unpack.s, EARLY). Behind it what the part that stays has no room for ---
        ldx #0
:       .repeat 3, i
        lda TUNE_WAS + i * 256,x
        sta TUNE_AT + i * 256,x
        .endrepeat
        inx
        bne :-
        lda #<TUNE_AT
        sta p
        lda #>TUNE_AT
        sta p + 1
@fix:   ldy tune_places,x               ; (x = 0)
        inx
        cpy #$ff
        beq @page
        lda (p),y
        clc
        adc #>(TUNE_AT - TUNE_WAS)
        sta (p),y
        bne @fix                        ; (always)
@page:  inc p + 1
        lda p + 1
        cmp #>TUNE_AT + 3
        bne @fix
        ldx #music_end - music_start - 1
:       lda music,x
        sta music_start,x
        dex
        bpl :-
.endif
        ldx #0                          ; the part that stays
:       lda __RESIDENT_LOAD__,x
        sta INTRO_CODE,x
        lda __RESIDENT_LOAD__ + $100,x
        sta INTRO_CODE + $100,x
        lda __RESIDENT_LOAD__ + $200,x
        sta INTRO_CODE + $200,x
        lda __RESIDENT_LOAD__ + $2fa,x  ; (not over the vectors)
        sta INTRO_CODE + $2fa,x
        inx
        bne :-
        .repeat (REST_SIZE + 255) / 256, i
:       lda rest + i * 256,x
        sta INTRO_TOP + i * 256,x
        inx
        bne :-
        .endrepeat
        txa                             ; an empty screen, white letters
:       sta INTRO_SCREEN,x
        sta INTRO_SCREEN + $100,x
        sta INTRO_SCREEN + $200,x
        sta INTRO_SCREEN + $2e8,x
        sta INTRO_CHARS,x               ; (character 0)
        inx
        bne :-

        ldx #0                          ; the last two rows: only the dots change
@foot:  lda foot,x
        cmp #$ff
        beq :+
        tay
        inx
        lda foot,x
        sta INTRO_SCREEN + 23 * 40,y
        inx
        lda foot,x
        sta COLOURS + 23 * 40,y
        inx
        bne @foot
:
        lda #1                          ; the button that has chosen the language
        sta held
        lda #0
        sta through
        sta letters_n
        lda #<first                     ; the characters of all pages
        ldx #>first
        jsr set_source
        lda #<(INTRO_CHARS + 8)
        ldx #>(INTRO_CHARS + 8)
        jsr unpack

        ldx #0
        txa
:       sta map,x
        inx
        bne :-
        lda LANG_RAW + TEXTS_AT         ; the texts, they came with the language: which character is which letter?
        clc
        adc #<LANG_RAW
        sta block
        lda LANG_RAW + TEXTS_AT + 1
        adc #>LANG_RAW
        sta block + 1
        lda #LETTERS_TO
        sta next_char
        jsr make_texts

        ldx #0
        jsr draw

        lda $dd00                       ; $c000-$ffff
        and #$fc
        sta $dd00
        lda #(((INTRO_SCREEN & $3c00) >> 6) | ((INTRO_CHARS & $3800) >> 10))
        sta $d018
        lda #8
        sta $d016
        lda #0
        sta $d015
        sta $d020
        sta $d021
.ifdef TAPE
        rts                             ; (the loading routine sees to $d011)
.else
        lda #$1b
        sta $d011
.endif
.ifdef CART
        jsr INTRO_UNPACK                ; interrupts from now on
        lda #$34
        sta $01
        cli
        jsr INTRO_WAIT
        lda #$37                        ; the texts lay over the starting program: once more
        sta $01
        ldx #0
        stx CART_BANK
:       lda BOOT_ROM,x
        sta BOOT_COLD,x
        lda BOOT_ROM + $100,x
        sta BOOT_COLD + $100,x
        inx
        bne :-
        lda RECORD + REC_LANGUAGE
        ldx RECORD + REC_CONTINENT
        ldy RECORD + REC_LINE
        jmp BOOT_PLAY
.endif
.ifndef ALONE
        lda #>(INTRO_SCREEN + 22 * 40)  ; the loader draws its bar on this screen ...
        sta bar_all + 2
        sta bar_one + 2
        sta bar_dots + 2
        lda #$20                        ; ... and calls INTRO_POLL for every block (jsr) ...
        sta hook
        lda #<intro_irq                 ; ... or the KERNAL does it, while it loads
        sta $0314
        lda #>intro_irq
        sta $0315
        lda fast
        beq :+
        jsr remember
:       lda #F_SAVE
        sta load_from
        lda #F_GAME
        sta load_to
        ldx #$36
        lda fast
        beq :+
        stx $01
        jmp stage2
:       inx
        stx $01
        lda #$81                        ; the KERNAL's interrupts turn the pages
        sta $dc0d
        cli
        jmp stage2
.endif

.ifndef TAPE
tune_places: tune_fix
music:
.org TUNE_AT + TUNE_SIZE
music_start:                            ; from the beginning, with the instrument of the continent
        lda TUNE_INSTRUMENT
        pha
        jsr TUNE_INIT
        pla
        sta TUNE_INSTRUMENT
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        rts
music_frame:
        inc frame
        jsr TUNE_PLAY
        jmp poll
music_stop:                             ; ... and dark, and the I/O chips away
        jsr TUNE_HUSH                   ; (A = 0)
        sta $d418
        lda #$0b
        sta $d011
        dec $01                         ; $35 -> $34
        rts
music_end:
.reloc
        .assert music_end <= INTRO_TOP, error, "the tune is too long"
        .assert music_end - music_start <= 128, error, "the loop"
.endif
; --- the texts of all pages: from the language's block, from the game's texts or from here -----------------------------------------------
make_texts:
        lda block                       ; its own letters lie in front
        clc
        adc #1
        sta own_at
        lda block + 1
        adc #0
        sta own_at + 1
        lda block
        sta p
        lda block + 1
        sta p + 1
        ldy #0
        lda (p),y
        sta len
        sty len + 1
        ldx #3
:       asl len
        rol len + 1
        dex
        bne :-
        lda own_at
        clc
        adc len
        sta read + 1
        lda own_at + 1
        adc len + 1
        sta read + 2
        lda #<records
        sta t
        lda #>records
        sta t + 1
        ldy #2                          ; the names of the weapons first (their page has no room for more letters), page 4, the story
@page:  sty now
        lda t
        sta text_lo,y
        lda t + 1
        sta text_hi,y
@line:  jsr read
        cmp #254
        bne :+
        jmp @end
:        cmp #255
        beq @literal
        jsr find_text                   ; a name out of the game's texts
        jsr read
        sta place
        jsr read
        sta place + 1
        jsr length_of                   ; to len
        jsr read                        ; 1, 2: an arrow behind it; + 128: in front, and all of it begins at this place
        sta arrow
        tax                             ; ("read" leaves the flags of its pointer)
        bmi :+
        lda #18                         ; in the middle, as in tools/intro.js
        sec
        sbc len
        lsr
        clc
        adc place
        sta place
        bcc :+
        inc place + 1
:       ldy len
        lda arrow
        beq :+
        iny
        iny
:       jsr start_line
        lda arrow
        bpl :+
        jsr put_arrow
        lda #0
        jsr put
:       ldy #0
@name:  lda (p),y
        and #$7f
        sty tmp
        jsr translate_name
        jsr put
        ldy tmp
        iny
        cpy len
        bne @name
        lda arrow
        beq @line
        bmi @line
        lda #0
        jsr put
        jsr put_arrow
        jmp @line
@literal:
        jsr read
        sta place
        jsr read
        sta place + 1
        jsr read
        sta len
        tay
        jsr start_line
:       jsr read
        jsr translate
        jsr put
        dec len
        bne :-
        jmp @line
@end:   lda t                           ; (the second page has no text: its list is the end of the last one)
        sta text_lo + 1
        lda t + 1
        sta text_hi + 1
        lda #$ff
        jsr put
        ldy now
        beq @done
        iny
        cpy #4
        bcc :+
        ldy #0
:       jmp @page
@done:  lda t                           ; pictures of letters that the other pages have no room for: behind the texts, for the pages 1 and 4
        sta letters_at
        lda t + 1
        sta letters_at + 1
        ldx next_char
        inx
        stx letters_from
        lda #PICTURES_TO + 1
        sec
        sbc letters_from
        bcc @none
        beq @none
        sta letters_n
        jsr letters_place
@copy:  ldy #0
:       lda (q),y
        jsr put
        iny
        cpy #8
        bne :-
        jsr next_letter
        dex
        bne @copy
@none:  rts
put_arrow:
        lda arrow
        lsr                             ; 1: up
        lda #ARROW_UP
        bcs put
        lda #ARROW_DOWN
        bne put                         ; always

start_line:                             ; place, colour, length Y
        sty line_len
        lda place + 1
        jsr put
        lda place
        jsr put
        jsr read
        jsr put
        lda line_len
put:    sty keep_put                    ; keeps X and Y
        ldy #0
        sta (t),y
        ldy keep_put
        jmp advance
read:   lda $ffff                       ; the same
        inc read + 1
        bne :+
        inc read + 2
:       rts

find_text:                              ; p = text A
        tax
        lda #<TEXTS
        sta p
        lda #>TEXTS
        sta p + 1
        ldy #0
:       dex
        bmi @here
@skip:  lda (p),y
        php
        inc p
        bne @same
        inc p + 1
@same:  plp
        bpl @skip
        bmi :-
@here:  rts
length_of:
        ldy #0
:       lda (p),y
        iny
        asl
        bcc :-
        sty len
        rts

; --- code of a letter -> its character. The first time its picture is copied there ----------------------------------------------------------
translate_name:                         ; some languages have other letters in place of a few Latin ones
        pha
        lda LETTER_ROWS
        lsr
        lsr
        lsr
        lsr
        tax
        pla
:       dex
        bmi translate
        cmp spare,x
        bne :-
        txa
        ora #$c0
translate:                              ; keeps Y
        tax
        beq @blank
        lda map,x
        bne @known
        sty keep_y
        stx n
        lda p
        pha
        lda p + 1
        pha
        lda next_char
        sta map,x
        dec next_char
        sta q
        lda #0
        sta q + 1
        ldx #3
:       asl q
        rol q + 1
        dex
        bne :-
        lda q + 1
        ora #>INTRO_CHARS
        sta q + 1
        jsr picture_of                  ; p = its picture, A = 0: without its top row
        tax
        ldy #7
        lda #0
        cpx #0
        beq @under
@row:   lda (p),y
        sta (q),y
        dey
        bne @row
        lda (p),y
        jmp @top
@under: lda (p),y
        sta (q),y
        dey
        bne @under
        tya
@top:   sta (q),y
        pla
        sta p + 1
        pla
        sta p
        ldy keep_y
        ldx n
        lda map,x
@known:
@blank: rts

picture_of:                             ; of code n
        lda n
        cmp #$c0
        bcs @instead
        cmp #128
        bcs @new
        cmp #OWN_CODE
        bcs @own
        cmp #FIRST_LETTER
        bcs @latin
        lda #62                         ; behind the texts, the last one first
        sec
        sbc n
        jmp @behind
@instead: and #$3f
        clc
        adc #62
@behind: tax
        lda #<(LETTER_ROWS - 8)
        sta p
        lda #>(LETTER_ROWS - 8)
        sta p + 1
:       dex
        bmi @rows
        lda LETTER_ROWS
        and #15
        eor #$ff
        sec
        adc p
        sta p
        bcs :-
        dec p + 1
        jmp :-
@rows:  lda LETTER_ROWS                 ; 7: the top row is empty
        and #15
        lsr
        bcs :+
        lda #1
        rts
:       lda #0
        rts
@latin: sbc #FIRST_LETTER               ; (C = 1)
        ldx #<latin
        ldy #>latin
        bne @times
@new:   and #$3f
        ldx own_at
        ldy own_at + 1
        jmp @times
@own:   sbc #OWN_CODE
        ldx #<OWN_FRONT
        ldy #>OWN_FRONT
        cmp #17
        bcc @times
        sbc #17
        ldx #<OWN_REST
        ldy #>OWN_REST
@times: stx p
        sty p + 1
        ldx #0
        stx len + 1                     ; (len: only the line's length lies in its low byte)
        asl
        rol len + 1
        asl
        rol len + 1
        asl
        rol len + 1
        clc
        adc p
        sta p
        lda len + 1
        adc p + 1
        sta p + 1
        lda #1
        rts
OWN_CODE = 109
spare:  .byte SPARE_CODES

.ifndef ALONE
.include "remember.s"
.endif
.ifdef CART
; --- the language's file out of the ROM: a line of the directory says where the list lies, a line of the list where the file lies ---
from_rom:
        lda RECORD + REC_LANGUAGE
        sta taking::langs_number
        lda #$37
        sta $01
        lda #0
        sta CART_BANK
        lda #<($8000 + ITEM_LANGUAGES * 4)
        sta src
        lda #>($8000 + ITEM_LANGUAGES * 4)
        sta src + 1
        jsr line_
        lda taking::langs_number
        asl
        asl
        sta src                         ; (the list begins with a page)
        bcc :+
        inc src + 1
:       jsr line_
        lda #<(LANG_AT - 2)             ; (it begins with its address)
        sta dst
        lda #>(LANG_AT - 2)
        sta dst + 1
        ldy #0
@page:  lda (src),y
        sta (dst),y
        inc dst
        bne :+
        inc dst + 1
:       inc src
        bne @page
        inc src + 1
        lda src + 1
        cmp #>CART_END
        bne :+
        lda #$80
        sta src + 1
        inc bank
        lda bank
        sta CART_BANK
:       lda dst + 1
        cmp #>(LANG_AT + LANG_BLOCKS * 254) + 1
        bne @page
        rts
line_:  ldy #3                          ; address, bank, (length)
:       lda (src),y
        sta line_is,y
        dey
        bpl :-
        lda line_is
        sta src
        lda line_is + 1
        sta src + 1
        lda line_is + 2
        sta bank
        sta CART_BANK
        rts
line_is: .res 4
bank:   .res 1
.endif
block:  .res 2
own_at: .res 2
place:  .res 2
now:    .res 1
arrow:  .res 1
keep_put: .res 1
line_len: .res 1
next_char: .res 1
keep_y: .res 1
tmp:    .res 1
latin:  intro_letters
foot:   intro_foot
first:  .incbin "intro-first.bin"
rest:   .incbin "intro-rest.bin"
        .assert * - rest = REST_SIZE, error
.ifndef TAPE
        .assert * <= LANG_RAW, lderror, "the introduction lies over the language"
.endif

; ---------------------------------------------------------------------------
; What stays
; ---------------------------------------------------------------------------
.segment "RESIDENT"
        jmp poll
        jmp unpacking
        jmp wait
        .byte "ZI"
.ifdef TAPE
        jmp draw
.endif

; --- space, right: the next page. Left, RUN/STOP: the one before. Fire: the next page, on the last one the game. Return: the game ---
poll:   lda #$ff                        ; no keyboard column
        sta $dc00
        lda $dc00
        eor #$ff
        sta stick + 1
        lda $dc01                       ; what is low now is a joystick in port 1, not a key
        eor #$ff
        sta quiet + 1
stick:  ora #0
        ldy #1                          ; 1 forward, 2 back, 3 the game
        tax
        and #$10
        bne fire
        txa
        and #8
        bne pressed
        txa
        and #4
        bne back
        lda #$fe
        jsr keys
        lsr
        lsr
        bcs go                          ; return
        lsr
        bcc :+                          ; cursor right, with shift: left
        lda #$fd
        jsr keys
        bmi back
        lda #$bf
        jsr keys
        and #$10
        beq pressed
        bne back                        ; always
:       lda #$7f
        jsr keys
        bmi back                        ; RUN/STOP
        and #$10                        ; space
        bne pressed
        sta held
out:    rts
fire:   ldx page
        cpx #3
        bne pressed
go:     iny
back:   iny
pressed: lda held                       ; once
        bne out
        sty held
        lda through
        bne out
        ldx page
        dey
        beq :+
        dey
        bne finished
        dex
        bpl draw
        rts
:       inx
        cpx #4
        bne draw
        rts
finished: inc through
        lda #7
enter:  ldx #4                          ; the colour of the return key
:       sta COLOURS + 23 * 40 + 28,x
        sta COLOURS + 24 * 40 + 28,x
        dex
        bpl :-
        rts
keys:   sta $dc00                       ; which are down?
        lda $dc01
quiet:  ora #0
        eor #$ff
        rts

; --- page X ---
draw:   stx page
        ldx #0                          ; nothing to see while it changes
        txa
:       .repeat 3, i
        sta COLOURS + i * 256,x
        .endrepeat
        sta COLOURS + INTRO_ROWS * 40 - 256,x
        inx
        bne :-
        ldx #11                         ; two rows of the weapons' page lie further down
:       sta INTRO_SCREEN + 23 * 40,x
        sta INTRO_SCREEN + 24 * 40,x
        dex
        bpl :-
        ldy page
        lda page_lo,y
        ldx page_hi,y
        jsr set_source
        lda #<(INTRO_CHARS + (COMMON + 1) * 8)
        ldx #>(INTRO_CHARS + (COMMON + 1) * 8)
        jsr unpack
        lda #<INTRO_SCREEN
        ldx #>INTRO_SCREEN
        jsr unpack
        lda #<COLOURS
        ldx #>COLOURS
        jsr unpack
        lda #>INTRO_SCREEN              ; 255: the next one of the page's own characters
        sta q + 1
        ldy #0
        sty q
        ldx #COMMON + 1
:       lda (q),y
        cmp #$ff
        bne :+
        txa
        sta (q),y
        inx
:       iny
        bne :--
        inc q + 1
        lda q + 1
        cmp #>INTRO_SCREEN + 4
        bne :--
        ldx letters_n                   ; letters that do not stay
        beq texts
        lda page
        beq :+
        cmp #3
        bne texts
:       lda letters_at
        sta t
        lda letters_at + 1
        sta t + 1
        jsr letters_place
copy_l: ldy #0
:       jsr get
        sta (q),y
        iny
        cpy #8
        bne :-
        jsr next_letter
        dex
        bne copy_l
texts:  ldx page
        lda text_lo,x
        sta t
        lda text_hi,x
        sta t + 1
line:   jsr get                         ; place, colour, length, characters
        cmp #$ff
        beq dots_
        tax
        ora #>INTRO_SCREEN
        sta letter + 2
        txa
        ora #>COLOURS
        sta paint + 2
        jsr get
        sta letter + 1
        sta paint + 1
        jsr get
        sta ink + 1
        jsr get
        sta len
        ldx #0
:       jsr get
letter: sta $ffff,x
        ldy #13
        cmp #ARROW_UP
        beq :+
        ldy #10
        cmp #ARROW_DOWN
        beq :+
ink:    ldy #0
:       tya
paint:  sta $ffff,x
        inx
        cpx len
        bne :--
        beq line                        ; always
dots_:  ldx #6
        ldy #3
:       lda #12
        sta COLOURS + DOTS,x
        lda #DOT_OFF
        cpy page
        bne :+
        lda #1
        sta COLOURS + DOTS,x
        lda #DOT_ON
:       sta INTRO_SCREEN + DOTS,x
        dex
        dex
        dey
        bpl :--
        ldx page                        ; an arrow that leads nowhere is dark
        lda arrow_inks,x
        sta COLOURS + ARROW_LEFT
        lda arrow_inks + 1,x
        sta COLOURS + ARROW_RIGHT
        rts
arrow_inks: .byte 11, 1, 1, 1, 11

letters_place:                          ; q = the picture of the first of these letters, X = how many
        lda #0
        sta q + 1
        lda letters_from
        ldx #3
:       asl
        rol q + 1
        dex
        bne :-
        sta q
        lda q + 1
        ora #>INTRO_CHARS
        sta q + 1
        ldx letters_n
        rts
next_letter:
        lda q
        clc
        adc #8
        sta q
        bcc :+
        inc q + 1
:       rts

; --- the texts lie in what is left free: behind the pages, behind this program and in two places that BASIC would use ---
get:    sty keep_get                    ; the next byte. Keeps X and Y
        ldy #0
        lda (t),y
        ldy keep_get
advance: pha                            ; t + 1. Keeps A, X, Y
        stx keep_adv
        inc t
        bne :+
        inc t + 1
:       ldx #2
:       lda t
        cmp ends_lo,x
        bne :+
        lda t + 1
        cmp ends_hi,x
        bne :+
        lda begins_lo,x
        sta t
        lda begins_hi,x
        sta t + 1
:       dex
        bpl :--
        ldx keep_adv
        pla
        rts
ROOM_1 = INTRO_CHARS - records
ROOM_3 = $0259 - $0200
ROOM_4 = $0300 - $02a7
ends_lo: .lobytes INTRO_CHARS, $fffa, $0259
ends_hi: .hibytes INTRO_CHARS, $fffa, $0259
begins_lo: .lobytes free, $0200, $02a7
begins_hi: .hibytes free, $0200, $02a7
.ifdef TAPE
TEXTS_HERE = TEXTS_TAPE
.else
TEXTS_HERE = TEXTS_ALL
.endif
        .assert ROOM_1 + $fffa - free + ROOM_3 + ROOM_4 >= TEXTS_HERE, lderror, "the texts of the introduction are too long"
        .assert free < $fffa, lderror, "the introduction's program is too long"

set_source:
        sta src
        stx src + 1
        rts
unpack: sta dst
        stx dst + 1
        lda #$80
        sta bitbuf
        ldy #0
        decrunch_main
finish: rts
        decrunch_subs
copy_literals = copy
getbyte: lda (src),y
        inc src
        bne :+
        inc src + 1
:       rts
offset_width: intro_classes
offset_lo = offset_width + 16
offset_hi = offset_width + 32

; --- while the game unpacks itself: interrupts, 50 a second ---
unpacking:
.ifdef TAPE
        lda #0                          ; the bar below the picture
        sta $d015
.endif
.ifdef TAPE
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
.else
        jsr music_start
.endif
        lda #$7f
        sta $dc0d
        lda $dc0d
        lda #250
        sta $d012
        lda #$1b
        sta $d011
        lda #1
        sta $d01a
        sta $d019
        rts
irq:    pha
        txa
        pha
        tya
        pha
        lda $01
        pha
        lda #$35
        sta $01
        sta $d019
.ifdef TAPE
        inc frame
        jsr poll
.else
        jsr music_frame
.endif
        pla
        sta $01
        pla
        tay
        pla
        tax
        pla
        rti

; --- the game is there ---
wait:   lda #$35
        sta $01
        ldx #5                          ; the dragon is ready ... ($35, too, is green: a colour is only the lower half)
:       sta COLOURS + 23 * 40 + 34,x
        sta COLOURS + 24 * 40 + 34,x
        dex
        bpl :-
        lda #1                          ; its eye and its lower jaw are white, as with the others ("low" in tools/intro.js)
        sta COLOURS + 23 * 40 + 37
        sta COLOURS + 24 * 40 + 38
        sta COLOURS + 24 * 40 + 39
@ready: lda through                     ; ... and the key shines until the reader says go
        bne @go
        lda frame
        lsr
        lsr
        and #7
        tax
        lda shine,x
        jsr enter
        bmi @ready                      ; always
@go:    sei                             ; A = 1
        sta $d019
        sta INTRO_MARK                  ; once only
        lsr
        sta $d01a
.ifdef TAPE
        lda #$0b
        sta $d011
        dec $01                         ; $35 -> $34
        rts
.else
        jmp music_stop
.endif
shine:  .byte 12, 15, 1, 1, 13, 1, 1, 15

page_lo: .lobytes PAGES_AT
page_hi: .hibytes PAGES_AT
text_lo: .res 4
text_hi: .res 4
letters_at: .res 2
letters_from: .res 1                    ; the first one of them, as a character
free:
records = INTRO_TOP + REST_SIZE
