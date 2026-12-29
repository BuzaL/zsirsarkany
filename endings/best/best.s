; ---------------------------------------------------------------------------
; The high score tables as programs of their own: everything around hiscore.s that the game has already.
; See the Makefile: best-b1, best-b3, best-mix. Space or fire: once again.
; ---------------------------------------------------------------------------
.include "config.inc"
.include "song.inc"
.include "gfx.inc"
.include "game/settings.inc"
.include "best/names.inc"
.if VICTORY                             ; which tune
TUNE = MUSIC_WIN
.else
TUNE = MUSIC_MENU
.endif
.import music_init, music_play, music_part, music_boom, shot_mode

SCREEN   = $6000                        ; all as in src/game/vars.s
COLOURS  = $d800
CHARSET  = $4000
SPR_COL  = $d027
SPR_PTR  = SCREEN + $3f8
FONT     = $c800                        ; the game's fixed characters. In the game they lie in every one of its four character
                                        ; sets; here one of these becomes ours, the others give their place to the turned letters

.segment "ZEROPAGE": zeropage           ; the game has these as well
p:            .res 2
q:            .res 2
r:            .res 2
tmp:          .res 4
frame:        .res 1
count:        .res 1
save_x:       .res 1
path_at:      .res 1
first_slot:   .res 1
star_speed:   .res 3
near_char:    .res 1
fire_was:     .res 1

.segment "STARVARS"
star_char:    .res 256
st_col:       .res NUM_STARS
st_frac:      .res NUM_STARS

.segment "RODATA"
.include "best/entries.inc"
.include "../endings/best/hiscore.s"

.segment "LOADADDR"
        .word $0801
.segment "EXEHDR"
        .word @next, 2026
        .byte $9e, "2061", 0
@next:  .word 0

.segment "BOOT"
start:  sei
        lda #$35
        sta $01
        ldx #$ff
        txs
        lda #$7f
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        lda #0
        sta $d011
        sta $d020
        sta $d021
        sta $d015
        sta $d01a
        sta $d017
        sta $d01d
        sta $d01b
        ldx #zp_end - 2
:       sta $02,x
        dex
        bpl :-
        lda #$5a                        ; always the same show
        sta rx
        lda #$17
        sta rx+2
        lda $dd00                       ; $4000-$7fff
        and #$fc
        ora #2
        sta $dd00
        lda #((SCREEN - CHARSET) / $400) << 4
        sta $d018
        lda #COL_SHADE
        sta $d025
        lda #COL_LIGHT
        sta $d026
        ldx #0
        lda #0
:       sta SCREEN,x
        sta SCREEN+$100,x
        sta SCREEN+$200,x
        sta SCREEN+$2e8,x
        inx
        bne :-
        ldx #24                         ; every row has the colour of its stars
row:    lda row_lo,x
        sta p
        lda row_hi,x
        eor #TO_COLOURS
        sta p+1
        lda row_colour,x
        ldy #39
:       sta (p),y
        dey
        bpl :-
        dex
        bpl row
        jsr star_table
        jsr stars_init                  ; (runs on into stars_speed)
        jsr hs_open
        lda #0
        sta shot_mode
        lda #TUNE
        jsr music_part
        lda #<hs_irq
        sta $fffe
        lda #>hs_irq
        sta $ffff
        lda #<hs_nmi
        sta $fffa
        lda #>hs_nmi
        sta $fffb
        lda #1
        sta hs_ready                    ; an empty picture to begin with
        sta $d019
        ldx #14                         ; the first event is "the next picture"
        stx s_at
        lda #251
        sta s_line
        sta $d012
        lda #$ff
        sta m_line
        sta $d015
        sta fire_was
        lda #$1b
        sta $d011
        lda #1
        sta $d01a
        cli
main:   lda hs_ready
        beq :+
        jsr hs_idle
        jmp main
:       jsr hs_frame
        lda #$7f                        ; space, or fire on one of the joysticks
        sta $dc00
        lda $dc01
        and $dc00
        and #$10
        cmp fire_was
        beq main
        sta fire_was
        cmp #0
        bne main
        jmp start

.segment "BOOT3"
make_touched: rts                       ; (stars.s ends with a jump to another table of the game)

.segment "RODATA"
row_lo:  .repeat 25, i
         .byte <(SCREEN + i*40)
         .endrepeat
row_hi:  .repeat 25, i
         .byte >(SCREEN + i*40)
         .endrepeat
.define ROW_LAYERS "1010201002101020010201010"
row_colour: .repeat .strlen(ROW_LAYERS), i
         .if .strat(ROW_LAYERS, i) = '0'
         .byte 11
         .elseif .strat(ROW_LAYERS, i) = '1'
         .byte 12
         .else
         .byte 1
         .endif
         .endrepeat

.segment "CODE"
.proc random                            ; A = 0..255; keeps X, Y
        inc rx
        lda rx
        eor rx+1
        eor rx+3
        sta rx+1
        clc
        adc rx+2
        sta rx+2
        lsr
        eor rx+1
        adc rx+3
        sta rx+3
        rts
.endproc
.include "game/stars.s"

.segment "ZEROPAGE": zeropage
zp_end:
.segment "SPRITES"
        .incbin "best/sprites.bin"
.segment "FIXED"
        .incbin "chars.bin"
