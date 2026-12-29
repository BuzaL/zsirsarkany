; ---------------------------------------------------------------------------
; Raster interrupts: six bands of sprites, two music calls, one frame change, and the
; two score lines, which are sprites in the opened upper and lower border.
; ---------------------------------------------------------------------------
.segment "RODATA"
EV_MUSIC = $80
EV_FRAME = $c0
EV_TOP   = $a0
EV_DRAGONS = $e0
EV_SPLIT = $90
EV_SHOW  = $98
EV_DISK  = $88                  ; (disk.s)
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
        ldx event
        inx
        cpx #EVENTS
        bcc :+
        ldx #0
:       stx event
        lda ev_line,x
        sta $d012
        lda #1
        sta $d019
.endmacro

irq:    pha
        txa
        pha
        lda #$35                        ; the main program may be looking behind the I/O chips
        sta $01
        ldx event
        lda ev_what,x
        bpl bands
        jmp special
bands:  ora front
        tax
        .repeat SLOTS, i                ; heights first: they are needed first
        lda b_y+i,x
        sta SPR_X + 7 + i*2
        .endrepeat
        .repeat SLOTS, i
        lda b_x+i,x
        sta SPR_X + 6 + i*2
        .endrepeat
        lda b_msb,x
        sta SPR_MSB
        .repeat SLOTS, i
        lda b_ptr+i,x
        sta SPR_PTR + 3 + i
        .endrepeat
        .repeat SLOTS, i
        lda b_col+i,x
        sta SPR_COL + 3 + i
        .endrepeat
irq_done:
        next_event
        lda main_bank
        sta $01
        pla
        tax
        pla
nmi:    rti

special:
        cmp #EV_MUSIC
        bne :+
        jmp music
:       cmp #EV_FRAME
        bne :+
        jmp new_frame
:       cmp #EV_TOP
        bne :+
        jmp top
.ifndef TAPE
:       cmp #EV_DISK
        bne :+
        lda $d011                       ; the other lines are below 256
        and #$7f
        sta $d011
        tya
        pha
        jsr disk_frame
        pla
        tay
        jmp irq_done
.endif
:       cmp #EV_SPLIT
        bne dragons
        lda split_colour
        bmi no_split
        .repeat BAR_SPRITES, i
        sta SPR_COL + BAR_SPRITE + i
        .endrepeat
no_split:
        jmp irq_done

dragons:
        cmp #EV_SHOW
        bne ships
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
        lda main_bank
        pha
        lda #$35
        sta main_bank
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
        sta main_bank
        sta $01
        pla
        tay
        pla
        tax
        pla
        rti

.macro score_line row, line             ; eight sprites side by side
        lda #line
        jsr side_by_side
        ldx #7
:       lda hud_colour + row*8,x
        sta SPR_COL,x
        .if row = 1
        txa
        clc
        adc #SPR_HUD + row*8
        sta SPR_PTR,x
        .endif
        dex
        bpl :-
.endmacro
side_by_side:                           ; at line A
        .repeat 8, i
        sta SPR_X+1 + i*2
        .endrepeat
        .repeat 8, i
        lda #<(HUD_LEFT + i*24)
        sta SPR_X + i*2
        .endrepeat
        lda #HUD_MSB
        sta SPR_MSB
        lda #0
        sta $d01c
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
        lda closed
        bne :+
        lda screen_mode                 ; 24 rows now: the VIC misses the line where the border closes
        eor #8
        sta $d011
:
.ifndef TAPE
        lda $d011                       ; DISK_LINE is beyond 255
        ora #$80
        sta $d011
.endif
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
        eor $d020
        and #15
        beq :+
        eor $d020
        sta $d020
:
        lda #COL_BORDER                 ; who wants another one says so in every frame
        sta border
        lda #0
        sta ready
        beq :+
late:   inc lost
:       inc frame
        jmp irq_done
