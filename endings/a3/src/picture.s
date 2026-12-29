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
; program (FLI_CODE, 84 times the same with other numbers) is written by tools/assets.js.
;
; One frame:  line 46   the buffer with the music goes to the SID; the fine scroll is led so that no bad line comes before
;             line 63, 65  two interrupts, the second one on the exact cycle
;             66-234    the picture
;             235       music again; the player runs twice, for now and for line 46; then the main program has its turn
; So the SID is served in line 235 and in line 47 of the next frame: every 124 and 188 lines instead of 156. That is 2 ms off
; and not to be heard.
; ---------------------------------------------------------------------------
.include "a3.inc"
.importzp due, meanwhile
.import clear, card_wait, card_off, look_at_fire
.import unpack, no_work, music_step, sid_out, sfx, tune, rnd
.import text_lo, text_hi
.importzp fire, frames
.export picture
FLI_TOP    = 66                 ; line of the first sprites
BLACK_MODE = $78                ; bitmap and "extended colours" together: nothing but black
RATE       = 5                  ; frames for one picture of the turning hole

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
time:     .res 2                ; frames since it began
spread:   .res 21               ; how far every row is uncovered: characters to each side of the middle + 1
round:    .res 1                ; the radius, in characters
budget:   .res 1
at_row:   .res 1
open:     .res 1                ; <> 0: everything is uncovered
r2:       .res 2
d2:       .res 2
belly_n:  .res 1                ; next character of the turning hole
belly_src:.res 2
belly_ph: .res 1
face_at:  .res 2                ; where the face that is being changed goes on
face_on:  .res 1                ; <> 0: a change is running
face_now: .res 1                ; bit 0 eyes shut, bit 1 burping
face_want:.res 1
late:     .res 1                ; frames that came too late (for the tests)
wait:     .res 1
stars_on: .res 1                ; stars in the air
bob:      .res 1
bob_time: .res 2
bob_x:    .res 2                ; dots, 1/256 dots
bob_xh:   .res 2
bob_xf:   .res 2
bob_y:    .res 2
bob_yf:   .res 2
bob_vy:   .res 2
bob_vyf:  .res 2
bob_no:   .res 2                ; which of the six stars
letter:   .res 1
rounds:   .res 1
busy:     .res 1
landed:   .res 1
over:     .res 1                ; <> 0: it is over
end_of_story:
.export picture_late := late

.segment "CODE"
.proc picture                           ; the screen is off, everything black
        lda #0
        ldx #$1f
:       sta time,x                      ; (time, spread...)
        dex
        bpl :-
        ldx #end_of_story-shake-1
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
        lda #P_CALM
        jsr unpack
        lda #P_FLI
        jsr unpack
        lda #P_FLI_COLOURS
        jsr unpack
        lda #P_BELLY
        jsr unpack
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
        lda #P_TABLES_C                 ; where the card was
        jsr unpack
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
:       cmp frames
        beq :-
        lda frames
        cmp #2
        bcc :+
        inc late
:       lda #0
        sta frames
        lda open
        bne :+
        jsr uncover
        jmp main
:       inc time
        bne :+
        inc time+1
:       lda face_on                     ; there is time for one thing only
        bne face
        lda face_now
        cmp face_want
        beq calm
face:   jsr change_face
        jmp told
calm:   lda busy                        ; a letter comes in this frame: that is enough
        bne :+
        jsr turn_belly
:       jsr fly
told:   jsr tell
        lda over
        beq main
        rts
.endproc

.segment "PICTURECODE"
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
        ldx #0
        lda shake
        beq :+
        dec shake
        jsr rnd
        and #7
        tax
:       txa                             ; 38 columns: the border hides what the shaking leaves open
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

.segment "CODE"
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
        lda #BLACK_MODE | 7
        sta $d011
        next_irq 46, irq_top
        lda #1
        sta $d019
        jsr registers
        jsr look_at_fire
        inc frames
        cli                             ; the main program waits, but nothing else has to
        ldx #32                         ; for line 46
        jsr music_step
        ldx #0                          ; for the end of the next picture
        jsr music_step
        jmp leave
.endproc

.segment "PICTURECODE"
; ---- it opens like the iris of an old cartoon ----------------------------------------
MID_X = 20
MID_Y = 7
.proc uncover
        lda #36                         ; as much as there is time for: a character costs 4, a row 1
        sta budget
        ldx at_row
rows:   stx row
        stx at_row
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
        cpy #24
        bcs full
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
        ldx row
        lda #MID_X
        clc
        adc spread,x
        cmp #40
        bcs :+
        jsr cell
:       ldx row
        lda #MID_X
        sec
        sbc spread,x
        cmp #3
        bcc :+
        cmp #40
        bcs :+
        jsr cell
:       ldx row
        inc spread,x
        lda spread,x
        cmp #18                         ; everything where the sprites are: now they may shine
        bne :+
        jsr sprite_row
        lda budget
        sbc #12
        sta budget
:       lda budget
        sec
        sbc #8
        sta budget
        jpl more
        rts                             ; (the next frame goes on here)
full:
next:   dec budget
        ldx row
        dex
        jpl rows
        ldx #20
        stx at_row
        inc round
        lda round
        cmp #27
        bne :+
        lda #P_STARS
        jsr unpack
        lda #P_FACES                    ; his other faces: where the colours came from
        jsr unpack
        inc open
        lda #0
        sta frames
        sta late
:       rts
.endproc
.proc cell                              ; character A of "row": its colours, at last
        sta w
        ldx row
        clc
        lda row40_lo,x
        adc w
        sta q                           ; offset
        lda row40_hi,x
        adc #0
        sta q+1
        txa
        asl
        asl
        tax                             ; pair of lines
        .repeat 4, s
        lda q
        sta p
        clc
        adc #<(FLI_SOURCE + 840*s)
        sta fetch+1
        lda q+1
        adc #>(FLI_SOURCE + 840*s)
        sta fetch+2
        lda fli_matrix+s,x
        clc
        adc q+1
        sta p+1
        jsr fetch
        .endrepeat
        rts
fetch:  lda $ffff
        ldy #0
        sta (p),y
        rts
.endproc
.proc sprite_row                        ; the colours of the sprites behind "row"
        lda row
        asl
        asl
        sta w                           ; pair of lines
        adc #4
        sta n
        lda w                           ; * 5
        asl
        asl
        sta q
        lda #0
        rol
        sta q+1
        lda q
        clc
        adc w
        sta q
        bcc :+
        inc q+1
:       clc
        lda q
        adc #<under_colours
        sta q
        lda q+1
        adc #>under_colours
        sta q+1
pair:   ldx w
        lda fli_colour_lo,x
        sta p
        lda fli_colour_hi,x
        sta p+1
        ldx #0
:       txa
        tay
        lda (q),y
        ldy times5,x
        sta (p),y
        inx
        cpx #5
        bne :-
        clc
        lda q
        adc #5
        sta q
        bcc :+
        inc q+1
:       inc w
        lda w
        cmp n
        bne pair
        rts
.endproc

; ---- the hole goes on turning --------------------------------------------------------
PER_FRAME = (BELLY_CELLS + RATE - 1) / RATE
.proc turn_belly
        lda #ALL_RAM                    ; its pictures lie below the I/O chips
        sta $01
        lda #PER_FRAME
        ldx bob_time                    ; (slower while stars are flying)
        bne few
        ldx bob_time+1
        beq :+
few:    lda #PER_FRAME / 6
:       sta n
        ldx belly_n
        bne next
        ldy belly_ph                    ; the next picture begins
        iny
        cpy #BELLY_PHASES
        bcc :+
        ldy #0
:       sty belly_ph
        lda belly_lo,y
        sta belly_src
        lda belly_hi,y
        sta belly_src+1
next:   lda belly_src
        sta q
        lda belly_src+1
        sta q+1
loop:   lda belly_dest_lo,x
        sta p
        lda belly_dest_hi,x
        sta p+1
        ldy #7
        .repeat 8, i
        lda (q),y
        sta (p),y
        .if i < 7
        dey
        .endif
        .endrepeat
        clc
        lda q
        adc #8
        sta q
        bcc :+
        inc q+1
:       inx
        cpx #BELLY_CELLS
        beq done
        dec n
        beq :+
        jmp loop
done:   ldx #0
:       stx belly_n
        lda q
        sta belly_src
        lda q+1
        sta belly_src+1
        lda #ROM_OFF
        sta $01
        rts
.endproc

; ---- his face ------------------------------------------------------------------------
; The lists in "faces" say which bytes differ and what to flip in them, so doing it twice takes a face back.
.proc change_face
        lda face_on
        bne going
        lda face_now
        cmp face_want
        bne :+
        rts
:       eor face_want                   ; which one to flip first
        and face_now
        bne :+                          ; first take off what is on
        lda face_now
        eor face_want
:       cmp #2
        bcs :+
        sta face_on                     ; 1: eyes
        eor face_now
        sta face_now
        lda #<(FACES_AT + FACE_BLINK)
        ldx #>(FACES_AT + FACE_BLINK)
        bne :++
:       lda #2
        sta face_on
        eor face_now
        sta face_now
        lda #<FACES_AT
        ldx #>FACES_AT
:       sta face_at
        stx face_at+1
going:  lda #85                         ; bytes for each frame, more or less
        sta n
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
        sta w                           ; how many
        clc
        lda q
        adc #2
        sta q
        sta a1+1
        lda q+1
        adc #0
        sta a1+2
        lda q
        adc w
        sta a2+1
        lda a1+2
        adc #0
        sta a2+2
        lda a2+1
        clc
        adc w
        sta face_at
        lda a2+2
        adc #0
        sta face_at+1
        ldx w
        dex
:
a1:     ldy $ffff,x
        lda (p),y
a2:     eor $ffff,x
        sta (p),y
        dex
        cpx #$ff
        bne :-
        lda n
        sec
        sbc w
        bcc out
        sbc #6
        bcc out
        sta n
        jmp group
end:    sty face_on
out:    rts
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
