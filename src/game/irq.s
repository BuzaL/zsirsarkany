; ---------------------------------------------------------------------------
; Raster interrupts: six bands of sprites, two music calls, one frame change, and the
; two score lines, which are sprites in the opened upper and lower border.
; ---------------------------------------------------------------------------
.segment "RODATA"
; what is not a band: $80 and the low byte of a jump. All of them lie together at the beginning of EXTRA (the same page in every version)
.segment "EXTRA"
.macro jump_to name, handler
name    = $80 | <*
        .assert >* = >go_special && <* < $80, lderror, "the jumps of the interrupts have to begin in the lower half of a page"
        jmp handler
.endmacro
go_special:
        jump_to EV_MUSIC, music
        jump_to EV_FRAME, new_frame
        jump_to EV_TOP, top
        jump_to EV_DRAGONS, ships
        jump_to EV_SPLIT, split
        jump_to EV_SHOW, show_hud
.ifndef TAPE
        jump_to EV_DISK, disk_event       ; (disk.s)
.endif
.segment "RODATA"
TOP_LINE    = 8                 ; the upper score line is prepared here
SHOW_LINE   = 22                ; and here it gets its pictures: until now the lower line's sprites
                                ; are still running (they match line 2 as well), but empty
SPLIT_LINE  = 33                ; between the bars of the two dragons
DRAGON_LINE = 45                ; and here the sprites go back to work
TOP_Y       = 24
BOTTOM_Y    = 2                 ; = line 258. (It also matches line 2; TOP_Y must be 22 lines later)
ev_line: .byte TOP_LINE, SHOW_LINE, SPLIT_LINE, PLAY_LINE_A, DRAGON_LINE
         .repeat 5, i
         .byte BAND_TOP + i * BAND_H
         .endrepeat
         .byte PLAY_LINE_B, BAND_TOP + 5 * BAND_H, FRAME_LINE
.ifndef TAPE
         .byte <DISK_LINE
.endif
ev_what: .byte EV_TOP, EV_SHOW, EV_SPLIT, EV_MUSIC, EV_DRAGONS, 0, 5, 10, 15, 20, EV_MUSIC, 25, EV_FRAME
.ifndef TAPE
         .byte EV_DISK
.endif
EVENTS = * - ev_what
.assert BAND_TOP + 4 * BAND_H + 7 < PLAY_LINE_B, error, "band and music interrupts are too close"

.segment "CODE"
.macro next_event
        ldx event                       ; (the last one of a frame leaves $ff there)
        inx
        stx event
        lda ev_line,x
        sta $d012
        lda #1
        sta $d019
.endmacro

; While the main program looks behind the I/O chips (look_behind) its interrupts come here: the chips back, and all the rest as if
; the interrupt had come in the middle of this
irq_behind:
        pha
        lda #$35
        sta $01
        lda #>behind_again
        pha
        lda #<behind_again
        pha
        php
        jmp irq
behind_again:
        lda #<irq_behind
        sta $fffe
        lda main_bank
        sta $01
        pla
        rti
irq:    pha
        txa
        pha
        ldx event
        lda ev_what,x
        bpl bands
        jmp special
bands:  ora front
        tax
        lda b_msb,x
        sta SPR_MSB
        .repeat SLOTS, i                ; heights first: they are needed first. An empty place needs nothing but its line 0
        .scope
        lda b_y+i,x
        sta SPR_X + 7 + i*2
        beq empty
        lda b_x+i,x
        sta SPR_X + 6 + i*2
        lda b_col+i,x
        sta SPR_COL + 3 + i
empty:
        .endscope
        .endrepeat
; The pictures come last, not before the third line of the band: until then the lowest rocks of the band above show their last
; (empty) line. So what has to be done for the next interrupt is done here, that is just enough even if all the places are empty.
; (9 cycles to get here from line 0, then 17 + 5 + 8 + 5 * 10 + 26)
        stx band_x+1
        next_event
band_x: ldx #0
        .repeat SLOTS, i
        lda b_ptr+i,x
        sta SPR_PTR + 3 + i
        .endrepeat
        pla
        tax
        pla
        rti
irq_done:
        next_event
        pla
        tax
        pla
nmi:    rti

special:
        and #$7f
        sta where+1
where:  jmp go_special
.ifndef TAPE
disk_event:
        lda $d011                       ; the other lines are below 256
        and #$7f
        sta $d011
        tya
        pha
        jsr disk_frame
        pla
        tay
        ldx #$ff                        ; the last event of a frame
        stx event
        jmp irq_done
.endif
split:  lda split_colour
        bmi no_split
        .repeat BAR_SPRITES, i
        sta SPR_COL + BAR_SPRITE + i
        .endrepeat
no_split:
        jmp irq_done

show_hud:
        .repeat 8, i
        lda #SPR_HUD + i
        sta SPR_PTR + i
        .endrepeat
        jmp irq_done
ships:
        ; --- the dragons ---
        ldx #2
:       lda la_ptr,x
        sta SPR_PTR,x
        lda la_col,x
        sta SPR_COL,x
        dex
        bpl :-
        lda la_y
        sta SPR_X+1
        lda la_y+1
        sta SPR_X+3
        lda la_y+2
        sta SPR_X+5
        lda la_x
        sta SPR_X
        lda la_x+1
        sta SPR_X+2
        lda la_x+2
        sta SPR_X+4
        ldx front                       ; the ninth bits as well, else a dragon that flies high on the right shows its
        lda b_msb,x                     ; first line on the left
        sta SPR_MSB
        lda #$fe                        ; the flame is the only sprite with fine pixels
        ora first_slot
        sta $d01c
        jmp irq_done

music:  next_event
        tya
        pha
        .assert >irq = >irq_behind, lderror, "irq and irq_behind have to lie in one page"
        lda #<irq
        sta $fffe
        cli                             ; bands may interrupt the music
        lda shots                       ; a shot has its own ways of getting into the music
        beq no_shot
        lsr shots
        bcc :+
        lda #0                          ; the first dragon's
        jsr music_shot
:       lsr shots
        bcc :+
        lda #1
        jsr music_shot
:       lda #0
        sta shots
no_shot:
        lda booms
        beq :+
        jsr music_boom
        lda #0
        sta booms
:       lda sound
        bmi silent
        jsr sfx_play
        lda #$ff
        sta sound
silent: jsr music_play
        sei
        pla
        tay
        pla
        tax
        pla
        rti

.macro score_line row, line             ; eight sprites side by side
        lda #line
        .if row = 1
        jsr side_by_side
        clc                             ; (it stays clear)
        .else
        jsr same_height                 ; from the lower line on nobody has moved them to the side
        .endif
        ldx #3
:       lda hud_colour + row*8,x
        sta SPR_COL,x
        lda hud_colour + row*8 + 4,x
        sta SPR_COL+4,x
        .if row = 1
        txa
        adc #SPR_HUD + row*8
        sta SPR_PTR,x
        adc #4
        sta SPR_PTR+4,x
        .endif
        dex
        bpl :-
.endmacro
side_by_side:                           ; at line A (heights first: a dragon at the lower edge is still being drawn)
        jsr same_height
        .repeat 8, i
        lda #<(HUD_LEFT + i*24)
        sta SPR_X + i*2
        .endrepeat
        lda #HUD_MSB
        sta SPR_MSB
        lda #0
        sta $d01c
        rts
same_height:
        .repeat 8, i
        sta SPR_X+1 + i*2
        .endrepeat
        rts
HUD_LEFT = 24 + (320 - 192) / 2
HUD_MSB  = %10000000                    ; 88 + 24 * i passes 255 at i = 7
.assert HUD_LEFT + 6*24 < 256 && HUD_LEFT + 7*24 >= 256, error, "HUD_MSB is wrong"

top:    lda screen_mode                 ; back to 25 rows, for the next opening
        sta $d011
        lda sprites_top
        sta $d015
        score_line 0, TOP_Y
        jmp irq_done

new_frame:
        lda screen_mode
        ldx closed
        bne :+
        eor #8                          ; 24 rows now: the VIC misses the line where the border closes
:
.ifndef TAPE
        ora #$80                        ; DISK_LINE is beyond 255
.endif
        sta $d011
        lda sprites_low
        sta $d015
        score_line 1, BOTTOM_Y
        lda ready
        beq late
        lda front                       ; show the other half
        eor #32
        sta front
        ldx #2
:       lda so_ptr,x
        sta la_ptr,x
        lda so_col,x
        sta la_col,x
        lda so_x,x
        sta la_x,x
        lda so_y,x
        sta la_y,x
        dex
        bpl :-
        lda charset_bits
        sta $d018
        lda border                      ; only when it changes: the later VIC (8565) shows a grey dot wherever a colour is written
        cmp $d020
        beq :+
        sta $d020
:
        lda #COL_BORDER | $f0           ; (as it reads) who wants another one says so in every frame
        sta border
        lda #0
        sta ready
        beq :+
late:   inc lost
:       inc frame
.ifdef TAPE
        ldx #$ff                        ; the last event of a frame
        stx event
.endif
        jmp irq_done
