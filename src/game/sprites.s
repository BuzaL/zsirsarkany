; ---------------------------------------------------------------------------
; Runs once at the start: sprites and dragon pictures are loaded column by column
; (tools/gfx.js), because that packs better. Here they get their normal form.
; This code runs where the player's variables will be.
; ---------------------------------------------------------------------------
UNFOLD = $e000                  ; free RAM for the loaded form, before other pictures move there

.ifndef CART
.segment "BOOT2"
.proc unfold_sprites
        ldx #0                          ; copy both parts, the sprites behind the dragons
:       .repeat (::DRAGON_FRAMES * 64 + 255) / 256, i
        lda __DRAGONS_LOAD__ + i * 256,x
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
.endif

; Everything to its place: the packed picture behind the I/O chips, the pictures of planet
; and holes behind the KERNAL.
.segment "BOOTCODE"
.proc arrange_memory                    ; interrupts are off
        lda #$34                        ; the dragons end up behind the I/O chips
        sta $01
        ldx #0
        .assert __BEHIND_SIZE__ <= $500 && __BEHIND3_LOAD__ - __BEHIND2_LOAD__ = __BEHIND3_RUN__ - __BEHIND2_RUN__, lderror, "one more page, please"
.ifdef CART                             ; (tools/cart.js has unfolded them already; whole pages, so what lies behind them comes later)
        move_pages __DRAGONS_LOAD__, __DRAGONS_RUN__, 6
.endif
        move_pages __BEHIND_LOAD__, __BEHIND_RUN__, 5
        jsr behind_code
.ifndef CART
        jsr unfold_sprites
.endif
        ldx #0
        move_pages __LATE_LOAD__, __LATE_RUN__, 5
        move_pages __LATE2_LOAD__, __LATE2_RUN__, 6
.ifndef CART                            ; the ROM brings the language and the picture
        jsr take_texts                  ; (its titles lie behind that)
        ldx #0
        move_pages __PACKED_LOAD__, __PACKED_RUN__, $13
.endif
        lda #$35
        sta $01
        rts
.endproc
.segment "BOOT2"
.proc behind_code                       ; whole pages are more than there is: before everything that comes behind it
        move_pages __BEHIND2_LOAD__, __BEHIND2_RUN__, 6         ; and the next segments, which lie behind it in both places
.ifndef CART
        .assert __SHAPE_A1_SIZE__ <= $200, lderror, "one more page, please"
        move_pages __SHAPE_A1_LOAD__, __SHAPE_A1_RUN__, 2         ; (the last one)
.endif
        jmp make_mirror
.endproc
