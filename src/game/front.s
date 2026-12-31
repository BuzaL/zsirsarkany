; ---------------------------------------------------------------------------
; The point of no return: a red front crosses the screen from right to left. Who is
; behind it falls into the hole; who is still flying when it stops has survived.
; One character is drawn anew for every step, so 25 rows move for the price of one. When the haze of the red zone (zone.s) is there, it
; begins just behind the line: then there is a character for each place of the line, with the haze to its right, and nothing is drawn.
; ---------------------------------------------------------------------------
FRONT_BAR = SWALLOW_BAR - 6     ; when it starts
.segment "RODATA"
.segment "LATE"                         ; (room)
front_short: .byte FRONT_SHORT
FRONT_RED = 1                           ; 1 = the line is as red as the haze behind it, 0 = it goes on glowing, and the haze in its column with it
.segment "CODE3"
front_glow: .byte 10, 2
front_haze: .byte 0                     ; the first character of the line with haze (three of them), 0 = they are not there
.segment "RODATA"

.segment "CODE"
.proc front_start
        lda #1
        sta front_on
        lda #159
        sta front_x
        lda #0
        sta front_xl
        sta front_haze                  ; (zone_frame changes both)
.if ::FRONT_RED
        lda #10
        sta front_glow
.endif
        lda #39
        sta front_col
        jmp front_draw
.endproc

.proc front_update
        lda front_on
        bne :+
        rts
:       lda music_scale                 ; a faster song leaves less time for its way
        lsr
        clc
        adc #FRONT_SPEED
        sta tmp
        lda front_xl
        sec
        sbc tmp
        sta front_xl
        bcs same
        dec front_x
        jsr front_draw
        lda m_front
        ldy round                       ; its first times it stops earlier
        cpy #STAGES
        bcs :+
        adc front_short,y
:       cmp front_x
        bcc same
        bcs survived                    ; always
same:   ldx players                     ; who is behind it?
next:   dex
        bmi done
        lda ship_mode,x
        bne next
        lda ship_xh,x                   ; the dragon's middle, 12 = left edge of the screen
        cmp front_x
        bcc next
        txa
        tay
        lda #M_EATEN
        jsr ship_end
        jmp next
done:   rts
.endproc

.proc survived                          ; everybody still flying gets away
        jsr front_stop
        ldx players
next:   dex
        bmi done
        lda ship_mode,x
        bne next
        inc saved_count
        sta tmp
        lda #>SCORE_SAVED
        jsr add_score
        txa
        tay
        lda #0
        sta safe,x
        sta turning,x
        lda #1                          ; its face to the left, so the pictures are in order
        sta face,x
        lda #M_WIN
        jsr ship_end
        jmp next
done:   rts
.endproc

.proc front_stop
        lda front_on
        beq :+
        lda #0
        sta front_on
        beq front_wipe                  ; always
:       rts
.endproc

; A column of 25 characters: five rows apart in the code, the index goes through the other four.
.macro column_cells
        .local rows
        clc
rows:
        .repeat 5, i
        column_cell i * 200
        .endrepeat
        tya
        adc #40                         ; carry stays clear: at most 39 + 160
        tay
        cpy #200
        bcc rows
.endmacro

.proc front_wipe                        ; the still picture back into its column
.macro column_cell at
        lda STILL + at,y
        sta SCREEN + at,y
        lda STILL_COLOURS + at,y
        sta COLOURS + at,y
.endmacro
        ldy front_col
        column_cells
        rts
.endproc

.proc front_draw
        lda front_x
        and #3
        tax
        lda front_haze
        beq plain
        cpx #3                          ; at the right edge of its character there is no room for haze: the line alone
        bcs plain
        txa
        adc front_haze                  ; (carry is clear)
        bne drawn                       ; always
plain:  lda bits,x                      ; the character in all four sets
        ldy #7
:       sta CHARSET + CH_FRONT*8,y
        sta CHARSET + $800 + CH_FRONT*8,y
        sta CHARSET + $1000 + CH_FRONT*8,y
        sta CHARSET + $1800 + CH_FRONT*8,y
        dey
        bpl :-
        lda #CH_FRONT
drawn:  sta character+1
        lda front_x
        lsr
        lsr
        cmp front_col
        beq :+
        pha
        jsr front_wipe
        pla
        sta front_col
:       lda last_tick                   ; it glows slowly with the beat
        and #8
        lsr
        lsr
        lsr
        tax
        lda front_glow,x
        sta tmp
character:
        ldx #CH_FRONT
        ldy front_col
        clc
:       lda tmp
        .repeat 5, i
        sta COLOURS + i*200,y
        .endrepeat
        txa
        .repeat 5, i
        sta SCREEN + i*200,y
        .endrepeat
        tya
        adc #40                         ; as above
        tay
        cpy #200
        bcc :-
        rts
.segment "EXTRA"
bits:   .byte %11000000, %00110000, %00001100, %00000011
.segment "CODE"
.endproc
