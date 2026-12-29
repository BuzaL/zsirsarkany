; ---------------------------------------------------------------------------
; Stand-alone music program. Keys: 1-3 the songs of the first three stages (SPACE: the first one), 4 5 play on from the
; dodging and from the black hole, 6 the vortex, 7 the sad tune, 8 the tune of victory, 9 that of
; the menu, F1 F3 F5 F7 play 0, 50, 75, 100 % faster, L fires the laser and K that of the second player (hold for autofire), M changes the
; way the laser sounds, A S D blow up a small, a medium and a big rock.
; Shows how the game will drive the player: two raster interrupts per frame.
; ---------------------------------------------------------------------------
.include "config.inc"
.include "song.inc"
.import music_init, music_play, music_shot, music_part, sfx_play, shot_mode
.import music_bar, music_section, music_note, music_scale, music_again

SCREEN = $0400
COLORS = $d800
ZP_ROW = $fd
AUTOFIRE = 13                   ; frames between shots while L is held, as in the game

.segment "LOADADDR"
        .word $0801
.segment "EXEHDR"
        .word nextline, 2026
        .byte $9e, "2061", 0            ; SYS 2061
nextline: .word 0

.segment "BSS"
last_bar:  .res 1
last_key:  .res 1
index:     .res 1
reload:    .res 1               ; frames until the next shot
frame:     .res 1

.segment "CODE"
start:  sei
        lda #$35                        ; no ROMs: the interrupt vector is ours
        sta $01
        lda #$7f
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        lda #0
        sta $d015
        sta $d020
        sta $d021
        sta last_key
        sta shot_mode                   ; 0 = SHOT_CLASSIC
        lda #$ff
        sta last_bar
        jsr draw_screen
        jsr show_mode
        lda #MUSIC_STAGE1
        jsr music_part
        lda #$1b
        sta $d011
        lda #PLAY_LINE_A
        sta $d012
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        lda #<nmi
        sta $fffa
        lda #>nmi
        sta $fffb
        lda #1
        sta $d01a
        sta $d019
        cli

main:   lda frame
:       cmp frame
        beq :-
        jsr show_bar
        jsr show_notes
        jsr read_keys
        jmp main

irq:    pha
        txa
        pha
        tya
        pha
        lda ZP_PTR                      ; the main program may be using it too
        pha
        lda ZP_PTR+1
        pha
        inc $d019
        ldx #PLAY_LINE_B                ; next call half a frame from now
        lda $d012
        cmp #PLAY_LINE_B
        bcc :+
        ldx #PLAY_LINE_A
        inc frame
:       stx $d012
        jsr music_play
        pla
        sta ZP_PTR+1
        pla
        sta ZP_PTR
        pla
        tay
        pla
        tax
        pla
nmi:    rti

; --- keys -------------------------------------------------------------------
read_keys:
        ldx #KEYS-1
:       lda key_col,x
        sta $dc00
        lda $dc01
        and key_row,x
        beq pressed
        dex
        bpl :-
        lda #0
        sta last_key
        rts
pressed:
        inx
        cpx last_key
        beq held
        stx last_key
        dex
        cpx #KEY_MODE
        beq mode
        cpx #KEY_BOOM
        bcs boom
        cpx #KEY_SHOT
        bcs shot
        sei
        lda key_tune,x
        bmi speed
        cmp #FROM_BAR
        bcs bar
        jsr music_part
        cpx #<STAGE_THREE               ; (music_part leaves its number in X)
        bne :+
        lda #96                         ; as in the game's normal mode
        sta music_scale
        lda #1
        sta music_again
:       cli
        rts
bar:    sbc #FROM_BAR                   ; (carry is set)
        jsr music_init
        lda #0
speed:  asl                             ; the bits below bit 7
        sta music_scale
        cli
        rts
boom:   txa                             ; (carry is set)
        adc #<(16 - KEY_BOOM - 1)       ; effects 16, 17, 18
        sei
        jsr sfx_play
        cli
        rts
mode:   ldx shot_mode
        inx
        cpx #2
        bcc :+
        ldx #0
:       stx shot_mode
        jmp show_mode
held:   dex                             ; only the lasers repeat
        cpx #KEY_SHOT
        bcc :+
        cpx #KEY_MODE
        bcs :+
        dec reload
        beq shot
:       rts
shot:   lda #AUTOFIRE
        sta reload
        txa                             ; the player, 0 or 1 (KEY_SHOT is even)
        and #1
        sei
        jsr music_shot
        cli
        rts
;                   1    2    3    4    5    6    7    space F1   F3   F5   F7   8    9    L    K    M    A    S    D
key_col:     .byte $7f, $7f, $fd, $fd, $fb, $fb, $f7, $7f,  $fe, $fe, $fe, $fe, $f7, $ef, $df, $ef, $ef, $fd, $fd, $fb
key_row:     .byte $01, $08, $01, $08, $01, $08, $01, $10,  $10, $20, $40, $08, $08, $01, $04, $20, $10, $04, $20, $04
KEYS     = * - key_row
KEY_SHOT = 14
KEY_MODE = 16
KEY_BOOM = 17
FROM_BAR = 16                           ; + a bar: play from there; $80 + half of music_scale
STAGE_THREE = MUSIC_STAGE3
key_tune:    .byte MUSIC_STAGE1, MUSIC_STAGE2, MUSIC_STAGE3, FROM_BAR + BAR_ZIG, FROM_BAR + BAR_HOLE, MUSIC_VORTEX, MUSIC_SAD, MUSIC_STAGE1
             .byte $80, $80 + 32, $80 + 48, $80 + 64, MUSIC_WIN, MUSIC_MENU

; --- texts --------------------------------------------------------------------
draw_screen:
        ldx #0
        lda #$20
:       sta SCREEN,x
        sta SCREEN+$100,x
        sta SCREEN+$200,x
        sta SCREEN+$2e8,x
        inx
        bne :-
        ldy #0
line:   ldx lines,y                     ; row, column, colour, text index
        bmi done
        lda row_lo,x
        clc
        adc lines+1,y
        sta ZP_ROW
        sta print+1
        lda row_hi,x
        adc #0
        sta print+2
        sta paint+2
        lda print+1
        sta paint+1
        lda paint+2
        clc
        adc #>(COLORS-SCREEN)
        sta paint+2
        lda lines+2,y
        sta colour+1
        lda lines+3,y
        sta text+1
        lda lines+4,y
        sta text+2
        ldx #0
text:   lda $ffff,x
        beq :+
        jsr to_screen
print:  sta $ffff,x
colour: lda #0
paint:  sta $ffff,x
        inx
        bne text
:       tya
        clc
        adc #5
        tay
        bne line
done:   rts

to_screen:                              ; capital letters to screen codes
        cmp #$40
        bcc :+
        and #$1f
:       rts

.macro entry row, col, colour, text
        .byte row, col, colour
        .word text
.endmacro
.segment "RODATA"
lines:  entry 2, 14, 13, t_title
        entry 4, 6, 3, t_sub
        entry 8, 6, 15, t_bar
        entry 12, 1, 7, t_v1
        entry 14, 1, 10, t_v2
        entry 16, 1, 14, t_v3
        entry 5, 13, 15, t_author
        entry 18, 1, 13, t_shot
        entry 20, 2, 12, t_keys
        entry 21, 2, 12, t_keys2
        entry 22, 2, 12, t_keys3
        entry 23, 2, 12, t_keys4
        entry 24, 2, 12, t_keys5
        .byte $ff
t_title: .byte "ZSIRSARKANY", 0
t_sub:   .byte "HAROM SZOLAM, 6581 SID, PAL", 0
t_author: .byte "BLZ ES CLAUDE", 0
t_bar:   .byte "UTEM:", 0
t_v1:    .byte "SZOLO", 0
t_v2:    .byte "ARP.", 0
t_v3:    .byte "BASSZUS", 0
t_shot:  .byte "LOVES", 0
t_keys:  .byte "1 2 3 PALYA  4 CIKAZAS  5 FEKETE LYUK", 0
t_keys2: .byte "6 ORVENY  7 SZOMORU  SPACE ELOLROL", 0
t_keys3: .byte "8 GYOZELEM  9 MENU", 0
t_keys4: .byte "F1 F3 F5 F7 TEMPO 100 150 175 200 %", 0
t_keys5: .byte "L K LOVES M LOVESHANG A S D ROBBANAS", 0
t_modes: .byte "CLASSIC PREMIX  "    ; 8 characters each
; 16 characters each
names:   .byte "RAJT            ASZTEROIDAMEZO  CIKAZAS         EGYRE SURUBB    "
         .byte "FEKETE LYUK!    ESEMENYHORIZONT CSEND           SZOMORU         "
         .byte "GYOZELEM!       MENU            ORVENY          "
row_lo:  .repeat 25, i
         .byte <(SCREEN + i*40)
         .endrepeat
row_hi:  .repeat 25, i
         .byte >(SCREEN + i*40)
         .endrepeat
bar_colour: .byte 3, 13, 7, 8, 10, 2, 11, 14, 7, 3, 4

.segment "CODE"
show_bar:
        lda music_bar
        cmp last_bar
        bne :+
        rts
:       sta last_bar
        clc
        adc #1
        jsr two_digits
        sta SCREEN + 8*40 + 13
        stx SCREEN + 8*40 + 12
        lda music_section
        tax
        asl
        asl
        asl
        asl
        tay
        lda bar_colour,x
        sta index
        ldx #0
:       lda names,y
        jsr to_screen
        sta SCREEN + 8*40 + 20,x
        lda index
        sta COLORS + 8*40 + 20,x
        iny
        inx
        cpx #16
        bne :-
        rts

two_digits:                             ; A < 110 -> X, A as screen codes
        ldx #$2f
        sec
:       inx
        sbc #10
        bcs :-
        adc #$3a
        rts

show_mode:
        lda shot_mode
        asl
        asl
        asl
        tax
        ldy #0
:       lda t_modes,x
        jsr to_screen
        sta SCREEN + 18*40 + 9,y
        lda #13
        sta COLORS + 18*40 + 9,y
        inx
        iny
        cpy #8
        bne :-
        rts

; --- one dot per voice, higher notes further right -----------------------------
show_notes:
        ldx #29
        lda #$2e
:       sta SCREEN + 12*40 + 9,x
        sta SCREEN + 14*40 + 9,x
        sta SCREEN + 16*40 + 9,x
        dex
        bpl :-
        ldx #29
:       lda #7
        sta COLORS + 12*40 + 9,x
        lda #10
        sta COLORS + 14*40 + 9,x
        lda #14
        sta COLORS + 16*40 + 9,x
        dex
        bpl :-
        ldy #$51                        ; a filled circle
        lda music_note
        jsr column
        bcs :+
        tya
        sta SCREEN + 12*40 + 9,x
:       lda music_note+1
        jsr column
        bcs :+
        tya
        sta SCREEN + 14*40 + 9,x
:       lda music_note+2
        jsr column
        bcs :+
        tya
        sta SCREEN + 16*40 + 9,x
:       rts
column: cmp #1                          ; note 9..68 -> column 0..29
        bcc rest
        sec
        sbc #9
        bcs :+
        lda #0
:       lsr
        cmp #30
        bcc :+
        lda #29
:       tax
        clc
        rts
rest:   sec
        rts
