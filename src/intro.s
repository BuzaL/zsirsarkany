; ---------------------------------------------------------------------------
; The introduction: four pages about the story, the controls, the weapons and what one meets, to be read while the game is loading. The
; language menu's loader brings this file behind the language and starts it. It builds what stays in memory (src/introdef.inc), shows the
; first page and lets the loader go on with the game; the packed game unpacks itself below, and then waits until the reader is through.
; tools/intro.js draws the pages and packs them: for each one its own characters, the screen, the colours. Every page has its own characters
; behind those that all pages share; the letters of all pages stay, from LETTERS_TO downwards.
; ---------------------------------------------------------------------------
.include "introdef.inc"
.include "core.inc"
.include "langcore.inc"
.include "ready.inc"
.include "intro.inc"
LONG_BITS  = 3
SHORT_BITS = 3
.include "decrunch.inc"
COLOURS    = $d800
map        = $c400              ; code of a letter -> its character; free here, like the next page
first_texts = $c500             ; the texts of the first page
TEXTS      = $0400              ; the language's texts and letters, see src/langload.s and src/game/texts.s
TEXT_BYTES = 1020
LETTER_ROWS = TEXTS + TEXT_BYTES - 1
OWN_FRONT  = $0375
OWN_REST   = $0304
SAVED      = $0334
DOTS       = 24 * 40 + 16
.import __RESIDENT_LOAD__, __RESIDENT_RUN__, __RESIDENT_SIZE__

.segment "ZP" : zeropage        ; BASIC's, free for everybody here
src:    .res 2
dst:    .res 2
bitbuf: .res 1
from:   .res 2
len:    .res 2
offs:   .res 2
class:  .res 1
row:    .res 1
p = src
q = dst
char    = offs
n       = class

.segment "LOADADDR"
        .word $0801
.segment "CODE"
        .word @next, 2026
        .byte $9e, "2061", 0            ; SYS 2061
@next:  .word 0
        sei
        lda #$0b                        ; dark meanwhile
        sta $d011
        lda #$35
        sta $01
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
        ldx language                    ; the texts: which character is which letter?
        lda block_lo,x
        sta block
        lda block_hi,x
        sta block + 1
        lda #LETTERS_TO
        sta next_char
        jsr make_texts

        lda #<(first + STREAM_OWN)      ; the first page is still here
        sta page_source
        lda #>(first + STREAM_OWN)
        sta page_source + 1
        jsr draw
        lda #<records                   ; from now on the others, in the order in which they are packed
        sta text_source
        lda #>records
        sta text_source + 1
        lda #<INTRO_TOP
        sta page_source
        lda #>INTRO_TOP
        sta page_source + 1

        ldx #63 - 3                     ; the scores and settings of a new disk? (Without the check bytes: the language is in them)
:       cpx #18 - 3
        beq :+
        lda SAVED + 3,x
        cmp new_disk,x
        bne @saved
:       dex
        bpl :--
        bmi :+
@saved: lda SAVED + 1
        cmp #'S'
        bne :+                          ; (there is no such file)
        lda #0
        sta fresh
:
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
        lda #$1b
        sta $d011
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
        ldx #3
        stx pages_left
@line:  jsr read
        cmp #254
        beq @page
        cmp #255
        beq @literal
        jsr find_text                   ; a name out of the game's texts
        jsr read
        sta place
        jsr read
        sta place + 1
        jsr length_of                   ; to len; the column: 6, or as many less as it needs to end in front of the next one
        jsr read
        sta tmp
        lda #20
        sec
        sbc len
        cmp tmp
        bcc :+
        lda tmp
:       clc
        adc place
        sta place
        bcc :+
        inc place + 1
:       jsr start_line
        ldy #0
@name:  lda (p),y
        and #$7f
        sty tmp
        jsr translate_name
        jsr put
        ldy tmp
        iny
        cpy len
        bne @name
        jmp @line
@literal:
        jsr read
        sta place
        jsr read
        sta place + 1
        jsr read
        sta len
        jsr start_line
:       jsr read
        jsr translate
        jsr put
        dec len
        bne :-
        jmp @line
@page:  lda #$ff
        jsr put
        ldx pages_left                  ; where the texts of the next one go
        lda text_places_lo,x
        beq :+
        sta put + 1
        lda text_places_hi,x
        sta put + 2
:       dec pages_left
        bmi :+
        jmp @line
:       rts
text_places_lo: .byte 0, <last_records, 0, <records     ; the first page's do not stay, the last one's lie behind the program
text_places_hi: .byte 0, >last_records, 0, >records
        .assert <last_records <> 0 && <records <> 0, lderror, "a zero means: behind the last one"
        .assert records + TEXTS_BEFORE <= INTRO_CHARS, lderror, "the names of the weapons are too long for the introduction"
        .assert last_records + TEXTS_LAST <= $fffa, lderror, "the texts of its last page are too long"

start_line:                             ; place, colour, length
        lda place + 1
        jsr put
        lda place
        jsr put
        jsr read
        jsr put
        lda len
put:    sta first_texts                   ; keeps X and Y
        inc put + 1
        bne :+
        inc put + 2
:       rts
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

.include "remember.s"
block:  .res 2
own_at: .res 2
place:  .res 2
pages_left: .res 1
next_char: .res 1
keep_y: .res 1
tmp:    .res 1
latin:  intro_letters
foot:   intro_foot
new_disk: .incbin "mentes.prg", 5
intro_languages
intro_texts
first:  .incbin "intro-first.bin"
rest:   .incbin "intro-rest.bin"
        .assert * - rest = REST_SIZE, error

; ---------------------------------------------------------------------------
; What stays
; ---------------------------------------------------------------------------
.segment "RESIDENT"
        jmp poll
        jmp unpacking
        jmp wait
        .byte "ZI"

; --- fire, space or return: the next page; RUN/STOP or the last page: the reader is through ---
poll:   ldy #0
        lda #$ff                        ; what is low without any key is a joystick in port 1
        sta $dc00
        lda $dc01
        eor #$ff
        sta quiet + 1
        and #$10
        bne pressed
        lda #$fe                        ; return
        jsr keys
        and #2
        beq pressed
        lda #$7f                        ; space, RUN/STOP; and the joystick in port 2
        jsr keys
        bmi :+
        ldy #$80
:       and #$10
        beq pressed
        lda $dc00
        and #$10
        bne :+
pressed: iny
:       tya
        beq nothing_
        ldx held
        bne out
        sta held
        asl
        bcs finished
        lda through
        bne out
        ldx page
        cpx #3
        beq finished
        jmp draw
nothing_:  sta held
out:    rts
finished: lda #1
        sta through
        ldx #2                          ; no more button
        lda #0
:       sta INTRO_SCREEN + 23 * 40 + 35,x
        sta INTRO_SCREEN + 24 * 40 + 35,x
        dex
        bpl :-
        sta INTRO_SCREEN + 23 * 40 + 38
        rts

keys:   sta $dc00
        lda $dc01
quiet:  ora #0
        rts

; --- the next page ---
draw:   inc page
        lda page
        cmp #3
        bne :+
        lda #<last_records
        sta text_source
        lda #>last_records
        sta text_source + 1
:
        ldx #0                          ; nothing to see while it changes
        txa
:       .repeat 3, i
        sta COLOURS + i * 256,x
        .endrepeat
        sta COLOURS + INTRO_ROWS * 40 - 256,x
        inx
        bne :-
        lda page_source
        ldx page_source + 1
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
        lda src
        sta page_source
        lda src + 1
        sta page_source + 1
        ldy #0                          ; its texts
line:   lda text_source
        sta src
        lda text_source + 1
        sta src + 1
        lda (src),y                     ; place
        iny
        cmp #$ff
        beq dots_
        tax
        ora #>INTRO_SCREEN
        sta letter + 2
        txa
        ora #>COLOURS
        sta paint + 2
        lda (src),y
        sta letter + 1
        sta paint + 1
        iny
        lda (src),y
        sta ink + 1
        iny
        lda (src),y
        sta len
        iny
        ldx #0
:       lda (src),y
letter: sta $ffff,x
ink:    lda #0
paint:  sta $ffff,x
        iny
        inx
        cpx len
        bne :-
        jsr forward
        jmp line
dots_:  jsr forward
        ldx #6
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
        rts
forward: tya
        clc
        adc text_source
        sta text_source
        bcc :+
        inc text_source + 1
:       ldy #0
        rts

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
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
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
        inc frame
        jsr poll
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
        ldx page                        ; who has turned a page may finish; otherwise only as long as nothing has ever been saved
        bne @ready
        lda fresh
        beq @go
@ready: lda frame                       ; the button shines
        lsr
        lsr
        and #7
        tax
        lda shine,x
        ldx #2
:       sta COLOURS + 23 * 40 + 35,x
        sta COLOURS + 24 * 40 + 35,x
        dex
        bpl :-
        lda through
        beq @ready
@go:    sei
        ldx #0
        stx $d01a
        inx
        stx $d019
        stx INTRO_MARK                  ; once only
        lda #$0b
        sta $d011
        lda #$34
        sta $01
        rts
shine:  .byte 2, 2, 10, 10, 7, 10, 10, 2

page:   .byte $ff
held:   .byte 1                         ; the button that has chosen the language
through: .byte 0
frame:  .byte 0
fresh:  .byte 1                         ; nothing has ever been saved
page_source: .res 2
text_source: .word first_texts
last_records:
records = INTRO_TOP + REST_SIZE
