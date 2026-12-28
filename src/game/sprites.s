; ---------------------------------------------------------------------------
; Runs once at the start: sprites and dragon pictures are loaded column by column
; (tools/gfx.js), because that packs better. Here they get their normal form.
; This code runs where the player's variables will be.
; ---------------------------------------------------------------------------
UNFOLD = $e000                  ; free RAM for the loaded form, before other pictures move there

.segment "BOOT2"
.proc unfold_sprites
        ldx #0                          ; copy both parts, the sprites behind the dragons
:       .repeat (::DRAGON_FRAMES * 64 + 255) / 256, i
        lda DRAGON_DATA + i * 256,x
        sta UNFOLD + i * 256,x
        .endrepeat
        inx
        bne :-
        ldy #(SPR_LIVE - SPR_FLAME) * 63 / 256 + 1
:       lda SPRITE_DATA,x
        sta UNFOLD + DRAGON_FRAMES * 64,x
        inx
        bne :-
        inc :- + 2
        inc :- + 5
        dey
        bne :-
        sty p                           ; p = loaded form, read straight through
        lda #>UNFOLD
        sta p+1
group:  lda sprite_groups+1,x           ; 0 = end
        beq done
        jsr third                       ; left, middle, right
        jsr third
        jsr third
        inx
        inx
        inx
        inx
        cpx #4
        bne group                       ; the sprites begin behind the dragons' unused 64th bytes
        lda #<(UNFOLD + DRAGON_FRAMES * 64)
        sta p
        lda #>(UNFOLD + DRAGON_FRAMES * 64)
        sta p+1
        bne group

third:  lda sprite_groups+2,x
        sta count
        lda sprite_groups,x             ; q = first picture's byte in this column
        sta q
        lda sprite_groups+1,x
        sta q+1
        inc sprite_groups,x             ; for the next column
picture:
        ldy #0
byte:   sty tmp
        ldy #0
        lda (p),y
        inc p
        bne :+
        inc p+1
:       ldy tmp
        sta (q),y
        iny
        iny
        iny
        cpy #63
        bcc byte
        clc
        lda q
        adc sprite_groups+3,x
        sta q
        bcc :+
        inc q+1
:       dec count
        bne picture
done:   rts
.endproc

; Everything to its place: the packed picture behind the I/O chips, the pictures of planet
; and holes behind the KERNAL, a copy of the fixed characters for menu_open.
.macro move_pages from, to, pages
        ldy #pages
        .local loop, source, target
loop:
source: lda from,x
target: sta to,x
        inx
        bne loop
        inc source+2
        inc target+2
        dey
        bne loop
.endmacro
.segment "BOOTCODE"
.proc arrange_memory                    ; interrupts are off
        jsr unfold_sprites
        ldx #0
        lda #$34
        sta $01
        move_pages __LATE_LOAD__, __LATE_RUN__, $0f
        jsr take_texts                  ; now there is room for them, and the characters are not yet over the file
        ldx #0
        move_pages __LATE2_LOAD__, __LATE2_RUN__, $0d
        move_pages __PACKED_LOAD__, __PACKED_RUN__, $13
        move_pages CHARSET, FIXED_CHARS, 4
        txa                             ; X = 0: empty live sprites
        ldy #$7a
:       sty clear+2
clear:  sta $7a00,x
        inx
        bne clear
        iny
        bpl :-
        lda #$35
        sta $01
        rts
.endproc
