; ---------------------------------------------------------------------------
; The end of the language menu on the disk: brings the chosen language out of the file LANGUAGES, which holds all of them
; (tools/langpack.js), and leaves it where the game takes it from (take_texts in src/game/texts.s). Included by globe.s.
;
; Only the blocks with the pieces of this one language are read, about nine of 140, each to the place that it would have if the whole
; file were in memory. The file lies on whole tracks (tools/d64.js), so the place of a block can be computed, and the blocks of a
; track are read in the order in which they pass the head. Every block names the next one, too: if that is not what we expect,
; somebody has copied the files to another disk, and we follow the blocks from the first one on.
; A drive that does not run our program: the KERNAL loads the whole file.
;
; This part waits behind the I/O chips until it is needed; then nothing of the menu is needed any more, and it goes to LANGS_RUN.
; ---------------------------------------------------------------------------
INTERLEAVE = 8                         ; sectors from one block to the next, no multiple of 3 or 7 (tools/d64.js reads this line)
GAP        = 6                          ; so many sectors pass while one is sent and put away
PER_TRACK  = 21
LANGS_WAIT = $d000
LANGS_RUN  = $9000                      ; up to $9fff: below the BASIC ROM, above the whole file
WHOLE      = $0400                      ; the file, when the KERNAL loads it
.assert WHOLE + LANGS_BYTES <= LANGS_RUN, error, "LANGUAGES is too long for the KERNAL's way"
unused_place = $0100
.include "ready.inc"
; where the game looks (src/game/texts.s)
LEFT_NUMBER = $03fd                     ; for the films between the laps (src/film/film.inc)
LEFT_MARK   = $0300                     ; the mark, then the last 16 bytes of the letters
LEFT_FRONT  = $0375                     ; their first 136
FRONT       = $03fd - LEFT_FRONT
LEFT_TITLES = $c800                     ; the loader puts them into the stack page at the very end, "leave" in fastload.s
.assert FRONT = 136, error

.segment "ZP" : zeropage
; places that the menu no longer uses
u      = s
bk     = tp
bc     = land_text
save_x = leaving
column = turn
place  = from                           ; and "to"
dest   = top                            ; and "open"
size   = land_is                        ; and "land_pos"
.segment "CODE"
CL_WINDOW  = $a000
CL_MODEL   = $af00
CL_STREAM  = $b200
.assert CL_MODEL_SIZE <= CL_STREAM - CL_MODEL && CL_STREAM + CL_STREAM_SIZE <= BLOCK, error, "too little room for the pieces"
texts      = $0400
text_lo    = $b800                      ; (the game makes its own)
text_hi    = $b880
needed     = passing + $20              ; for each block of the file: <> 0 = to be read
passing    = $ba00                      ; for each sector of a track: the block that has to be read there, + 1
.assert BLOCK + 5 + 256 <= text_lo, error
own        = $b900                      ; the language's own letters
name_text  = LEFT_TITLES
best_text  = LEFT_TITLES + 24
cl_fetch   = langs_fetch
CL_LETTERS = common_letters
.macro cl_put_row
        sta own,x
.endmacro

.segment "LANGS"
        .assert * = LANGS_RUN, error
        jmp langs_fast
        .assert * = LANGS_SLOW, error, "fastload.s jumps here"
        jmp langs_slow
langs_number: .byte 0
.include "unlang.s"

; Where can a language be? In a file of its own, ready to be copied (LANG.1: the first language, LANG.2: the second, LANG.3: the last other
; one that has been chosen, see src/side.s), or in LANGUAGES with all the others. That file may lie on the other side of the disk: then
; SIDE is loaded, asks for it and goes on from here.
langs_fast:                             ; our program is in the drive
        jsr which_ready
        jsr find_file
        bcs all_fast
        jsr read_file
        jsr spread
        bcc langs_ready
all_fast:   ldx #name_all - langs_names
        jsr find_file
        bcs other_side
        jsr read_pieces
        jsr unpack_it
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
        jsr which_ready
        jsr langs_load
        bcs @all
        jsr spread
        bcc @ready
@all:   ldx #name_all - langs_names
        jsr langs_load
        bcs @side
        cpx #<(WHOLE + LANGS_BYTES)     ; LOAD does not notice when a file breaks off
        bne @no
        cpy #>(WHOLE + LANGS_BYTES)
        beq @unpack
        bne @no
@side:
        ldx #name_side - langs_names
        jsr langs_load
        bcs @no
        sei
        lda #$35
        sta $01
        jmp SIDE_SLOW
@unpack: jsr unpack_slowly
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
unpack_slowly:
        sei
        lda #$35
        sta $01
        jsr unpack_it
        lda #$37
        sta $01
        cli
        rts

which_ready:                            ; X = the name of the file that may have it ready
        ldx langs_number
        cpx #2
        bcc :+
        ldx #2
:       txa
        clc
        adc #'1'
        sta name_ready + 5
        ldx #name_ready - langs_names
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

; --- the ready file at READY to where the game looks. Carry: that is another language, or it is broken ---
spread: lda #<READY
        sta place
        lda #>READY
        sta place+1
        ldx #>READY_SIZE
        ldy #0
        lda #READY_SEED
:       eor (place),y
        iny
        bne :-
        inc place+1
        dex
        bne :-
:       eor (place),y
        iny
        cpy #<READY_SIZE
        bne :-
        cmp #0
        sec
        bne @no
        lda READY
        cmp langs_number
        sec
        bne @no
        sta LEFT_NUMBER
        ldx #19
:       lda READY + 1,x
        sta LEFT_MARK,x
        dex
        bpl :-
        ldx #FRONT - 1
:       lda READY + 21,x
        sta LEFT_FRONT,x
        dex
        cpx #$ff
        bne :-
        inx
:       .repeat 4, i
        lda READY + 21 + FRONT + i * 255,x
        sta texts + i * 255,x
        .endrepeat
        inx
        cpx #255
        bne :-
        ldx #47
:       lda READY + 21 + FRONT + 1020,x
        sta LEFT_TITLES,x
        dex
        bpl :-
        inx
        stx langs_todo
        clc
@no:    rts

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
name_ready: .byte "LANG.1", FILE_SUFFIX, 0
name_all: .byte "LANGUAGES", FILE_SUFFIX, 0
name_side: .byte "SIDE", FILE_SUFFIX, 0

unpack_it:
        ldx #0                          ; the tables of the pictures, which everybody needs, came with the menu
:       lda langs_tables,x
        sta WHOLE + LANGS_TABLES_AT,x
        inx
        cpx #LANGS_TABLES_SIZE
        bne :-
        lda langs_number
        jsr unlang::language_unpack
        ldx #FRONT - 1
:       lda own,x
        sta LEFT_FRONT,x
        dex
        cpx #$ff
        bne :-
        lda langs_number
        sta LEFT_NUMBER
        ldx #3
:       lda langs_mark,x
        sta LEFT_MARK,x
        dex
        bpl :-
        ldx #LETTER_SLOTS * 8 - FRONT - 1
:       lda own + FRONT,x
        sta LEFT_MARK + 4,x
        dex
        bpl :-
        inx
        stx langs_todo
        rts

; --- piece A to X + 256 * Y; all of them are in memory now ------------------------------------------------------------------------
.proc langs_fetch
        stx dest
        sty dest+1
        jsr piece_at
        clc
        lda place
        adc #<WHOLE
        sta place
        lda place+1
        adc #>WHOLE
        sta place+1
        ldy #0
        ldx size+1
        beq rest
:       lda (place),y
        sta (dest),y
        iny
        bne :-
        inc place+1
        inc dest+1
        dex
        bne :-
rest:   cpy size
        beq :+
        lda (place),y
        sta (dest),y
        iny
        bne rest
:       rts
.endproc
piece_at:                               ; place = where piece A begins in the file, size
        asl
        tax
        lda langs_index,x
        sta place
        lda langs_index+1,x
        sta place+1
        lda langs_index+2,x
        sec
        sbc place
        sta size
        lda langs_index+3,x
        sbc place+1
        sta size+1
        rts
; --- the blocks with the pieces that the language needs -------------------------------------------------------------------------------
.proc read_pieces
        ldx #0
        txa
:       sta needed,x
        inx
        bne :-
        ldx langs_number
        jsr of_language
        ldx langs_number
        lda unlang::cl_parent,x
        cmp #$ff
        beq :+
        tax
        jsr of_language
:       ldx langs_number                ; its pictures
        lda langs_kind,x
        lsr
        lsr
        lsr
        lsr
        clc
        adc #CL_PICTURES
        jsr mark
        lda #0
        sta track_no
track_: lda langs_t           ; what do we need from this track?
        clc
        adc track_no
        sta track_want
        ldx #PER_TRACK - 1
        lda #0
        sta found_
:       sta passing,x
        dex
        bpl :-
        ldx track_no
        lda times_21,x
        tax                             ; block
        ldy #0                          ; its sector
:       lda needed,x
        beq :+
        inc found_
        txa
        clc
        adc #1
        sta passing,y
:       inx
        tya
        clc
        adc #INTERLEAVE
        cmp #PER_TRACK
        bcc :+
        sbc #PER_TRACK
:       tay
        bne :---                        ; back at sector 0: all 21
        lda found_
        beq done
        lda #0
        sta sector_want
next:   lda sector_want                 ; the first one that comes by after a short while
        clc
        adc #GAP
        cmp #PER_TRACK
        bcc :+
        sbc #PER_TRACK
:       tax
:       lda passing,x
        bne :+
        inx
        cpx #PER_TRACK
        bne :-
        ldx #0
        beq :-
:       stx sector_want
        sec
        sbc #1
        sta block_here
        lda #0
        sta passing,x
        jsr langs_sector
        ldx block_here                  ; does it name the next one as it should? (The last one names none)
        inx
        cpx #LANGS_BLOCKS
        beq :++
        txa
        ldx #$ff
:       inx
        sec
        sbc #PER_TRACK
        bcs :-
        eor #$ff                        ; how many are missing to the next track
        sta tmp
        stx tmp+1
        lda langs_t
        clc
        adc tmp+1
        cmp BLOCK + 5
        bne follow
        lda tmp                         ; 20 - the number within the track, so count from sector 0 backwards
        clc
        adc #1
        tax
        lda #0
@back:  sec
        sbc #INTERLEAVE
        bcs @on
        adc #PER_TRACK
@on:    dex
        bne @back
        cmp BLOCK + 6
        bne follow
:       jsr put_away
        dec found_
        beq done
        jmp next
done:   inc track_no
        lda track_no
        cmp #(LANGS_BLOCKS + PER_TRACK - 1) / PER_TRACK
        beq :+
        jmp track_
:       rts
follow: lda #0                          ; another disk: one block after the other
        sta block_here
        lda langs_t
        ldx langs_s
:       sta track_want
        stx sector_want
        jsr langs_sector
        ldx block_here
        lda needed,x
        beq :+
        jsr put_away
:       inc block_here
        ldx block_here
        cpx #LANGS_BLOCKS
        beq :+
        ldx BLOCK + 6
        lda BLOCK + 5
        bne :--
        jmp langs_fail                  ; it ends too early
:       rts
of_language:                            ; the piece of language X, and its tables
        txa
        pha
        jsr mark
        pla
        tax
        lda langs_kind,x
        and #15
        clc
        adc #CL_MODELS
mark:   jsr piece_at                    ; the blocks of piece A
        lda place                       ; the file begins with its address
        clc
        adc #2
        sta place
        bcc :+
        inc place+1
:       ldx #0
:       lda place
        sec
        sbc #254
        tay
        lda place+1
        sbc #0
        bcc :+
        sty place
        sta place+1
        inx
        bne :-
:       lda size                        ; bytes from the beginning of block X on
        clc
        adc place
        sta size
        bcc :+
        inc size+1
:       lda #1
        sta needed,x
        inx
        lda size
        sec
        sbc #254
        tay
        lda size+1
        sbc #0
        sty size
        sta size+1
        bcc :+
        ora size
        bne :-
:       rts
.endproc
times_21: .repeat 8, i
        .byte i * PER_TRACK
        .endrepeat

.proc put_away                          ; BLOCK is block block_here: to its place
        lda #<(WHOLE - 2)
        sta dest
        lda #>(WHOLE - 2)
        sta dest+1
        ldx block_here
        beq :+++
:       lda dest
        clc
        adc #254
        sta dest
        bcc :+
        inc dest+1
:       dex
        bne :--
:       ldy #0
:       lda BLOCK + 7,y
        sta (dest),y
        iny
        cpy #254
        bne :-
        rts
.endproc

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

block_here: .byte 0
track_no: .byte 0                       ; of the file
found_: .byte 0                         ; blocks still to be read from this track
track_want: .byte 0
sector_want: .byte 0
damaged: .byte 0
langs_errors: .byte 0
langs_mark: .byte LANGS_MARK
common_letters: .incbin "langs-font.bin"
langs_tables: .incbin "languages.bin", LANGS_TABLES_AT, LANGS_TABLES_SIZE
langs_kind: .byte LANGS_KIND
langs_index: .incbin "languages.bin", 0, (CL_ITEMS + 1) * 2
langs_end:
