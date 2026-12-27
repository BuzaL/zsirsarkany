; ---------------------------------------------------------------------------
; Rocks: 6 bands x 5 slots. A big rock is four sprites and borrows the first four
; slots of two neighbouring bands (both bands hold the same values, so the
; interrupt between them changes nothing).
; ---------------------------------------------------------------------------
X_RIGHT  = 172                  ; just behind the right border (2-pixel units)
X_GONE   = 200                  ; anything from here to 255 has left the screen

.segment "RODATA"
slot_top:  .repeat ROCKS, i     ; first line of the slot's band
           .byte BAND_TOP + (i / SLOTS) * BAND_H
           .endrepeat
slot_pair: .repeat ROCKS, i
           .byte i / (2 * SLOTS)
           .endrepeat
band_slot: .repeat BANDS, i
           .byte i * SLOTS
           .endrepeat
band_top:  .repeat BANDS, i
           .byte BAND_TOP + i * BAND_H
           .endrepeat
pair_slot: .byte 0, 2 * SLOTS, 4 * SLOTS

.segment "CODE"
.proc rocks_clear
        ldx #ROCKS-1
        lda #K_FREE
:       sta r_kind,x
        dex
        bpl :-
        lda #0
        ldx #2
:       sta big_flash,x
        dex
        bpl :-
        lda #$ff
        sta big_wanted
        rts
.endproc

; --- move everything and write the hidden half of the sprite buffers --------------
.proc rocks_update
        ldx #0
        ldy back
next_band:
        lda #SLOTS
        sta count
        lda first_slot
        beq slot
        lda so_y+3                      ; two players: the second dragon's head
        sta b_y,y
        lda so_x+3
        sta b_x,y
        lda so_ptr+3
        sta b_ptr,y
        lda so_col+3
        sta b_col,y
        lda so_msb+3
        lsr
        ror msb
        inx
        iny
        dec count
slot:   lda r_kind,x
        bne live
empty:  sta b_y,y                       ; line 0 is never visible
        clc
        ror msb
        inx
        iny
        dec count
        bne slot
        jmp band_done
gone:   lda #K_FREE
        sta r_kind,x
        beq empty
far_gone:
        jmp gone
live:   sec
        lda r_xl,x
        sbc r_vl,x
        sta r_xl,x
        lda r_xh,x
        sbc r_vh,x
        cmp #X_GONE
        bcs far_gone
        sta r_xh,x
        lda count                       ; floating and turning: every second frame is enough
        eor frame                       ; (by place in the band: copies must stay in step)
        lsr
        bcc :+
        jmp same
:       lda r_wob,x                     ; float up and down
        clc
        adc r_wobv,x
        sta r_wob,x
        lsr
        lsr
        lsr
        ora r_amp,x
        stx save_x
        tax
        lda wobble,x
        ldx save_x
        clc
        adc r_y,x
        sta r_cy,x
        lda r_spin,x                    ; turn
        clc
        adc r_spinv,x
        sta r_spin,x
        bcc same
        lda r_frame,x
        clc
        adc r_step,x
        cmp r_span,x
        bcc :+
        sbc r_span,x
        sta r_frame,x
        lda r_kind,x
        cmp #K_BOOM                     ; an explosion plays once
        bne turning
        jmp gone
turning:
        lda r_frame,x
        clc
:       sta r_frame,x
        adc r_base,x
        sta r_ptr,x
same:   lda r_cy,x
        sta b_y,y
        lda r_ptr,x
        sta b_ptr,y
        lda r_col,x
        sta b_col,y
        lda r_xl,x                      ; 2-pixel units and a fraction -> pixels
        asl
        lda r_xh,x
        rol
        sta b_x,y
        ror msb
        inx
        iny
        dec count
        beq band_done
        jmp slot
band_done:
        lda msb                         ; bits 3-7 are ours, 0-2 the dragon's
        and #$f8
        ora ship_msb
        sta b_msb-SLOTS,y
        cpx #ROCKS
        beq :+
        jmp next_band
:       ldx #2                          ; big rocks stop glowing
flash:  lda big_flash,x
        beq :+
        dec big_flash,x
        bne :+
        lda big_col,x
        jsr paint_big
:       dex
        bpl flash
        rts
.endproc

.proc paint_big                         ; A = colour, X = pair; keeps X
        sta tmp
        lda pair_slot,x
        clc
        adc first_slot
        tay
        jsr four
        iny
        jsr four
        rts
four:   lda #4
        sta count
:       lda r_kind,y
        cmp #K_BIG
        bcc skip
        cmp #K_COPY+1
        bcs skip
        lda tmp
        sta r_col,y
skip:   iny
        dec count
        bne :-
        rts
.endproc

; Near the hole everything falls to the right, faster and faster.
.proc rocks_gravity
        lda frame                       ; a quarter of them in every frame
        and #3
        clc
        adc #ROCKS-4
        tax
next:   lda r_kind,x
        beq skip
        cmp #K_GREASE
        beq :+
        cmp #K_BIG                      ; the big ones are too heavy
        bcs skip
:       lda r_vl,x
        sec
        sbc #GRAVITY
        sta r_vl,x
        bcs :+
        dec r_vh,x
:       lda r_xh,x                      ; swallowed at the middle of the hole
        cmp hole_x
        bcc skip
        ldy hole_shown                  ; only in the bands it covers
        txa
        cmp hole_slot_a,y
        bcc skip
        cmp hole_slot_b,y
        bcs skip
        lda #K_FREE
        sta r_kind,x
skip:   dex
        dex
        dex
        dex
        bpl next
        rts
.endproc

hole_slot_a: .byte 10, 10, 5, 5
hole_slot_b: .byte 20, 20, 25, 25

; --- new rocks ---------------------------------------------------------------------
.proc rocks_spawn                       ; once per 32nd note
        ldx part
        lda lv_step,x
        beq done
        dec until_rock
        beq :+
done:   rts
:
        sec
        sbc round                       ; later rounds are denser
        bcc :+
        cmp #3
        bcs :++
:       lda #3
:       sta until_rock
        jsr random
        cmp lv_big,x
        bcs normal
        lda big_wanted
        bpl normal
        jsr random                      ; ask for a pair of bands to empty itself
        and #3
        cmp #3
        beq normal
        sta big_wanted
normal: jsr random
        cmp #GREASE_CHANCE
        lda #K_GREASE
        bcc kind
        jsr random
        cmp lv_small,x
        lda #K_SMALL
        bcc kind
        jsr random
        and #1
        adc #K_MED1-1                   ; carry is set
        cmp #K_MED2+1
        bcc kind
        lda #K_MED1
kind:   sta new_kind
        jsr random
        cmp lv_aim,x
        bcs any
        lda frame                       ; the band of one of the dragons
        and first_slot
        tay
        lda ship_y,y
        sec
        sbc #BAND_TOP - 8
        ldy #$ff
        sec
:       iny
        sbc #BAND_H
        bcs :-
        cpy #BANDS
        bcc set
any:    jsr random
        and #7
        cmp #BANDS
        bcs any
        cmp band                        ; not twice in the same band
        beq any
        tay
set:    sty band
        jsr free_slot
        bcs :+
        jmp make_rock
:       rts
.endproc

; X = a free slot of band Y; carry set if there is none
.proc free_slot
        tya
        lsr
        cmp big_wanted
        beq last_only                   ; the first four are kept for a big rock
        ldx band_slot,y
        inx
        inx
        inx
        inx
        lda #SLOTS
        sec
        sbc first_slot
        tay
:       lda r_kind,x
        beq found
        dex
        dey
        bne :-
none:   sec
        rts
last_only:
        lda first_slot
        bne none
        lda band_slot,y
        clc
        adc #4
        tax
        lda r_kind,x
        bne none
found:  clc
        rts
.endproc

; new_kind in slot X at the edge of the screen
.proc make_rock
        jsr set_kind
        lda #X_RIGHT
        sta r_xh,x
        jsr random
        sta r_xl,x
        jsr random_speed
        ldy part
        cpy #HOLE_PART
        bcc :+
        lda #0                          ; from behind, slowly at first
        sta r_xh,x
        sec
        sbc r_vl,x
        sta r_vl,x
        lda #0
        sbc r_vh,x
        sta r_vh,x
:       rts
.endproc

.proc random_speed
        ldy part
        jsr random
        and lv_speed_rand,y
        clc
        adc lv_speed_lo,y
        sta r_vl,x
        lda lv_speed_hi,y
        adc #0
        sta r_vh,x
        lda round                       ; + 1/8 pixel per round
        cmp #9
        bcc :+
        lda #8
:       asl
        asl
        asl
        asl
        clc
        adc r_vl,x
        sta r_vl,x
        bcc :+
        inc r_vh,x
:       rts
.endproc

; Everything but place and speed for new_kind in slot X
.proc set_kind
        ldy new_kind
        tya
        sta r_kind,x
        lda k_base,y
        sta r_base,x
        sta r_ptr,x
        lda k_span,y
        sta r_span,x
        lda k_wobble,y
        sta r_amp,x
        lda #0
        sta r_frame,x
        sta r_spin,x
        lda slot_top,x
        clc
        adc #FIRST_Y
        sta r_y,x
        sta r_cy,x
        jsr random
        sta r_wob,x
        jsr random
        and #6
        clc
        adc #2
        sta r_wobv,x
        jsr random
        and #$7f
        adc #$40
        sta r_spinv,x
        lda #1                          ; which way it turns
        sta r_step,x
        jsr random
        bpl :+
        lda r_span,x
        sec
        sbc #1
        beq :+
        sta r_step,x
:       jsr random
        and #7
        tay
        lda rock_colours,y
        ldy new_kind
        cpy #K_GREASE
        bne :+
        lda #7
:       sta r_col,x
        rts
.endproc

; A big rock enters as soon as its eight slots are free.
.proc big_spawn
        ldy big_wanted
        bpl :+
no:     rts
:       lda part
        cmp #HOLE_PART
        bcc :+
        jmp cancel
:        lda pair_slot,y
        clc
        adc first_slot
        tax
        ldy #4
:       lda r_kind,x
        ora r_kind+SLOTS,x
        bne no
        inx
        dey
        bne :-
        ldy big_wanted
        lda #BIG_HP
        sta big_hp,y
        jsr random
        and #7
        tax
        lda rock_colours,x
        sta big_col,y
        sta tmp+3
        lda pair_slot,y
        clc
        adc first_slot
        tax
        jsr random
        and #7                          ; it keeps this height
        clc
        adc slot_top,x
        adc #FIRST_Y
        sta tmp                         ; upper quarters
        jsr random
        and #$3f
        adc #$70
        sta tmp+1                       ; speed: slow
        jsr random
        and #$3f
        adc #$30
        sta tmp+2                       ; turning speed
        jsr random
        sta band                        ; which way (borrowed variable)
        lda #0
        sta count
part4:  jsr quarter
        txa
        pha
        clc
        adc #SLOTS
        tax
        jsr quarter
        lda count                       ; the band that does not own the quarter
        cmp #2                          ; upper ones belong to the first band
        pla
        tay
        lda #K_COPY
        bcs :+
        sta r_kind+0,x
        bcc :++
:       sta r_kind,y
:       tya
        tax
        inx
        inc count
        lda count
        cmp #4
        bne part4
cancel: lda #$ff
        sta big_wanted
        rts

quarter:                                ; count = 0-3, X = slot
        lda count
        clc
        adc #K_BIG
        sta r_kind,x
        lda count
        adc #SPR_BIG
        sta r_base,x
        sta r_ptr,x
        lda #BIG_FRAMES * 4
        sta r_span,x
        lda #4
        bit band
        bpl :+
        lda #BIG_FRAMES * 4 - 4
:       sta r_step,x
        lda #0
        sta r_xl,x
        sta r_amp,x
        sta r_wob,x
        sta r_wobv,x
        sta r_frame,x
        sta r_spin,x
        sta r_vh,x
        lda tmp+1
        sta r_vl,x
        lda tmp+2
        sta r_spinv,x
        lda tmp+3
        sta r_col,x
        ldy count
        lda quarter_x,y
        sta r_xh,x
        lda tmp
        clc
        adc quarter_y,y
        sta r_y,x
        sta r_cy,x
        rts
quarter_x: .byte X_RIGHT, X_RIGHT+12, X_RIGHT, X_RIGHT+12
quarter_y: .byte 0, 0, 21, 21
.endproc

; --- hits ---------------------------------------------------------------------------
; Who touches whom: rocks against dragons and beams, half of the rocks in every frame
.proc rocks_hits
        lda frame
        and #1
        clc
        adc #ROCKS-2
        tax
next:   ldy r_kind,x
        lda k_flags,y
        bne solid
skip:   dex
        dex
        bpl next
        rts
solid:  sta tmp+3
        lda r_cy,x                      ; tmp = top, tmp+1 = bottom
        clc
        adc k_top,y
        sta tmp
        adc k_height,y
        sta tmp+1
        lda r_xh,x                      ; r = left, r+1 = right
        clc
        adc k_left,y
        sta r
        adc k_width,y
        bcs skip
        sta r+1
        bit tmp+3
        bvc no_beam
        lda r                           ; the column of its middle
        sec
        sbc #8
        bcc no_beam
        lsr
        lsr
        cmp #40
        bcs no_beam
        tay
        .repeat ::NUM_BEAMS, i            ; is a beam as high as the rock there?
        lda bm_path + i*40,y
        beq :+
        clc
        adc #50
        cmp tmp+1
        bcs :+
        adc #4
        cmp tmp
        bcs shot
:
        .endrepeat
        jmp no_beam
shot:   jsr rock_shot
        jmp skip
no_beam:
        ldy players
ship:   dey
        bpl :+
        jmp skip
:       lda ship_mode,y
        bne ship
        lda ship_y,y
        clc
        adc #5
        cmp tmp+1
        bcs ship
        adc #11
        cmp tmp
        bcc ship
        lda ship_xh,y
        adc #2                          ; carry is set: + 3
        cmp r+1
        bcs ship
        adc #19
        cmp r
        bcc ship
        sty player
        lda tmp+3
        lsr
        bcs take
        lda safe,y
        bne ship
        jsr ship_hit
        ldy r_kind,x                    ; small ones break on the dragon
        cpy #K_BIG
        bcs :+
        jsr explode
:       jmp skip
take:   jsr take_grease
        jmp skip
.endproc

.proc rock_shot                         ; X = slot, keeps X
        ldy r_kind,x
        cpy #K_BIG
        bcs big
        jsr add_kind_score
        lda #4
        sta sound
        cpy #K_SMALL
        beq explode
        jsr random
        cmp #SPLIT_CHANCE
        bcs explode
        lda #K_SMALL                    ; the rest flies on, a little faster
        sta new_kind
        lda r_vl,x
        pha
        lda r_vh,x
        pha
        jsr set_kind
        pla
        sta r_vh,x
        pla
        clc
        adc #$30
        sta r_vl,x
        bcc :+
        inc r_vh,x
:       rts
big:    ldy slot_pair,x
        lda big_flash,y                 ; one beam counts once
        beq :+
        rts
:       lda #14
        sta big_flash,y
        txa
        pha
        tya
        tax
        dec big_hp,x
        beq :+
        lda #1
        jsr paint_big
        lda #5
        sta sound
        jmp back_x
:       jsr big_break
back_x: pla
        tax
        rts
.endproc

.proc explode                           ; slot X turns into an explosion, keeps X
        lda r_cy,x                      ; it must end before the band does
        ldy r_kind,x
        cpy #K_BIG
        bcs :+
        sta r_y,x
        lda slot_top,x
        clc
        adc #FIRST_Y + 3
        cmp r_y,x
        bcc :+
        lda r_y,x
:       sta r_y,x
        sta r_cy,x
        lda #K_BOOM
        sta r_kind,x
        lda #SPR_EXPLOSION
        sta r_base,x
        sta r_ptr,x
        lda #EXPLOSION_FRAMES
        sta r_span,x
        lda #1
        sta r_step,x
        lda #0
        sta r_frame,x
        sta r_spin,x
        sta r_amp,x
        sta r_wob,x
        sta r_wobv,x
        lda #$a0
        sta r_spinv,x
        lda #7
        sta r_col,x
        rts
.endproc

.proc big_break                         ; X = pair
        lda #0
        sta big_flash,x
        lda #<SCORE_BIG
        sta tmp
        lda #>SCORE_BIG
        jsr add_score
        lda #4
        sta sound
        lda pair_slot,x
        clc
        adc first_slot
        sta q
        lda #2
        sta q+1
half:   ldx q
        lda #4
        sta count
:       lda r_kind,x
        beq :+
        jsr explode
:       inx
        dec count
        bne :--
        lda q
        clc
        adc #SLOTS
        sta q
        dec q+1
        bne half
        sec                             ; two pieces fly on, one in each band
        sbc #2 * SLOTS
        tax
        jsr piece
        txa
        clc
        adc #SLOTS
        tax
piece:  lda r_kind,x
        beq :+                          ; that corner has already left
        jsr random
        and #1
        clc
        adc #K_MED1
        sta new_kind
        lda r_vl,x
        pha
        jsr set_kind
        lda r_xh,x
        clc
        adc #6
        cmp #X_GONE
        bcs :+
        sta r_xh,x
:       pla
        sta tmp
        jsr random
        and #$3f
        adc tmp
        sta r_vl,x
        bcc :+
        inc r_vh,x
:       rts
.endproc
