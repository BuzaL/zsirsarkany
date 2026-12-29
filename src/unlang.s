; ---------------------------------------------------------------------------
; Unpacks one language. tools/langpack.js packs all of them together (build/languages.bin) and describes the format; it does
; the same steps in JavaScript.
;
; A language needs: the tables of its kind, its own piece, the piece of one similar language (its "parent"), the pictures of its
; script and their tables. Whoever includes this file has included build/unlang.inc (the numbers, and small tables that go with the
; code) and provides
;   cl_fetch    a routine that puts piece A to X + 256 * Y, from a ROM or from a disk; it may change A, X, Y
;   CL_WINDOW   $F00 bytes of RAM at the beginning of a page: the letters of both languages, one byte each; later the pictures
;   CL_MODEL    a page for the tables: CL_MODEL_SIZE bytes; CL_STREAM: CL_STREAM_SIZE bytes for the packed piece
;   zero page   p, q, r, u, bk, bc (pointers), tmp (4 bytes), count, save_x, column: what the game's main program has anyway
;   CL_LETTERS  the pictures of the 44 letters that every language has
;   cl_put_row  a macro that stores A, byte X (0-151) of the language's own letters
;   the places of the texts: texts, text_lo, text_hi, name_text, best_text; the numbers CH_SLOT, LETTER_SLOTS, EXTRA_LETTERS, CENTRED,
;               TEXT_COUNT, TEXT_BYTES (build/gfx.inc)
; "language_unpack" with A = number of the language does it all, interrupts may go on. The code changes itself: RAM only.
; ---------------------------------------------------------------------------
.scope unlang
CL_FONT   = CL_WINDOW + $480            ; the letters that every language has, behind them the pictures of the group
CL_PIX    = CL_FONT + CL_BASE
own_lo    = CL_WINDOW + $d00            ; where each text begins: of this language, and of its parent
own_hi    = own_lo + $80
par_lo    = own_lo + $100
par_hi    = own_lo + $180
flag      = own_lo                      ; (later) for each letter: $80 seen, 1 needed during a round, 2 uses the top row, 4 on the
list      = own_lo + $100               ; page with the names; then its character. The letters in their order
list2     = own_lo + $180
.assert <CL_WINDOW = 0 && <CL_MODEL = 0, error, "CL_WINDOW and CL_MODEL must begin with a page"
.assert CL_MESSAGES < 128, error, "more texts than places in own_lo"
SAME = 16
NEAR = 17

; zero page: whatever the main program does not need while the message is shown
dst    = p
from   = q
tab    = r
last   = u                              ; the last distance
kept   = bk
into   = bk                              ; (at the end) name_text, best_text
bitbuf = tmp
code   = tmp+1
index  = tmp+2
before = tmp+3                          ; the letter in front
length = bc
text_no = bc+1
at     = count                          ; 1: at the beginning of a text
fresh  = save_x                         ; the next letter that nobody has used
pixels = column                         ; bit 7: pictures, not texts
stop   = index                          ; END, or in a picture a number that never comes

.macro bit_to_carry                     ; the next bit; keeps A, X, Y
        asl bitbuf
        bne *+5
        jsr refill
.endmacro
.proc language_unpack                   ; A = its number
        ldx #$ff
        stx model
        inx
        stx pixels
        stx has_parent
@chain: sta chain,x                     ; first the parents
        inx
        tay
        lda cl_parent,y
        cmp #$ff
        bne @chain
        stx chain_n
        lda #<CL_WINDOW
        sta dst
        lda #>CL_WINDOW
        sta dst+1
@next:  dec chain_n
        ldx chain_n
        lda chain,x
        jsr piece
        jsr run
        ldx #0                          ; now it is the parent
:       lda own_lo,x
        sta par_lo,x
        inx
        bne :-
        inc has_parent
        lda chain_n
        bne @next

        lda par_lo                      ; its letters to the beginning of the window
        sta from
        lda par_hi
        sta from+1
        lda #<CL_WINDOW
        sta tab
        lda #>CL_WINDOW
        sta tab+1
        ldx #5
        ldy #0
:       lda (from),y
        sta (tab),y
        iny
        bne :-
        inc from+1
        inc tab+1
        dex
        bne :-

        ldy #0                          ; the pictures: the common letters come first
        ldx #2
        lda #<CL_LETTERS
        sta from
        lda #>CL_LETTERS
        sta from+1
        lda #>CL_FONT
        sta tab+1
        lda #<CL_FONT
        sta tab
@font:  lda (from),y
        lsr
        bcc :+
        ora #$80
:       eor #CL_KEY
        sta (tab),y
        iny
        bne @font
        inc from+1
        inc tab+1
        dex
        bne @font
        lda #<CL_PIX
        sta dst
        lda #>CL_PIX
        sta dst+1
        jsr first_letter                ; no further than to the last one that it needs
        ldx #CL_OWN - 1
        stx code
        ldx #0
@last:  lda (from),y
        cmp #CL_END
        beq @text
        cmp code
        bcc @letter
        sta code
@letter: iny
        bne @last
        inc from+1
        bne @last                       ; always
@text:  inx
        cpx #CL_MESSAGES
        bne @letter
        lda code
        clc
        adc #1
        jsr picture_of
        lda tab
        sta limit
        lda tab+1
        sta limit+1
        lda CL_STREAM                   ; which list of pictures
        lsr
        lsr
        lsr
        lsr
        clc
        adc #CL_PICTURES
        jsr piece
        lda #$80
        sta pixels
        jsr run
        jsr order
        jsr codes
        jmp write
.endproc

.proc piece                             ; number A to CL_STREAM, and the tables it needs
        ldx #0
        ldy #>CL_STREAM
        jsr cl_fetch
        lda CL_STREAM
        and #15
        cmp model                       ; a language and its parent often have the same tables
        beq same
        sta model
        clc
        adc #CL_MODELS
        ldx #0
        ldy #>CL_MODEL
        jsr cl_fetch
        ldx #CL_CLASSES + 2 - 1         ; the places of the tables count from its beginning
:       lda CL_MODEL + CL_CLASSES + 2,x
        clc
        adc #>CL_MODEL
        sta CL_MODEL + CL_CLASSES + 2,x
        dex
        bpl :-
same:   lda CL_STREAM+1
        sta fresh
        lda #<(CL_STREAM + 2)
        sta next_byte+1
        lda #>(CL_STREAM + 2)
        sta next_byte+2
        lda #$80
        sta bitbuf
        rts
.endproc

.proc run                               ; unpacks the piece to dst
        lda #0
        sta text_no
        sta at
        sta before
        lda #CL_NEW                     ; pictures: no number means the end of anything
        ldx #<enough                    ; but there is a limit, which is looked at each time
        ldy #>enough
        bit pixels
        bmi :+
        lda #CL_END
        sta before
        jsr begins
        lda #CL_END
        ldx #<one
        ldy #>one
:       sta stop
        stx next+1
        sty next+2
next:   jmp one
one:    ldx before                      ; the table depends on the letter in front
        cpx #CL_OWN
        bcc :+
        ldx #CL_OWN
:       ldy cl_class,x
        lda CL_MODEL,y                  ; here "symbol" stands once more: this is where the time goes
        sta tab
        lda CL_MODEL + CL_CLASSES + 2,y
        sta tab+1
        ldy #0
        tya
@bit:   bit_to_carry
        rol
        cmp (tab),y
        bcc @found
        sbc (tab),y
        iny
        iny
        bne @bit
@found: iny                             ; (carry is clear)
        adc (tab),y
        tay
        lda (tab),y
        cmp #CL_NEW
        bcs special
        ldy #0                          ; and here "put"
        sty at
        sta (dst),y
        sta before
        inc dst
        bne :+
        inc dst+1
:       cmp stop
        bne next
ended:  jsr text_begins                 ; that was the end of a text
        lda text_no
        cmp #CL_MESSAGES
        bne next
        rts
enough: lda dst                         ; so many pictures, and no more
        cmp limit
        lda dst+1
        sbc limit+1
        bcc one
out:    rts
special:
        bne :+
        lda fresh
        inc fresh
        bne put_it                      ; always
:       sbc #CL_ESC                     ; carry is set
        bne copy
        lda #8
        jsr number
put_it: ldy #0
        sty at
        sta (dst),y
        sta before
        inc dst
        bne :+
        inc dst+1
:       cmp stop
        beq ended
        jmp next
copy:   tax                             ; X = 1...: so many letters once more
        lda len_from-1,x
        sta length
        lda len_bits-1,x
        beq :+
        jsr number
        clc
        adc length
        sta length
:       lda #CL_CLASSES
        clc
        adc at
        tax
        jsr symbol                      ; from how far back?
        cmp #SAME
        beq go
        bcs near
        tax
        lda #1
        sta last
        lda #0
        sta last+1
        inx
        bne @first
@bit:   bit_to_carry
        rol last
        rol last+1
@first: dex
        bne @bit
        jmp go
near:   lda #3
        jsr number
        cmp #4
        bcs @more
        sbc #4 - 1                      ; carry is clear: 4 to 1 less
        clc
        adc last
        sta last
        bcs go
        dec last+1
        bcc go
@more:  sbc #3                          ; 1 to 4 more
        clc
        adc last
        sta last
        bcc go
        inc last+1
go:     sec
        lda dst
        sbc last
        sta from
        lda dst+1
        sbc last+1
        sta from+1
        lda last                        ; (the beginning of a text changes it)
        sta kept
        lda last+1
        sta kept+1
        ldy #0
@copy:  lda (from),y
        sta (dst),y
        iny
        cmp stop
        beq @end_of_text
        cpy length
        bne @copy
        jsr onward
        lda #0
        sta at
        lda kept
        sta last
        lda kept+1
        sta last+1
        jmp next
@end_of_text:                           ; in the middle of it, or at its end
        jsr onward
        ldy #0
        lda length
        bne :+
        jmp ended
:       jsr text_begins
        ldy #0
        beq @copy                       ; always
onward: sta before                      ; dst and from move on by Y, so much less is left
        tya
        clc
        adc dst
        sta dst
        bcc :+
        inc dst+1
        clc
:       tya
        adc from
        sta from
        bcc :+
        inc from+1
:       sty code
        lda length
        sec
        sbc code
        sta length
        rts
.endproc

.proc put
text_begins:                            ; one more text begins: the "last" distance is that to the same one of the parent
        inc text_no
begins: ldx text_no
        lda #1
        sta at
        lda dst
        sta own_lo,x
        lda dst+1
        sta own_hi,x
        lda has_parent
        beq out
        sec
        lda dst
        sbc par_lo,x
        sta last
        lda dst+1
        sbc par_hi,x
        sta last+1
out:    rts
.endproc
begins = put::begins
text_begins = put::text_begins

.proc symbol                            ; X = which table; see "table" in langpack.js
        lda CL_MODEL,x
        sta tab
        lda CL_MODEL + CL_CLASSES + 2,x
        sta tab+1
        ldy #0
        tya
@bit:   bit_to_carry
        rol
        cmp (tab),y                     ; is it one of the codes of this length?
        bcc @found
        sbc (tab),y
        iny
        iny
        bne @bit
@found: iny                             ; (carry is clear)
        adc (tab),y
        tay
        lda (tab),y
        rts
.endproc
.proc number                            ; A = so many bits -> A
        tax
        lda #0
:       bit_to_carry
        rol
        dex
        bne :-
        rts
.endproc
refill: sta kept_a                      ; keeps A, X, Y
next_byte: lda CL_STREAM                ; carry is set here: the end marker goes in again at the right
        inc next_byte+1
        bne :+
        inc next_byte+2
:       rol
        sta bitbuf
        lda kept_a
        rts

; ---- which letter gets which character: in the order of their first use, those of a round first, then those with a top row
.proc order
        ldx #0
        txa
:       sta flag,x
        inx
        bne :-
        stx letters_n
        stx text_no
        jsr first_letter
next:   lda (from),y                    ; (Y = 0)
        cmp #CL_END
        bcc skip
        beq over
        tax
        lda flag,x
        bne seen
        txa
        ldy letters_n
        sta list,y
        inc letters_n
        jsr picture_of
        lda (tab),y                     ; the first row
        cmp #CL_KEY                     ; (0)
        beq :+
        lda #2
        .byte $2c
:       lda #0
        ora #$80
seen:   sta code
        ldy text_no
        lda cl_flags,y
        and #5
        ora code
        sta flag,x
        ldy #0
skip:   inc from
        bne next
        inc from+1
        bne next                        ; always
over:   inc text_no
        lda text_no
        cmp #CL_MESSAGES
        bne skip
        ldx letters_n
        cpx #LETTER_SLOTS + 1
        bcc out
        ldx #0
        stx index                       ; from the first letter on
        stx length
        lda #1
        tay
        jsr pass
        lda #3
        ldy #2
        jsr pass
        lda #3
        ldy #0
        jsr pass
        jsr back
        ldx letters_n
        cpx #LETTER_SLOTS + EXTRA_LETTERS + 1
        bcc out
        lda #LETTER_SLOTS               ; too many: those that replace Latin letters must not be on the page with the names
        sta index
        sta length
        lda #4
        tay
        jsr pass
        lda #4
        ldy #0
        jsr pass
back:   ldx letters_n
:       lda list2-1,x
        sta list-1,x
        dex
        bne :-
out:    rts
pass:   sta code                        ; from "index" on: all whose flags, masked by A, are Y go to list2
        sty before
        ldy index
@next:  ldx list,y
        lda flag,x
        and code
        cmp before
        bne :+
        txa
        ldx length
        sta list2,x
        inc length
:       iny
        cpy letters_n
        bne @next
        rts
.endproc
first_letter:                           ; from = the first letter of the language, Y = 0
        lda #<CL_WINDOW
        sta from
        lda #>CL_WINDOW
        sta from+1
        ldy #0
        rts

.proc picture_of                        ; tab = the picture of letter A, Y = 0; keeps X
        sec
        sbc #CL_OWN - CL_BASE / 8
common: ldy #0                          ; (the letters that every language has lie in front of them, from 0 on)
        sty tab+1
        asl
        rol tab+1
        asl
        rol tab+1
        asl
        rol tab+1
        clc
        adc #<CL_FONT
        sta tab
        lda tab+1
        adc #>CL_FONT
        sta tab+1
        rts
.endproc
.proc row                               ; A = row Y of it
        lda (tab),y
        eor #CL_KEY
        asl
        adc #0
        rts
.endproc

; ---- flag = the character of each letter; the letters that are always there; those behind the texts ---------------------------------
.proc codes
        lda #7                          ; rows
        sta rows
        ldx #0
next:   stx text_no
        cpx letters_n
        bcs @none
        ldy list,x
        cpx #LETTER_SLOTS
        bcs behind
        txa
        adc #CH_SLOT                    ; carry is clear
        sta flag,y
        tya
        jsr picture_of
        jmp slot
@none:  cpx #LETTER_SLOTS
        bcs done
        lda #$ff                        ; empty
        sta tab+1
slot:   lda text_no
        asl
        asl
        asl
        tax
        ldy #0
:       lda tab+1
        cmp #$ff
        lda #0
        bcs @put
        jsr row
@put:   cl_put_row
        inx
        iny
        cpy #8
        bne :-
        beq on
behind: lda flag,y
        and #2
        beq :+
        lda #8
        sta rows
:       txa
        sbc #LETTER_SLOTS + EXTRA_LETTERS       ; carry is set
        bcs @latin
        eor #$ff                        ; EXTRA_LETTERS ... 1
        adc #1
        bne :+
@latin: tax
        lda spare,x
:       sta flag,y
on:     ldx text_no
        inx
        bne next
done:   rts
.endproc

; ---- the texts to their places ----------------------------------------------------------------------------------------------------------
.proc write
        jsr first_letter
        sty text_no
        lda #<texts
        sta dst
        lda #>texts
        sta dst+1
        lda #<name_text
        sta into
        lda #>name_text
        sta into+1
next:   jsr measure                     ; length = letters of this text
        ldx text_no
        cpx #TEXT_COUNT
        bcs titles
        lda dst
        sta text_lo,x
        lda dst+1
        sta text_hi,x
        lda cl_flags,x
        and #8
        beq :+
        lda #40
        sec
        sbc length
        lsr
        beq :+                          ; blanks in front: only their number
        pha
        lda #CENTRED
        jsr out
        pla
        jsr out
:       ldy #0                          ; ("translate", but quicker)
@letter: lda (from),y
        beq :++
        cmp #CL_OWN
        bcs :+
        adc #64
        bne :++                         ; always
:       tax
        lda flag,x
:       sta (dst),y
        iny
        cpy length
        bne @letter
        dey
        ora #$80                        ; the last one
        sta (dst),y
        tya
        sec
        adc dst
        sta dst
        bcc :+
        inc dst+1
:       jsr skip
        jmp next
titles: ldy #23                         ; the two that have places of their own
        lda #0
:       sta (into),y
        dey
        bpl :-
        lda #24
        sec
        sbc length
        lsr
        tax
        ldy #0
        lda length
        beq @end
:       jsr translate
        sty index
        sta code
        txa
        tay
        lda code
        and #$7f
        sta (into),y
        inx
        ldy index
        cpy length
        bne :-
@end:   ldy #23
        lda (into),y
        ora #$80
        sta (into),y
        lda #<best_text
        sta into
        lda #>best_text
        sta into+1
        jsr skip
        cmp #CL_MESSAGES
        beq :+
        jmp next

:       lda #0                          ; nothing behind the texts
        jsr out
        lda dst
        cmp #<(texts + TEXT_BYTES)
        bne :-
        lda dst+1
        cmp #>(texts + TEXT_BYTES)
        bne :-
        lda #<(texts + TEXT_BYTES - 1)       ; and at the very end the letters, the first one last
        sta dst
        lda #>(texts + TEXT_BYTES - 1)
        sta dst+1
        lda letters_n
        sec
        sbc #LETTER_SLOTS + EXTRA_LETTERS
        bcs :+
        lda #0
:       sta length                      ; so many replace Latin ones
        asl
        asl
        asl
        asl
        ora rows
        ldy #0
        sta (dst),y
        ldx #LETTER_SLOTS
@own:   cpx letters_n
        bcs @latin
        lda list,x
        jsr picture_of
        jsr letter_down
        inx
        bne @own
@latin: ldx #0
:       cpx length
        beq @done
        lda spare,x                     ; the Latin ones themselves
        sec
        sbc #65
        jsr picture_of::common
        jsr letter_down
        inx
        bne :-
@done:  rts
letter_down:                            ; its last "rows" rows below dst; keeps X
        lda dst
        sec
        sbc rows
        sta dst
        bcs :+
        dec dst+1
:       lda #8                          ; from = the row that goes to dst + 0
        sec
        sbc rows
        clc
        adc tab
        sta tab
        bcc :+
        inc tab+1
:       ldy #0
:       jsr row
        sta (dst),y
        iny
        cpy rows
        bne :-
        rts
out:    sty index
        ldy #0
        sta (dst),y
        ldy index
        inc dst
        bne :+
        inc dst+1
:       rts
translate:                              ; letter Y of the text as the game needs it; Y + 1
        lda (from),y
        beq :++
        cmp #CL_OWN
        bcs :+
        adc #64
        bne :++
:       stx code
        tax
        lda flag,x
        ldx code
:       iny
        cpy length
        bne :+
        ora #$80                        ; the last one
:       rts
measure: ldy #$ff
:       iny
        lda (from),y
        cmp #CL_END
        bne :-
        sty length
        rts
skip:   lda from                        ; the next text
        sec
        adc length
        sta from
        bcc :+
        inc from+1
:       inc text_no
        lda text_no
        rts
.endproc

len_from: .byte 2, 3, 4, 5, 6, 7, 8, 9, 10, 18, 34
len_bits: .byte 0, 0, 0, 0, 0, 0, 0, 0, 3, 4, 7
spare:  .byte CL_SPARE
        cl_tables
limit:  .res 2
chain:  .res 6
kept_a: .res 1
chain_n: .res 1
has_parent: .res 1
letters_n: .res 1
rows:   .res 1
model:  .res 1
.endscope
