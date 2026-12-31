; ---------------------------------------------------------------------------
; The black hole: four sizes, each with four pictures of its spiral. The pictures
; live in four copies of the character set, so turning costs nothing. A new size is
; loaded a little every frame behind the scenes.
; ---------------------------------------------------------------------------
LOAD_BYTES = 80                 ; per frame, a little more

.segment "RODATA"
h_packed_lo: .lobytes hole0_packed, hole1_packed, hole2_packed, hole3_packed
h_packed_hi: .hibytes hole0_packed, hole1_packed, hole2_packed, hole3_packed
; where the unpacked map lies: behind the characters of the second set; the colours: of the third
MAPS = CHARSET + $800 + DYN*8
h_map_lo:  .lobytes MAPS + HOLE0_CHARS*8, MAPS + HOLE1_CHARS*8, MAPS + HOLE2_CHARS*8, MAPS + HOLE3_CHARS*8
h_map_hi:  .hibytes MAPS + HOLE0_CHARS*8, MAPS + HOLE1_CHARS*8, MAPS + HOLE2_CHARS*8, MAPS + HOLE3_CHARS*8
h_size:    .byte HOLE0_W, HOLE1_W, HOLE2_W, HOLE3_W
SCREEN_BITS = ((SCREEN & $3c00) >> 6)
set_bits:  .byte SCREEN_BITS, SCREEN_BITS | 2, SCREEN_BITS | 4, SCREEN_BITS | 6

.segment "LATE"                         ; (NEAR is full)
hole_time: .res 1, 0             ; when it took its last step (stages 3 and 4), see step_due
hole_edge: .res 1, 0             ; the first column on its right that it has never covered
.segment "BSS"

.segment "CODE2"
.proc hole_reset
        lda #$ff
        sta hole_shown
        sta hole_x
        lda #0
        sta load_step
        sta hole_wait
        sta hole_edge
        lda set_bits
        sta charset_bits
        lda #HOLE_Y
        jmp hole_height
.endproc

.segment "CODE"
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
load:   ldx hole_next
        sta hole_next
        cmp hole_shown
        beq hole_draw                   ; same size: just a step closer
        ldy load_step                   ; when time is short, loading takes longer than a bar:
        beq begin
        cpx hole_next                   ; it goes on, only its place is a new one
        beq no
        cpy #4                          ; or the set that we would have to show is not complete: "finished" sees to it
        beq no
begin:
.ifndef TAPE
        lda disk_have                   ; not here yet: hole_update looks again in every frame
        cmp disk_want
        beq start
        ldy hole_shown                  ; or it was: the red zone (zone.s) may be there or on its way, where the smaller sizes were
        bpl start
        lda #$80
        sta load_step
        rts
start:
.endif
        lda set_bits+3                  ; hold still on the last set while loading the others
        sta charset_bits
        lda #1                          ; load_step = 1, 2, 3, 4 fills sets 0, 1, 2, 3
        sta load_step
        ldx hole_next
        lda h_packed_lo,x
        sta lz_src
        lda h_packed_hi,x
        sta lz_src+1
.ifndef TAPE
        cpx #2                          ; the last but one: in rounds with a red front what lies behind it is loaded meanwhile (zone.s). It
        bne to_set                      ; begins to write over this picture after 2.5 seconds, when it has long been unpacked
        ldx stage                       ; 1 or 2
        dex
        cpx #2
        bcs to_set
        lda #FILE_ZONE
        sta disk_want
.endif
to_set: lda load_step
        asl
        asl
        asl
        adc #>(CHARSET + DYN*8) - 8     ; carry is clear
        sta lz_dst+1
        lda #<(CHARSET + DYN*8)
        sta lz_dst
no:     rts
.endproc

hole_load = hole_bar::load
.proc hole_draw                         ; hole_next at column hole_to
        ldx hole_next
        stx hole_shown
        lda stage
        cmp #VORTEX
        bne :+
        lda #1                          ; here, too
        sta vx_beat
        asl
        asl
        sta vx_draw
        lda #0
        sta vx_dx
        sta vx_dy
        rts
:       cmp #3
        bne :+
        lda #1                          ; from now on it moves by itself
        sta hole_wait
        jmp hole_place
:
.if !(.defined(TAPE) || .defined(CART))
        jmp hole_steps
.endproc
.segment "HOLECODE"                     ; comes with the pictures of the hole: nobody draws it before they are there
.proc hole_steps
.endif
        lda h_size,x
        sta tmp
        sta tmp+1
        asl                             ; middle = 12 + 4 * column + 2 * size
        sta hole_x
        lda h_size,x                    ; its middle column
        lsr
        clc
        adc hole_to
        sta hole_mid
        lda hole_to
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
        lda q
        sta u
        lda q+1
        clc
        adc #8
        sta u+1
        lda h_size,x
        lsr
        eor #$ff
        sec
        adc #12                         ; first row
        tax
        ldy hole_to
        jsr hole_map
        ldx hole_shown                  ; wipe the columns it has left; more than one if a step was left out
        lda hole_to
        clc
        adc h_size,x
        tay
        ldx hole_edge
        sta hole_edge
        stx tmp
next_column:
        cpy #40
        bcs :+
        cpy tmp
        bcs :+
        ldx hole_shown
        lda h_size,x
        sta tmp+1
        lsr
        eor #$ff
        sec
        adc #12
        tax
wipe:   jsr row_pointers
        lda #0
        sta (p),y
        sta (bk),y
        inx
        dec tmp+1
        bne wipe
        iny
        bne next_column
:       rts
.endproc
.segment "CODE"

.proc zone_there                        ; Z: the program of the red zone is in its place
.ifdef CART
        lda window_has
        cmp #WINDOW_ZONE
.elseif .defined(TAPE)
        lda #0
.else
        lda disk_have
        cmp #FILE_ZONE
        bne :+
        lda zone_magic                  ; (somebody has copied the files to another disk: it was another file)
        cmp #ZONE_MAGIC
:
.endif
        rts
.endproc
.ifdef TAPE                             ; (CODE is full. On the disk it comes with the hole: nobody needs it without that)
.segment "CODE2"
.else
.segment "HOLECODE"
.endif
.proc hole_map
        jsr zone_there
        bne :+
        jmp zone_map_
:       jmp draw_map
.endproc
.segment "CODE"

.proc hole_update                       ; every frame
        lda load_step
        beq done
.ifndef TAPE
        bpl :+
        lda disk_have
        cmp disk_want
        bne done
        jmp hole_bar::start
:
.endif
        lda #LOAD_BYTES
        sta count
more:   jsr lz_token
        bcs set_done
        eor #$ff
        sec
        adc count
        sta count
        beq done
        bcc done
        lda ready                       ; not longer than there is time (see no_time_then), but here the lower border counts as well:
        bne more                        ; the next size has to be there in time
        lda $d011
        bmi more
        lda $d012
        cmp #FRAME_LINE
        bcs more
        ldx state
        dex                             ; S_PLAY
        beq done
        cmp #LOAD_END                   ; the round is over
        bcc more
done:   rts
later:  lda lz_src                      ; the end of this part will be read again in the next frame
        bne :+
        dec lz_src+1
:       dec lz_src
        rts
set_done:
        lda load_step
        cmp #3
        bne next_step
        lda ready                       ; now the new size comes: its map now, its characters with the next frame. So it has to be drawn when the
        bne :+                          ; beam has passed the hole, and before FRAME_LINE
        ldx state
        dex                             ; S_PLAY
        beq later
        bne next_step                   ; always (calm.s: there "ready" is never set here)
:       lda $d012
        cmp #96
        bcc :-
        cmp #FRAME_LINE - 4
        bcs later
next_step:
        inc load_step
        lda load_step
        cmp #5
        beq finished
.ifndef TAPE
        cmp #2
        bne :+
        jmp zone_at_once
:
.endif
        cmp #4
        bne :+
        lda set_bits                    ; sets 0-2 are ready: change over
        sta charset_bits
        jsr hole_draw
:
next_set: jmp hole_bar::to_set
finished:
        lda #0
        sta load_step
        lda hole_next                   ; another size became due in the meantime?
        cmp hole_shown
.ifdef CART
        bne again
        cmp #2                          ; the last but one is there: only the largest is needed yet, and in rounds with a red
        bcc done                        ; front now comes what lies behind it. Or behind the largest, if that was due before the
        jsr zone_there                  ; last but one was ready (a fast song and two dragons)
        beq done
        lda stage                       ; 1 or 2 (0 has none, but there it does no harm)
        cmp #3
        bcs done
        jmp cart_zone
again:
.else
        beq done
.endif
jmp hole_bar::begin
.endproc

.segment "LATE"
.proc hole_spin                         ; every frame, before "ready": so each picture that is shown is one further, whatever time there was
        lda load_step
        bne out                         ; (it holds still)
        lda hole_shown
        bmi out
        lda bar                         ; from the horizon on every other step is twice as large
        cmp #BAR_HORIZON
        lda frame
        and #1
        bcs :+
        lda #0
:       sec                             ; 2 * A + 2: the next set or the one behind it
        rol
        adc charset_bits
        adc #1
        and #6
        ora #SCREEN_BITS
        sta charset_bits
out:    rts
.endproc
.segment "CODE"
.ifndef TAPE
.segment "LATE"
zone_at_once:                           ; the first set is full, so nobody reads any more where the zone's program begins to lie. Where LOAD
        lda disk_fast                   ; takes no time (the browser version) it comes now: the third set, where "kernal_begin" keeps our
        beq :+                          ; variables, is not on the screen and not filled yet
        lda disk_want
        cmp #FILE_ZONE
        bne :+
        jsr disk_fetch
:       jmp hole_update::next_set
.segment "CODE"
.endif

; Stage 3 (stages.s): the hole flies through the picture
.proc hole_enters                       ; instead of hole_bar's table: the biggest size, just behind the right border
        lda bar
        cmp #HOLE_BAR
        beq :+
        rts
:       lda #40
        sta hole_to
        lda #3
        jmp hole_bar::load
.endproc

