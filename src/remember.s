; ---------------------------------------------------------------------------
; What the next start should know, written to the disk by our program in the drive, block by block over the old ones: the language's file to
; LANGUAGE-LAST if it came from the other side (so nobody has to turn the disk again), and the line of the menu to SAVED (so the menu begins with it). Included by intro.s;
; the page is on the screen meanwhile. On a write protected disk nothing happens. The language loader (src/langload.s) is still in memory.
; ---------------------------------------------------------------------------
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
        jsr name_it                     ; one that lies on this side?
        jsr find_file
        bcc @number
        ldx #name_saved - langs_names
        jsr find_file
        bcs @number
        jsr read_place
        lda BLOCK + 9                   ; it begins with its address
        cmp language
        beq @number
        lda #<(LANG_AT - 2)             ; the file as it has come (it begins with its address), over the old one
        sta data
        lda #>(LANG_AT - 2)
        sta data + 1
        lda #<LANG_AT
        sta LANG_AT - 2
        lda #>LANG_AT
        sta LANG_AT - 1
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
@number: lda first_t + F_SAVE
        beq @over
        lda SAVED + 1
        cmp #'S'
        bne @over
        lda place_no                    ; the line of the menu: with the language it names the country, too
        cmp SAVED
        beq @over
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
