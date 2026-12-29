; ---------------------------------------------------------------------------
; The table of a round: how many rocks a dragon has bumped into and how many it has shot, one line for each size, and how
; often it has fallen. Alone it stands on the right; with two dragons in the middle, the first one's numbers on the left,
; the second one's on the right, and the better one of two numbers shines. The rocks beside the numbers are sprites that
; turn in their places in the bands (rocks.s); only the pebbles are characters.
; ---------------------------------------------------------------------------
TALLY_ROWS  = 6                 ; its head, four sizes, falls
TALLY_PACE  = 14                ; frames from one row to the next
TALLY_Y     = 130
TALLY_LOCK  = 50                ; frames until the button counts
ICONS       = DYN               ; eight characters: bumped into, shot
.segment "RODATA"
tally_rows:   .byte 0, 2, 6, 10, 15, 22
size_of:      .byte 0, 2, 4, 4, 6, 6, 6, 6      ; kind of a rock -> its place in tally
tally_x:      .byte 13, 148                     ; two dragons at both sides
number_cols:  .byte 29, 35                      ; one dragon
              .byte 8, 13, 25, 30               ; two
icon_x:       .byte 12 + 22*4, 12 + 17*4        ; where a big rock begins
tally_inks:   .byte 10, 13                      ; bumped into, shot
shine:        .byte 1, 7, 1, 15
.segment "BEHIND"
icon_bits:                                      ; two pictures of 2 x 2 characters, the left half first
        .byte %00000001,%00010001,%00001001,%00000101,%01110111,%00011111,%00001111,%01111111
        .byte %00001111,%00011111,%01110111,%00000101,%00001001,%00010001,%00000001,%00000000
        .byte %00000000,%00010000,%00100000,%01000000,%11011100,%11110000,%11100000,%11111100
        .byte %11100000,%11110000,%11011100,%01000000,%00100000,%00010000,%00000000,%00000000
        .byte %00000001,%00000001,%00000111,%00011001,%00100001,%00100001,%01000000,%11111001
        .byte %01000000,%00100001,%00100001,%00011001,%00000111,%00000001,%00000001,%00000000
        .byte %00000000,%00000000,%11000000,%00110000,%00001000,%00001000,%00000100,%00111110
        .byte %00000100,%00001000,%00001000,%00110000,%11000000,%00000000,%00000000,%00000000

; --- counting -----------------------------------------------------------------------------
.segment "CODE3"
.proc tally_met                         ; the dragon "player" has met a rock of kind Y; keeps X
        cpy #K_BIG
        bcc :+
        ldy player                      ; a big one stays: only once
        lda shield,y
        bne out
        ldy #K_BIG
:       lda size_of,y
        ldy player
        jmp tally_add
out:    rts
.endproc
.proc tally_dust                        ; a pebble has been shot: keeps X
        ldy #0
.endproc                                ; falls through
.proc tally_shot                        ; the dragon "shooter" has shot a rock of kind Y; keeps X
        inc lap_rocks
        bne :+
        inc lap_rocks+1
:       lda size_of,y
        ora #SHOT_AT
        ldy shooter
.endproc                                ; falls through
.proc tally_add                         ; place A of dragon Y (which has been loaded last: the zero flag); keeps X
        beq :+
        ora #DRAGON_AT
:       stx keep+1
        tax
        inc tally,x
        bne keep
        inc tally+1,x
keep:   ldx #0
        rts
.endproc

; --- the page -----------------------------------------------------------------------------
.proc tally_open
        jsr rocks_clear
        jsr behind
        ldx #63
:       lda icon_bits,x
        sta CHARSET + ICONS*8,x
        dex
        bpl :-
        jsr front_again
.ifndef TAPE
        lda saved_count
        bne :+
        lda #FILE_TABLE                 ; lost: the table of the high scores is next, now or from the menu
        sta disk_want
        bne :++                         ; always
:       jsr film_want
:
.endif
        ldx players                     ; who has fallen comes back, but it is sad
ship:   dex
        bmi :++
        lda ship_mode,x
        cmp #M_WIN
        beq ship
        lda #M_SAD
        sta ship_mode,x
        lda #0
        sta safe,x
        sta shield,x
        lda #TALLY_Y
        sta ship_y,x
        lda #<-24
        cpx #0
        beq :+
        lda #174
:       sta ship_xh,x
        bne ship                        ; always
:       lda #0
        sta tally_row
        rts
.endproc

.proc tally_frame
        lda tally_row
        cmp #TALLY_ROWS
        bcs all
        lda fired                       ; all at once?
        bne :+
        lda calm_time
        cmp #TALLY_PACE
        bcc out
:       lda #0
        sta calm_time
        lda #SFX_THUD
        sta sound
        ldx tally_row
        jsr tally_line
        inc tally_row
out:    rts
all:    lda frame                       ; the better ones shine: one row after the other
        and #7
        beq text
        cmp #TALLY_ROWS
        bcs button
        tax
        jsr tally_numbers
        jmp button
text:   lda frame                       ; the last line: what has happened, what the button does, a new high score
        and #$38
        bne button
        ldx #24
        jsr clear_row
        lda frame
        asl
        rol
        rol
        and #3
        tay
        cpy #2
        bne :+
        jsr place_of_score
        txa
        beq high_
        ldy #2
:       tya
        ldx saved_count
        beq :+
        ora #4
:       tay
        ldx tally_texts,y
        .byte $2c                       ; skips the next instruction
high_:  ldx #t_newhigh
        jsr text_from
        lda #7
        ldx #24
        ldy #0
        jsr print_at
button: lda calm_time
        cmp #TALLY_LOCK
        bcc out
        lda fired
        beq out
        lda saved_count
        beq :+
.if .defined(TAPE) && (!.defined(CART))
        jmp quiet_start                 ; the next round
.else
        jmp film_go
.endif
:       jsr score_entered
        cpx #TABLE_SIZE
        beq :+
        ldy #2
        jmp table_open                  ; which goes on to the menu
:       pla                             ; (calm_frame has called this)
        pla
        jmp to_menu
.endproc
.segment "RODATA"
tally_texts: .byte t_over, t_mainmenu, t_over, t_mainmenu
             .byte t_survived, t_start, t_survived, t_start

.segment "CODE3"
.proc tally_line                        ; row X of the table appears
        txa
        bne :+
        jmp head
:       pha
        jsr tally_numbers
        pla
        tax
        dex                             ; --- what it is about ---
        bne :+
        jmp dust
:       ldy first_slot
        lda icon_x,y
        sta tmp+1
        dex
        beq small
        dex
        beq medium
        dex
        bne :+
        jmp big
:
        ldx #5*SLOTS + 1                ; falls: a burst
        lda #K_GREASE
        jsr one
        jsr burst_pictures
        lda #$20
        sta r_spinv,x
        lda #7
        sta r_col,x
        lda #BAND_TOP + 5*BAND_H + FIRST_Y
        bne place
small:  ldx #1*SLOTS + 1
        lda #K_SMALL
        jsr one
        lda #BAND_TOP + 6*8 + 4 - 6
        bne place
medium: ldx #2*SLOTS + 1
        lda #K_MED1
        jsr one
        lda #BAND_TOP + 10*8 + 4 - 9
place:  sta r_y,x
        sta r_cy,x
        rts
one:    sta new_kind                    ; it stands still in slot X
        jsr set_kind
        lda #15                         ; always grey, whatever colour they had in the round
        sta r_col,x
        lda #0
        sta r_vl,x
        sta r_vh,x
        sta r_xl,x
        sta r_wob,x
        sta r_wobv,x
        sta r_amp,x
        lda tmp+1
        clc
        adc #6
        sta r_xh,x
        rts
dust:   ldx #1                          ; three pebbles
:       stx count
        lda dust_row,x
        tax
        jsr row_pointers
        ldx count
        ldy first_slot
        beq @one
        inx
        inx
@one:   ldy dust_col,x
        lda #CH_PEBBLE
        sta (p),y
        sta (bk),y
        lda #15
        sta (r),y
        sta (bc),y
        ldx count
        dex
        bpl :-
        rts
big:    lda #BAND_TOP + 3*BAND_H + FIRST_Y
        sta tmp
        lda tmp+1
        sta save_x
        lda #0
        sta tmp+1                       ; it does not move
        sta band
        sta count
        lda #$50
        sta tmp+2
        lda #12
        sta tmp+3
        ldx #3*SLOTS + 1
@part:  jsr @half                       ; like big_spawn: both bands hold all of it
        txa
        clc
        adc #SLOTS
        tax
        jsr @half
        txa
        sec
        sbc #SLOTS - 1
        tax
        inc count
        lda count
        cmp #4
        bne @part
        rts
@half:  jsr big_spawn::quarter
        lda count
        and #1
        beq :+
        lda #12
:       clc
        adc save_x
        sta r_xh,x
        rts
head:   ldx players                     ; --- its head: two pictures over the columns ---
        dex
        txa
        asl
        tax                             ; 0 or 2
:       stx offset
        jsr one_head
        ldx offset
        inx
        cpx #2                          ; one dragon: columns 0 and 1, two: 2 to 5
        beq :+
        cpx #6
        bne :-
:       rts
one_head:
        txa
        and #1
        tay
        lda tally_inks,y
        sta tmp
        tya
        asl
        asl
        adc #ICONS
        sta tmp+1
        ldy number_cols,x
        iny
        sty column
        ldx #0
        jsr two
        ldx #1
two:    jsr row_pointers
        ldy column
        lda tmp+1
        jsr cell
        iny
        lda tmp+1
        clc
        adc #2
        jsr cell
        inc tmp+1
        rts
cell:   sta (p),y
        sta (bk),y
        lda tmp
        sta (r),y
        sta (bc),y
        rts
.endproc

.proc tally_numbers                     ; the numbers of row X (1-5)
        stx along_from
        lda tally_rows,x
        tax
        jsr row_pointers
        lda players
        asl
        sta along                       ; columns to do
next:   dec along
        bpl :+
        rts
:       lda along                       ; --- where is it? ---
        lsr
        tay                             ; Y = dragon
        ldx along_from
        cpx #5
        bne :+
        lda along
        lsr
        bcs next                        ; falls: only one number for each
        tya
        adc #FALLS
        tax
        lda #0
        sta tmp+1
        tya
        eor #1
        adc #FALLS                      ; (carry is clear)
        tay
        lda tally,y
        sta tmp+2
        lda #0
        beq values
:       txa
        rol                             ; row * 2 (+ 1)
        and #$fe
        sbc #1                          ; - 2 with the carry clear, - 1 with it set
        and #$fe
        sta tmp
        lda along
        and #1
        beq :+
        lda #SHOT_AT
:       ora tmp
        cpy #0
        beq :+
        ora #DRAGON_AT
:       tax
        eor #DRAGON_AT                  ; the other dragon's
        tay
        lda tally+1,x
        sta tmp+1
        lda tally,y
        sta tmp+2
        lda tally+1,y
values: sta tmp+3
        lda tally,x
        sta tmp
        lda along                       ; --- its colour ---
        and #1
        tay
        lda tally_inks,y
        sta plain
        lda players
        lsr
        bcs ink                         ; alone
        lda tmp                         ; compare
        cmp tmp+2
        bne :+
        lda tmp+1
        cmp tmp+3
        beq ink                         ; the same
:       lda tmp
        cmp tmp+2
        lda tmp+1
        sbc tmp+3
        lda #0                          ; carry set: it is the larger one
        rol
        cpy #1                          ; fewer bumps and more hits are better
        beq :+
        eor #1
:       tay
        lda #12
        cpy #0
        beq :+
        lda frame
        lsr
        lsr
        lsr
        clc
        adc along_from
        and #3
        tay
        lda shine,y
:       sta plain
ink:    ldx along                       ; --- three digits ---
        lda first_slot
        beq :+
        inx
        inx
:       ldy number_cols,x
        ldx #0
:       lda tmp                         ; hundreds
        cmp #100
        lda tmp+1
        sbc #0
        bcc :+
        sta tmp+1
        lda tmp
        sbc #100
        sta tmp
        inx
        cpx #9
        bcc :-
:       stx shift                       ; 0 as long as there has been no digit
        txa
        jsr digit
        ldx #0
        lda tmp
:       cmp #10
        bcc :+
        sbc #10
        inx
        cpx #9
        bcc :-
:       pha
        txa
        ora shift
        sta shift
        txa
        jsr digit
        pla
        inc shift
        jsr digit
        jmp next
digit:  clc
        adc #CH_0
        ldx shift
        bne :+
        txa                             ; no 0 in front
:       sta (p),y
        sta (bk),y
        lda plain
        sta (r),y
        sta (bc),y
        iny
        rts
.endproc
.segment "RODATA"
dust_row: .byte 2, 3
dust_col: .byte 24, 25, 19, 20
