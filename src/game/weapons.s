; ---------------------------------------------------------------------------
; Every colour of dragon has its own weapon: a line of numbers in these tables. Most of them are
; beams (beam.s) that differ in length, rhythm, colours and what they do to a rock; the fire
; cone and the rocket use the rings of the vacuum bomb (blast.s).
; To give a colour another weapon change colour_weapon. The names are the texts weapon0...
; ---------------------------------------------------------------------------
W_FIRE   = 0                    ; the dragon's breath
W_CONE   = 1                    ; short, wide, breaks everything in front
W_ICE    = 2                    ; slows down what it does not break
W_GUN    = 3                    ; many small shots that scatter
W_LASER  = 4                    ; crosses the screen in no time
W_WAVE   = 5                    ; flies up and down
W_ROCKET = 6                    ; explodes and takes the neighbours along
WEAPONS  = 7
HEAT_FULL = 40                  ; as hot as this: no more shots ...
HEAT_COOL = 12                  ; ... until it is only as hot as that
HEAT_TIME = 3                   ; frames for cooling down by one

.segment "RODATA"
;                    fire cone ice gun laser wave rocket
w_length:       .byte 13, 0,   13, 12, 20,   13,  6     ; characters; less than 6 jumps over rocks
w_pause:        .byte 13, 26,  13, 7,  20,   18,  20    ; frames between two shots
w_heat:         .byte 6,  13,  5,  5,  10,   8,   10
w_ink:          .byte ink_fire - beam_colour, 0, ink_ice - beam_colour, ink_gun - beam_colour, ink_laser - beam_colour, ink_wave - beam_colour, ink_rocket - beam_colour
; colours from the tip backwards
beam_colour:
ink_fire:       .byte 1,1,1,7,7,7,7,8,8,10,8,2,2
ink_ice:        .byte 1,1,1,3,3,3,3,14,14,3,14,6,6
ink_gun:        .byte 1,7,0,0,1,7,0,0,1,7,0,0           ; three shots and nothing between them
ink_laser:      .byte 1,1,1,1,1,1,1,1,1,1,1,1,1,1,3,3,14,14,6,6
ink_wave:       .byte 1,1,3,3,13,13,5,5,3,3,14,14,6
ink_rocket:     .byte 1,1,7,8,8,2
; in the order of the colours: green, red, blue, yellow, white, purple, orange, turquoise, pink, light green, light blue, silver
; (purple, pink, light green, light blue and silver still wait for theirs)
colour_weapon:  .byte W_FIRE, W_CONE, W_ICE, W_GUN, W_LASER, W_FIRE, W_ROCKET, W_WAVE, W_FIRE, W_FIRE, W_FIRE, W_FIRE
; the wave: up and down from column to column, 24 lines in all
wave_step:      .lobytes 5,3,3,1,-1,-3,-3,-5,-5,-3,-3,-1,1,3,3,5
WAVE_HIGH       = 12

.segment "CODE2"
.proc weapon_fire                       ; dragon Y shoots; keeps Y
        ldx weapon,y
        cpx #W_CONE
        beq cone
        jsr fire_beam
        bcs no
        lda shots
        ora shot_bit,y
        sta shots
heat_up:
        ldx weapon,y
        lda w_pause,x
        ldx part
        cpx #HOLE_PART                  ; near the hole beams are bent, which costs time: half as many
        bcc :+
        asl
:       sta beam_pause,y
        ldx weapon,y
        lda state                       ; (trying it in the menu costs nothing)
        beq no
        lda heat,y
        clc
        adc w_heat,x
        cmp #HEAT_FULL
        bcc :+
        lda #1
        sta hot,y
        lda #SFX_CLANK
        sta sound
        lda #HEAT_FULL
:       sta heat,y
no:     rts
shot_bit: .byte 1, 2

cone:   lda blast_step                  ; one ring at a time
        bne no
        jsr mouth
        sta blast_column
        ldx face,y
        inx
        stx blast_side                  ; 1 = to the right, 2 = to the left
        lda ship_y,y
        sec
        sbc #39 - 1
        lsr
        lsr
        lsr
        sta blast_row
        lda #8
        ldx #8
        jsr small_ring
        lda #2
        jsr boom
        jmp heat_up
.endproc

.proc small_ring                        ; a weapon's ring: A = size, X = colour of its glow; place and side are set
        sta blast_size
        stx blast_colour
        lda blast_row                   ; four rows up and down
        sec
        sbc #4
        bcs :+
        lda #0
:       sta blast_from
        lda blast_row
        clc
        adc #5
        cmp #25
        bcc :+
        lda #25
:       sta blast_to
        lda #2
        sta blast_breaks
        sta blast_turns
        lda #0
        sta blast_turn
        lda #BLAST_SUCK + 1             ; it only grows
        sta blast_step
        rts
.endproc

.proc mouth                             ; A = the column in front of dragon Y's mouth; keeps X, Y
        lda face,y
        bne left
        lda ship_xh,y
        clc
        adc #6
        lsr
        lsr
        rts
left:   lda ship_xh,y
        sec
        sbc #8
        lsr
        lsr
        rts
.endproc

.proc cool_down                         ; once per frame
        dec cooling
        bpl done
        lda #HEAT_TIME - 1
        sta cooling
        ldx #1
next:   lda heat,x
        beq :+
        dec heat,x
:       lda heat,x
        cmp #HEAT_COOL
        bcs :+
        lda #0
        sta hot,x
:       dex
        bpl next
done:   rts
.endproc

.proc choose_weapons                    ; from the dragons' colours
        ldx #1
:       ldy set_colour,x
        lda colour_weapon,y
        sta weapon,x
        lda #0
        sta heat,x
        sta hot,x
        sta bomb_wait,x
        dex
        bpl :-
        rts
.endproc

; What is special about a hit: carry set = that was all, the rock stays as it is. X = slot, keeps X.
; shot_weapon and shot_beam say what has hit it.
.proc special_hit
        lda shot_weapon
        cmp #W_ICE
        beq ice
        cmp #W_ROCKET
        beq rocket
normal: clc
        rts
rocket: ldy shot_beam                   ; it ends here, in a ring
        lda #0
        sta bm_tip,y
        lda blast_step
        bne normal
        lda r_xh,x
        sec
        sbc #6
        bcs :+
        lda #0
:       lsr
        lsr
        sta blast_column
        lda r_cy,x
        sec
        sbc #40
        lsr
        lsr
        lsr
        sta blast_row
        lda #0
        sta blast_side
        txa
        pha
        lda #4
        ldx #7
        jsr small_ring
        pla
        tax
        clc
        rts
ice:    ldy r_kind,x
        cpy #K_SMALL                    ; small ones break as always
        beq normal
        cpy #K_BIG
        bcs big
        lda r_col,x                     ; medium ones break when they are frozen already,
        cmp #3
        bne freeze
        txa                             ; but not by the same shot
        ldy shot_beam
        cmp bm_hit,y
        bne normal
        sec
        rts
freeze: lda #3
        sta r_col,x
        lsr r_spinv,x
        jsr slower                      ; a quarter of its speed: time for the second shot
        jsr slower
        txa
        ldy shot_beam
        sta bm_hit,y
        lda #SFX_THUD
        sta sound
        sec
        rts
big:    ldy slot_pair,x
        lda big_flash,y                 ; one beam counts once
        bne normal
        lda #3
        sta big_col,y
        txa
        pha
        lda pair_slot,y
        clc
        adc first_slot
        tax
        jsr four
        inx
        jsr four
        pla
        tax
        clc
        rts
four:   ldy #4
:       jsr slower
        inx
        dey
        bne :-
        rts
slower: lda r_vh,x                      ; half as fast, whichever way it flies
        cmp #$80
        ror r_vh,x
        ror r_vl,x
        rts
.endproc
