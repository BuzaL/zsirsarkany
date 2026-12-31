; ---------------------------------------------------------------------------
; The program that starts the cartridge (EasyFlash; tools/cart.js puts everything together). It lies in bank 0:
;   COLD  $fe00  the machine begins here after switching on or a reset: only the ROM and 4 KB of RAM are there. C= held down: no
;                cartridge, the C64 starts as usual
;   BOOT  copied to $0200, below the language menu and what comes later: loads the language menu, and
;         when a language has been chosen, the game. The game itself comes back here when F1 is pressed.
; ---------------------------------------------------------------------------
.include "cart.inc"
.include "cart-rom.inc"                 ; what lies where: tools/cart.js
.segment "ZP": zeropage
p:      .res 2
to:     .res 2
bank:   .res 1
pages:  .res 1

.segment "BOOT"
        jmp cold
        jmp again
        jmp play
        jmp intro
intro_seen: .byte 0
        .assert intro_seen = BOOT_SEEN, error

again:  sei
        cld
        ldx #$ff
        txs
        jsr hardware
        ldx #0
        jsr load
        lda #$35
        sta $01
        jmp ENTRY                       ; the language menu
intro:  cpx RECORD + REC_CONTINENT      ; in another language nobody has seen it yet
        bne :+
        cpy RECORD + REC_LINE
        bne :+
        bit intro_seen
        bmi play
:       sec
        bcs go                          ; always
play:   clc
go:     sei
        php
        cpx RECORD + REC_CONTINENT
        bne :+
        cpy RECORD + REC_LINE
        beq :++
:       inc RECORD + REC_CHANGED        ; the game writes it into the flash ROM as soon as it begins (cart_begin)
:       sta RECORD + REC_LANGUAGE
        stx RECORD + REC_CONTINENT
        sty RECORD + REC_LINE
        jsr seal
        jsr hardware
        ldx #MENU_LIST_SIZE             ; the game
        plp
        bcc :+
        ldx #INTRO_LIST                 ; or the introduction, which comes back to "play"
:       jsr load
        lda #$35
        sta $01
        jmp ENTRY

hardware:                               ; as the KERNAL would leave it, but dark
        lda #$35
        sta $01
        ldx #$2e
        lda #0
:       sta $d000,x
        dex
        bpl :-
        ldx #$18
:       sta $d400,x
        dex
        bpl :-
        sta $dc0e
        sta $dc0f
        sta $dd0e
        sta $dd0f
        sta $dc03
        sta $dd00                       ; the VIC looks at $c000; nobody holds a line of the serial bus
        lda #$08
        sta $d016
        lda #$0b
        sta $d011
        lda #$7f
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        lda #$ff
        sta $dc02
        lda #$3f
        sta $dd02
        lda #<nothing                   ; one interrupt of CIA 2 that nobody ever answers: RESTORE can cause no other
        sta $fffa
        lda #>nothing
        sta $fffb
        lda #0
        sta $dd05
        lda #8
        sta $dd04
        lda #$81
        sta $dd0d
        lda #$19
        sta $dd0e
        ldx #16
:       dex
        bne :-
        rts
nothing: rti

; --- loads the parts that are listed from X on: bank, page, where to (low, high), pages; bank $ff: the end -----------------------
load:   lda #$37
        sta $01
@part:  lda parts,x
        bpl :+
        rts
:       sta bank
        lda parts+1,x
        ldy #0
:       sta @from+2,y                   ; four quarters of a page at once
        iny
        iny
        iny
        iny
        iny
        iny
        cpy #24
        bne :-
        lda parts+2,x
        sta to
        lda parts+3,x
        sta to+1
        lda parts+4,x
        sta pages
        ldy #0
:       lda to
        sta @from+4,y
        clc
        adc #$40
        sta to
        lda to+1
        sta @from+5,y
        adc #0
        sta to+1
        tya
        clc
        adc #6
        tay
        cpy #24
        bne :-
        txa
        pha
@page:  lda bank
        sta CART_BANK
        ldx #0
@from:  .repeat 4, i
        lda $8000 + i*$40,x
        sta $ff00,x
        .endrepeat
        inx
        cpx #$40
        bne @from
        ldy #18
:       lda @from+5,y
        clc
        adc #1
        sta @from+5,y
        lda @from+2,y
        adc #1
        cmp #>CART_END
        bcc :+
        lda #$80                        ; the next bank
:       sta @from+2,y
        tya
        sec
        sbc #6
        tay
        bpl :--
        lda @from+2
        cmp #$80
        bne :+
        inc bank
:       dec pages
        bne @page
        pla
        clc
        adc #5
        tax
        jmp @part

; --- the record -----------------------------------------------------------------------------------------------------------------------
sum:    ldy #REC_SUM - 1
        lda #$a5
        clc
:       eor (p),y
        rol
        dey
        bpl :-
        ldy #REC_SUM
        rts
seal:   lda #<RECORD
        sta p
        lda #>RECORD
        sta p+1
        jsr sum
        sta (p),y
        rts
parts:  cart_parts
        .assert * <= $0400, error, "this part must survive the language menu, which begins at $0400"
; --- only after switching on and after a reset -----------------------------------------------------------------------------
cold:   lda #$07
        sta CART_MODE
        lda #<RECORD                    ; after a reset it is still there
        sta p
        lda #>RECORD
        sta p+1
        jsr check
        bne from_flash
ready:  jmp again
check:  ldy #1                          ; is there one at p? Zero flag set: yes
        lda (p),y
        cmp #'S'
        bne :+
        dey
        lda (p),y
        cmp #'Z'
        bne :+
        jsr sum
        cmp (p),y
:       rts
from_flash:                             ; the last good record that was written
        lda #SAVE_BANK
        sta bank
@bank:  jsr select
        ldx #SAVE_RECORDS
@next:  ldy #0
        lda (p),y
        cmp #$ff                        ; nothing has been written from here on
        beq @back
        lda p
        clc
        adc #REC_SIZE
        sta p
        bcc :+
        inc p+1
:       dex
        bne @next
        inc bank
        lda bank
        cmp #SAVE_BANK + 8
        bne @bank
@back:  lda p
        sec
        sbc #REC_SIZE
        sta p
        lda p+1
        sbc #0
        sta p+1
        bmi :+
        dec bank
        lda bank
        cmp #SAVE_BANK
        bcc @none
        jsr select
        lda #<($8000 + (SAVE_RECORDS - 1) * REC_SIZE)
        sta p
        lda #>($8000 + (SAVE_RECORDS - 1) * REC_SIZE)
        sta p+1
:       jsr check
        bne @back
        ldy #REC_SIZE - 1
:       lda (p),y
        sta RECORD,y
        dey
        bpl :-
        bmi ready
@none:  ldy #REC_SIZE - 1               ; the first time
:       lda first_record,y
        sta RECORD,y
        dey
        bpl :-
        jsr seal
        jmp ready
select: lda bank
        sta CART_BANK
        lda #0
        sta p
        lda #$80
        sta p+1
        rts
first_record:
        .byte "ZS", 0, FIRST_CONTINENT, FIRST_LINE, $ff
        .res REC_SIZE - 6

.segment "COLD"
reset:  sei
        cld
        ldx #$ff
        txs
        lda #$08
        sta $d016                       ; from now on the VIC refreshes the RAM
:       sta $0100,x                     ; which may need a moment
        dex
        bne :-
        lda #$37
        sta $01
        lda #$2f
        sta $00
:       lda BOOT_ROM + $4000,x          ; (now $e000 is what will be $a000 later)
        sta BOOT_COLD,x
        lda BOOT_ROM + $4100,x
        sta BOOT_COLD + $100,x
        lda BOOT_ROM + $4200,x
        sta BOOT_COLD + $200,x
        inx
        bne :-
        lda #$ff                        ; C= held down?
        sta $dc02
        stx $dc03
        lda #$7f
        sta $dc00
        lda $dc01
        cmp #$df                        ; this key and nothing else
        beq off
        jmp BOOT_COLD
off:    ldx #off_size - 1
:       lda gone,x
        sta $0100,x
        dex
        bpl :-
        jmp $0100
gone:   lda #$04                        ; no ROM of ours any more
        sta CART_MODE
        jmp ($fffc)
off_size = * - gone
nmi:    rti
.segment "VECTORS"
        .word nmi, reset, nmi
