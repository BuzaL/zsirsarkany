; ---------------------------------------------------------------------------
; The black hole: four sizes, each with four pictures of its spiral. The pictures
; live in four copies of the character set, so turning costs nothing. A new size is
; loaded a little every frame behind the scenes.
; ---------------------------------------------------------------------------
LOAD_BYTES = 80                 ; per frame; the last piece must end inside the character set
.assert DYN*8 + (HOLE3_CHARS*8+LOAD_BYTES-1)/LOAD_BYTES*LOAD_BYTES <= 2048, error, "LOAD_BYTES spills over"

.segment "RODATA"
h_data_lo: .lobytes hole0_data, hole1_data, hole2_data, hole3_data
h_data_hi: .hibytes hole0_data, hole1_data, hole2_data, hole3_data
h_map_lo:  .lobytes hole0_map, hole1_map, hole2_map, hole3_map
h_map_hi:  .hibytes hole0_map, hole1_map, hole2_map, hole3_map
h_col_lo:  .lobytes hole0_col, hole1_col, hole2_col, hole3_col
h_col_hi:  .hibytes hole0_col, hole1_col, hole2_col, hole3_col
h_size:    .byte HOLE0_W, HOLE1_W, HOLE2_W, HOLE3_W
h_bytes_lo: .byte <(HOLE0_CHARS*8), <(HOLE1_CHARS*8), <(HOLE2_CHARS*8), <(HOLE3_CHARS*8)
h_bytes_hi: .byte >(HOLE0_CHARS*8), >(HOLE1_CHARS*8), >(HOLE2_CHARS*8), >(HOLE3_CHARS*8)
h_chunks:  .byte (HOLE0_CHARS*8+LOAD_BYTES-1)/LOAD_BYTES, (HOLE1_CHARS*8+LOAD_BYTES-1)/LOAD_BYTES
           .byte (HOLE2_CHARS*8+LOAD_BYTES-1)/LOAD_BYTES, (HOLE3_CHARS*8+LOAD_BYTES-1)/LOAD_BYTES
SCREEN_BITS = ((SCREEN & $3c00) >> 6)
set_bits:  .byte SCREEN_BITS, SCREEN_BITS | 2, SCREEN_BITS | 4, SCREEN_BITS | 6
load_set:  .byte 0, 1, 2, 3, 0          ; set 0 stays on screen until the others are ready

.segment "BSS"
load_src:  .res 2
load_dst:  .res 2
hole_x:    .res 1                       ; its middle in 2-pixel units
hole_turn: .res 1

.segment "CODE"
.proc hole_reset
        lda #$ff
        sta hole_shown
        sta hole_x
        lda #40
        sta hole_col
        lda #0
        sta load_step
        sta hole_turn
        lda set_bits
        sta charset_bits
        rts
.endproc

.proc hole_bar                          ; a new bar: look up size and place
        lda bar
        sec
        sbc #HOLE_BAR
        bcc no
        cmp #SWALLOW_BAR - HOLE_BAR
        bcs no
        tax
        lda hole_column,x
        sta hole_to
        lda hole_size,x
        sta hole_next
        cmp hole_shown
        beq hole_draw                   ; same size: just a step closer
        lda set_bits                    ; hold still on set 0 while loading
        sta charset_bits
        ldx #1
        stx load_step
start:  ldx hole_next                   ; load_step = 1, 2, 3, 4 fills sets 1, 2, 3, 0
        lda h_chunks,x
        sta load_pages
        lda h_data_lo,x
        sta load_src
        lda h_data_hi,x
        sta load_src+1
        lda load_step
        cmp #4
        bcs first
        tay                             ; skip the pictures before this one
:       clc
        lda load_src
        adc h_bytes_lo,x
        sta load_src
        lda load_src+1
        adc h_bytes_hi,x
        sta load_src+1
        dey
        bne :-
first:  ldx load_step
        lda load_set,x
        asl
        asl
        asl
        clc
        adc #>(CHARSET + DYN*8)
        sta load_dst+1
        lda #<(CHARSET + DYN*8)
        sta load_dst
no:     rts
.endproc

.proc hole_draw                         ; hole_next at column hole_to
        ldx hole_next
        stx hole_shown
        lda h_size,x
        sta tmp
        sta tmp+1
        asl                             ; middle = 12 + 4 * column + 2 * size
        sta hole_x
        jsr cut_beams
        lda hole_to
        sta hole_col
        asl
        asl
        clc
        adc hole_x
        adc #12
        sta hole_x
        lda h_map_lo,x
        sta q
        lda h_map_hi,x
        sta q+1
        lda h_col_lo,x
        sta u
        lda h_col_hi,x
        sta u+1
        lda h_size,x
        lsr
        eor #$ff
        sec
        adc #12                         ; first row
        tax
        ldy hole_to
        jsr draw_map
        ldx hole_shown                  ; wipe the column it has left
        lda hole_to
        clc
        adc h_size,x
        cmp #40
        bcs :+
        tay
        lda h_size,x
        sta tmp+1
        lsr
        eor #$ff
        sec
        adc #12
        tax
wipe:   jsr set_row
        lda #0
        sta (p),y
        inx
        dec tmp+1
        bne wipe
:       rts
.endproc

.proc cut_beams                         ; the hole came closer: no beam may stay behind its edge
        ldx #23
row:    jsr set_row
        ldy hole_to
        bne check
next:   lda (p),y
        cmp #CH_BEAM
        bcc :+
        cmp #CH_DROP
        bcs :+
        lda #0
        sta (p),y
:       iny
check:  cpy hole_col
        bcc next
        dex
        bne row
        ldx hole_next
        rts
.endproc

.proc hole_update                       ; every frame
        lda load_step
        beq turn
        lda load_src
        sta q
        lda load_src+1
        sta q+1
        lda load_dst
        sta p
        lda load_dst+1
        sta p+1
        ldy #LOAD_BYTES-1
:       lda (q),y
        sta (p),y
        dey
        lda (q),y
        sta (p),y
        dey
        bpl :-
        lda load_src
        clc
        adc #LOAD_BYTES
        sta load_src
        bcc :+
        inc load_src+1
:       lda load_dst
        clc
        adc #LOAD_BYTES
        sta load_dst
        bcc :+
        inc load_dst+1
:       dec load_pages
        bne done
        inc load_step
        lda load_step
        cmp #5
        beq finished
        cmp #4
        bne :+
        lda set_bits+1                  ; sets 1-3 are ready: change over
        sta charset_bits
        jsr hole_draw
:       jmp hole_bar::start
finished:
        lda #0
        sta load_step
done:   rts
turn:   lda hole_shown
        bmi done
        lda bar                         ; faster and faster
        cmp #40
        lda #$38
        bcc :+
        lda #$60
:       clc
        adc hole_turn
        sta hole_turn
        rol
        rol
        rol
        and #3
        tax
        lda set_bits,x
        sta charset_bits
        rts
.endproc
