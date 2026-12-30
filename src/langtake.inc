; Unpacks a language (src/langload.s for the disk, src/intro.s for tape and cartridge). Needs: langs_number, the language that is wanted; place
; (2 bytes) and take_zp (12) in the zero page
; --- the file at LANG_AT: unpacked, and to where the game looks. Carry: that is another language, or it is broken ---
take:   lda LANG_AT
        cmp langs_number
        beq :+
@bad:   sec
        rts
:       lda LANG_AT + 3                 ; its length: a file that has broken off may have anything there
        cmp #>(LANG_BLOCKS * 254) + 1
        bcs @bad
        lda #<LANG_AT                   ; all bytes together with the check byte
        sta place
        lda #>LANG_AT
        sta place+1
        ldx LANG_AT + 3
        ldy #0
        tya
        eor #LANG_SEED
        cpx #0
        beq :++
:       eor (place),y
        iny
        bne :-
        inc place+1
        dex
        bne :-
:       sta @sum + 1
        lda LANG_AT + 2                 ; what is left, and the head
        clc
        adc #LANG_HEAD
        sta @end + 1
        lda #0                          ; (one page more, perhaps)
        adc #0
        tax
@rest:  cpx #0
        bne @more
@end:   cpy #0
        beq @all
@more:  lda (place),y
        eor @sum + 1
        sta @sum + 1
        iny
        bne @rest
        inc place+1
        dex
        jmp @rest
@all:
@sum:   lda #0
        bne @bad
        jsr take_unpack
        lda langs_number
        sta LEFT_NUMBER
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
        lda #<LANG_RAW
        sta dst
        lda #>LANG_RAW
        sta dst + 1
        lda #$80
        sta bitbuf
        ldy #0
        decrunch_main
finish: rts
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

