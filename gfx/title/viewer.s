; Shows the opening picture: bitmap at $E000, screen at $C400, VIC bank 3 ($C000-$FFFF).
; From the project folder:  ca65 gfx/title/viewer.s -o v.o && ld65 -t none v.o -o viewer.prg
        .org $0801 - 2
        .word $0801
        .word basend, 2026                ; 2026 SYS 2064
        .byte $9e, "2064", 0
basend: .word 0
        .res $0810 - *, 0
src = $fb
dst = $fd
start:  sei
        lda #0
        sta $d020
        sta $d021
        sta $d011                       ; screen off while copying
        ldx #<bitmap                    ; the RAM below the KERNAL takes writes without switching it off
        ldy #>bitmap
        lda #$e0
        jsr copy
        ldx #<screen
        ldy #>screen
        lda #$c4
        jsr copy4
        ldx #<colour
        ldy #>colour
        lda #$d8
        jsr copy4
        lda $dd00
        and #$fc                        ; VIC bank 3
        sta $dd00
        lda #$18                        ; screen +$0400, bitmap +$2000
        sta $d018
        lda #$18                        ; multicolour
        sta $d016
        lda #$3b                        ; bitmap mode, screen on
        sta $d011
        jmp *
copy4:  sta dst+1
        lda #4
        bne run
copy:   sta dst+1
        lda #$1f                        ; 31 pages and the rest below: $FF40 and up stays untouched
        jsr run
        ldy #$3f                        ; src and dst already point to the last, partial page
:       lda (src),y
        sta (dst),y
        dey
        bpl :-
        rts
run:    stx src
        sty src+1
        tax
        ldy #0
        sty dst
:       lda (src),y
        sta (dst),y
        iny
        bne :-
        inc src+1
        inc dst+1
        dex
        bne :-
        rts
bitmap: .incbin "bitmap.bin"
screen: .incbin "screen.bin"
        .res 24, 0
colour: .incbin "colour.bin"
        .res 24, 0
