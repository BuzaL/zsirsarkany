; ---------------------------------------------------------------------------
; The music program: all tunes of the game one after the other, by themselves, in the order of a whole game (the menu at the end goes round
; and round), and on a second page all sounds. Tunes and sounds are the game's own: tour.s starts the tunes the way the game
; does, game/sounds.s are the very lines of its interrupt, names, weapons, colours and numbers come from its sources
; (tools/musicprog.js, which also describes the pages and the keys).
; Two raster interrupts a picture play the music, the main program draws and looks at the keys.
; ---------------------------------------------------------------------------
.include "config.inc"
.include "song.inc"
.include "game/settings.inc"
.include "musicnames.inc"
.import music_init, music_play, music_shot, music_boom, sfx_play, shot_mode
.import music_bar, music_section, music_note, music_scale, rate
.import tune_start, tune_fall, tune_step, tune_after, tune, tune_level, t_note, t_wave
.import __BSS_RUN__, __BSS_SIZE__
.importzp TUNE_STAGE3, TUNE_SAD, TUNE_WIN, TUNE_MENU, TUNE_LANGUAGE

CHARSET = $4000                 ; places as in the game
SCREEN  = $6000
COLOURS = $d800
TO_COLOURS = >SCREEN ^ >COLOURS
FLASH_TIME = 12                 ; frames
KEY_INK = 1                     ; the names of keys
PLAYS_INK = 13                  ; the tune that is on
LAMPS   = 30                    ; for each voice, one for two semitones
LAMP_AT = 9                     ; their column
TIME_AT = 26                    ; where the time stands
STATUS_MUSIC = 17               ; the row that says what is being heard: first page, second page
STATUS_SOUNDS = 22
LINE_ROW = 18

.segment "ZEROPAGE": zeropage
p:          .res 2
q:          .res 2
r:          .res 2
frame:      .res 1
count:      .res 1
star_speed: .res 3
near_char:  .res 1
first_slot: .res 1              ; (stars.s: 0 = all of them)
ink:        .res 1
tmp:        .res 2

.segment "BSS"
star_char:  .res 256
shots:      .res 1              ; for game/sounds.s
booms:      .res 1
sound:      .res 1
paused:     .res 1
muted:      .res 1              ; the tunes are off, only the sounds are heard
clock:      .res 1              ; calls, then seconds, tens of them, minutes
seconds:    .res 1
tens:       .res 1
minutes:    .res 1
cell_left:  .res 2              ; calls until the line gets longer
cells:      .res 1
news:       .res 1              ; <> 0: the main program has to draw which tune is on
page:       .res 1              ; 0 music, 1 sounds
language:   .res 1              ; 0, or TEXTS
weapon:     .res 1              ; line of the list
pause:      .res 2              ; frames until the next shot, for both dragons
flash:      .res 1              ; line of an effect that has just been heard, frames left
flash_left: .res 1
shown_kind: .res 1
shown_time: .res 1
shown_cells: .res 1
held:       .res KEYS
heat:       .res 3 * LAMPS
width:      .res 1

.segment "LOADADDR"
        .word $0801
.segment "EXEHDR"
        .word nextline, 2026
        .byte $9e, "2061", 0            ; SYS 2061
nextline: .word 0

.segment "CODE"
start:  sei
        ldx #$ff
        txs
        lda #$35                        ; no ROMs: the interrupt vectors are ours
        sta $01
        lda #$7f
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        lda #0
        sta $d01a
        sta $d015
        sta $d020
        sta $d021
        sta $d011
        ldx #$02
:       sta $00,x                       ; all variables are 0
        inx
        bne :-
:       .repeat 2, i
        sta __BSS_RUN__ + i*$100,x
        .endrepeat
        inx
        bne :-
        .assert __BSS_SIZE__ <= $200, lderror, "more variables than are cleared"
        lda $dd02                       ; the VIC looks at $4000-$7fff
        ora #3
        sta $dd02
        lda $dd00
        and #$fc
        ora #2
        sta $dd00
        lda #((SCREEN - CHARSET) / $400) << 4
        sta $d018
        lda #8
        sta $d016
        lda #$ff
        sta sound
        sta $dc02
        lda #0
        sta $dc03
        lda #SHOT_PREMIX                ; as the game begins
        sta shot_mode
        lda #2
        sta tune_level
        ldx #0
        lda #0
:       .repeat 4, i
        sta SCREEN + i*$100,x
        .endrepeat
        inx
        bne :-
        jsr star_table
        lda #TUNE_LANGUAGE
        jsr begin
        jsr draw_page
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
        jsr stars_update
        jsr lamps
        jsr status
        jsr keys
        jsr fire
        jmp main

irq:    pha
        txa
        pha
        tya
        pha
        inc $d019
        ldx #PLAY_LINE_B                ; next call half a frame from now
        lda $d012
        cmp #PLAY_LINE_B
        bcc :+
        ldx #PLAY_LINE_A
        inc frame
:       stx $d012
        lda paused
        bne :+
        jsr one_step
:       pla
        tay
        pla
        tax
        pla
nmi:    rti

; --- sound: in the interrupt ----------------------------------------------------------------------------------
.proc one_step
        lda muted
        beq tunes
        lda #0                          ; the player stands in a silent bar and never gets any further
        sta rate
        sta rate+1
        jmp mix
tunes:  lda tune
        cmp #TUNE_LANGUAGE
        bne :+
        jsr tune_step
        jmp :++
:       jsr mix
        jsr tune_after
:       bcs over
        inc clock
        lda clock
        cmp #100
        bcc line
        lda #0
        sta clock
        inc seconds
        lda seconds
        cmp #10
        bcc line
        lda #0
        sta seconds
        inc tens
        lda tens
        cmp #6
        bcc line
        lda #0
        sta tens
        inc minutes
line:   lda cell_left
        bne :+
        dec cell_left+1
:       dec cell_left
        lda cell_left
        ora cell_left+1
        bne :+
        jsr next_cell
        lda cells
        cmp #CELLS
        bcs :+
        inc cells
:       rts
over:   ldx tune                        ; what goes round is left after one round: otherwise the sad tune would never end. Only the
        cpx #TUNE_MENU                  ; menu, which is the last one, repeats itself
        beq time_begins
        inx
        cpx #TUNE_LANGUAGE + 1
        bcc :+
        ldx #0
:       txa
::begin:                                ; tune A from its beginning. With the interrupt off
        jsr tune_start
time_begins:
        lda #0
        sta clock
        sta seconds
        sta tens
        sta minutes
        sta cells
        lda #1
        sta news
next_cell:
        jsr which_length
        lda cell_lo,x
        sta cell_left
        lda cell_hi,x
        sta cell_left+1
        rts
.endproc
.proc mix                               ; what the game does in its interrupt
.include "game/sounds.s"
        rts
.endproc
.proc which_length                      ; X = place of the tune in the tables of lengths
        ldx tune
        cpx #TUNE_STAGE3
        bne out
        lda tune_level                  ; 1 easy, 2 normal, 3 hard
        cmp #2
        beq out
        ldx #TUNE_LANGUAGE + 1
        bcc out
        inx
out:    rts
.endproc

; --- keys -----------------------------------------------------------------------------------------------------
.proc keys
        ldx #KEYS - 1
next:   lda key_column,x
        sta $dc00
        lda $dc01
        and key_row,x
        beq down
        lda #0
        sta held,x
        beq out                         ; always
down:   lda held,x
        bne out
        inc held,x
        txa
        pha
        jsr do
        pla
        tax
out:    dex
        bpl next
        rts
do:     lda key_does_hi,x
        pha
        lda key_does_lo,x
        pha
        lda key_value,x                 ; A = its number, X = key
        rts
.endproc
do_nothing:
        rts
.proc do_space                          ; music: from the beginning; sounds: fire, see there
        lda page
        bne do_nothing
        lda tune
        ; falls through
.endproc
.proc do_tune
        sei
        ldx #0
        stx muted
        stx paused
        jsr begin
        cli
        rts
.endproc
.proc do_step                           ; 1 or 255
        clc
        adc tune
        bpl :+
        lda #TUNE_LANGUAGE
:       cmp #TUNE_LANGUAGE + 1
        bcc do_tune
        lda #0
        beq do_tune
.endproc
.proc do_cursor
        tay
        lda #$fd                        ; with shift: the other way
        sta $dc00
        lda $dc01
        bpl back
        lda #$bf
        sta $dc00
        lda $dc01
        and #$10
        bne :+
back:   ldy #255
:       tya
        ldx page
        beq do_step
        clc
        adc weapon
        bpl :+
        lda #11
:       cmp #12
        bcc :+
        lda #0
:       sta weapon
        jmp mark_weapon
.endproc
.proc do_level
        sta tune_level
        lda #TUNE_STAGE3
        bne do_tune
.endproc
.proc do_page
        lda page
        eor #1
        sta page
        jmp draw_page
.endproc
.proc do_language
        lda language
        eor #TEXTS
        sta language
        jmp draw_page
.endproc
.proc do_pause
        sei
        lda paused
        eor #1
        sta paused
        beq :+
        lda #0
        beq loud
:       lda #$1f
        ldx muted
        bne loud
        ldx tune
        cpx #TUNE_LANGUAGE
        bne loud
        lda #$0f                        ; (it has no filter)
loud:   sta $d418
        cli
        inc news
        rts
.endproc
.proc do_mute
        lda muted
        bne on
        sei
        lda #BAR_SILENT
        jsr music_init
        lda #0
        sta paused
        lda #1
        sta muted
        sta news
        cli
        rts
on:     lda tune
        jmp do_tune
.endproc
.proc do_mix
        lda shot_mode
        eor #SHOT_CLASSIC ^ SHOT_PREMIX
        sta shot_mode
        jmp draw_mix
.endproc
.proc do_fall
        jsr light
        sei
        jsr tune_fall
heard:  lda #0
        sta muted
        sta paused
        jsr one_step::time_begins
        cli
        rts
.endproc
.proc do_win
        jsr light
        lda #TUNE_WIN
        jmp do_tune
.endproc
.proc do_boom
        jsr light
        ora booms
        sta booms
        rts
.endproc
.proc do_sound
        jsr light
        sta sound
        rts
.endproc
.proc light                             ; the line of effect X - KEY_EFFECTS lights up, and somebody has to play it; keeps A
        pha
        txa
        pha
        jsr dark
        pla
        sec
        sbc #KEY_EFFECTS
        sta flash
        lda #FLASH_TIME
        sta flash_left
        lda #1
        jsr effect_ink
        jsr awake
        pla
        rts
.endproc
.proc awake                             ; the language menu has a player without sounds: then the menu plays
        lda muted
        bne :+
        lda tune
        cmp #TUNE_LANGUAGE
        bne :+
        lda #TUNE_MENU
        jmp do_tune
:       lda paused
        beq :+
        jmp do_pause
:       rts
.endproc

.proc fire                              ; the weapons, while their keys are down on the second page: as fast as in the game
        ldx #1
next:   lda pause,x
        beq :+
        dec pause,x
        bne out
:       lda page
        beq out
        lda held,x                      ; keys 0 and 1: the first dragon's and the second one's
        beq out
        txa
        pha
        jsr awake
        pla
        tax
        ldy weapon
        lda weapon_at,y
        tay
        cpy #W_CONE                     ; (weapon_fire in game/weapons.s: this one sounds like a rock)
        bne :+
        lda #2
        ora booms
        sta booms
        bne paid
:       lda shots
        ora shot_bit,x
        sta shots
paid:   lda w_pause,y
        ldy music_section               ; near the hole half as many
        cpy #HOLE_PART
        beq :+
        cpy #HOLE_PART + 1
        bne :++
:       asl
:       sta pause,x
out:    dex
        bpl next
        lda page                        ; the arrow glows until the weapon is ready again
        beq :++
        ldy #7
        lda pause
        ora pause+1
        beq :+
        ldy #10
:       jmp draw_arrow
:       rts
.endproc
shot_bit: .byte 1, 2

; --- pictures -------------------------------------------------------------------------------------------------
.proc place                             ; q, r = screen and colours of row X, column A
        clc
        adc row_lo,x
        sta q
        sta r
        lda row_hi,x
        adc #0
        sta q+1
        eor #TO_COLOURS
        sta r+1
        rts
.endproc
.proc print                             ; text A to q, r in the colour "ink", blanks up to "width"
        clc
        adc language
        tax
        lda text_lo,x
        sta p
        lda text_hi,x
        sta p+1
        ldy #0
next:   lda (p),y
        cmp #$ff
        beq blanks
        ldx ink
        asl
        bcc :+
        ldx #KEY_INK
:       lsr
        sta (q),y
        txa
        sta (r),y
        iny
        bne next
:       lda #0
        sta (q),y
        iny
blanks: cpy width
        bcc :-
        rts
.endproc

.proc draw_page
        lda #0
        sta width
        ldx #24
row:    lda #0
        jsr place
        ldy #39
:       lda row_colour,x                ; the colour of the row's stars
        sta (r),y
        lda #0
        sta (q),y
        dey
        bpl :-
        dex
        bpl row
        lda #LOGO_H * LOGO_W            ; the name of the game
        sta count
        ldx #1
        lda #(40 - LOGO_W) / 2
        jsr place
        ldx #0
logo:   ldy #0
:       lda logo_map,x
        sta (q),y
        lda logo_colours,x
        sta (r),y
        inx
        iny
        cpy #LOGO_W
        bcc :-
        lda q
        adc #39                         ; (carry is set)
        sta q
        sta r
        bcc :+
        inc q+1
        inc r+1
:       cpx count
        bcc logo
        lda page
        bne sounds
        lda #<page_music
        ldx #>page_music
        bne :+
sounds: lda #<page_sounds
        ldx #>page_sounds
:       sta entry
        stx entry+1
entries:
        jsr read
        cmp #$ff
        beq texts
        tax
        jsr read
        jsr place
        jsr read
        sta ink
        jsr read
        jsr print
        jmp entries
texts:  ldx #2                          ; the lamps, all of them out
voice:  stx count
        lda lamp_row,x
        tax
        lda #LAMP_AT
        jsr place
        ldy #LAMPS - 1
:       lda #CH_LAMP
        sta (q),y
        lda #11
        sta (r),y
        dey
        bpl :-
        ldx count
        dex
        bpl voice
        ldx #3 * LAMPS - 1
        lda #0
:       sta heat,x
        dex
        bpl :-
        lda #$ff
        sta shown_kind
        sta shown_time
        lda #1
        sta news
        lda #0
        sta flash_left
        lda page
        beq tunes
        jsr draw_mix
        jmp mark_weapon
tunes:  ldx #LIST_ROW + 9               ; the keys of the tunes
:       lda #3
        jsr place
        ldy #0
        txa
        clc
        adc #CH_0 - LIST_ROW
        sta (q),y
        lda #KEY_INK
        sta (r),y
        dex
        cpx #LIST_ROW
        bcs :-
        ldx #LINE_ROW
        lda #3
        jsr place
        ldy #CELLS - 1
:       lda #CH_LINE
        sta (q),y
        lda #11
        sta (r),y
        dey
        bpl :-
        rts
read:   lda $ffff
entry = * - 2
        inc entry
        bne :+
        inc entry+1
:       cmp #$ff
        rts
.endproc

.proc draw_mix                          ; the way shots sound: only on the second page
        lda page
        beq out
        lda #0
        sta width
        lda #15
        sta ink
        ldx #6
        lda #11
        jsr place
        lda #t_mix_key
        jsr print
        lda #8
        sta width
        lda #13
        sta ink
        ldx #6
        lda #13
        jsr place
        lda shot_mode
        clc
        adc #t_mix0
        .assert t_mix1 = t_mix0 + 1 && SHOT_PREMIX = 1, error, "t_mix"
        jmp print
out:    rts
.endproc

.proc mark_weapon                       ; the arrow in front of it
        ldx #LIST_ROW + 11
:       lda #1
        jsr place
        ldy #0
        tya
        sta (q),y
        dex
        cpx #LIST_ROW
        bcs :-
        ldy #7
::draw_arrow:
        sty ink                         ; (only the arrow itself, in colour Y)
        lda weapon
        clc
        adc #LIST_ROW
        tax
        lda #1
        jsr place
        ldy #0
        lda #CH_ARROW
        sta (q),y
        lda ink
        sta (r),y
        rts
.endproc

.proc dark                              ; the effect that lights up goes out
        lda flash_left
        beq out
        lda #0
        sta flash_left
        lda #14
::effect_ink:                           ; colour A for the line of effect "flash"
        ldx page
        beq out
        sta ink
        lda flash
        clc
        adc #LIST_ROW - 1
        tax
        lda #23
        jsr place
        ldy #16
        lda ink
:       sta (r),y
        dey
        bpl :-
out:    rts
.endproc

; What is being heard, how long already and how long in all; the line below it
.proc status
        lda flash_left
        beq :+
        dec flash_left
        bne :+
        inc flash_left
        jsr dark
:       lda news
        beq :+
        jsr tune_names
:       ldx #t_paused
        lda paused
        bne kind
        ldx #t_muted
        lda muted
        bne kind
        ldx #t_kind_language
        lda tune
        cmp #TUNE_LANGUAGE
        beq kind
        lda #t_kind_start
        clc
        adc music_section
        tax
kind:   cpx shown_kind
        beq same
        stx shown_kind
        ldy page
        lda status_row,y
        tax
        lda #3
        jsr place
        lda #7
        sta ink
        lda #18
        sta width
        lda shown_kind
        jsr print
        ldx #1                          ; the stars fly as fast as in the game
        lda paused
        ora muted
        bne :+
        lda tune
        cmp #TUNE_LANGUAGE
        beq :+
        ldy music_section
        ldx lv_stars,y
:       txa
        jsr stars_speed
same:   lda seconds
        cmp shown_time
        beq line
        sta shown_time
        ldy page
        ldx status_row,y
        lda #TIME_AT
        jsr place
        ldy #10
:       lda #15
        sta (r),y
        dey
        bpl :-
        iny
        ldx #0
        lda minutes
        jsr digit
        lda #CH_COLON
        jsr char
        lda tens
        jsr digit
        lda seconds
        jsr digit
        lda #CH_SLASH
        iny
        jsr char
        iny
        jsr which_length
        lda time_min,x
        jsr digit
        lda #CH_COLON
        jsr char
        lda time_ten,x
        jsr digit
        lda time_one,x
        jsr digit
line:   lda page
        bne out
        lda cells
        cmp shown_cells
        beq out
        sta shown_cells
        ldx #LINE_ROW
        lda #3
        jsr place
        ldy #CELLS - 1
:       lda #13
        cpy shown_cells
        bcc :+
        lda #11
:       sta (r),y
        dey
        bpl :--
out:    rts
digit:  clc
        adc #CH_0
char:   sta (q),y
        iny
        rts
.endproc
status_row: .byte STATUS_MUSIC, STATUS_SOUNDS

.proc tune_names                        ; which one is on
        lda #0
        sta news
        lda #$ff
        sta shown_time
        sta shown_cells
        lda page
        beq names
        ldx #STATUS_SOUNDS              ; the second page: only its number, that is its key
        lda #1
        jsr place
        ldy #0
        lda tune
        clc
        adc #CH_0 + 1
        cmp #CH_0 + 10
        bcc :+
        lda #CH_0
:       ldx muted
        beq :+
        tya
:       sta (q),y
        lda #PLAYS_INK
        sta (r),y
        rts
names:  ldx #9
next:   stx count
        txa                             ; line 0 is the language menu, line n is tune n - 1
        sec
        sbc #1
        bpl :+
        lda #TUNE_LANGUAGE
:       ldy #14
        cmp tune
        bne :+
        lda muted
        bne :+
        ldy #PLAYS_INK
:       sty ink
        txa
        clc
        adc #LIST_ROW
        tax
        lda #5
        jsr place
        ldy #17
        lda ink
:       sta (r),y
        dey
        bpl :-
        ldx count
        dex
        bpl next
        ldx #LIST_ROW + 3               ; how hard the third stage is
        lda #23
        jsr place
        lda #12
        sta ink
        lda #10
        sta width
        lda tune_level
        clc
        adc #t_mode1 - 1
        .assert t_mode3 = t_mode1 + 2, error, "t_mode"
        jsr print
out:    rts
.endproc

; A row of lamps for each voice, one for two semitones: a note lights its lamp, which goes out slowly
.proc lamps
        lda paused
        bne out
        ldx #2
notes:  lda music_note,x
        ldy tune
        cpy #TUNE_LANGUAGE
        bne :+
        ldy muted
        bne :+
        txa                             ; (its voices are in the other order, its numbers 12 higher)
        eor #$ff
        clc
        adc #3
        tay
        lda t_wave,y
        lsr
        lda #0
        bcc :+
        lda t_note,y
        sbc #12                         ; (carry is set)
:       cmp #1
        bcc rest
        sbc #9
        bcs :+
        lda #0
:       lsr
        cmp #LAMPS
        bcc :+
        lda #LAMPS - 1
:       clc
        adc first_lamp,x
        tay
        lda #7
        sta heat,y
rest:   dex
        bpl notes
        lda frame                       ; one voice in every picture gets its colours
        and #3
        cmp #3
        beq out
        sta count
        tay
        ldx lamp_row,y
        lda #LAMP_AT
        jsr place
        ldx count
        lda ramp_at,x
        sta tmp
        lda first_lamp,x
        tax
        ldy #0
next:   lda heat,x
        beq :+
        dec heat,x
        clc
        adc tmp
        stx tmp+1
        tax
        lda ramps - 1,x
        sta (r),y
        ldx tmp+1
:       inx
        iny
        cpy #LAMPS
        bcc next
out:    rts
.endproc
.segment "RODATA"
lamp_row:   .byte 19, 20, 21
first_lamp: .byte 0, LAMPS, 2 * LAMPS
ramp_at:    .byte 0, 7, 14
ramps:      .byte 11, 9, 8, 10, 7, 7, 1         ; from dark to bright: melody
            .byte 11, 5, 5, 5, 13, 13, 1        ; chords
            .byte 11, 6, 6, 14, 14, 3, 1        ; bass
.include "musicprog.inc"
row_lo:     .repeat 25, i
            .byte <(SCREEN + i*40)
            .endrepeat
row_hi:     .repeat 25, i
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
.segment "BOOT3"
make_touched: rts                       ; (stars.s ends with a jump to another table of the game)
.include "game/stars.s"

.segment "CHARS"
        .incbin "musicchars.bin"
