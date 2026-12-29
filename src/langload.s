; ---------------------------------------------------------------------------
; Loads the language that has been chosen in src/globe.s: one packed file with everything that is written in it (tools/langfile.js). It unpacks
; it, puts the game's part where the game looks for it, and leaves the rest at LANG_RAW for the introduction (src/intro.s).
; Where can the file be? "L.07" is the seventh of LANGS in the Makefile: the ones in QUICK lie on side 1 of the disk, the others on side 2.
; "LANG" on side 1 is the last one that came from side 2, so nobody has to turn the disk each time (src/remember.s writes it). When both are
; missing, SIDE is loaded, asks for the other side and goes on from here (src/side.s).
; With our program in the drive (langs_fast) block after block, else the KERNAL loads the file (langs_slow).
;
; This part waits behind the I/O chips until it is needed; then nothing of the menu is needed any more, and it goes to LANGS_RUN.
; ---------------------------------------------------------------------------
LANGS_WAIT = $d000
LANGS_RUN  = $9000                      ; below the BASIC ROM, above the file and what comes out of it
unused_place = $0100
.include "ready.inc"
.include "langfile.inc"
LONG_BITS  = 3
SHORT_BITS = 3
.include "decrunch.inc"
.assert LANG_AT + LANG_BLOCKS * 254 <= LANGS_RUN && LANG_RAW + LANG_RAW_MOST <= LANG_AT - 2, error, "the language files are too long"
; where the game looks (src/game/texts.s)
LEFT_NUMBER = $03fd                     ; for the films between the laps (src/film/film.inc)
LEFT_MARK   = $0300                     ; the mark, then the last 16 bytes of the letters
LEFT_FRONT  = $0375                     ; their first 136
FRONT       = $03fd - LEFT_FRONT
LEFT_TITLES = $c800                     ; the loader puts them into the stack page at the very end, "leave" in fastload.s
texts       = $0400
TEXT_PART   = 1020
.assert FRONT = 136 && 20 + FRONT + TEXT_PART + 48 = TEXTS_AT, error

.segment "ZP" : zeropage
; places that the menu no longer uses
place  = from                           ; and "to"
dest   = top                            ; and "open"
size   = land_is                        ; and "land_pos"

.segment "LANGS"
        .assert * = LANGS_RUN, error
        jmp langs_fast
        .assert LANGS_SLOW = *, error, "LANGS_SLOW: another address, see src/fastload.s"
        jmp langs_slow
langs_number: .byte 0                   ; the language that is wanted

langs_fast:                             ; our program is in the drive
        jsr name_it
        jsr find_file
        bcc @read
        ldx #name_saved - langs_names
        jsr find_file
        bcs other_side
        lda langs_t                     ; the right one? Its number is the third byte
        sta track_want
        lda langs_s
        sta sector_want
        jsr langs_sector
        lda BLOCK + 5 + 4
        cmp langs_number
        bne other_side
@read:  jsr read_file
        jsr take
        bcs langs_fail
langs_ready:
        lda #$36
        sta $01
        jmp stage2                      ; the rest: the introduction, what was saved, and the game
other_side: ldx #name_side - langs_names
        jsr find_file
        bcs langs_fail
        jsr read_file
        jmp SIDE_FAST
langs_fail:
        jmp give_up                     ; which leads to langs_slow

langs_slow:                             ; the KERNAL is there, interrupts are on
        jsr name_it
        jsr langs_load
        bcs :+
        jsr take_slowly
        bcc @ready
        bcs @no                         ; it is broken
:       ldx #name_saved - langs_names
        jsr langs_load
        bcs @side
        jsr take_slowly
        bcc @ready
@side:  ldx #name_side - langs_names
        jsr langs_load
        bcs @no
        sei
        lda #$35
        sta $01
        jmp SIDE_SLOW
@ready: jmp slow
@no:    jmp failed                      ; red border, and once more
kernal_load:                            ; for src/side.s, which lies below the ROM
        lda #$37
        sta $01
        cli
        jsr langs_load
        sei
        lda #$35
        sta $01
        rts
langs_to_slow:
        lda #$37
        sta $01
        cli
        jmp slow
take_slowly:
        sei
        lda #$35
        sta $01
        jsr take
        lda #$37
        sta $01
        cli
        rts

name_it:                                ; X = the name of the language's file
        lda langs_number                ; + 1, two digits
        ldx #'0' - 1
        sec
:       inx
        sbc #10
        bcs :-
        adc #'0' + 10 + 1
        cmp #'9' + 1
        bcc :+
        lda #'0'
        inx
:       stx name_lang + 2
        sta name_lang + 3
        ldx #name_lang - langs_names
        rts
langs_load:                             ; file X to its address, by the KERNAL ($01 = $37). Carry: not there, or not complete
        txa
        clc
        adc #<langs_names
        tay
        lda #0
        adc #>langs_names
        sta place+1
        sty place
        ldy #$ff
:       iny
        lda (place),y
        bne :-
        tya
        ldx place
        ldy place+1
        jsr $ffbd                       ; SETNAM
        lda #1
        ldx device
        ldy #1
        jsr $ffba                       ; SETLFS
        lda #0
        jsr $ffd5                       ; LOAD
        bcs @no
        lda $90
        and #$bf                        ; (the end of the file is no error)
        cmp #1
@no:    rts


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
        jsr unpack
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
        inx
        stx langs_todo
        clc
        rts

.proc unpack
src    = shown_view                     ; (twelve bytes that the globe no longer uses)
dst    = src + 2
bitbuf = src + 4
from   = src + 5
len    = src + 7
offs   = src + 9
class  = src + 11
.assert class = bytes, error, "the variables of the globe have changed"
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

; --- file X in the directory: langs_t, langs_s. Carry: not there ---
find_file:
        stx name_from
        lda #18
        sta track_want
        lda #1
        sta sector_want
@sector: jsr langs_sector
        ldx #0
@entry: stx entry_at
        ldy name_from
        lda BLOCK + 5 + 2,x
        and #$bf
        cmp #FILE_TYPE
        bne @next
:       lda langs_names,y
        cmp #','
        beq @end
        cmp BLOCK + 5 + 5,x
        bne @next
        inx
        iny
        bne :-
@end:   lda BLOCK + 5 + 5,x
        cmp #$a0
        bne @next
        ldx entry_at
        lda BLOCK + 5 + 3,x
        sta langs_t
        lda BLOCK + 5 + 4,x
        sta langs_s
        clc
        rts
@next:  lda entry_at
        clc
        adc #32
        tax
        bcc @entry
        lda BLOCK + 6
        sta sector_want
        lda BLOCK + 5
        sta track_want
        bne @sector
        sec
        rts

; --- the file that find_file has found, to its address ---
read_file:
        lda langs_t
        ldx langs_s
        ldy #2                          ; the first block begins with the address
        sty from_index
@block: sta track_want
        stx sector_want
        jsr langs_sector
        ldy from_index
        beq :+
        lda BLOCK + 7
        sec
        sbc #2
        sta dest
        lda BLOCK + 8
        sbc #0
        sta dest+1
:       ldx #254                        ; how many bytes
        lda BLOCK + 5
        bne :+
        ldx BLOCK + 6
        dex
:       stx size
        ldy from_index
:       lda BLOCK + 7,y
        sta (dest),y
        iny
        cpy size
        bne :-
        lda #0
        sta from_index
        lda dest
        clc
        adc #254
        sta dest
        bcc :+
        inc dest+1
:       ldx BLOCK + 6
        lda BLOCK + 5
        bne @block
        rts
langs_t: .byte 0
langs_s: .byte 0
name_from: .byte 0
entry_at: .byte 0
from_index: .byte 0
langs_names:
name_lang:  .byte "L.01", FILE_SUFFIX, 0, 0
name_saved: .byte "LANG", FILE_SUFFIX, 0
name_side:  .byte "SIDE", FILE_SUFFIX, 0

; --- one sector, as "ask", "stream" and "sector_here" of the menu do it ---------------------------------------------------------------
.proc langs_sector
        lda #0
        sta damaged
ask_:   lda track_want
        jsr send_byte
        lda sector_want
        ora #$a0                        ; only this one; not to be marked as sent: the file loader wants it from the drive, too
        ora damaged
        jsr send_byte
        lda #0
        sta SERIAL
        tax
:       bit SERIAL                      ; it answers "busy" at once
        bvc :+
        dex
        bne :-
fail_:  jmp langs_fail                  ; (src/side.s sends that elsewhere)
:       ldy #4                          ; up to 2.9 s
        sty patience
        ldx #0
        ldy #0
:       bit SERIAL
        bvs :+
idle_:  bit unused_place                ; (or jsr: src/side.s)
        inx
        bne :-
        iny
        bne :-
        dec patience
        bne :-
        beq fail_
:       lda #33
        sta burst
        lda #<BLOCK
        sta into
        lda #>BLOCK
        sta into+1
:       jsr langs_burst
        dec burst
        bne :-
        lda BLOCK + 4
        cmp #7
        bne bad
        lda BLOCK + 3
        cmp track_want
        bne bad
        lda BLOCK + 2
        cmp sector_want
        bne bad
        lda #0
        tay
:       eor BLOCK + 5,y
        iny
        bne :-
        cmp BLOCK + 261
        bne bad
        rts
bad:    lda #$80
        sta damaged
        inc langs_errors
        lda langs_errors
        cmp #16
        bcs :+
        jmp ask_
:       jmp langs_fail
.endproc

; --- eight bytes, the same as one_burst in globe.s, which may have been written over by now
.align $80
.proc langs_burst
        tsx
        stx stack
        ldx #7
        txs
        ldy #0
        ldx #DATA_LO
@burst: lda $d012
        and #7
        cmp #3
        bne @burst
        nop
        nop
        stx SERIAL
        dec a:unused_
        sty SERIAL
        nop
        nop
        stx SERIAL
        nop
        nop
        sty SERIAL
        lda #$47
        sta count
        nop
        nop
@byte:  lda SERIAL
        lsr
        lsr
        eor SERIAL
        lsr
        lsr
        dec count
        bit count
        eor SERIAL
        lsr
        lsr
        eor SERIAL
        pha
        eor a:unused_
        sta a:unused_
        bvs @byte
        .assert >* = >@byte, error, "the loop must not cross a page"
        ldx stack
        txs
        ldx #7
:       lda $0100,x
        sta (into),y
        iny
        dex
        bpl :-
        lda into
        clc
        adc #8
        sta into
        bcc :+
        inc into+1
:       rts
unused_: .byte 0
.endproc

track_want: .byte 0
sector_want: .byte 0
damaged: .byte 0
langs_errors: .byte 0
langs_end:
