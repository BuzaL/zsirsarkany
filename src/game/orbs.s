; ---------------------------------------------------------------------------
; Orbs: everything a dragon shoots that is not a beam (beam.s) and not only a ring (blast.s):
; the rocket, the plasma ball, the pellets of the shotgun, the seeker, the charged ball, the mine.
; An orb flies from character to character. Its picture is a list in "shapes", so a new weapon
; is a column in the tables and a line there.
; ---------------------------------------------------------------------------
NUM_ORBS    = 6                 ; three for each dragon
O_ROCKET    = W_ROCKET - W_ROCKET       ; kinds: in the order of the weapons, and one more
O_PLASMA    = W_PLASMA - W_ROCKET
O_PELLET    = W_SHOT - W_ROCKET
O_SEEKER    = W_SEEK - W_ROCKET
O_TAP       = W_CHARGE - W_ROCKET       ; the charged weapon when fire was only tapped ...
O_MINE      = W_MINE - W_ROCKET
O_BIG       = O_MINE + 1                ; ... and when it was held long enough
O_FAINT     = O_BIG + 1                 ; the plasma ball when a medium rock has weakened it
O_DIM       = O_BIG + 2                 ; the same for the big charged one
MINE_STAYS  = 100               ; double frames a mine waits; before that it flies
PIERCES     = $80

.segment "PAGE2"
orb_waited:   .res 1
ob_dive:      .res 1            ; the seeker's whole rows for a step
hit_kind:     .res 1            ; what an orb has hit
ob_on:        .res NUM_ORBS     ; steps left, 0 = free
ob_kind:      .res NUM_ORBS
ob_wait:      .res NUM_ORBS     ; frames until its next step
ob_col:       .res NUM_ORBS     ; may be a little outside
ob_row:       .res NUM_ORBS
ob_line:      .res NUM_ORBS     ; the row in pixels
ob_dir:       .res NUM_ORBS     ; 1 or $ff
ob_frac:      .res NUM_ORBS     ; 1/256 rows
ob_vl:        .res NUM_ORBS     ; rows for each step, up is negative
ob_vh:        .res NUM_ORBS
ob_aim:       .res NUM_ORBS     ; the seeker's rock, $ff = none
.segment "ZEROPAGE": zeropage
shape:        .res 1            ; where we are in "shapes"

.segment "LATE2"
;                     rocket plasma pellet seeker tap   mine            big     faint   dim
o_step:         .byte 2,     1,     2,     2,     2,    2,              2,      1,      2       ; columns for every second frame
o_life:         .byte 30,    19,    10,    30,    15,   MINE_STAYS + 7, 11      ; steps
o_wide:         .byte 3,     3,     2,     2,     2,    3,              4,      2,      3       ; it hits rocks less than this many columns away ...
o_high:         .byte 28,    15,    12,    13,    12,   16,             14,     13,     11      ; ... and this many lines (a lane has 33)
o_does:         .byte 4,     PIERCES, 0,   0,     0,    5,              PIERCES, PIERCES, PIERCES ; the ring at the end of it; or it flies on
o_glow:         .byte 7,     0,     0,     0,     0,    5                       ; colour of that ring
; What pierces breaks small rocks and flies on. A medium one makes it weaker: it becomes this, or ends ($ff). A big
; one stops it, but bursts at once if it still had its full strength.
o_next:         .byte 0,     O_FAINT, 0,   0,     0,    0,              O_DIM,  $ff,    $ff
o_shape:        .byte sh_rocket - shapes, sh_plasma - shapes, sh_pellet - shapes, sh_seeker - shapes, sh_tap - shapes, sh_mine - shapes, sh_big - shapes, sh_faint - shapes, sh_dim - shapes
; The pictures, row by row: 4 * (rows up or down + 2) + how far in front the row's first character is; then its characters
; from the front backwards, each with its colour. ROW is added where another row begins, STOP ends it all. 0 wipes what
; the orb has just left: as many as it takes columns in one step.
EMBER = $10
DENSE = $20
THIN  = $30
BALL  = $40
FULL  = $50
ROW   = $80
STOP  = $ff
orb_chars:       .byte CH_SPARKS + 4, CH_SPARKS, CH_SPARKS + 2, CH_DISC, CH_BLOCK
shapes:
sh_rocket:       .byte 4 + 1, EMBER + 7, DENSE + 8, THIN + 10, 0, 0
                 .byte ROW + 8 + 2, BALL + 1, FULL + 1, FULL + 7, DENSE + 8, THIN + 10, 0, 0
                 .byte ROW + 12 + 1, EMBER + 7, DENSE + 8, THIN + 10, 0, 0, STOP
sh_plasma:       .byte 4 + 1, EMBER + 14, DENSE + 4, EMBER + 14, 0
                 .byte ROW + 8 + 1, DENSE + 14, FULL + 1, DENSE + 14, 0
                 .byte ROW + 12 + 1, EMBER + 14, DENSE + 4, EMBER + 14, 0, STOP
sh_pellet:       .byte 8 + 0, BALL + 1, EMBER + 15, 0, 0, STOP
sh_seeker:       .byte 8 + 0, BALL + 1, DENSE + 3, THIN + 14, EMBER + 6, 0, 0, STOP
sh_tap:          .byte 8 + 0, BALL + 1, THIN + 10, 0, 0, STOP
sh_mine:         .byte 4 + 1, EMBER + 5, EMBER + 5, EMBER + 5, 0, 0      ; three rows high: so many pebbles it sweeps away
                 .byte ROW + 8 + 1, EMBER + 5, BALL + 13, EMBER + 5, 0, 0
                 .byte ROW + 12 + 1, EMBER + 5, EMBER + 5, EMBER + 5, 0, 0, STOP
sh_alarm:        .byte 4 + 1, EMBER + 2, EMBER + 2, EMBER + 2, 0, 0
                 .byte ROW + 8 + 1, EMBER + 2, BALL + 2, EMBER + 2, 0, 0
                 .byte ROW + 12 + 1, EMBER + 2, EMBER + 2, EMBER + 2, 0, 0, STOP
sh_big:          .byte 0 + 1, EMBER + 10, THIN + 10, EMBER + 10, 0, 0
                 .byte ROW + 4 + 2, EMBER + 10, DENSE + 10, FULL + 10, DENSE + 10, EMBER + 10, 0, 0
                 .byte ROW + 8 + 2, THIN + 10, FULL + 10, FULL + 1, FULL + 10, THIN + 10, 0, 0
                 .byte ROW + 12 + 2, EMBER + 10, DENSE + 10, FULL + 10, DENSE + 10, EMBER + 10, 0, 0
                 .byte ROW + 16 + 1, EMBER + 10, THIN + 10, EMBER + 10, 0, 0, STOP
sh_faint:        .byte 8 + 1, EMBER + 4, BALL + 14, EMBER + 4, 0, STOP
sh_dim:          .byte 4 + 1, EMBER + 10, THIN + 10, EMBER + 10, 0, 0
                 .byte ROW + 8 + 1, DENSE + 10, BALL + 1, DENSE + 10, 0, 0
                 .byte ROW + 12 + 1, EMBER + 10, THIN + 10, EMBER + 10, 0, 0, STOP
.assert * - shapes < 256, error, "the shapes are too long"

; Dragon Y shoots with weapon X = W_ROCKET or more; carry set: not possible now. Keeps Y.
.proc orbs_fire
        txa
        sec
        sbc #W_ROCKET
        sta tmp+2                       ; the kind
        cmp #O_TAP
        bne :+
        lda state                       ; in the menu it shows what it can do
        beq big
        lda charge,y
        cmp #CHARGE_FULL
        bcc :+
big:    lda #O_BIG
        sta tmp+2
:       lda #0
        sta tmp+3                       ; how many so far
        tya
        asl
        adc orb_first,y
        tax                             ; 3 * Y
        lda #3
        sta count
slot:   lda ob_on,x
        beq free
again:  inx
        dec count
        bne slot
        lda tmp+3
        beq none
        clc
        rts
none:   sec
        rts
free:   sty save_x
        ldy tmp+2
        lda o_life,y
        sta ob_on,x
        tya
        sta ob_kind,x
        txa                             ; not all of them in the same frame
        and #1
        clc
        adc #1
        sta ob_wait,x
        lda #$ff
        sta ob_aim,x
        ldy tmp+3                       ; pellets: straight, up, down
        lda fan_lo,y
        sta ob_vl,x
        lda fan_hi,y
        sta ob_vh,x
        lda #$80
        sta ob_frac,x
        ldy save_x
        jsr mouth
        sta ob_col,x
        lda ship_y,y
        sec
        sbc #39 - 2
        lsr
        lsr
        lsr
        sta ob_row,x
        asl
        asl
        asl
        sta ob_line,x
        lda face,y                      ; 0, 1 -> 1, $ff
        asl
        eor #$ff
        adc #2                          ; carry is clear
        sta ob_dir,x
        inc tmp+3
        lda tmp+2                       ; three pellets at once, else only one
        cmp #O_PELLET
        beq again
        clc
        rts
orb_first: .byte 0, 1
fan_lo: .lobytes 0, -$b0, $b0
fan_hi: .hibytes 0, -$b0, $b0
.endproc

.segment "CODE"
.proc orbs_clear
        lda #0
        ldx #NUM_ORBS-1
:       sta ob_on,x
        dex
        bpl :-
        rts
.endproc
.segment "LATE2"

.proc orbs_move                         ; the same, but when time is short they may wait: not twice in a row
        lda ready
        ora orb_waited
        bne orbs_update
        inc orb_waited
        rts
.endproc
.proc orbs_update                       ; every frame
        lda #0
        sta orb_waited
        ldx #NUM_ORBS-1
next:   lda ob_on,x
        beq :+
        dec ob_wait,x
        bne :+
        stx save_x
        cpx #NUM_ORBS / 2
        lda #0
        rol
        sta shooter
        jsr orb_step
        ldx save_x
:       dex
        bpl next
        rts
.endproc

.segment "CODE"
.proc orbs_end                          ; all of them go at once, with their pictures
        ldx #NUM_ORBS-1
:       stx save_x
        lda ob_on,x
        beq :+
        jsr orb_end
:       dex
        bpl :--
        rts
.endproc
.segment "LATE2"
.proc orb_end                           ; X = save_x = orb
        jsr orb_wipe
.endproc                                ; falls through
.proc orb_free
        lda #0
        sta ob_on,x
        rts
.endproc

.proc orb_step                          ; X = save_x = orb
        ldy ob_kind,x
        lda #2
        sta ob_wait,x
        dec ob_on,x
        beq orb_end
        cpy #O_MINE
        bne not_mine
        lda ob_col,x                    ; a mine soon stays where it is and blinks, and at once at the edge of the
        sbc #2                          ; screen, or it would wait outside (carry is set)
        cmp #40 - 4
        lda ob_on,x
        bcs :+
        cmp #MINE_STAYS
        bcs flies
:
        ldy state                       ; in the menu it does not wait for long: it shows its ring
        bne :+
        cmp #MINE_STAYS - 18
        bcs :+
        ldy blast_step
        bne :+
        lda #5
        jsr orb_ring
        jmp orb_end
:       and #3
        bne quiet
        jmp orb_draw
quiet:  rts
not_mine:
        cpy #O_SEEKER
        bne flies
        jsr steer
flies:  jsr orb_bend
        bcs orb_end
        lda ob_frac,x                   ; carry is clear
        adc ob_vl,x
        sta ob_frac,x
        lda ob_row,x
        adc ob_vh,x
        cmp ob_row,x
        beq :+
        pha                             ; another row: the old picture must go first
        jsr orb_wipe
        pla
        sta ob_row,x
        asl
        asl
        asl
        sta ob_line,x
        lda ob_row,x
        cmp #25
        bcs gone
:       ldy ob_kind,x
        lda o_step,y
        ldy ob_dir,x                    ; (the carry is set or not before that, by the row)
        cpy #$80
        bcc :+                          ; to the right
        eor #$ff
:       adc ob_col,x                    ; to the left: minus, with the carry
        sta ob_col,x
        clc
        adc #6                          ; so far outside that its tail has gone, too
        cmp #40 + 12
        bcs gone
        bcc orb_draw                    ; always
gone:   jmp orb_free
.endproc
.proc orb_bend                          ; the hole pulls orb X; carry set: swallowed
        lda hole_shown
        bmi free
        lda ob_col,x
        sec
        sbc hole_mid
        jsr positive
        cmp #14
        bcs free
        sta tmp
        lda ob_row,x
        cmp hole_line
        beq level
        lda #$30
        ldy #0
        bcc :+
        lda #$d0
        dey
:       clc
        adc ob_vl,x
        sta ob_vl,x
        tya
        adc ob_vh,x
        sta ob_vh,x
free:   clc
        rts
level:  lda tmp
        cmp #3
        lda #0                          ; carry set: still outside
        rol
        eor #1
        lsr
        rts
.endproc
.proc orb_wipe                          ; the still picture back; X = save_x, keeps X
        lda #$b0                        ; bcs: the carry is set there
        .byte $2c                       ; skips the next instruction
start_draw:
        lda #$90                        ; bcc: never
        sta wipes
        lda #$c8                        ; from the front backwards: dey, or iny
        ldy ob_dir,x
        bmi :+
        lda #$88
:       sta onward
        ldy ob_kind,x
        lda o_shape,y
        cpy #O_MINE                     ; a mine that waits blinks red
        bne :+
        ldy ob_on,x
        cpy #MINE_STAYS
        bcs :+
        cpy #20                         ; (and near its end stays red)
        bcc red
        pha
        tya
        and #4
        cmp #4
        pla
        bcs :+
red:    lda #sh_alarm - shapes
:       sta shape
row:    ldy shape
        inc shape
        lda shapes,y
        and #3                          ; its first column
        ldx save_x
        pha
        lda ob_dir,x
        asl
        pla
        bcc :+
        eor #$ff
        adc #0                          ; carry is set
:       clc
        adc ob_col,x
        sta column
        lda shapes,y                    ; and its row
        and #$7f
        lsr
        lsr
        clc
        adc ob_row,x
        sec
        sbc #2
        cmp #25
        bcc :+
        lda #99                         ; outside: nothing of it is drawn
        sta column
        lda #24
:       jsr row_a
        ldy column
cell:   ldx shape
        inc shape
        lda shapes,x
        bmi ended
        cpy #40
        bcs onward
        cmp #1
        bcc still
wipes:  bcs still                       ; or bcc, which never happens here
        lda (p),y
        cmp #CH_PEBBLE
        bcc :+
        cmp #CH_PEBBLE_END
        bcs :+
        jsr pebble_shot
:       lda shapes,x                    ; (only four bits of a colour count)
        sta (r),y
        lda (bk),y                      ; in front of the planet and the hole only its light can be seen
        bmi onward
        lda shapes,x
        lsr
        lsr
        lsr
        lsr
        tax
        lda orb_chars-1,x
        sta (p),y
onward: dey
        jmp cell
still:  lda (bk),y
        sta (p),y
        lda (bc),y
        sta (r),y
        jmp onward
ended:  dec shape
        cmp #STOP
        beq :+
        jmp row
:       ldx save_x
        rts
.endproc
orb_draw = orb_wipe::start_draw

; Rocks that touch an orb: half of them in every frame.
.proc orbs_hits
        lda #0
        ldx #NUM_ORBS-1
:       ora ob_on,x
        dex
        bpl :-
        cmp #1
        bcs :+
        rts
:       lda frame
        and #1
        clc
        adc #ROCKS-2
        tax
rock_:  ldy r_kind,x
        lda k_flags,y
        asl                             ; F_SHOT
        bpl next
        lda r_xh,x                      ; the column of its middle
        sec
        sbc #6
        bcc next
        lsr
        lsr
        cmp #40
        bcs next
        sta column
        lda r_cy,x                      ; and the line, as if it were as small as a character
        sec
        sbc #44
        sta height
        ldy #NUM_ORBS-1
orb:    lda ob_on,y
        beq no
        sty tmp
        lda ob_kind,y
        sta tmp+1
        lda column
        sec
        sbc ob_col,y
        bcs :+
        eor #$ff
        adc #1
:       ldy tmp+1
        cmp o_wide,y
        bcs :++
        ldy tmp
        lda height
        sec
        sbc ob_line,y
        bcs :+
        eor #$ff
        adc #1
:       ldy tmp+1
        cmp o_high,y
        bcc hit
:       ldy tmp
no:     dey
        bpl orb
next:   dex
        dex
        bpl rock_
        rts
hit:    txa
        pha
        tya
        adc #W_ROCKET                   ; carry is clear
        sta shot_weapon
        lda tmp
        pha                             ; the orb
        ldy r_kind,x
        sty hit_kind
        cpy #K_BIG
        bcs :+
        jsr unlink
        jmp shoot
:       ldy tmp+1                       ; with full strength: the next hit is its last one
        lda o_next,y
        bmi shoot
        beq shoot
        jsr slot_pair
        lda #0
        sta big_flash,y
        lda #1
        sta big_hp,y
shoot:  pla                             ; the orb: the first three are those of the first dragon
        pha
        cmp #NUM_ORBS / 2
        lda #0
        rol
        sta shooter
        sta blast_owner                 ; (it may end in a ring)
        jsr rock_shot
        pla
        tax
        stx save_x
        ldy ob_kind,x
        lda o_does,y
        bmi pierces
        beq ends
        ldy blast_step
        bne ends
        jsr orb_ring
        stx save_x
ends:   jsr orb_end
        beq flies_on                    ; always (orb_free leaves A = 0)
pierces:
        lda hit_kind
        cmp #K_BIG
        bcs ends
        cmp #K_SMALL
        beq flies_on
        lda o_next,y
        bmi ends
        pha
        jsr orb_wipe                    ; weaker, and another picture
        pla
        sta ob_kind,x
flies_on:
        pla
        tax
        jmp next
.endproc

.segment "CODE2"
.proc orb_ring                          ; A = size: orb X ends in a ring; keeps X
        pha
        ldy ob_kind,x
        lda o_glow,y
        tay
        lda ob_col,x
        cmp #40
        bcc :+
        lda #39                         ; (a rock at the edge)
:       sta blast_column
        lda ob_row,x
        sta blast_row
        lda #0
        sta blast_side
        pla
        stx tmp
        sty tmp+1
        ldx tmp+1
        jsr small_ring
        ldx tmp
        rts
.endproc

.segment "CODE"
; The seeker flies towards the nearest rock in front of it: every step it aims anew.
.proc steer                             ; X = save_x = orb
        ldy ob_aim,x
        bmi find
        jsr in_front
        bcc aim
        lda #0                          ; it has gone: straight on, until there is another one
        sta ob_vl,x
        sta ob_vh,x
        lda #$ff
        sta ob_aim,x
find:   lda ob_on,x                     ; looking for one takes time: every second step, but at once in the first one
        lsr
        bcc done
        lda #$ff
        sta tmp+3
        ldy #ROCKS-1
next:   jsr in_front
        bcs :+
        lda tmp                         ; the nearest: columns count half
        lsr
        adc tmp+1
        bcs :+
        cmp tmp+3
        bcs :+
        sta tmp+3
        tya
        sta ob_aim,x
:       dey
        bpl next
        ldy ob_aim,x
        bmi done
        jsr in_front
aim:    lda tmp+1                       ; rows for each step = lines / distance: in one step it flies 8 units and the
        lsr                             ; rock comes nearer as well, so a quarter more
        lsr
        adc tmp+1
        ldy #0                          ; Y = whole rows, at most 2
:       cmp tmp
        bcc :+
        sbc tmp
        iny
        cpy #2
        bcc :-
        lda #0                          ; 45 degrees is the most
:       sta tmp+1
        sty ob_dive
        ldy #8                          ; and the fraction
:       asl tmp+1
        bcs :+
        lda tmp+1
        cmp tmp
        bcc :++
:       lda tmp+1
        sbc tmp                         ; carry is set
        sta tmp+1
        sec
:       rol tmp+3
        dey
        bne :---
        lda tmp+3
        ldy ob_dive
        bit tmp+2
        bmi :+
        eor #$ff                        ; up: minus as much
        clc
        adc #1
        pha
        tya
        eor #$ff
        adc #0
        tay
        pla
:       sta ob_vl,x
        tya
        sta ob_vh,x
done:   rts
; Carry clear: orb X could reach rock Y; tmp = how far in front of it (2-pixel units), tmp+1 = lines up or down,
; tmp+2 bit 7 = down. Keeps X, Y.
in_front:
        stx keep+1
        ldx r_kind,y
        lda k_flags,x
keep:   ldx #0
        asl                             ; F_SHOT
        bpl no
        lda r_xh,y
        cmp #X_RIGHT - 6
        bcs no
        sbc #6 - 1                      ; carry is clear
        bcc no
        sta tmp
        lda ob_col,x
        bpl :+
        lda #0
:       asl
        asl
        sta tmp+1
        lda tmp
        sec
        sbc tmp+1
        sta tmp
        lda ob_dir,x
        bcs :+
        bpl no                          ; it is on the left
        lda #0                          ; carry is clear: 1 less does not matter
        sbc tmp
        sta tmp
        jmp lines
:       bmi no
lines:  lda r_cy,y
        sec
        sbc #44
        sec
        sbc ob_line,x
        ror tmp+2                       ; the carry: bit 7 = down
        bit tmp+2
        bmi :+
        eor #$ff
        clc
        adc #1
:       sta tmp+1
        sbc #8                          ; too steep?
        bcc yes
        cmp tmp
        rts
yes:
        rts
no:     sec
        rts
.endproc
