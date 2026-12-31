; ---------------------------------------------------------------------------
; The first scene: the dragon flees, thinks again, and eats the black hole. A hires bitmap with the hole (eight pictures of its
; turning), and in front of it the dragon: two sprites at first, later a body of up to 12 and a head of 8, which moves by itself.
; What happens when is written in script.s.
;
; One frame:  line 26   all sprite registers for the coming picture
;             60, 216   music (156 lines apart, exactly half a frame)
;             between   the sprites are used again further down: head once, body once or twice
; from line 248 the main program: first everything in the bitmap, then the story and the next places
; ---------------------------------------------------------------------------
.include "a3.inc"
.importzp fire, frames, due, meanwhile
.import look_at_fire, clear
.import unpack, no_work, music_step, sid_out, sfx, tune, rnd, leave, nmi
.import text_lo, text_hi, slim_tail, slim_head, slim_turn, hole_row20_lo, hole_row20_hi, hole_map
.import squares_lo, squares_hi, row40_lo, row40_hi
.import iris_path, iris_rows, iris_dots
.export stage, scene_late
CRUMBS   = 12
STARS    = 20                   ; half of them move in every frame
BX = 0                          ; the five springs: body, head, belly
BY = 1
HX = 2
HY = 3
SQ = 4
SPRINGS  = 5
SLIM = 0                        ; modes
ONE  = 1
TWO  = 2
HELD = 3                        ; "one" from the spare sprites, while the others are being replaced

.segment "ZEROPAGE": zeropage
s:        .res 2
d:        .res 2
m:        .res 2
t:        .res 4
lh:       .res 1                ; lines where sprites are used again: head, body, body
lb:       .res 1
lc:       .res 1
.segment "STAGEBSS"
vars:
scene_late: .res 1
mode:     .res 1
scene_over: .res 1
top_done: .res 1
clock:    .res 1                ; frames
; --- springs: place (8.8), speed, where they are drawn to
pos_lo:   .res SPRINGS
pos_hi:   .res SPRINGS
vel_lo:   .res SPRINGS
vel_hi:   .res SPRINGS
goal:     .res SPRINGS
; --- how he looks
pose:     .res 1                ; slim: 0 to the left, 1-3 turning, 4 to the right
mouth:    .res 1                ; slim: 1 = open
head:     .res 1                ; HEAD_...
flap_on:  .res 1                ; frames for each beat of the wings
flap_t:   .res 1
flap:     .res 1
hover:    .res 1                ; <> 0: goes up and down a little
quake:    .res 1
flash:    .res 1                ; growing: changes between two modes
flash_to: .res 1
flash_from: .res 1
; --- the registers of the next picture
n_reg:
n_x:      .res 8
n_y:      .res 8
n_ptr:    .res 8
n_col:    .res 8
n_msb:    .res 1
n_on:     .res 1
n_multi:  .res 1
n_shared: .res 1
n_scroll: .res 1
n_mode:   .res 1
n_lines:  .res 3
n_ptr2:   .res 12               ; second row of head (4) and body (4), third row of the body
c_ptr2:   .res 12               ; the same for the picture being shown
c_mode:   .res 1
; --- hole
phase:    .res 1
cell:     .res 1
alive:    .res HOLE_CELLS
bite_on:  .res 1                ; rows left
bite_c:   .res 1
bite_r:   .res 1
bite_at:  .res 2
slurp:    .res 1                ; the column that is swallowed next + 1, 0 = none
slurp_r:  .res 1                ; and the row
; --- small things
cr_t:     .res CRUMBS           ; age, 0 = none
cr_xl:    .res CRUMBS
cr_xh:    .res CRUMBS
cr_yl:    .res CRUMBS
cr_yh:    .res CRUMBS
cr_ul:    .res CRUMBS           ; speed
cr_uh:    .res CRUMBS
cr_vl:    .res CRUMBS
cr_vh:    .res CRUMBS
cr_m:     .res CRUMBS           ; dots that are lit, 0 = none
cr_al:    .res CRUMBS
cr_ah:    .res CRUMBS
cr_bl:    .res CRUMBS
cr_bh:    .res CRUMBS
pull_x:   .res 1                ; where they are drawn to (dots / 2, line)
pull_y:   .res 1
pull_far: .res 1                ; 1 = the hole draws them, 0 = his mouth
drip:     .res 1                ; <> 0: he loses drops all the time
sky_on:   .res 1
sky_v:    .res 1                ; speed: 0 slower and slower until they stand (the hole stands, too)
sky_ease: .res 1                ; how far that is
; --- the story
pause:    .res 1
load_want:.res 1                ; piece + 1 to be unpacked in the background
load_busy:.res 1
word:     .res 2                ; the letters still to be flipped
word_c:   .res 1
word_r:   .res 1
word_col: .res 1
last_id:  .res 1
last_c:   .res 1
last_r:   .res 1
cloud_n:  .res 1                ; rows still to come
cloud_x:  .res 1                ; <> 0: away with it
iris:     .res 1                ; <> 0: closing, frames + 1
iris_r:   .res 1                ; radius + IRIS_BIAS
iris_n:   .res 1                ; which step comes next
iris_t:   .res 1                ; frames since the last one
star_xl:  .res STARS
star_xh:  .res STARS
star_m:   .res STARS
star_al:  .res STARS
star_ah:  .res STARS
vars_end:
.assert vars_end - vars < 1024, error, "too much"

.segment "HIGHCODE"
star_y:   .byte 4, 9, 13, 18, 22, 26, 31, 35, 7, 29, 157, 162, 166, 171, 175, 180, 184, 189, 193, 197
star_v:   .byte 60, 20, 110, 35, 190, 25, 80, 45, 140, 55, 30, 170, 65, 25, 95, 210, 40, 120, 28, 75
bits2:    .byte $c0, $30, $0c, $03
bits1:    .byte $80, $40, $20, $10, $08, $04, $02, $01
hovering: .repeat 32, i
          .byte (((i .mod 16) * (16 - (i .mod 16))) / 26) ^ ((i / 16) * $ff)
          .endrepeat
head_dx:  .byte 0, 32, 50, 32            ; the head's place on the body, by mode
head_dy:  .byte 0, <-17, <-23, <-17
spring_k: .byte 3, 4, 3, 3, 3           ; how stiff: distance / 2^k
spring_f: .byte 2, 3, 2, 2, 3           ; and how soon at rest: speed / 2^k

; ================================================================ set up
.segment "CODE"
.proc stage
        lda #>vars                      ; (round them lies nothing yet that matters)
        ldx #>(vars_end - vars) + 2
        jsr clear
        lda #<no_work
        sta meanwhile
        lda #>no_work
        sta meanwhile+1
        lda #P_ONE
        jsr unpack
        lda #P_SLIM
        jsr unpack
        lda #P_CLOUD
        jsr unpack
        lda #P_HOLE
        jsr unpack
        lda #P_TABLES_A
        jsr unpack
        jsr mirror
        jsr hole_tables
        jsr line_table
        ldx #STARS-1                    ; stars
:       jsr rnd
        and #127
        sta star_xh,x
        dex
        bpl :-
        ldx #HOLE_CELLS-1
        lda #1
:       sta alive,x
        dex
        bpl :-
        jsr canvas
        lda #<script
        sta tale_at
        lda #>script
        sta tale_at+1
        lda #1
        sta sky_on
        sta hover
        rts
.endproc

.proc mirror                            ; the slim one to the left: every sprite the other way round
        lda #<SLIM_AT
        sta s
        lda #>SLIM_AT
        sta s+1
        lda #<(SLIM_AT + SLIM_LEFT*64)
        sta d
        lda #>(SLIM_AT + SLIM_LEFT*64)
        sta d+1
        lda #SLIM_MIRROR
        sta t+3
sprite: ldy #62
line:   ldx #2                          ; three bytes: the last one becomes the first
byte:   lda (s),y
        sta t
        txa
        pha
        ldx #4                          ; four dots
:       lda t
        lsr t
        lsr t
        and #3
        asl t+1
        asl t+1
        ora t+1
        sta t+1
        dex
        bne :-
        pla
        tax
        sty t+2
        tya
        clc
        adc other,x
        tay
        lda t+1
        sta (d),y
        ldy t+2
        dey
        dex
        bpl byte
        tya
        bpl line
        ldx #2                          ; 64 bytes further, both
:       clc
        lda s,x
        adc #64
        sta s,x
        bcc :+
        inc s+1,x
:       dex
        dex
        bpl :--
        dec t+3
        bne sprite
        rts
other:  .byte 2, 0, <-2
        .assert d = s + 2, error, "s and d must be neighbours"
.endproc

; What the program must know of every character of the hole, from a map with one bit for each of 20 x 14: its place in the bitmap and in the
; matrix, and which one stands where (hole_index, 255: none)
.proc hole_tables
        ldx #5
:       lda first,x
        sta s,x
        dex
        bpl :-
        ldx #0                          ; number of the character
        stx t+2                         ; and how far in the map
        lda #$80
        sta t
        lda #HOLE_ROWS
        sta t+1
row:    ldy #0
column: asl t                           ; the next bit
        bne :+
        stx t+3
        ldx t+2
        inc t+2
        lda hole_map,x
        ldx t+3
        sec
        rol
        sta t
:       lda #$ff
        bcc none
        lda d
        sta hole_dest_lo,x
        lda d+1
        sta hole_dest_hi,x
        tya
        clc
        adc m
        sta hole_attr_lo,x
        lda m+1
        adc #0
        sta hole_attr_hi,x
        txa
        inx
none:   sta (s),y
        clc
        lda d
        adc #8
        sta d
        bcc :+
        inc d+1
:       iny
        cpy #20
        bne column
        stx t+3
        ldx #4                          ; the next row
:       clc
        lda s,x
        adc row_s,x
        sta s,x
        bcc :+
        inc s+1,x
:       dex
        dex
        bpl :--
        ldx t+3
        dec t+1
        bne row
        rts
first:  .addr hole_index, BITMAP + HOLE_ROW*320 + HOLE_COL*8, MATRIX + HOLE_ROW*40 + HOLE_COL
row_s:  .byte 20, 0, 160, 0, 40
        .assert d = s + 2 && m = s + 4, error, "s, d and m must be neighbours"
.endproc

.proc line_table
        lda #<BITMAP
        sta d
        lda #>BITMAP
        sta d+1
        ldx #0
:       lda d
        sta LINE_LO,x
        lda d+1
        sta LINE_HI,x
        inc d
        bne :+
        inc d+1
:       inx
        txa
        and #7
        bne :+
        clc
        lda d
        adc #<312
        sta d
        lda d+1
        adc #>312
        sta d+1
:       cpx #200
        bne :---
        rts
.endproc

.proc canvas                            ; empty bitmap, colours, the hole
        lda #>BITMAP
        ldx #32
        jsr clear
        ldx #24
rows:   lda row40_lo,x
        sta d
        lda row40_hi,x
        ora #>MATRIX
        sta d+1
        jsr sky_colour
        ldy #39
:       sta (d),y
        dey
        bpl :-
        dex
        bpl rows
        ldx #0
:       lda hole_attr_lo,x
        sta d
        lda hole_attr_hi,x
        sta d+1
        lda hole_colour,x
        ldy #0
        sta (d),y
        inx
        cpx #HOLE_CELLS
        bne :-
        lda #$ff
        ldx #0
:       .repeat 4, i
        sta MASK + i*256,x
        .endrepeat
        inx
        bne :-
        lda #HOLE_CELLS                 ; draw it as a whole
        jmp turn_cells
.endproc
sky_colour:                             ; of row X
        lda #$70
        cpx #5
        bcs :+
        lda #$f0
:       cpx #19
        bcc :+
        lda #$c0
:       rts

; ================================================================ one run
.export play_stage
.proc play_stage
        lda #P_TABLES_B                 ; where the card was
        jsr unpack
        sei
        lda $dd00
        and #$fc
        ora #2
        sta $dd00
        lda #$08
        sta $d018
        lda #0
        sta $d017
        sta $d01d
        sta $d01b
        sta $d015
        lda #11
        sta $d025
        jsr springs
        jsr look
        next_irq 26, irq_top
        lda #1
        sta $d01a
        sta $d019
        lda #$3b
        sta $d011
        lda #0
        sta frames
        sta due
        lda #<work
        sta meanwhile
        lda #>work
        sta meanwhile+1
        cli
loop:   lda due
        bpl :+
        lsr due
        jsr work
:       lda load_want
        beq :+
        ldx #0
        stx load_want
        jsr load
:       lda scene_over
        beq loop
        rts
.endproc

.proc load                              ; A = piece + 1, or $ff: put the present sprites aside
        cmp #$ff
        beq aside
        tax
        dex
        txa
        jsr unpack
        lda #0
        sta load_busy
        rts
aside:  ldx #0
        lda #<($4000 + HOLD_SPRITE*64)
        sta d
        lda #>($4000 + HOLD_SPRITE*64)
        sta d+1
next:   lda n_ptr+4,x                   ; body: two rows of three, head: eight
        cpx #3
        bcc :+
        lda n_ptr2+4-3,x
        cpx #6
        bcc :+
        lda n_ptr-6,x
        cpx #10
        bcc :+
        lda n_ptr2-10,x
:       pha                             ; * 64
        lsr
        lsr
        ora #>$4000
        sta s+1
        pla
        ror
        ror
        ror
        and #$c0
        sta s
        ldy #62
:       lda (s),y
        sta (d),y
        lda due                         ; the show goes on
        bpl :+
        lsr due
        sty t+3
        txa
        pha
        lda s
        pha
        lda s+1
        pha
        lda d
        pha
        lda d+1
        pha
        tya
        pha
        jsr work
        pla
        tay
        pla
        sta d+1
        pla
        sta d
        pla
        sta s+1
        pla
        sta s
        pla
        tax
:       dey
        bpl :--
        clc
        lda d
        adc #64
        sta d
        bcc :+
        inc d+1
:       inx
        cpx #14
        bne next
        lda #HELD
        sta mode
        lda #0
        sta load_busy
        rts
.endproc

.proc work                              ; ---------------- one frame of the main program
        lda frames
        cmp #2
        bcc :+
        inc scene_late
:       lda #0
        sta frames
        sta top_done
:       lda $d011                       ; nothing is drawn before the beam has left the picture
        bmi :+
        lda $d012
        cmp #248
        bcc :-
:       inc clock
        jsr crumbs_off
        jsr sky
        lda bite_on
        beq :+
        jsr bite_rows
        jmp :++
:       jsr hole_turns
:       jsr slurping
        jsr crumbs_move
        jsr words
        jsr clouds
        lda iris
        beq :+
        jsr closing
:       lda top_done                    ; the registers for the coming picture have been taken?
        beq :-
        jsr story
        jsr springs
        jmp look
.endproc

; ================================================================ interrupts
.proc irq_top                           ; line 26
        enter_irq
        ldx #7
        ldy #14
:       lda n_x,x
        sta $d000,y
        lda n_y,x
        sta $d001,y
        lda n_col,x
        sta $d027,x
        lda n_ptr,x
        sta MATRIX+$3f8,x
        dey
        dey
        dex
        bpl :-
        lda n_msb
        sta $d010
        lda n_on
        sta $d015
        lda n_multi
        sta $d01c
        lda n_shared
        sta $d026
        lda n_scroll
        sta $d016
        ldx #11
:       lda n_ptr2,x
        sta c_ptr2,x
        dex
        bpl :-
        lda n_mode
        sta c_mode
        lda n_lines
        sta lh
        lda n_lines+1
        sta lb
        lda n_lines+2
        sta lc
        lda #1
        sta top_done
        next_irq 60, irq_music_a
        lda #1
        sta $d019
        jmp leave
.endproc

.proc irq_music_a                       ; line 60
        enter_irq
        ldx #0
        jsr sid_out
        lda c_mode
        beq :+
        sec
        lda lh
        sbc #3
        sta $d012
        lda #<irq_head
        sta $fffe
        lda #>irq_head
        sta $ffff
        jmp :++
:       next_irq 216, irq_music_b
:       lda #1
        sta $d019
        cli                             ; the sprites cannot wait for the music
        ldx #32
        jsr music_step
        jmp leave
.endproc
.proc irq_music_b                       ; line 216
        enter_irq
        ldx #32
        jsr sid_out
        jsr look_at_fire
        inc frames
        inc iris_t
        lda #$80
        sta due
        next_irq 26, irq_top
        lda #1
        sta $d019
        cli
        ldx #0
        jsr music_step
        jmp leave
.endproc

; A sprite reads its pointer in every line. In its last line there is just time to change it; a new sprite begins in the
; next line if its place has been changed before. That line must not be a bad line: "look" sees to it.
.macro again first, line, pointers      ; four sprites
        lda line
        .repeat 4, k
        sta $d001 + 2*(first + k)
        .endrepeat
        ldx c_ptr2 + pointers
        ldy c_ptr2 + pointers + 1
:       lda $d012
        cmp line
        bcc :-
        stx MATRIX+$3f8 + first
        sty MATRIX+$3f9 + first
        lda c_ptr2 + pointers + 2
        sta MATRIX+$3fa + first
        lda c_ptr2 + pointers + 3
        sta MATRIX+$3fb + first
.endmacro
.proc irq_head
        enter_irq
        again 0, lh, 0
        sec
        lda lb
        sbc #3
        sta $d012
        lda #<irq_body
        sta $fffe
        lda #>irq_body
        sta $ffff
        lda #1
        sta $d019
        jmp leave
.endproc
.proc irq_body
        enter_irq
        again 4, lb, 4
        lda #1                          ; below the wing
        sta $d02b
        sta $d02c
        lda c_mode
        cmp #TWO
        bne :+
        sec
        lda lc
        sbc #3
        sta $d012
        lda #<irq_belly
        sta $fffe
        lda #>irq_belly
        sta $ffff
        lda #1
        sta $d019
        jmp leave
:       next_irq 216, irq_music_b
        lda #1
        sta $d019
        jmp leave
.endproc
.proc irq_belly
        enter_irq
        again 4, lc, 8
        next_irq 216, irq_music_b
        lda #1
        sta $d019
        jmp leave
.endproc

; ================================================================ the dragon
.proc springs                           ; place, speed: like a weight on a spring
        ldx #SPRINGS-1
next:   sec                             ; distance
        lda #0
        sbc pos_lo,x
        sta t
        lda goal,x
        cpx #BY
        bne :+
        ldy hover
        beq :+
        lda clock
        lsr
        and #31
        tay
        lda goal,x
        clc
        adc hovering,y
:       sta t+2
        lda t                           ; (the borrow of the low byte)
        beq :+
        sec
        lda t+2
        sbc #1
        sta t+2
:       sec
        lda t+2
        sbc pos_hi,x
        sta t+1
        ldy spring_k,x
:       lda t+1
        cmp #$80
        ror t+1
        ror t
        dey
        bne :-
        clc
        lda vel_lo,x
        adc t
        sta vel_lo,x
        sta t
        lda vel_hi,x
        adc t+1
        sta vel_hi,x
        sta t+1
        ldy spring_f,x
:       lda t+1
        cmp #$80
        ror t+1
        ror t
        dey
        bne :-
        sec
        lda vel_lo,x
        sbc t
        sta vel_lo,x
        lda vel_hi,x
        sbc t+1
        sta vel_hi,x
        clc
        lda pos_lo,x
        adc vel_lo,x
        sta pos_lo,x
        lda pos_hi,x
        adc vel_hi,x
        sta pos_hi,x
        dex
        jpl next
        rts
.endproc

.proc look                              ; everything about the sprites of the next picture
        inc flap_t
        lda flap_t
        cmp flap_on
        bcc :+
        lda #0
        sta flap_t
        lda flap
        eor #1
        sta flap
:       ldx #0                          ; the picture shakes
        lda quake
        beq :+
        dec quake
        jsr rnd
        and #3
        tax
        lda quake
        cmp #20
        bcc :+
        jsr rnd
        and #7
        tax
:       stx t+3
        txa
        sta n_scroll                    ; 38 columns
        lda flash                       ; growing: now one, now the other
        beq :+++
        dec flash
        lda flash_to
        ldx flash
        beq :+
        txa
        and #4
        beq :+
        lda flash_from
        bpl :++
:       lda flash_to
:       sta mode
:       lda mode
        sta n_mode
        jne fat
; --- slim: two sprites
        ldx #7
        lda #0
:       sta n_ptr,x
        dex
        bpl :-
        lda pos_hi+BX
        clc
        adc t+3
        sta n_x
        clc
        adc #24
        sta n_x+1
        lda #0
        rol
        asl
        sta n_msb
        lda pos_hi+BY
        sta n_y
        sta n_y+1
        lda #5
        sta n_col
        sta n_col+1
        lda #3
        sta n_on
        lda #$ff
        sta n_multi
        lda #1
        sta n_shared
        lda clock                       ; wings: 0 1 2 1
        lsr
        lsr
        ldx flap_on
        cpx #4
        bcc :+
        lsr
:       and #3
        tay
        lda pose
        beq left
        cmp #4
        beq right
        asl                             ; turning
        tax
        lda slim_turn-2,x
        sta n_ptr
        lda slim_turn-1,x
        sta n_ptr+1
        rts
left:   lda slim_tail+4,y
        sta n_ptr+1
        ldx mouth
        lda slim_head+2,x
        sta n_ptr
        rts
right:  lda slim_tail,y
        sta n_ptr
        ldx mouth
        lda slim_head,x
        sta n_ptr+1
        rts

; --- fat: a body of 3 x 2 or 4 x 3 and a head
fat:    lda #5
        sta n_shared
        lda #$fc                        ; the black ones of the head are of single dots
        sta n_multi
        lda #0
        sta n_msb
        sta n_col
        sta n_col+1
        lda #1
        sta n_col+2
        sta n_col+3
        sta n_col+6
        sta n_col+7
        lda #7
        sta n_col+4
        sta n_col+5
        ldx #$ff
        lda mode
        cmp #TWO
        beq :+
        ldx #$7f
:       stx n_on
        lda pos_hi+BX                   ; body
        clc
        adc t+3
        sta t
        lda #0
        adc #0
        sta t+1
        ldx #0
:       lda t
        sta n_x+4,x
        lda t+1
        beq :+
        lda n_msb
        ora bit4,x
        sta n_msb
:       clc
        lda t
        adc #24
        sta t
        bcc :+
        inc t+1
:       inx
        cpx #4
        bne :---
        lda pos_hi+BY
        ldx mode
        jsr quiet_line
        sta t+2
        .repeat 4, k
        sta n_y+4+k
        .endrepeat
        clc
        adc #21
        sta n_lines+1
        adc #21
        sta n_lines+2
        ldx mode                        ; head
        clc
        lda pos_hi+HY
        bmi :+
        cmp #11                         ; (not too low: its second row must begin well before the body's)
        bcc :+
        lda #11
        clc
:       adc head_dy,x
        clc
        adc t+2
        ldx #ONE
        jsr quiet_line
        sta n_y
        sta n_y+1
        sta n_y+2
        sta n_y+3
        clc
        adc #21
        sta n_lines
        ldy #0
        ldx mode
        lda pos_hi+HX
        bpl :+
        dey
:       clc
        adc head_dx,x
        bcc :+
        iny
:       sty t+1
        clc
        adc pos_hi+BX
        bcc :+
        inc t+1
        clc
:       adc t+3
        bcc :+
        inc t+1
:       sta n_x
        sta n_x+2
        clc
        adc #24
        sta n_x+1
        sta n_x+3
        lda t+1
        adc #0
        lsr
        bcc :+
        lda #%1010
        ora n_msb
        sta n_msb
:       lda t+1
        lsr
        bcc :+
        lda #%0101
        ora n_msb
        sta n_msb
:       lda mode
        cmp #HELD
        jeq held
        ldx #0                          ; set "one" or "two"
        ldy #0
        lda mode
        cmp #ONE
        beq :+
        ldx #64
        ldy #HEADS*8
:       stx t
        tya                             ; head * 8
        sta t+1
        lda head
        asl
        asl
        asl
        adc t+1
        tay
        .repeat 4, k
        lda head_frames + (k & 1) + (k & 2) * 2, y
        sta n_ptr + k
        lda head_frames + 2 + (k & 1) + (k & 2) * 2, y
        sta n_ptr2 + k
        .endrepeat
        lda pos_hi+SQ                   ; the belly
        ldy #BODY_REST
        clc
        adc #8
        cmp #6
        bcs :+
        ldy #BODY_TALL
:       cmp #10
        bcc :+
        ldy #BODY_MID
:       cmp #12
        bcc :+
        ldy #BODY_WIDE
:       tya
        asl
        asl
        asl
        asl
        adc t
        tay
        .repeat 4, k
        lda body_frames + k, y
        sta n_ptr + 4 + k
        lda body_frames + 4 + k, y
        sta n_ptr2 + 4 + k
        lda body_frames + 8 + k, y
        sta n_ptr2 + 8 + k
        .endrepeat
        lda t                           ; the wing beats by itself
        lsr
        lsr
        lsr
        lsr
        sta t
        lda flap
        asl
        adc t
        tay
        lda wing_frames,y
        sta n_ptr+4
        lda wing_frames+1,y
        sta n_ptr+5
        rts
held:   ldx #2
:       txa
        clc
        adc #HOLD_SPRITE
        sta n_ptr+4,x
        adc #3
        sta n_ptr2+4,x
        dex
        bpl :-
        ldx #3
:       txa
        clc
        adc #HOLD_SPRITE+6
        sta n_ptr,x
        adc #4
        sta n_ptr2,x
        dex
        bpl :-
        rts
bit4:   .byte $10, $20, $40, $80
.endproc

.proc quiet_line                        ; A = line of a sprite whose pointer changes 21 (and with X = TWO also 42) lines below:
        sta t                           ; moved down by one if that were a bad line
        and #7
        cmp #6
        beq more
        cpx #TWO
        bne :+
        cmp #1
        beq more
:       lda t
        rts
more:   lda t
        clc
        adc #1
        rts
.endproc

; ================================================================ the hole
PER_FRAME = 20
.proc hole_turns
        lda #PER_FRAME
.endproc
.proc turn_cells                        ; A = how many
        sta t
        lda #ALL_RAM
        sta $01
        ldx cell
next:   lda alive,x
        beq skip
        jsr one_cell
skip:   inx
        cpx #HOLE_CELLS
        bcc :+
        lda phase
        adc #0
        and #HOLE_PHASES-1
        sta phase
        ldx #0
:       dec t
        bne next
        stx cell
        lda #ROM_OFF
        sta $01
        rts
.endproc
.proc one_cell                          ; character X: the present picture where it has not been eaten
        txa
        ldy #0
        sty t+1
        asl
        asl
        rol t+1
        asl
        rol t+1
        sta m
        sta s
        lda t+1
        ora #>MASK
        sta m+1
        ldy phase
        clc
        lda s
        adc phase_lo,y
        sta s
        lda t+1
        adc phase_hi,y
        sta s+1
        lda hole_dest_lo,x
        sta d
        lda hole_dest_hi,x
        sta d+1
        ldy #7
        .repeat 8, i
        lda (s),y
        and (m),y
        sta (d),y
        .if i < 7
        dey
        .endif
        .endrepeat
        rts
phase_lo: .repeat ::HOLE_PHASES, i
        .byte <(HOLE_AT + i*HOLE_CELLS*8)
        .endrepeat
phase_hi: .repeat ::HOLE_PHASES, i
        .byte >(HOLE_AT + i*HOLE_CELLS*8)
        .endrepeat
.endproc

.proc bite_rows                         ; two of the six rows of a bite for every frame
        jsr :+
:       lda bite_on
        bne :+
        rts
:       dec bite_on
        ldy bite_r
        inc bite_r
        cpy #14
        bcs all_out
        ldx #0
col:    stx t+2
        txa
        clc
        adc bite_c
        cmp #20
        bcs out                         ; (left of it: 255 and so on)
        adc hole_row20_lo,y             ; number in the 20 x 14 characters
        sta t
        lda hole_row20_hi,y
        adc #>hole_index
        sta s+1
        lda #<hole_index
        sta s
        sty t+1
        ldy t
        lda (s),y
        ldy t+1
        cmp #$ff
        beq out
        tax
        tya
        pha
        jsr gnaw
        pla
        tay
out:    lda #8
        jsr further
        ldx t+2
        inx
        cpx #6
        bne col
        rts
all_out: lda #48
further: clc
        adc bite_at
        sta bite_at
        bcc :+
        inc bite_at+1
:       rts
.endproc
.proc gnaw                              ; character X: take off what the shape at bite_at says
        lda alive,x
        beq out
        lda bite_at
        sta s
        lda bite_at+1
        sta s+1
        txa
        ldy #0
        sty t+3
        asl
        asl
        rol t+3
        asl
        rol t+3
        sta m
        lda t+3
        ora #>MASK
        sta m+1
        lda hole_dest_lo,x
        sta d
        lda hole_dest_hi,x
        sta d+1
        lda #0
        sta t+3
        ldy #7
:       lda (s),y
        and (m),y
        sta (m),y
        pha
        ora t+3
        sta t+3
        pla
        and (d),y
        sta (d),y
        dey
        bpl :-
        lda t+3
        sta alive,x                     ; 0: nothing left
        lda hole_attr_lo,x              ; black behind it
        sta d
        lda hole_attr_hi,x
        sta d+1
        iny
        lda (d),y
        and #$f0
        sta (d),y
out:    rts
.endproc

.proc slurping                          ; the rest goes down like a noodle, column by column, the far end first
        lda slurp
        beq out
        lda #5                          ; places for each frame
        sta t+3
next:   ldy slurp_r
        clc
        lda hole_row20_lo,y
        adc #<(hole_index - 1)
        sta s
        lda hole_row20_hi,y
        adc #>(hole_index - 1)
        sta s+1
        ldy slurp
        lda (s),y
        cmp #$ff
        beq eaten
        tax
        lda alive,x
        beq eaten
        lda #0
        sta alive,x
        lda hole_dest_lo,x
        sta d
        lda hole_dest_hi,x
        sta d+1
        lda #0
        ldy #7
:       sta (d),y
        dey
        bpl :-
        lda hole_attr_lo,x              ; a crumb from there
        sta d
        lda hole_attr_hi,x
        and #3
        sta d+1
        jsr crumb_from_cell
eaten:  dec slurp_r
        bpl :+
        lda #HOLE_ROWS-1
        sta slurp_r
        dec slurp
        beq out
:       dec t+3
        bne next
out:    rts
.endproc

; ================================================================ crumbs and drops
.proc crumb_from_cell                   ; d = row * 40 + column
        ldy #0
loop:   lda d+1
        bne sub
        lda d
        cmp #40
        bcc done
sub:    iny
        sec
        lda d
        sbc #40
        sta d
        bcs loop
        dec d+1
        bcc loop
done:   asl                             ; (A = column)
        asl
        sta t+1
        tya
        asl
        asl
        asl
        sta t+2
        jmp new_crumb
.endproc
.proc new_crumb                         ; at t+1 (dots / 2), t+2 (line); keeps t+3
        ldx #CRUMBS-1
:       lda cr_t,x
        beq :+
        dex
        bpl :-
        rts
:       lda #1
        sta cr_t,x
        lda t+1
        sta cr_xh,x
        lda t+2
        sta cr_yh,x
        jsr rnd                         ; any direction
        sta cr_ul,x
        and #1
        beq :+
        lda #$ff
:       sta cr_uh,x
        jsr rnd
        sta cr_vl,x
        and #3
        sec
        sbc #2
        sta cr_vh,x
        rts
.endproc

.proc crumbs_off                        ; flip them away
        ldx #CRUMBS-1
next:   lda cr_m,x
        beq skip
        ldy cr_al,x
        sty d
        ldy cr_ah,x
        sty d+1
        ldy cr_bl,x
        sty s
        ldy cr_bh,x
        sty s+1
        ldy #0
        eor (d),y
        sta (d),y
        lda cr_m,x
        eor (s),y
        sta (s),y
        tya
        sta cr_m,x
skip:   dex
        bpl next
        rts
.endproc

.proc crumbs_move
        lda drip                        ; drops from his back
        beq :+
        lda clock
        and #3
        bne :+
        lda pos_hi+BX
        lsr
        clc
        adc #3
        sta t+1
        lda pos_hi+BY
        sec
        sbc #44
        sta t+2
        jsr rnd
        and #7
        adc t+2
        sta t+2
        jsr new_crumb
:       lda pull_far
        bne :+
        jsr find_mouth
:       ldx #CRUMBS-1
next:   lda cr_t,x
        bne :+
        jmp skip
:       inc cr_t,x
        cmp #10
        bcc fly                         ; at first they just fly apart
        sec                             ; then they are drawn
        lda pull_x
        sbc cr_xh,x
        sta t
        bcs :+
        eor #$ff
:       cmp #4
        bcs far
        lda pull_y
        sbc cr_yh,x
        bcs :+
        eor #$ff
:       cmp #8
        bcs far
gone:   lda #0
        sta cr_t,x
        jeq skip
far:    lda cr_t,x
        cmp #90
        bcs gone
        txa                             ; (half of them in every frame)
        eor clock
        lsr
        bcs fly
        lda pull_x                      ; speed += distance * 8, speed -= speed / 4
        sec
        sbc cr_xh,x
        jsr times8
        lda cr_ul,x
        adc t
        sta cr_ul,x
        lda cr_uh,x
        adc t+1
        sta cr_uh,x
        lda pull_y
        sec
        sbc cr_yh,x
        jsr times8
        lda cr_vl,x
        adc t
        sta cr_vl,x
        lda cr_vh,x
        adc t+1
        sta cr_vh,x
        jsr brake
fly:    clc
        lda cr_xl,x
        adc cr_ul,x
        sta cr_xl,x
        lda cr_xh,x
        adc cr_uh,x
        cmp #160
        bcs gone
        sta cr_xh,x
        clc
        lda cr_yl,x
        adc cr_vl,x
        sta cr_yl,x
        lda cr_yh,x
        adc cr_vh,x
        cmp #198
        bcs gone
        sta cr_yh,x
        tay                             ; draw 2 x 2 dots
        lda cr_xh,x
        and #$fc
        asl
        sta t
        lda #0
        rol
        sta t+1
        clc
        lda LINE_LO,y
        adc t
        sta d
        sta cr_al,x
        lda LINE_HI,y
        adc t+1
        sta d+1
        sta cr_ah,x
        clc
        lda LINE_LO+1,y
        adc t
        sta s
        sta cr_bl,x
        lda LINE_HI+1,y
        adc t+1
        sta s+1
        sta cr_bh,x
        lda cr_xh,x
        and #3
        tay
        lda bits2,y
        sta cr_m,x
        ldy #0
        eor (d),y
        sta (d),y
        lda cr_m,x
        eor (s),y
        sta (s),y
skip:   dex
        jpl next
        rts
times8: ldy #0
        sta t
        bcs :+                          ; (carry: not negative)
        dey
:       sty t+1
        asl t
        rol t+1
        asl t
        rol t+1
        asl t
        rol t+1
        clc
        rts
brake:  lda cr_uh,x
        sta t+1
        lda cr_ul,x
        ldy #2
:       pha
        lda t+1
        cmp #$80
        ror t+1
        pla
        ror
        dey
        bne :-
        sta t
        sec
        lda cr_ul,x
        sbc t
        sta cr_ul,x
        lda cr_uh,x
        sbc t+1
        sta cr_uh,x
        lda cr_vh,x
        sta t+1
        lda cr_vl,x
        ldy #2
:       pha
        lda t+1
        cmp #$80
        ror t+1
        pla
        ror
        dey
        bne :-
        sta t
        sec
        lda cr_vl,x
        sbc t
        sta cr_vl,x
        lda cr_vh,x
        sbc t+1
        sta cr_vh,x
        rts
.endproc
.proc find_mouth                        ; in dots of the bitmap: x / 2, y
        ldx mode
        lda pos_hi+HX
        cmp #$80
        ror                             ; / 2
        clc
        adc mouth_dx,x
        sta t
        lda pos_hi+BX
        lsr
        clc
        adc t
        sta pull_x
        clc
        lda pos_hi+HY
        adc mouth_dy,x
        clc
        adc pos_hi+BY
        sta pull_y
        rts
mouth_dx: .byte 9, 21, 32, 21           ; ((from the body's corner) - 24 + mouth) / 2
mouth_dy: .byte <(12-50), <(14-50), <(8-50), <(14-50)
.endproc

; ================================================================ stars
.proc sky
        lda sky_on
        bne :+
        rts
:       ldx #STARS-1
        lda sky_v
        beq :+
        lda #0
        sta sky_ease
        beq go
:       lda clock
        and #7
        bne go
        lda sky_ease
        cmp #8
        beq go
        inc sky_ease
go:     lda clock
        lsr
        bcc next
        dex
next:   lda star_m,x
        beq :+
        ldy star_al,x
        sty d
        ldy star_ah,x
        sty d+1
        ldy #0
        eor (d),y
        sta (d),y
:       lda star_v,x
        ldy sky_ease
        beq :++
:       lsr
        dey
        bne :-
:       ldy sky_v
        cpy #2                          ; 1 quick, 2 very quick
        bcc :+
        inc star_xh,x
:       clc
        adc star_xl,x
        sta star_xl,x
        bcc :+
        inc star_xh,x
:       lda star_xh,x
        cmp #160
        bcc :+
        lda #0
        sta star_xh,x
:       ldy star_y,x
        lda star_xh,x
        and #$fc
        asl
        sta t
        lda #0
        rol
        sta t+1
        clc
        lda LINE_LO,y
        adc t
        sta d
        sta star_al,x
        lda LINE_HI,y
        adc t+1
        sta d+1
        sta star_ah,x
        lda star_xl,x
        asl
        lda star_xh,x
        rol
        and #7
        tay
        lda bits1,y
        sta star_m,x
        ldy #0
        eor (d),y
        sta (d),y
        dex
        dex
        bmi :+
        jmp next
:       rts
.endproc

; ================================================================ words, the cloud
.proc words                             ; one letter for each frame: flipped in, later flipped out
        lda word+1
        beq out
        sta s+1
        lda word
        sta s
        ldy #0
        lda (s),y
        bne :+
        sta word+1
out:    rts
:       inc word
        bne :+
        inc word+1
:       sec
        sbc #1
        sta s                           ; GLYPHS + 8 + letter * 32
        lda #0
        ldy #5
:       asl s
        rol
        dey
        bne :-
        tay
        clc
        lda s
        adc #<(GLYPHS + 8)
        sta s
        tya
        adc #>(GLYPHS + 8)
        sta s+1
        ldx word_r
        lda word_col
        jsr half
        ldx word_r
        inx
        lda word_col
        beq :+
        asl
        asl
        asl
        asl
:       jsr half
        inc word_c
        inc word_c
        rts
half:   and #$f0                        ; row X, colour A (0 = the sky's)
        bne :+
        jsr sky_colour
:       pha
        lda row40_lo,x
        clc
        adc word_c
        sta d
        lda row40_hi,x
        adc #>MATRIX
        sta d+1
        pla
        ldy #0
        sta (d),y
        iny
        sta (d),y
        txa
        asl
        asl
        asl
        tax
        lda word_c
        asl
        asl
        asl
        sta d
        lda #0
        rol
        sta d+1
        clc
        lda LINE_LO,x
        adc d
        sta d
        lda LINE_HI,x
        adc d+1
        sta d+1
        ldy #15
:       lda (s),y
        eor (d),y
        sta (d),y
        dey
        bpl :-
        clc
        lda s
        adc #16
        sta s
        bcc :+
        inc s+1
:       rts
.endproc

CLOUD_C = 9
CLOUD_R = 2
.proc clouds                            ; from below: first the small ones, then what he thinks of
        lda cloud_n
        bne :+
        rts
:       dec cloud_n
        ldx cloud_n
        lda #<CLOUD_BITS
        sta s
        lda #>CLOUD_BITS
        sta s+1
:       cpx #0
        beq :++
        clc
        lda s
        adc #CLOUD_W*8
        sta s
        bcc :+
        inc s+1
:       dex
        jmp :--
:       lda cloud_n
        clc
        adc #CLOUD_R
        tax
        pha
        asl
        asl
        asl
        tay
        clc
        lda LINE_LO,y
        adc #CLOUD_C*8
        sta d
        lda LINE_HI,y
        adc #0
        sta d+1
        ldy #CLOUD_W*8-1
:       lda (s),y
        eor (d),y
        sta (d),y
        dey
        bpl :-
        clc                             ; colours
        lda row40_lo,x
        adc #CLOUD_C
        sta d
        lda row40_hi,x
        adc #>MATRIX
        sta d+1
        lda cloud_n                     ; * 9
        asl
        asl
        asl
        adc cloud_n
        adc #<(CLOUD_BITS + CLOUD_W*CLOUD_H*8)
        sta s
        lda #>(CLOUD_BITS + CLOUD_W*CLOUD_H*8)
        adc #0
        sta s+1
        pla
        tax
        ldy #CLOUD_W-1
:       jsr sky_colour
        bit cloud_x
        bmi :+
        lda (s),y
:       sta (d),y
        dey
        bpl :--
        rts
.endproc

; ================================================================ the iris closes
; A soft circle round his face. Its edge is IRIS_EDGE dots wide, a pattern of dots that grows denser: every byte of the bitmap (8 x 1 dots) takes one of
; the lines of "iris_dots" by its distance from the middle. Lit dots are black and hide the sprites. The distances of the characters round him are
; calculated once (IRIS_FAR, a half of them: it is the same on both sides), a column in each frame. Then the radius follows "iris_path"
; (tools/assets.js): it goes past its goal and swings back, like rubber, looks at him once more, and shuts.
IRIS_X = 17                     ; the middle: this character, and
IRIS_Y = 63                     ; this line
IRIS_LEFT = 10                  ; the characters that he covers
IRIS_RIGHT = 22
IRIS_TOP = 5
IRIS_ROWS = 12
IRIS_COLUMNS = 8                ; as far as the left one is away, + 1
IRIS_FAR = MASK                 ; (the hole is eaten)
IRIS_LINES = IRIS_ROWS * 8
IRIS_MID = IRIS_Y - IRIS_TOP * 8
.assert IRIS_COLUMNS * IRIS_LINES <= $400, error, "too many distances"
.segment "PICTURECODE"
eight:  .byte 0, 1, 2, 3, 4, 5, 6, 7
iris_far_lo: .repeat IRIS_RIGHT - IRIS_LEFT + 1, i
        .if i < IRIS_X - IRIS_LEFT
        .byte <(IRIS_FAR + IRIS_LINES * (IRIS_X - IRIS_LEFT - i))
        .else
        .byte <(IRIS_FAR + IRIS_LINES * (i - IRIS_X + IRIS_LEFT))
        .endif
        .endrepeat
iris_far_hi: .repeat IRIS_RIGHT - IRIS_LEFT + 1, i
        .if i < IRIS_X - IRIS_LEFT
        .byte >(IRIS_FAR + IRIS_LINES * (IRIS_X - IRIS_LEFT - i))
        .else
        .byte >(IRIS_FAR + IRIS_LINES * (i - IRIS_X + IRIS_LEFT))
        .endif
        .endrepeat
.proc closing
        ldx iris
        dex
        cpx #IRIS_COLUMNS + 1
        bcs :+
        inc iris
        cpx #IRIS_COLUMNS
        jcc distances
        jmp black
:       lda iris_t                      ; every other picture, however long one step takes
        cmp #2
        bcs :+
        rts
:       lda #0
        sta iris_t
        ldx iris_n
        inc iris_n
        lda iris_path,x
        bne :+
        inc scene_over
        rts
:       ldy iris_r                      ; radius + IRIS_BIAS: as it was, as it will be
        sta iris_r
        sty t
        cmp t
        bcs :+
        sta t                           ; the smaller one
        tya
:       clc                             ; the larger one: whatever is further away was black and stays black
        adc #IRIS_EDGE/2 + 1
        sec
        sbc #IRIS_BIAS
        bcs :+
        lda #0
:       sta t+1
        lda t                           ; and what is nearer than this stays open
        sec
        sbc #IRIS_EDGE/2 + IRIS_BIAS
        bcs :+
        lda #0
:       sta t
        sec                             ; where the row of patterns for distance 0 stands in the table
        lda #<(iris_rows + IRIS_BIAS)
        sbc iris_r
        sta at+1
        lda #>(iris_rows + IRIS_BIAS)
        sbc #0
        sta at+2
        jsr far_stars
        ldx #IRIS_RIGHT
column: stx t+2
        lda #0
        sta t+3
        ldy t+2                         ; distances of this column
        lda iris_far_lo - IRIS_LEFT,y
        sta s
        lda iris_far_hi - IRIS_LEFT,y
        sta s+1
        tya
        asl
        asl
        asl
        clc
        adc #<(BITMAP + IRIS_TOP*320)
        sta d
        lda #>(BITMAP + IRIS_TOP*320)
        adc #0
        sta d+1
cell:   ldy #0                          ; the nearest and the furthest line of this character
        lda (s),y
        ldy #7
        cmp (s),y
        bcc :+
        cmp t                           ; above the middle: the first one is the furthest
        bcc skip
        lda (s),y
        cmp t+1
        bcs skip
        bcc draw
:       cmp t+1
        bcs skip
        lda (s),y
        cmp t
        bcc skip
draw:   lda (s),y
        tax
at:     lda $ffff,x
        ora eight,y
        tax
        lda iris_dots,x
        sta (d),y
        dey
        bpl draw
skip:   clc
        lda s
        adc #8
        sta s
        bcc :+
        inc s+1
        clc
:       lda d
        adc #<320
        sta d
        lda d+1
        adc #>320
        sta d+1
        inc t+3
        lda t+3
        cmp #IRIS_ROWS
        bne cell
        ldx t+2
        dex
        cpx #IRIS_LEFT
        bcs column
        rts
.endproc

; Column X of the distances: how far (8 * X, dy) is from the middle, line by line, without a root: D grows as long as D * (D + 1) is less than
; the sum of the squares. What is kept (t) is that sum - D * D + D: with every line 2 * dy + 1 more, with every step of D 2 * D less.
.proc distances
        txa
        tay
        lda #<IRIS_FAR
        sta s
        lda #>IRIS_FAR
        sta s+1
        bne :++
:       clc
        lda s
        adc #IRIS_LINES
        sta s
        bcc :+
        inc s+1
:       dey
        bpl :--
        txa
        asl
        asl
        asl
        sta d                           ; D
        sta t
        asl
        sta t+1                         ; 2 * D
        ldx #0                          ; dy
line:   txa
        clc
        adc #IRIS_MID
        tay
        lda d
        sta (s),y
        stx t+2
        lda #IRIS_MID
        sec
        sbc t+2
        bcc :+
        tay
        lda d
        sta (s),y
:       txa
        sec
        rol                             ; 2 * dy + 1
        adc t                           ; (carry clear)
more:   bcs further
        cmp t+1
        beq enough
        bcc enough
further: sbc t+1                        ; (carry set)
        inc d
        inc t+1
        inc t+1
        clc
        bcc more
enough: sta t
        inx
        cpx #IRIS_LINES - IRIS_MID
        bne line
        rts
.endproc

.proc black                             ; the characters round him are empty, and what will be lit in them is black
        lda #IRIS_R0
        sta iris_r
        ldx #IRIS_TOP + IRIS_ROWS - 1
row:    lda row40_lo,x
        sta s
        lda row40_hi,x
        ora #>MATRIX
        sta s+1
        txa
        asl
        asl
        asl
        tay
        lda LINE_LO + 0,y
        clc
        adc #IRIS_LEFT*8
        sta d
        lda LINE_HI + 0,y
        adc #0
        sta d+1
        lda #0
        ldy #IRIS_LEFT
:       sta (s),y
        iny
        cpy #IRIS_RIGHT + 1
        bne :-
        ldy #(IRIS_RIGHT - IRIS_LEFT + 1)*8 - 1
:       sta (d),y
        dey
        cpy #$ff
        bne :-
        dex
        cpx #IRIS_TOP
        bcs row
        lda #$ff
        sta $d01b                       ; whatever is lit hides him
        rts
.endproc

.proc far_stars                         ; stars outside go out: a square is good enough for them
        ldx #STARS-1
next:   lda star_m,x
        beq skip
        lda star_xh,x                   ; dots / 2
        sec
        sbc #IRIS_X*4 + 2
        bcs :+
        eor #$ff
        adc #1
:       asl
        bcs out
        adc #IRIS_BIAS
        bcs out
        cmp iris_r
        bcs out
        lda star_y,x
        sec
        sbc #IRIS_Y
        bcs :+
        eor #$ff
        adc #1
:       clc
        adc #IRIS_BIAS
        cmp iris_r
        bcc skip
out:    lda star_al,x
        sta d
        lda star_ah,x
        sta d+1
        lda star_m,x
        eor #$ff
        ldy #0
        and (d),y
        sta (d),y
        tya
        sta star_m,x
skip:   dex
        bpl next
        rts
.endproc
.segment "CODE"
.include "script.s"
