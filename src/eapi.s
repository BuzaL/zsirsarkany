; ---------------------------------------------------------------------------
; EAPI: the driver for the flash ROM of an EasyFlash cartridge, our own version for the chips Am29F040 (M29F040, MX29F040).
; Its interface is the one that all programs for this cartridge use (Thomas "skoe" Giesel's EasyFlash), so whoever has another kind
; of memory finds it by its first four bytes and puts a driver of his own in its place: 1541 Ultimate, programs that write
; the .crt into a real cartridge. That is why it lies at $b800 in bank 0, 768 bytes long.
;   copy it to the beginning of a page, $01 = $37, no interrupts, then JSR + 20: carry clear = it can write
;   $df80  write A to X + 256 * Y ($8000-$9fff, or $e000-$ffff for the ROM that one reads at $a000); carry set: failed
;   $df83  erase the 64 KB (8 banks) from bank A on, Y = $80 or $e0; carry set: failed
;   $df86  bank A for reading and writing     $df89  which one is it?
; The other entries (reading and writing in sequence) are missing here: nothing in the game uses them.
; Assembled for page 0; "init" finds out where it is.
; ---------------------------------------------------------------------------
BANK = $de00
MODE = $de02
READ = $07                              ; 16 KB at $8000-$bfff
ONLY = $85                              ; ROM at $8000 and $e000, RAM only below $1000: only now can be written (and the LED is on)
.segment "EAPI"
        .byte $65, $61, $70, $69
        .byte "ZSIR AM29F040", 0, 0, 0
        .assert * = 20, error
init:   php
        sei
        lda #$60                        ; on which page are we? The return address is still in the stack
        sta $df80
        jsr $df80
        tsx
        lda $0100,x
        sta $dffa                       ; LDA page:copy,Y; RTS
        lda #$b9
        sta $dff8
        lda #<copy
        sta $dff9
        lda #$60
        sta $dffb
        ldy #COPIED - 1
:       jsr $dff8
        sta $df80,y
        dey
        bpl :-
        ldy #3*JUMPS - 1                   ; the jumps lead to this page
:       lda $df80,y
        clc
        adc $dffa
        sta $df80,y
        dey
        dey
        dey
        bpl :-
        lda #READ
        sta MODE
        lda #0
        sta BANK
        sta shadow
        lda #$80
        sta base
        lda #$90                        ; who are you?
        jsr to_command
        ldy #$80
        ldx #1
        jsr peek
        pha
        ldx #0
        jsr peek
        pha
        lda #$f0                        ; enough
        jsr poke
        pla
        tax                             ; the maker
        pla                             ; the chip
        ldy #64
        cmp #$a4
        beq :+
        cmp #$e2
        beq :+
        plp
        sec
        rts
:       plp
        clc
        rts

write:  sta value
        stx low
        sty high
        php
        sei
        jsr to_which
        lda #$a0
        jsr to_command
        ldx low
        ldy high
        lda value
        jsr poke
        jsr to_ready
        bcs failed
        cmp value
        bne failed
good:   plp
        clc
back:   lda value
        ldx low
        ldy high
        rts                             ; (LDA and so on leave the carry alone)
failed: lda #$f0
        jsr poke
        plp
        sec
        bcs back

erase:  sta value
        stx low
        sty high
        php
        sei
        sta BANK
        jsr to_which
        lda #$80
        jsr to_command
        lda #$30
        pha
        jsr to_unlock
        pla
        ldy base
        ldx #0
        jsr poke
        ldx #0
        jsr to_ready
        ldx shadow
        stx BANK
        bcs failed
        cmp #$ff
        bne failed
        beq good

set:    sta shadow
        sta BANK
        rts
get:    lda shadow
        rts
none:   sec
        rts
which:  tya                             ; Y = high byte of an address: which of the two chips
        and #$e0
        cmp #$a0
        bne :+
        lda #$e0
:       sta base
        rts
unlock: lda base                        ; the chip listens to a command only after these two
        ora #$05
        tay
        ldx #$55
        lda #$aa
        jsr poke
        lda base
        ora #$02
        tay
        ldx #$aa
        lda #$55
        jmp poke
command: pha                            ; A
        jsr to_unlock
        lda base
        ora #$05
        tay
        ldx #$55
        pla
        jmp poke
ready:  tya                             ; wait until address X, Y no longer changes from one reading to the next: A = what is there
        and #$bf                        ; ($e000 is read at $a000)
        tay
:       jsr peek
        sta seen
        jsr peek
        cmp seen
        beq :+
        and #$20                        ; the chip says that it has taken too long
        beq :-
        jsr peek
        sta seen
        jsr peek
        cmp seen
        beq :+
        sec
        rts
:       clc
        rts
; what runs in the cartridge's RAM, the only memory that is there in both modes
copy:
.org $df80
        jmp write
        jmp erase
        jmp set
        jmp get
        .repeat 6
        jmp none
        .endrepeat
        .assert * = $df80 + 30, error
to_which:   jmp which                   ; the way back into the page where all else lies
to_unlock:  jmp unlock
to_command: jmp command
to_ready:   jmp ready
JUMPS = (* - $df80) / 3
poke:   sty target+2                    ; A to X + 256 * Y; keeps all three
        stx target+1
        ldx #ONLY
        stx MODE
target: sta $ffff
        ldx #READ
        stx MODE
        ldx target+1
        rts
peek:   sty source+2
        stx source+1
source: lda $ffff
        rts
value:  .byte 0
low:    .byte 0
high:   .byte 0
base:   .byte 0
shadow: .byte 0
seen:   .byte 0
        .assert * <= $dff8, error, "too long"
COPIED = * - $df80
.reloc
