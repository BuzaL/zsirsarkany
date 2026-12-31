; ---------------------------------------------------------------------------
; The big picture: 320 x 168 single dots with two free colours for every 8 x 2 of them and a third one from sprites behind.
;
; "Hires FLI, every second line, on a layer of sprites." The VIC reads its colours only in a "bad line". Writing the right
; fine scroll into $D011 in cycle 14 of every second line makes that line a bad one too, so it reads new colours, this time
; from another video matrix ($D018). Its first three reads come too early and return nothing: that is the grey "FLI bug"
; on the left, which a black sprite covers. Behind the picture lie five sprites, twice as wide and twice as high, side by
; side, and below each other four times: wherever the bitmap has a 0, their dots show through. Their colours change
; every second line as well.
;
; Such a pair of lines leaves the processor 48 cycles (a bad line takes 40 to 43, six sprites take 12 and what goes with them): just enough
; for $D018, $D011, five colours and one or two more writes. These carry the sprites' next places and pointers. The
; program (FLI_CODE, 84 times the same with other numbers) is written by "make_fli" below.
;
; One frame:  line 46   the buffer with the music goes to the SID; the fine scroll is led so that no bad line comes before
;             line 63, 65  two interrupts, the second one on the exact cycle
;             66-234    the picture
;             235       music again; then the main program has its turn: at first what flies, in one go
;             268       the player runs twice, for line 235 and for line 46; then the main program goes on, all in all it has some
;                       3000 cycles. It does its work in small pieces until "time_left" says no: what comes first is in "main"
; So the SID is served in line 235 and in line 47 of the next frame: every 124 and 188 lines instead of 156. That is 2 ms off
; and not to be heard.
; ---------------------------------------------------------------------------
.include "a3.inc"
.importzp due, meanwhile
.import clear, card_wait, card_off, look_at_fire
.import star_small, star_big, star_col, star_row, star_ink, star_vx_lo, star_vx_hi, star_vy0_lo, star_vy0_hi
.import face_lists_lo, face_lists_hi, music_tick
.import unpack, no_work, music_step, sid_out, sfx, tune, rnd
.import text_lo, text_hi
.importzp fire, frames
.export picture
FLI_TOP    = 66                 ; line of the first sprites
BLACK_MODE = $78                ; bitmap and "extended colours" together: nothing but black
GAS_END    = GAS_W + 4          ; the last place of the cloud's front
; his faces, in the order in which his mouth opens
CALM  = 0
FULL  = 1                       ; he holds it back
BELCH = 2
AJAR  = 3
BLINK = 4

.segment "ZEROPAGE": zeropage
p:        .res 2
q:        .res 2
w:        .res 1
n:        .res 1
p1:       .res 2
p2:       .res 2
step:     .res 2                ; of the story
row:      .res 1
.segment "BSS"
shake:    .res 1                ; how long it still shakes
shaken:    .res 1                ; 0-7 dots to the right
time:     .res 2                ; frames, for everything that takes turns
spread:   .res 21               ; how far every row is uncovered: characters to each side of the middle + 1
round:    .res 1                ; the radius, in characters
at_row:   .res 1
row_set:  .res 1                ; <> 0: the addresses in "half_cell" are those of this row
open:     .res 1                ; <> 0: everything is uncovered
r2:       .res 2
d2:       .res 2
belly_n:  .res 1                ; next character of the turning hole
belly_src:.res 2
belly_ph: .res 1
face_at:  .res 2                ; where the face that is being changed goes on
face_on:  .res 1                ; <> 0: a change is running
face_now: .res 1                ; CALM ... BLINK
face_want:.res 1
roar:     .res 1                ; frames in which his mouth goes on opening and closing
shake_by: .res 1                ; how far it shakes: 1, 3 or 7
gas_front: .res 1               ; the cloud: how far its new colour has come, from the left
gas_ink:  .res 1
late:     .res 1                ; frames that came too late (for the tests)
wait:     .res 1
bob:      .res 1
star_steps: .res 1              ; steps that are left to them, 0: none in the air
star_next: .res 1               ; which one goes next
star_there: .res 1              ; <> 0: they have arrived
star_x:   .res BIG_STARS            ; dots - 64, 1/256 dots
star_xf:  .res BIG_STARS
star_y:   .res BIG_STARS
star_yf:  .res BIG_STARS
star_vy:  .res BIG_STARS
star_vyf: .res BIG_STARS
letter:   .res 1
slot_no:  .res 1
over:     .res 1                ; <> 0: it is over
end_of_story:
.export picture_late := late

.segment "PICTURECODE"
.proc picture                           ; the screen is off, everything black
        lda #0
        ldx #$1f
:       sta time,x                      ; (time, spread...)
        dex
        bpl :-
        ldx #end_of_story-shake-1
        .assert end_of_story-shake <= 128, error, "too much for this loop"
:       sta shake,x
        dex
        bpl :-
        lda #20
        sta at_row
        lda #<tale
        sta step
        lda #>tale
        sta step+1
        lda #<no_work
        sta meanwhile
        lda #>no_work
        sta meanwhile+1
        lda #GAS_END
        sta gas_front
        lda #P_SLOTS                    ; the program of the picture
        jsr unpack
        jsr make_fli
        lda #P_TABLES_C
        jsr unpack
        lda #P_CALM
        jsr unpack
        lda #P_FLI_COLOURS
        jsr unpack
        jsr first_belly
        lda #P_BELLY
        jsr unpack
        jsr make_stars
        jsr gas_word
        ; nothing is to be seen yet: every matrix black
        lda #>$4000
        ldx #32
        jsr clear
        ; the pointers of the sprites
        lda #COVER_SPRITE
        .repeat 8, s
        sta $43fd + s*$400
        .endrepeat
        jsr pointers
        lda #100                        ; the card has to be read
        jsr card_wait
        jsr card_off
        lda #MUSIC_WIN
        jsr tune
        ldx #0
        jsr music_step
        ldx #32
        jsr music_step
        jsr registers
        lda #0
        sta frames
        next_irq 46, irq_top
        lda #1
        sta $d01a
        sta $d019
        lda #BLACK_MODE | 7
        sta $d011
        cli

main:   lda frames                      ; ------------------ one round for every frame
        beq main
        cmp #2
        bcc :+
        inc late
:       lda #0
        sta frames
        lda open
        bne :++
:       jsr uncover
        lda open
        bne main
        jsr time_left
        bcc :-
        bcs main
:       inc time
        jsr fly                         ; (first, so that nobody sees a half of it)
        jsr tell
        lda over
        beq mouth
        rts
mouth:  ldx roar                        ; it flutters
        beq :++
        dec roar
        lda #BELCH
        cpx #1
        beq :+
        txa
        and #8
        cmp #8
        lda #BELCH
        adc #0                          ; (BELCH or AJAR)
:       sta face_want
:
work:   jsr time_left                   ; and then, as long as there is time: the face, the cloud, the hole
        bcs main
        ldx gas_front                   ; >= GAS_END: the cloud has its colour
        lda face_on
        bne :+
        lda face_now
        cmp face_want
        beq :++
:       cpx #GAS_END                    ; if both have something to do, they take turns, but only while it flutters
        bcs face
        lda roar
        beq face
        lda time
        and #1
        bne gas
face:   jsr change_face
        jmp work
:       cpx #GAS_END
        bcs :+
gas:    jsr gas_step
        jmp work
:       jsr turn_belly
        bne work
        jmp main
        .assert AJAR = BELCH + 1, error, "the mouth"
.endproc

; carry clear: there is still time in this frame for a small piece of work
.proc time_left
        lda $d011
        bmi yes
        lda $d012
        cmp #236
        bcs yes
        cmp #30
        rts
yes:    clc
        rts
.endproc

; Writes the picture's program. A stretch, 46 bytes, or 43 where the bad line comes by itself (every fourth):
;   lda # / sta $d018           the matrix of the coming pair of lines
;   lda # / sta $d011           (43) its fine scroll, or a free place
;   lda # / sta ....            a free place: the list in SLOTS_AT says what stands there
;   lda # / sta $d027 ...       five colours, filled in later ("sprite_row")
;   nop / lda # / sta $d011     (46) the fine scroll that makes a bad line, on the exact cycle; or nop / bit $02
.segment "PICTURECODE"
.proc make_fli
        lda #<FLI_CODE
        sta p
        lda #>FLI_CODE
        sta p+1
        lda #>$4000                     ; the first four of the eight matrices; after 21 pairs of lines the others
        sta w
        lda #21
        sta row
        ldx #0
        stx slot_no
        stx n
stretch: txa
        and #3
        asl
        asl
        ora w
        sta fli_matrix,x
        asl
        asl
        ora #8
        ldx #$18
        jsr chip
        lda n
        and #3
        bne :+
        jsr scroll
        jmp :++
:       jsr slot
:       jsr slot
        ldx n
        clc
        lda p
        adc #1
        sta fli_colour_lo,x
        lda p+1
        adc #0
        sta fli_colour_hi,x
        ldx #$27
:       lda #0
        jsr chip
        inx
        cpx #$2c
        bne :-
        lda #$ea
        jsr byte
        lda n
        and #3
        beq :+
        jsr scroll
        jmp :++
:       lda #$24
        jsr byte
        lda #2
        jsr byte
:       dec row
        bne :+
        lda #21
        sta row
        lda w
        eor #$10
        sta w
:       inc n
        ldx n
        cpx #PAIRS
        bne stretch
        lda #BLACK_MODE | 2
        ldx #$11
        jsr chip
        lda #$60
byte:   ldy #0
        sta (p),y
        lda #1
        bne further
scroll: lda n
        asl
        adc #FIRST_LINE
        and #7
        ora #$38
        ldx #$11
chip:   ldy #$d0                        ; lda #A, sta $d000+X; keeps X
store:  sty q+1
        ldy #1
        sta (p),y
        dey
        lda #$a9
        sta (p),y
        ldy #2
        lda #$8d
        sta (p),y
        iny
        txa
        sta (p),y
        iny
        lda q+1
        sta (p),y
        lda #5
further: clc
        adc p
        sta p
        bcc :+
        inc p+1
:       rts
slot:   ldy slot_no
        inc slot_no
        ldx SLOTS_AT + SLOTS,y
        lda SLOTS_AT + 2*SLOTS,y
        pha
        lda SLOTS_AT,y
        sta q
        pla
        tay
        lda q
        jmp store
.endproc

.proc pointers                           ; for the first two rows; the picture's program sets those of the others
        ldx #4
        ldy #UNDER_SPRITE + 4
:       tya
        .repeat 4, s
        sta $43f8 + s*$400,x
        .endrepeat
        adc #5
        .repeat 4, s
        sta $53f8 + s*$400,x
        .endrepeat
        dey
        dex
        bpl :-
        rts
.endproc

.proc registers                         ; everything that the picture needs at its beginning
        clc
        jsr pointers
        lda $dd00
        and #$fc
        ora #2                          ; $4000-$7FFF
        sta $dd00
        lda shake
        beq :+
        dec shake
        and #7                          ; (not at random: so it is the same every time)
        tax
        lda shaking,x
        and shake_by
        ldx shake
        cpx #14                         ; (it dies away)
        bcs :+
        lsr
:       tax                             ; 38 columns: the border hides what the shaking leaves open
        sta $d016
        stx shaken
        lda #FLI_TOP
        .repeat 6, k
        sta $d001 + 2*k
        .endrepeat
        clc
        .repeat 5, k                    ; 48, 96, 144, 192, 240
        lda #48 + 48*k
        adc shaken
        sta $d000 + 2*k
        .endrepeat
        lda #24
        adc shaken
        sta $d00a
        lda #0
        sta $d010
        sta $d01c
        sta $d020
        sta $d021
        sta $d02c
        lda #$3f
        sta $d015
        sta $d017                       ; twice as high
        lda #$1f
        sta $d01d                       ; twice as wide
        sta $d01b                       ; behind
        rts
.endproc

.segment "PICTURECODE"
; ---- the interrupts ----------------------------------------------------------------
.proc irq_top                           ; line 46
        enter_irq
        lda #1
        sta $d019
        ldx #32
        jsr sid_out
        ; $D011 still says 7: the next bad line would be 55
:       lda $d012
        cmp #54
        bcc :-
        lda #BLACK_MODE | 5             ; would be 61
        sta $d011
        lda #60
:       cmp $d012
        bne :-
        lda #BLACK_MODE | 3             ; 67: where the picture begins
        sta $d011
        next_irq 63, irq_first
        jmp leave
.endproc
leave:  pla
        sta $01
        pla
        tay
        pla
        tax
        pla
nmi:    rti
.export nmi, leave

.proc irq_first                         ; line 63: sets up a second interrupt that can only come during 2-cycle instructions
        enter_irq
        next_irq 65, irq_exact
        lda #1
        sta $d019
        tsx
        cli
        .repeat 60
        nop
        .endrepeat
.endproc
.proc irq_exact                         ; line 65, now at most one cycle off
        txs
        lda #>(shown-1)                 ; where the picture's program returns to
        pha
        lda #<(shown-1)
        pha
        ldx #5
:       dex
        bne :-
        nop
        nop
        nop
        nop
        lda $d012                       ; the last cycle: is it still this line or the next one?
        cmp $d012
        beq :+
:       jmp FLI_CODE                    ; begins in cycle 7 of line 66, always
shown:
        lda #1
        sta $d019
        ldx #0
        jsr sid_out
        lda #BLACK_MODE | $80 | 7       ; (and the upper bit of the next interrupt's line)
        sta $d011
        next_irq 268 - 256, irq_player
        lda #1
        sta $d019
        jsr registers
        jsr look_at_fire
        inc frames
        jmp leave
.endproc
.proc irq_player                        ; line 268
        enter_irq
        lda #BLACK_MODE | 7
        sta $d011
        next_irq 46, irq_top
        lda #1
        sta $d019
        cli                             ; the main program waits, but nothing else has to
        ldx #32                         ; for line 46
        jsr music_step
        ldx #0                          ; for the end of the next picture
        jsr music_step
        jmp leave
.endproc

.segment "PICTURECODE"
; ---- it opens like the iris of an old cartoon ----------------------------------------
; Its edge is soft: of the four pairs of lines of a character two come first, the other two when the circle is SOFT characters further; which ones
; changes from character to character, like a chessboard.
SOFT = 3
MID_X = 20
MID_Y = 7
.proc uncover
        ldx at_row
rows:   stx row
        stx at_row
        lda #0
        sta row_set
        txa
        sec
        sbc #MID_Y
        bcs :+
        eor #$ff
        adc #1
:       tay
        lda squares_lo,y                ; how far may this row go?
        sta d2
        lda squares_hi,y
        sta d2+1
more:   ldx row
        ldy spread,x
        cpy #24 + SOFT
        bcs full
        cpy #24
        bcs inside                      ; only what is still missing further in
        clc
        lda squares_lo,y
        adc d2
        sta q
        lda squares_hi,y
        adc d2+1
        sta q+1
        ldy round
        lda q
        cmp squares_lo,y
        lda q+1
        sbc squares_hi,y
        bcs next
inside: lda row_set
        bne :+
        jsr set_row
:       ldx row
        lda spread,x
        sta w
        clc                             ; to the right: the first half of this character, the second one of that SOFT further in
        adc #MID_X
        ldx #0
        jsr half_cell
        lda #MID_X
        sec
        sbc w
        ldx #0
        jsr half_cell
        lda w
        clc
        adc #MID_X - SOFT
        ldx #1
        jsr half_cell
        lda #MID_X + SOFT
        sec
        sbc w
        ldx #1
        jsr half_cell
        ldx row
        inc spread,x
        lda spread,x
        ldx #4                          ; everything where one of the sprites is: now it may shine
:       cmp when_open,x
        beq :+
        dex
        bpl :-
        bmi :++
:       jsr sprite_row
:       jsr time_left
        jcc more
        rts                             ; (the next frame goes on here)
full:
next:   ldx row
        dex
        jpl rows
        ldx #20
        stx at_row
        inc round
        lda round
        cmp #27 + SOFT + 1
        bne :+
        lda #P_FACES                    ; his other faces: where the colours came from
        jsr unpack
        inc open
        lda #0
        sta frames
        sta late
:       rts
.endproc
.proc half_cell                         ; column A of "row", half X: the colours of two of its pairs of lines, at last
        cmp #40                         ; (also what lies left of 0)
        bcs out
        cmp #3
        bcc out
        tay
        txa
        eor row
        sty n
        eor n
        lsr
        bcs odd
from0:  lda $ffff,y
to0:    sta $ffff,y
from2:  lda $ffff,y
to2:    sta $ffff,y
out:    rts
odd:
from1:  lda $ffff,y
to1:    sta $ffff,y
from3:  lda $ffff,y
to3:    sta $ffff,y
        rts
.endproc
.proc set_row                           ; the addresses for it
        inc row_set
        ldx row
        lda row40_lo,x
        sta half_cell::to0+1
        sta half_cell::to1+1
        sta half_cell::to2+1
        sta half_cell::to3+1
        sta p
        lda row40_hi,x
        sta p+1
        txa
        asl
        asl
        tax                             ; pair of lines (carry clear)
        lda fli_matrix,x
        adc p+1
        sta half_cell::to0+2
        lda fli_matrix+1,x
        adc p+1
        sta half_cell::to1+2
        lda fli_matrix+2,x
        adc p+1
        sta half_cell::to2+2
        lda fli_matrix+3,x
        adc p+1
        sta half_cell::to3+2
        lda p
        adc #<FLI_SOURCE
        sta half_cell::from0+1
        lda p+1
        adc #>FLI_SOURCE
        sta half_cell::from0+2
        clc
        lda p
        adc #<(FLI_SOURCE + 840)
        sta half_cell::from1+1
        lda p+1
        adc #>(FLI_SOURCE + 840)
        sta half_cell::from1+2
        clc
        lda p
        adc #<(FLI_SOURCE + 1680)
        sta half_cell::from2+1
        lda p+1
        adc #>(FLI_SOURCE + 1680)
        sta half_cell::from2+2
        clc
        lda p
        adc #<(FLI_SOURCE + 2520)
        sta half_cell::from3+1
        lda p+1
        adc #>(FLI_SOURCE + 2520)
        sta half_cell::from3+2
        rts
.endproc
when_open: .byte 18 + SOFT, 12 + SOFT, 6 + SOFT, 7 + SOFT, 13 + SOFT ; sprite K lies behind the characters 3 + 6 * K to 8 + 6 * K
        .assert MID_X = 20, error, "when_open"
.proc sprite_row                        ; the colours of sprite X behind "row"
        stx n
        lda row
        asl
        asl
        sta w                           ; pair of lines
        asl                             ; * 5, and the sprite
        asl
        sta q
        lda #0
        rol
        sta q+1
        lda q
        adc w                           ; (carry clear)
        bcc :+
        inc q+1
        clc
:       adc n
        bcc :+
        inc q+1
        clc
:       adc #<under_colours
        sta q
        lda q+1
        adc #>under_colours
        sta q+1
        ldy #0
pair:   ldx w
        lda fli_colour_lo,x
        sta p
        lda fli_colour_hi,x
        sta p+1
        lda (q),y
        sty p1
        ldx n
        ldy times5,x
        sta (p),y
        inc w
        lda p1
        clc
        adc #5
        tay
        cpy #20
        bne pair
        rts
.endproc

; ---- the hole goes on turning --------------------------------------------------------
.proc turn_belly                        ; one character of it; zero flag: there is nothing to do
        ldx belly_n
        bne next
        lda music_tick                  ; the next picture begins: three times round in every bar of the tune
        asl
        asl
        asl
        clc
        adc music_tick
        ror
        lsr
        lsr
        lsr
:       sec
        sbc #BELLY_PHASES
        bcs :-
        adc #BELLY_PHASES
        cmp belly_ph
        beq out
        sta belly_ph
        tay
        lda belly_lo,y
        sta belly_src
        lda belly_hi,y
        sta belly_src+1
next:   jsr belly_places
        ldy #7
:       lda (q),y
        sta (p),y
        dey
        bpl :-
        clc
        lda belly_src
        adc #8
        sta belly_src
        bcc :+
        inc belly_src+1
:       inx
        cpx #BELLY_CELLS
        bne :+
        ldx #0
:       stx belly_n
        lda #ROM_OFF
        sta $01
out:    rts
        .assert BELLY_PHASES = 6, error, "18 pictures in a bar"
.endproc
shaking: .byte 0, 6, 2, 7, 1, 5, 3, 7
.proc belly_places                      ; character X: in the bitmap (p), in the pictures (q); these lie below the I/O chips
        lda #ALL_RAM
        sta $01
        lda belly_src
        sta q
        lda belly_src+1
        sta q+1
        lda belly_dest_lo,x
        sta p
        lda belly_dest_hi,x
        sta p+1
        rts
.endproc
.proc first_belly                       ; the first of its pictures is in the bitmap: "behind" goes on from it
        lda #<BELLY_AT
        sta belly_src
        lda #>BELLY_AT
        sta belly_src+1
        ldx #0
next:   jsr belly_places
        ldy #7
:       lda (p),y
        sta (q),y
        dey
        bpl :-
        clc
        lda belly_src
        adc #8
        sta belly_src
        bcc :+
        inc belly_src+1
:       inx
        cpx #BELLY_CELLS
        bne next
        lda #ROM_OFF
        sta $01
        rts
.endproc

; ---- his face ------------------------------------------------------------------------
; The lists say which bytes differ between two faces and what to flip in them, so doing it twice takes it back: calm-full, full-belch,
; belch-ajar, calm-blink.
.proc change_face                       ; one group of a list, or the choice of the next one
        lda face_on
        bne group
        ldx face_now
        cpx #BLINK                      ; the eyes open first
        beq eyes
        lda face_want
        cmp #BLINK
        bne :+
        txa                             ; and shut last
        bne down
        lda #BLINK
        ldx #BLINK-1
        bne set
eyes:   dex
        lda #CALM
        beq set
:       cmp face_now
        bcc down
        inx                             ; his mouth opens a step
        txa
        dex
        bcs set
down:   dex
        txa
set:    sta face_now
        lda face_lists_lo,x
        sta face_at
        lda face_lists_hi,x
        sta face_at+1
        inc face_on
group:  lda face_at
        sta q
        lda face_at+1
        sta q+1
        ldy #0
        sty p
        lda (q),y
        beq end
        sta p+1
        iny
        lda (q),y
        sta w                           ; how many - 1
        clc
        lda q
        adc #2
        sta a1+1
        lda q+1
        adc #0
        sta a1+2
        lda a1+1
        sec
        adc w
        sta a2+1
        lda a1+2
        adc #0
        sta a2+2
        lda a2+1
        sec
        adc w
        sta face_at
        lda a2+2
        adc #0
        sta face_at+1
        ldx w
        ldy #0
        clc
:       tya                             ; (the places are given from one to the next, there is never a carry)
a1:     adc $ffff,x
        tay
        lda (p),y
a2:     eor $ffff,x
        sta (p),y
        dex
        bpl :-
        rts
end:    sty face_on
        rts
.endproc

.segment "HIGHCODE"
squares_lo: .repeat 65, i
        .byte <(i*i)
        .endrepeat
squares_hi: .repeat 65, i
        .byte >(i*i)
        .endrepeat
row40_lo: .repeat 25, i
        .byte <(i*40)
        .endrepeat
row40_hi: .repeat 25, i
        .byte >(i*40)
        .endrepeat
.export squares_lo, squares_hi, row40_lo, row40_hi
times5: .byte 0, 5, 10, 15, 20
belly_lo: .repeat 8, i
        .byte <(BELLY_AT + i*BELLY_CELLS*8)
        .endrepeat
belly_hi: .repeat 8, i
        .byte >(BELLY_AT + i*BELLY_CELLS*8)
        .endrepeat
.include "finale.s"
