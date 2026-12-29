; ---------------------------------------------------------------------------
; What the next start should know, written to the disk by our program in the drive, block by block over the old ones: the language to LANG.3 if it
; is not one of the first two (so nobody has to turn the disk again), and its number to MENTES (so the menu begins with it). Included by intro.s;
; the page is on the screen meanwhile. On a write protected disk nothing happens. The language loader (src/langload.s) is still in memory.
; ---------------------------------------------------------------------------
COLLECT = $3000                         ; as READY, see src/ready.inc
OUT     = $3600                         ; 325 + 5 bytes
SERIAL  = $dd00
.segment "ZP" : zeropage
to:     .res 2                          ; not among those that INTRO_POLL changes
data:   .res 2
.segment "CODE"
remember:
        lda #<@over                     ; whatever goes wrong
        sta langs_fail + 1
        lda #>@over
        sta langs_fail + 2
        lda #$20                        ; pages can be turned meanwhile
        sta idle_
        lda #<reader
        sta idle_ + 1
        lda #>reader
        sta idle_ + 2
        tsx
        stx @stack + 1
        lda #0
        sta langs_errors
        lda language
        cmp #2
        bcc @number
        lda #'3'
        sta name_ready + 5
        ldx #name_ready - langs_names
        jsr find_file
        bcs @number
        jsr read_place
        lda BLOCK + 9                   ; it begins with its address
        cmp language
        beq @number
        jsr write_ready
@number: lda first_t + F_SAVE
        beq @over
        lda SAVED + 1
        cmp #'S'
        bne @over
        lda SAVED
        cmp language
        beq @over
        lda language
        sta SAVED
        ldx #17                         ; both check bytes, as in src/game/save.s
        jsr save_sum
        sta SAVED + 18
        ldx #63
        jsr save_sum
        sta SAVED + 64
        lda #<(SAVED - 2)               ; the block: address, the 65 bytes, whatever follows
        sta data
        lda #>(SAVED - 2)
        sta data + 1
        lda #<SAVED
        sta SAVED - 2
        lda #>SAVED
        sta SAVED - 1
        lda first_t + F_SAVE
        sta langs_t
        lda first_s + F_SAVE
        sta langs_s
        jsr read_place
        jsr one_block
@over:
@stack: ldx #0
        txs
        rts
reader: pha                             ; (keeps all)
        txa
        pha
        tya
        pha
        jsr INTRO_POLL
        pla
        tay
        pla
        tax
        pla
        rts
save_sum:
        lda #$a5
        clc
:       eor SAVED,x
        rol
        dex
        bpl :-
        rts
read_place:                             ; the block at langs_t, langs_s as it is: where the next one lies, and its header
        lda langs_t
        sta track_want
        lda langs_s
        sta sector_want
        jmp langs_sector

; --- LANG.3: what lies in memory now ---
write_ready:
        lda language
        sta COLLECT
        ldx #19
:       lda $0300,x
        sta COLLECT + 1,x
        dex
        bpl :-
        ldx #0
:       lda $0375,x
        sta COLLECT + 21,x
        inx
        cpx #136
        bne :-
        ldx #0
:       .repeat 4, i
        lda $0400 + i * 255,x
        sta COLLECT + 157 + i * 255,x
        .endrepeat
        inx
        cpx #255
        bne :-
        ldx #47
:       lda $c800,x
        sta COLLECT + 157 + 1020,x
        dex
        bpl :-
        lda #<(COLLECT - 2)               ; the file begins with its address
        sta data
        lda #>(COLLECT - 2)
        sta data + 1
        lda #<READY
        sta COLLECT - 2
        lda #>READY
        sta COLLECT - 1
        lda #READY_SEED                 ; the check byte
        ldx #>(READY_SIZE - 1)
        ldy #0
        sty to
        sta @sum + 1
        lda #>COLLECT
        sta to + 1
@page:  jsr @part
        dex
        bne @page
        ldy #0
:       lda (to),y
        jsr @add
        iny
        cpy #<(READY_SIZE - 1)
        bne :-
        lda @sum + 1
        sta (to),y
        jmp @write
@part:  lda (to),y
        jsr @add
        iny
        bne @part
        inc to + 1
        rts
@add:   
@sum:   eor #0
        sta @sum + 1
        rts
@write:
@block: jsr read_place                  ; the next one's place stays as it is
        jsr one_block
        lda data
        clc
        adc #254
        sta data
        bcc :+
        inc data + 1
:       lda BLOCK + 6
        sta langs_s
        lda BLOCK + 5
        sta langs_t
        bne @block
        rts

; --- the block that has just been read once more, but with 254 bytes from "data": as raw bytes for the disk, 4 bits become 5 ---
one_block:
        lda #<OUT
        sta to
        lda #>OUT
        sta to + 1
        lda #8
        sta bits_left
        lda #7
        jsr gcr_put
        lda #0
        sta check
        lda BLOCK + 5
        jsr gcr_put
        lda BLOCK + 6
        jsr gcr_put
        ldy #0
:       lda (data),y
        jsr gcr_put
        iny
        cpy #254
        bne :-
        lda check
        jsr gcr_put
        lda #0
        jsr gcr_put
        lda #0
        jsr gcr_put
        ldx #0                          ; the header of its sector, to find the place
:       lda BLOCK,x
        jsr gcr_put
        inx
        cpx #4
        bne :-
        lda #$fe                        ; write
        jsr send_byte
        lda langs_t
        jsr send_byte
        lda #<OUT
        sta to
        lda #>OUT
        sta to + 1
        ldy #0
:       sty keep_y2
        lda (to),y
        jsr send_byte
        ldy keep_y2
        iny
        bne :-
        inc to + 1
:       sty keep_y2
        lda (to),y
        jsr send_byte
        ldy keep_y2
        iny
        cpy #<330
        bne :-
        lda #0
        sta SERIAL
        tax
:       bit SERIAL                      ; "busy"
        bvc :+
        dex
        bne :-
:       bit SERIAL                      ; until it is done
        bvc :-
        rts
gcr_put:
        sta @byte + 1                   ; keeps X and Y
        stx keep_x2
        sty keep_y2
        eor check
        sta check
@byte:  lda #0
        lsr
        lsr
        lsr
        lsr
        jsr @code
        lda @byte + 1
        and #15
        jsr @code
        ldx keep_x2
        ldy keep_y2
        rts
@code:  tax
        lda gcr,x
        asl
        asl
        asl
        ldx #5
@bit:   asl
        rol bits
        dec bits_left
        bne :+
        pha
        lda bits
        ldy #0
        sta (to),y
        lda #8
        sta bits_left
        pla
        inc to
        bne :+
        inc to + 1
:       dex
        bne @bit
        rts
gcr:    .byte 10, 11, 18, 19, 14, 15, 22, 23, 9, 25, 26, 27, 13, 29, 30, 21
check:  .byte 0
bits:   .byte 0
bits_left: .byte 0
keep_x2: .byte 0
keep_y2: .byte 0
