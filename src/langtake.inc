; Unpacks a language (src/langload.s for the disk, src/intro.s for tape and cartridge). Needs: langs_number, the language that is wanted; place
; (2 bytes) and take_zp (12) in the zero page
; --- the file at LANG_AT: unpacked, and to where the game looks. Carry: that is another language, or it is broken ---
; (disk only) or LANGUAGES, which holds the first ones together: so much of it as this one needs. See tools/langfile.js
take:
.ifdef STAGE_2
        ldy langs_number
        cpy #LANGS_TOGETHER
        bcs @alone
        lda LANG_AT
        cmp #$80 | LANGS_TOGETHER
        bne @bad
        lda tg_check,y
        sta @check + 1
        lda #<LANG_RAW                  ; the ones in front of it come in front of its place
        sec
        sbc tg_front_lo,y
        sta take_to + 1
        lda #>LANG_RAW
        sbc tg_front_hi,y
        sta take_to + 5
        sty take_left
        ldx tg_size_hi,y
        lda tg_size_lo,y
        tay
        lda #0
        beq @size                       ; always
@alone:
.endif
        lda LANG_AT
        cmp langs_number
        beq :+
@bad:   sec
        rts
:       lda LANG_AT + 3                 ; its length: a file that has broken off may have anything there
        cmp #>(LANG_BLOCKS * 254) + 1
        bcs @bad
.ifdef STAGE_2
        lda #0
        sta @check + 1
        sta take_left
        lda #<LANG_RAW
        sta take_to + 1
        lda #>LANG_RAW
        sta take_to + 5
.endif
        ldx LANG_AT + 3
        lda LANG_AT + 2                 ; and its head
        clc
        adc #LANG_HEAD
        tay
        bcc :+
        inx
:       lda #LANG_SEED
@size:  sty @end + 1                    ; X, Y: so many bytes, all of them together with the check byte give 0
        pha
        lda #<LANG_AT
        sta place
        lda #>LANG_AT
        sta place+1
        ldy #0
        pla
        cpx #0
        beq :++
:       eor (place),y
        iny
        bne :-
        inc place+1
        dex
        bne :-
:       sta @sum + 1
@rest:
@end:   cpy #0                          ; what is left
        beq @sum
        lda (place),y
        eor @sum + 1
        sta @sum + 1
        iny
        bne @rest                       ; always
@sum:   lda #0
@check: cmp #0
        bne @bad
        jsr take_unpack
        lda langs_number
        sta LEFT_NUMBER
.ifdef STAGE_2
        lda place_no
        sta LEFT_PLACE
.endif
        ldx #19
:       lda LANG_RAW,x
        sta LEFT_MARK,x
        dex
        bpl :-
        ldx #FRONT - 1
:       lda LANG_RAW + 20,x
        sta LEFT_FRONT,x
        dex
        cpx #$ff
        bne :-
        inx
:       .repeat 4, i
        lda LANG_RAW + 20 + FRONT + i * 255,x
        sta texts + i * 255,x
        .endrepeat
        inx
        cpx #255
        bne :-
        ldx #47
:       lda LANG_RAW + 20 + FRONT + TEXT_PART,x
        sta LEFT_TITLES,x
        dex
        bpl :-
.ifdef STAGE_2                          ; (with the disk's loader)
        inx
        stx langs_todo
.endif
        clc
        rts

.proc take_unpack
src    = take_zp
dst    = take_zp + 2
bitbuf = take_zp + 4
from   = take_zp + 5
len    = take_zp + 7
offs   = take_zp + 9
class  = take_zp + 11
        lda #<(LANG_AT + LANG_HEAD + 48)
        sta src
        lda #>(LANG_AT + LANG_HEAD + 48)
        sta src + 1
take_dest: lda #<LANG_RAW
        sta dst
        lda #>LANG_RAW
        sta dst + 1
        lda #$80
        sta bitbuf
        ldy #0
        decrunch_main
.ifdef STAGE_2
finish: dec take_more                      ; (in LANGUAGES) another one behind it?
        bmi :+
        jmp after_match
:       rts
take_more: .byte 0
.else
finish: rts
.endif
        decrunch_subs
copy_literals = copy
getbyte: lda (src),y
        inc src
        bne :+
        inc src + 1
:       rts
.endproc
offset_width = LANG_AT + LANG_HEAD
offset_lo    = offset_width + 16
offset_hi    = offset_width + 32
.ifdef STAGE_2
take_to   = take_unpack::take_dest
take_left = take_unpack::take_more
together_tables
together_front
tg_front_lo = front_lo
tg_front_hi = front_hi
.endif
