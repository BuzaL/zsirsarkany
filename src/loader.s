; ---------------------------------------------------------------------------
; The first program on the disk: choose a language with joystick 2, the cursor keys or
; the numbers 1-6, then the game in that language is loaded over this program.
; ---------------------------------------------------------------------------
.include "loader.inc"
SCREEN  = $c000                 ; above everything the game's file covers, so the text
FONT    = $c800                 ; stays readable during the whole loading
COLOURS = $d800
SETNAM  = $ffbd
SETLFS  = $ffba
LOAD    = $ffd5
GETIN   = $ffe4
STAGE2  = $0340                 ; the part that survives the loading
ENTRY   = $080d                 ; where every game program starts
FIRST_ROW = 9
p       = $fb
q       = $fd

.segment "LOADADDR"
        .word $0801
.segment "CODE"
        .word next, 2026
        .byte $9e, "2061", 0            ; SYS 2061
next:   .word 0
        jmp start

start:  lda #0
        sta $d020
        sta $d021
        ldx #0
:       lda #0                          ; empty screen
        sta SCREEN,x
        sta SCREEN+$100,x
        sta SCREEN+$200,x
        sta SCREEN+$2e8,x
        lda font,x
        sta FONT,x
        lda font+$100,x
        sta FONT+$100,x
        inx
        bne :-
        lda $dd00                       ; the VIC looks at $c000-$ffff
        and #$fc
        sta $dd00
        lda #$02                        ; screen at $c000, characters at $c800
        sta $d018
        lda #<t_title
        ldy #>t_title
        ldx #4
        jsr row
        ldy #(40 - LEN_TITLE) / 2
        lda #5
        jsr print
        ldx #LANGUAGES-1                ; line is still $ff: none chosen
:       jsr show_line
        ldx this
        dex
        bpl :-
        ldx #0
        stx line
        jsr show_line

wait:   lda #$ff                        ; joystick 2 without the keyboard
        sta $dc00
        lda $dc00
        eor #$ff
        and #$1f
        cmp last
        beq keys                        ; only changes count
        sta last
        lsr
        bcs up
        lsr
        bcs down
        and #4
        bne chosen
keys:   jsr GETIN
        beq wait
        cmp #$91
        beq up
        cmp #$11
        beq down
        cmp #13
        beq chosen
        cmp #' '
        beq chosen
        sec
        sbc #'1'
        cmp #LANGUAGES
        bcs wait
        pha
        jsr leave
        pla
        sta line
chosen: jmp load_it

up:     jsr leave
        dec line
        bpl moved
        lda #LANGUAGES-1
        sta line
        bne moved
down:   jsr leave
        inc line
        lda line
        cmp #LANGUAGES
        bcc moved
        lda #0
        sta line
moved:  ldx line
        jsr show_line
        jmp wait

leave:  ldx line                        ; draw the old line without its mark
        ldy #$ff
        sty shown
        jsr show_line
        ldy #0
        sty shown
        rts

show_line:                              ; line X, bright if it is the chosen one
        stx this
        lda name_lo,x
        pha
        lda name_hi,x
        tay
        txa
        asl
        adc #FIRST_ROW
        tax
        pla
        jsr row
        lda #14
        ldx this
        cpx line
        bne :+
        ldx shown
        bne :+
        lda #1
:       pha
        ldy #16
        jsr print
        pla
        cmp #1
        beq :+
        lda #0
        beq :++
:       lda #CH_MARK
:       ldy #14
        sta (p),y
        rts

row:    sta text+1                      ; text = A, Y; p = screen row X
        sty text+2
        lda #0
        sta p+1
        txa
        asl
        asl
        asl                             ; * 8
        sta p
        asl
        rol p+1
        asl
        rol p+1                         ; * 32
        clc
        adc p
        sta p
        lda p+1
        adc #>SCREEN
        sta p+1
        rts
print:  sta colour+1                    ; at column Y in colour A
        lda p
        sta q
        lda p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta q+1
        ldx #0
text:   lda $ffff,x
        cmp #255
        beq :+
        sta (p),y
colour: lda #0
        sta (q),y
        iny
        inx
        bne text
:       rts

load_it:
        ldx line
        jsr show_line
        lda line                        ; the two letters of the language
        asl
        tax
        lda codes,x
        sta lang_name + 5
        lda codes+1,x
        sta lang_name + 6
        lda #<t_wait
        ldy #>t_wait
        ldx #22
        jsr row
        ldy #18
        lda #7
        jsr print
        ldx #0
:       lda stage2,x
        sta STAGE2,x
        inx
        cpx #stage2_end - stage2
        bne :-
        lda #7                          ; the texts go to $0400, out of everybody's way
        ldx #<lang_name
        ldy #>lang_name
        jsr load
        bcs :+
        jmp STAGE2
:       jmp failed

stage2: .org STAGE2
        lda #4
        ldx #<name_there
        ldy #>name_there
        jsr load
        bcs failed
        jmp ENTRY                       ; the unpacker darkens the picture
load:   jsr SETNAM
        lda #1
        ldx $ba                         ; the drive this program came from
        bne :+
        ldx #8
:       ldy #1                          ; to the address in the file
        jsr SETLFS
        lda #0
        jmp LOAD
failed: lda #2                          ; red border: the file is missing
        sta $d020
        jmp *
name_there:
        .reloc
name:   .byte "GAME"
stage2_end:
lang_name: .byte "LANG.HU"

line:   .byte $ff
last:   .byte 0
this:   .byte 0
shown:  .byte 0                         ; $ff = draw it as not chosen
        loader_texts
font:   .incbin "loaderfont.bin"
        .res 512 - (* - font), 0
