; ---------------------------------------------------------------------------
; The other side of the disk, please. The language menu loads this (src/langload.s) when the chosen language is not on the side in the drive:
; a disk turns round on the screen and rests with the side in front that is wanted; below it: from which side to which. As soon as the language's file
; is there it is unpacked, the disk turns back, and the game is loaded. No key is needed. RUN/STOP: back to the menu. The introduction then writes the
; language to LANGUAGE-LAST on the first side, so that the next start needs no turning.
; ---------------------------------------------------------------------------
.include "introdef.inc"
.include "core.inc"
.include "langcore.inc"
.include "side.inc"
.include "filetype.inc"
.include "ready.inc"
.include "langfile.inc"
langs_idle = idle_
SCREEN  = $c000
CHARS   = $f000
COLOURS = $d800
PLACE   = 4 * 40 + (40 - DISK_W) / 2    ; upper left corner of the disk
WAY     = 16 * 40 + 11                  ; and of what stands below it: 17 columns, 5 rows
SERIAL  = $dd00
LOOK    = 50                            ; frames from one look at the disk to the next

.segment "ZP" : zeropage                ; free: the menu's own ones are still in use
from:   .res 2
to:     .res 2
.segment "LOADADDR"
        .word $e000
.segment "CODE"
        jmp fast_way                    ; SIDE_FAST: our program is in the drive
        jmp slow_way                    ; SIDE_SLOW: the KERNAL has to load

; ================================================================ with our program in the drive
fast_way:
        jsr screen
        lda #$4c
        sta langs_fail
        lda #<lost
        sta langs_fail + 1
        lda #>lost
        sta langs_fail + 2
        lda #$20                        ; the disk also turns while we wait for the drive
        sta langs_idle
        lda #<turn
        sta langs_idle + 1
        lda #>turn
        sta langs_idle + 2
        lda #0
        sta backwards
@again: ldx #name_lang - langs_names
        jsr until_there
        jsr hold                        ; the "2" stays while it is read
        jsr read_file
        jsr take
        bcs @again
        lda #1
        sta backwards
        ldx #name_side - langs_names    ; (that is on the first side only)
        jsr until_there
        jsr hold
        jmp langs_ready                 ; (the introduction writes it to LANG)

until_there:                            ; file X
        stx wanted
        jsr show_way
        tsx
        stx stack
look_again:
        lda #0
        sta langs_errors
        ldx wanted
        jsr find_file
        bcs missing
        rts
lost:   ldx stack                       ; nothing comes from the drive: somebody is turning the disk
        txs
missing: jsr look
        jmp look_again
look:   lda #LOOK
        sta pause
:       jsr turn
        lda pause
        bne :-
        rts

; --- the disk on the screen. Called all the time; changes nothing but the flags ---
turn:   pha
        lda $d012                       ; once a frame
        cmp #250
        bne @out
        txa
        pha
        tya
        pha
:       lda $d012
        cmp #250
        beq :-
        lda pause
        beq :+
        dec pause
:       dec delay
        bne @key
        ldx step
        inx
        cpx #STEPS
        bcc :+
        ldx #0
:       stx step
        lda delays,x
        sta delay
        lda pictures,x
        jsr show
@key:   lda #$ff                        ; RUN/STOP: the menu. It is on the first side
        sta $dc00
        lda $dc01
        eor #$ff
        sta @quiet + 1
        lda #$7f
        sta $dc00
        lda $dc01
@quiet: ora #0
        bmi @go_on
        lda stopped                     ; (once)
        bne @go_on
        inc stopped
        ldx #$ff
        txs
        jmp back
@go_on: pla
        tay
        pla
        tax
@out:   pla
        rts
pictures: .byte 0, 1, 2, 3, 4, 5, 6
delays:   .byte 20, 4, 3, 2, 3, 4, 100
STEPS   = 7
stopped: .byte 0

back:   lda #1                          ; the first side, then the menu as at the beginning
        sta backwards
        lda fast
        beq back_slowly
        ldx #name_side - langs_names
        jsr until_there
        lda #F_MENU
        sta load_from
        lda #F_SAVE
        sta load_to
        lda #0
        sta langs_todo
        jmp langs_ready
back_slowly:
        lda #F_MENU
        sta load_from
        lda #F_SAVE
        sta load_to
        lda #0
        sta langs_todo
        jmp langs_to_slow

hold:   lda #6                          ; the side that is there
show:   ldx backwards                   ; picture A
        beq :+
        eor #$ff
        clc
        adc #7
:       tax
        lda maps_lo,x
        sta from
        lda maps_hi,x
        sta from + 1
        lda #<(SCREEN + PLACE)
        sta to
        lda #>(SCREEN + PLACE)
        sta to + 1
        ldx #DISK_H
@row:   ldy #DISK_W - 1
:       lda (from),y
        sta (to),y
        dey
        bpl :-
        jsr colours
        ldy #DISK_W - 1
:       lda (from),y
        cmp #LABEL_FROM
        lda #SLEEVE
        bcc :+
        lda #LABEL
:       sta (to),y
        dey
        bpl :--
        jsr screen_again
        lda from
        clc
        adc #DISK_W
        sta from
        bcc :+
        inc from + 1
:       jsr next_row
        dex
        bne @row
        rts
colours: lda to + 1                     ; they lie $1800 behind the screen
        clc
        adc #>(COLOURS - SCREEN)
        bne :+                          ; always
screen_again:
        lda to + 1
        sec
        sbc #>(COLOURS - SCREEN)
:       sta to + 1
        rts
next_row:
        lda to
        clc
        adc #40
        sta to
        bcc :+
        inc to + 1
:       rts

; --- the side that has been there, an arrow, the one that is wanted: whole characters, three bytes for each row ---
show_way:
        lda #<(SCREEN + WAY)
        sta to
        lda #>(SCREEN + WAY)
        sta to + 1
        ldx #0
        lda backwards
        beq @row
        ldx #15
@row:   ldy #0
@byte:  lda ways,x
        inx
        sta bits
@bit:   lda #0
        asl bits
        bcc :+
        lda #SOLID
:       sta (to),y
        jsr colours
        lda #11
        cpy #5
        bcc :+
        lda #12
        cpy #14
        bcc :+
        lda #7
:       sta (to),y
        jsr screen_again
        iny
        tya
        and #7
        bne @bit
        cpy #24
        bne @byte
        jsr next_row
        cpx #15
        beq :+
        cpx #30
        bne @row
:       rts
ways:   which_way
bits:   .byte 0

screen: lda #8                          ; one colour for each character
        sta $d016
        ldx #0                          ; only the title stays
        txa
:       sta SCREEN + 80,x
        sta SCREEN + $100,x
        sta SCREEN + $200,x
        sta SCREEN + $2e8,x
        inx
        bne :-
:       .repeat (PACKED_SIZE + 255) / 256, i    ; what unpacks the languages unpacks this, too (src/langtake.inc)
        lda packed + i * 256,x
        sta LANG_AT + LANG_HEAD + i * 256,x
        .endrepeat
        inx
        bne :-
        stx take_more
        lda #<chars
        sta take_dest + 1
        lda #>chars
        sta take_dest + 5
        jsr take_unpack
        ldx #0
:       .repeat (DISK_CHARS * 8 + 255) / 256, i
        lda chars + i * 256,x
        sta CHARS + 8 + i * 256,x
        .endrepeat
        inx
        bne :-
        txa
        jmp show

; ================================================================ with the KERNAL. It gets the time between two tries only
slow_way:
        jsr screen
        lda #0
        sta backwards
@all:   jsr look
        ldx #name_lang - langs_names
        jsr kernal_load                 ; (this lies below the KERNAL's ROM)
        bcs @all
        jsr hold
        jsr take
        bcs @all
        lda #1
        sta backwards
@first: jsr look                        ; the introduction is what comes next anyway
        jsr load_introduction
        bcs @first
        jsr hold
        lda #0
        sta langs_todo
        jmp $080d
name_intro: .byte "INTRO", FILE_SUFFIX, 0
load_introduction:                      ; langs_load knows only its own names
        ldy #0
:       lda name_intro,y
        sta name_lang,y                 ; (there is room)
        beq :+
        iny
        bne :-
:       ldx #name_lang - langs_names
        jmp kernal_load

backwards: .byte 0
wanted: .byte 0
stack:  .byte 0
pause:  .byte 0
step:   .byte 0
delay:  .byte 25
maps_lo: .repeat 7, i
        .lobytes maps + i * DISK_W * DISK_H
        .endrepeat
maps_hi: .repeat 7, i
        .hibytes maps + i * DISK_W * DISK_H
        .endrepeat
packed: disk_packed
chars:                                  ; from here on: what comes out of it
maps    = chars + DISK_CHARS * 8
        .assert maps + 7 * DISK_W * DISK_H = chars + DISK_SIZE, error, "tools/side.js"
        .assert chars + DISK_SIZE <= $f000, error, "SIDE is too long"
