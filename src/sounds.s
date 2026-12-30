; ---------------------------------------------------------------------------
; Demo: a sound of its own for every weapon, in several versions, to choose from. Version 0 is what the game has now. The sounds:
; tools/sounds/table.py, what plays them: music/weapon-sounds.s, inside the game's own player. Rhythm, heat, colours, names and the
; drawings of the shots come from the game's sources (tools/sounds/demo.js).
; The browser page (tools/sounds/page.html) reads the variables and puts its orders into "remote".
; ---------------------------------------------------------------------------
.include "config.inc"
.include "song.inc"
.include "game/settings.inc"
.include "soundnames.inc"
.import music_init, music_play, music_shot, music_boom, sfx_play, shot_mode, weapon_shot
.import music_section, rate, loop_end, inst_wave, inst_ad, inst_sr, inst_pwspeed, inst_pwbase, premix_mask
.import ws_map, ws_most, ws_ad, ws_on, ws_drum, ws_first, ws_duck, ws_tuned, ws_grid, ws_old
.import tune_start, tune_after, tune_level
.import __BSS_RUN__, __BSS_SIZE__
.importzp TUNE_MENU

CHARSET = $4000
SCREEN  = $6000
SPRITES = $6400
COLOURS = $d800
TO_COLOURS = >SCREEN ^ >COLOURS
LIST_ROW = 4
MARK_ROW = 7
VERSION_AT = 19                 ; the four numbers, two columns each
VERSIONS = 4
NAME_ROW = 16
RANGE_ROW = 17                  ; five rows
START    = 7                    ; where a shot begins
STATUS_ROW = 22
SHOTS    = 3
ALL_TIME = 130                  ; frames for each version when all are played one after the other

.segment "ZEROPAGE": zeropage
p:          .res 2
q:          .res 2
r:          .res 2
frame:      .res 1
count:      .res 1
star_speed: .res 3
near_char:  .res 1
first_slot: .res 1
ink:        .res 1
tmp:        .res 3

.segment "BSS"
star_char:  .res 256
shots:      .res 1              ; for game/sounds.s
booms:      .res 1
sound:      .res 1
want:       .res 2              ; for each dragon: sound of the table + 1
turn:       .res 1
muted:      .res 1
song:       .res 1              ; which of the four
page:       .res 1              ; 0 try, 1 mixer (sounds-mixer.s), 2 marks
language:   .res 1              ; 0 or TEXTS
line:       .res 1              ; of the list of weapons
version:    .res 12             ; for each line
favourite:  .res 12             ; the same, $ff = none
remote:     .res 1              ; from the browser: which order + 1
remote_value: .res 1
touch:      .res 2              ; from the browser: fire for the two dragons
fire:       .res 2
charge:     .res 2
pause:      .res 2
heat:       .res 2
hot:        .res 2
cooling:    .res 1
all_on:     .res 1              ; 0, or version + 1
all_left:   .res 1
looping:    .res 1              ; 1: two seconds of shots, two seconds without, for ever
loop_at:    .res 1              ; its frame
held:       .res KEYS
sh_on:      .res SHOTS          ; steps left
sh_kind:    .res SHOTS
sh_col:     .res SHOTS
sh_next:    .res 1
shown_heat: .res 1
shown_kind: .res 1
width:      .res 1

.segment "LOADADDR"
        .word $0801
.segment "EXEHDR"
        .word nextline, 2026
        .byte $9e, "2061", 0
nextline: .word 0

.segment "CODE"
start:  sei
        ldx #$ff
        txs
        lda #$35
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
        ldx #2
:       sta $00,x
        inx
        bne :-
:       .repeat 2, i
        sta __BSS_RUN__ + i*$100,x
        .endrepeat
        .repeat 4, i
        sta SCREEN + i*$100,x
        .endrepeat
        inx
        bne :-
        .assert __BSS_SIZE__ <= $200, lderror, "more variables than are cleared"
        lda $dd02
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
        sta $dc02
        sta sound
        ldx #11
:       sta favourite,x
        dex
        bpl :-
        lda #0
        sta $dc03
        lda #2
        sta tune_level
        lda #1
        sta song                        ; the first level's song: the menu's has next to no chords
        ldx #32
:       lda inst_wave,x
        sta wave_kept,x
        lda inst_ad,x
        sta ad_kept,x
        lda inst_sr,x
        sta sr_kept,x
        lda inst_pwspeed,x
        sta speed_kept,x
        lda inst_pwbase,x
        sta base_kept,x
        dex
        bpl :-
        jsr do_reset
        ldx #62                         ; the dragon
:       lda dragon_head,x
        sta SPRITES,x
        lda dragon_tail,x
        sta SPRITES+64,x
        dex
        bpl :-
        ldx #(SPRITES - CHARSET) / 64
        stx SCREEN+$3f8
        inx
        stx SCREEN+$3f9
        lda #COL_SHADE
        sta $d025
        lda #COL_LIGHT
        sta $d026
        lda #3
        sta $d01c
        lda #24 + 8*3
        sta $d000
        lda #24
        sta $d002
        lda #50 + 8*(RANGE_ROW + 2) - 7
        sta $d001
        sta $d003
        lda #0
        sta $d017
        sta $d01b
        sta $d01d
        sta $d010
        jsr star_table
        lda #1
        jsr stars_speed
        jsr play_song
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
        jsr keys
        jsr triggers
        jsr all_step
        jsr weapons
        jsr shots_fly
        jsr status
        jmp main

irq:    pha
        txa
        pha
        tya
        pha
        inc $d019
        ldx #PLAY_LINE_B
        lda $d012
        cmp #PLAY_LINE_B
        bcc :+
        ldx #PLAY_LINE_A
        inc frame
:       stx $d012
        jsr one_step
        pla
        tay
        pla
        tax
        pla
nmi:    rti

; --- sound ----------------------------------------------------------------------------------------------------
.proc one_step
        lda muted
        beq :+
        lda #0                          ; the player stands in a silent bar
        sta rate
        sta rate+1
:       lda want                        ; both at the same moment: they take turns in being the one that is heard
        beq :+
        lda want+1
        beq :+
        lda turn
        eor #1
        sta turn
        tax
        lda #0
        sta want,x
:       ldx #1
        lda heard + M_SHOT
        beq quiet
next:   ldy want,x
        beq :+
        lda ws_table_hi-1,y
        pha
        lda ws_table_lo-1,y
        sta sound_low
        pla
        tay
        lda #0
sound_low = * - 1
        jsr weapon_shot                 ; X = dragon
        ldx tmp_x
:       dex
        stx tmp_x
        bpl next
quiet:  lda #0
        sta want
        sta want+1
        lda heard + M_SHOT              ; level 0: none
        bne :+
        sta shots
        sta booms
:       jsr mix
        lda muted
        bne out
        jsr tune_after
        bcc out
        jmp play_song                   ; round and round
out:    rts
tmp_x:  .byte 0
.endproc
.proc mix
.include "game/sounds.s"
        rts
.endproc
.proc play_song                         ; the chosen one from its beginning, with the interrupt off
        ldx song
        lda songs,x
        jsr tune_start
        lda song                        ; the levels' songs without their lead-ins, which have no chords
        beq :+
        cmp #3
        beq :+
        lda #0
        sta loop_end
:       rts
.endproc
songs:  .byte TUNE_MENU, MUSIC_STAGE1, MUSIC_STAGE3, MUSIC_VORTEX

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
        ldy key_does,x
        lda key_value,x
        jsr do
        pla
        tax
out:    dex
        bpl next
        ldy remote                      ; the browser's buttons
        beq :+
        lda #0
        sta remote
        lda remote_value
        dey
        jsr do
:       rts
do:     tax
        lda do_hi,y
        pha
        lda do_lo,y
        pha
        txa
        rts
.endproc
do_nothing: rts
.proc do_cursor
        ldy #$fd                        ; with shift: the other way
        sty $dc00
        ldy $dc01
        bpl back
        ldy #$bf
        sty $dc00
        pha
        lda $dc01
        and #$10
        cmp #1
        pla
        bcs :+
back:   lda #255
:       ldy page
        cpy #1
        bne :+
        jmp mix_cursor
:       clc
        adc line
        bpl :+
        lda #11
:       cmp #12
        bcc do_weapon
        lda #0
.endproc                                ; falls through
.proc do_weapon
        ldx #0
        stx all_on
        stx charge
        stx charge+1
        stx heat
        stx heat+1
        stx hot
        stx hot+1
        pha
        lda line
        tax
        pla
        sta line
        ldy page
        bne :+
        txa
        jsr draw_line                   ; the one that was chosen, and the new one
:       jsr mix_drawn                   ; (its own loudness)
        jmp chosen
.endproc
.proc do_version
        ldx #0
        stx all_on
        ldx compare                     ; (who chooses wants to hear it)
        beq set_version
        pha
        jsr do_compare
        pla
::set_version:
        ldx line
        sta version,x
::chosen:
        lda page
        bne :+
        lda line
        jsr draw_line
        jmp draw_name
:       rts
.endproc
.proc do_mark                           ; once more: the mark goes away
        ldx line
        lda version,x
        cmp favourite,x
        bne :+
        lda #$ff
:       sta favourite,x
        lda page
        bne :+
        txa
        jmp draw_line
:       jmp draw_page
.endproc
.proc do_all
        lda all_on
        beq :+
        lda #0
        sta all_on
        rts
:       lda #1
        sta all_on
        lda #ALL_TIME
        sta all_left
        lda #0
        jmp set_version
.endproc
.proc do_tune
        inc song
        lda song
        and #3
        sta song
        sei
        lda #0
        sta muted
        jsr play_song
        cli
        jmp draw_status
.endproc
.proc do_loop
        lda looping
        eor #1
        sta looping
        lda #0
        sta loop_at
        rts
.endproc
.proc now_or                            ; the version of line Y that is heard; keeps X, Y
        lda compare
        bne :+
        lda version,y
        rts
:       lda #0
        rts
.endproc
.proc do_mute
        sei
        lda muted
        eor #1
        sta muted
        beq :+
        lda #BAR_SILENT
        jsr music_init
        jmp :++
:       jsr play_song
:       cli
        jmp draw_status
.endproc
.proc do_language
        lda language
        eor #TEXTS
        sta language
        jmp draw_page
.endproc
.proc do_page
        ldx page
        inx
        cpx #3
        bcc :+
        ldx #0
:       stx page
        jmp draw_page
.endproc

; --- the weapons ------------------------------------------------------------------------------------------------
.proc triggers                          ; who holds fire?
        ldx #1
:       lda held,x
        ora touch,x
        ldy page
        cpy #2
        bne :+
        lda #0
:       sta fire,x
        dex
        bpl :--
        lda looping
        beq out
        lda #0                          ; it never gets too hot meanwhile
        sta heat
        sta hot
        ldx loop_at
        inx
        cpx #200
        bcc :+
        ldx #0
:       stx loop_at
        cpx #100
        bcs out
        ldy line
        lda weapon_at,y
        cmp #W_CHARGE                   ; twice charged and let go
        bne on
        cpx #48
        bcc on
        cpx #52
        bcc out
on:     lda #1
        sta fire
out:    rts
.endproc
.proc all_step                          ; all versions one after the other: a while of fire, a little rest
        ldy all_on
        beq out
        lda fire                        ; whoever fires himself ends it
        ora fire+1
        bne stop
        lda page
        cmp #2
        beq stop
        dec all_left
        bne :+
        lda #ALL_TIME
        sta all_left
        inc all_on
        lda all_on
        cmp #VERSIONS + 1
        bcs stop
        adc #<-1                        ; (carry is clear)
        jmp set_version
:       ldx line
        lda weapon_at,x
        cmp #W_CHARGE
        beq charged
        lda all_left
        cmp #34
        lda #0
        rol
        sta fire
out:    rts
charged:                                ; held for 45 frames, twice; the second time is only a tap
        lda all_left
        cmp #ALL_TIME - 1
        bcs out
        cmp #ALL_TIME - 46
        bcs :+
        cmp #40
        bcs out
        cmp #37
        bcc out
:       lda #1
        sta fire
        rts
stop:   lda #0
        sta all_on
        rts
.endproc

.proc weapons                           ; as in ship.s and weapons.s
        dec cooling
        bpl :+++
        lda #HEAT_TIME - 1
        sta cooling
        ldx #1
cool:   lda heat,x
        beq :+
        dec heat,x
:       lda heat,x
        cmp #HEAT_COOL
        bcs :+
        lda #0
        sta hot,x
:       dex
        bpl cool
:       ldx #1
next:   lda pause,x
        beq :+
        dec pause,x
:       ldy line
        lda weapon_at,y
        cmp #W_CHARGE
        bne trigger
        lda fire,x
        beq let_go
        lda charge,x                    ; it charges
        bne :+
        ldy line
        jsr now_or
        beq :+
        lda pause,x
        ora hot,x
        bne :+
        jsr now_or
        clc
        adc #WS_CHARGING
        sta want,x
:       lda charge,x
        cmp #CHARGE_FULL
        bcs over
        inc charge,x
        bcc over
let_go: lda charge,x
        beq over
        bne shoot
trigger:
        lda fire,x
        beq over
shoot:  lda pause,x
        ora hot,x
        bne :+
        jsr shot
        lda #0                          ; (what cannot be fired yet waits)
        sta charge,x
:
over:   dex
        bpl next
        rts
shot:   stx tmp
        ldy line
        lda weapon_at,y
        sta tmp+1
        jsr now_or
        bne new
        lda tmp+1                       ; as the game has it now
        cmp #W_CONE
        bne :+
        lda booms
        ora #2
        sta booms
        bne heard
:       lda shots
        ora shot_bit,x
        sta shots
        bne heard
new:    lda tmp+1
        cmp #W_CHARGE
        bne :+
        lda charge,x
        cmp #CHARGE_FULL
        bcs :+
        lda #WS_TAPPED                  ; only tapped
        bcc :++
:       lda tmp+1
        asl
        adc tmp+1                       ; (carry is clear)
:       clc
        adc version,y
        sta want,x
heard:  ldy tmp+1
        lda w_pause,y
        ldy music_section               ; near the hole half as many
        cpy #HOLE_PART
        beq :+
        cpy #HOLE_PART + 1
        bne :++
:       asl
:       sta pause,x
        ldy tmp+1
        lda heat,x
        clc
        adc w_heat,y
        cpy #W_CHARGE
        bne :+
        ldy charge,x
        cpy #CHARGE_FULL
        bcc :+
        adc #CHARGE_HEAT - 1
:       cmp #HEAT_FULL
        bcc :+
        lda #1
        sta hot,x
        lda #SFX_CLANK
        sta sound
        lda #HEAT_FULL
:       sta heat,x
        ldy tmp+1                       ; its picture
        cpy #W_CHARGE
        bne :+
        lda charge,x
        cmp #CHARGE_FULL
        bcs :+
        ldy #12
:       jsr shot_begins
        ldx tmp
        rts
.endproc
shot_bit: .byte 1, 2

; --- the shots ------------------------------------------------------------------------------------------------
.proc shot_begins                       ; kind Y
        inc sh_next
        ldx sh_next
        cpx #SHOTS
        bcc :+
        ldx #0
        stx sh_next
:       lda sh_on,x                     ; the oldest one gives its place
        beq :+
        tya
        pha
        jsr wipe
        pla
        tay
        ldx sh_next
:       tya
        sta sh_kind,x
        lda #60
        sta sh_on,x
        lda #START
        sta sh_col,x
        lda page
        beq :+
        lda #0
        sta sh_on,x
:       rts
wipe:   lda #0
        beq draw                        ; always
::shots_fly:
        lda page
        bne none
        lda frame
        lsr
        bcs none
        ldx #SHOTS - 1
next:   lda sh_on,x
        beq :++
        stx count
        lda #0
        jsr draw
        ldx count
        dec sh_on,x
        beq :++
        ldy sh_kind,x
        lda shot_way,y
        cmp #FLY_MINE                   ; a mine soon stays where it is, for as long as there is no other
        bne :+
        lda sh_col,x
        cmp #START + 14
        bcs still
:       lda sh_col,x
        clc
        adc shot_step,y
        sta sh_col,x
        cmp #70
        bcc still
        lda #0
        sta sh_on,x
        beq :+
still:  lda #1
        jsr draw
        ldx count
:       dex
        bpl next
none:   rts
draw:   sta mode                        ; shot X: 0 wipes it
        ldy sh_kind,x
        lda shot_lo,y
        sta p
        lda shot_hi,y
        sta p+1
        lda shot_way,y
        sta way
        lda shot_count,y
        sta cells
        lda sh_col,x
        sta head
cell:   ldy #0
        lda #0
head = * - 1
        sec
        sbc (p),y
        cmp #START
        bcc skip
        cmp #40
        bcs skip
        sta col
        iny
        lda (p),y                       ; its row, 0 to 4
        ldx #0
way = * - 1
        beq straight
        cpx #FLY_WAVE
        bne :+
        ldx col
        clc
        adc wave_row,x
        jmp straight
:       cpx #FLY_CONE
        beq fan
        cpx #FLY_SPREAD
        bne straight
        ldx col                         ; pellets: together at first
        cpx #START + 8
        bcs straight
        lda #2
        bne straight
fan:    pha                             ; the cone: the wider the further
        sec
        sbc #2
        bcs :+
        eor #$ff
        adc #1
:       asl
        adc #START
        cmp #0
col = * - 1
        beq :+
        bcs outside
:       lda col
        cmp #START + 11                 ; and no further than this
        bcs outside
        pla
straight:
        clc
        adc #RANGE_ROW
        tax
        lda row_lo,x
        sta q
        sta r
        lda row_hi,x
        sta q+1
        eor #TO_COLOURS
        sta r+1
        iny
        lda (p),y
        ldx #0
mode = * - 1
        bne :+
        txa
:       pha
        iny
        lda (p),y
        ldy col
        sta (r),y
        pla
        sta (q),y
skip:   lda p
        clc
        adc #4
        sta p
        bcc :+
        inc p+1
:       dec cells
        beq :+
        jmp cell
:       rts
outside: pla
        jmp skip
cells:  .byte 0
.endproc

; --- pictures -------------------------------------------------------------------------------------------------
.segment "CODEMORE"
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
        ldx #1                          ; a key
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
        ldx #SHOTS - 1
:       sta sh_on,x
        dex
        bpl :-
        ldx #24
row:    lda #0
        jsr place
        ldy #39
:       lda row_colour,x
        sta (r),y
        lda #0
        sta (q),y
        dey
        bpl :-
        dex
        bpl row
        lda #LOGO_H * LOGO_W
        sta count
        ldx #0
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
        ldx page
        lda pages_lo,x
        sta entry
        lda pages_hi,x
        sta entry+1
entries:
        jsr read
        cmp #$ff
        beq done
        tax
        jsr read
        jsr place
        jsr read
        sta ink
        jsr read
        jsr print
        jmp entries
done:   lda #3
        ldx page
        beq :+
        lda #0
:       sta $d015
        lda page
        beq try
        cmp #1
        bne list
        jmp draw_mixer
try:    lda #11
:       pha
        jsr draw_line
        pla
        sec
        sbc #1
        bcs :-
        jsr draw_name
        lda #$ff
        sta shown_heat
        jmp draw_status
list:   ldx #11                         ; the marks: number and name
next:   stx count
        txa
        clc
        adc #MARK_ROW
        tax
        lda #19
        jsr place
        ldx count
        lda #1
        sta ink
        ldy #0
        lda favourite,x
        bmi none
        clc
        adc #CH_0
        sta (q),y
        lda ink
        sta (r),y
        lda favourite,x
        jsr text_of
        pha
        lda #21
        sta tmp
        lda count
        clc
        adc #MARK_ROW
        tax
        lda tmp
        jsr place
        lda #15
        sta ink
        pla
        jsr print
        jmp :+
none:   lda #CH_MINUS
        sta (q),y
        lda #11
        sta (r),y
:       jsr own_mark
        ldx count
        dex
        bmi :+
        jmp next
:       jmp all_marks
read:   lda $ffff
entry = * - 2
        inc entry
        bne :+
        inc entry+1
:       rts
.endproc
pages_lo:   .lobytes page_try, page_mixer, page_marks
pages_hi:   .hibytes page_try, page_mixer, page_marks
.proc text_of                           ; the name of version A of line X
        sta tmp+2
        lda weapon_at,x
        asl
        asl
        adc tmp+2
        tay
        lda version_text,y
        rts
.endproc

.proc draw_line                         ; line A of the list: the arrow, the four numbers, the mark
        sta count
        clc
        adc #LIST_ROW
        tax
        lda #0
        jsr place
        ldy #0
        ldx #0
        lda count
        cmp line
        bne :+
        ldx #CH_ARROW
:       txa
        sta (q),y
        lda #7
        sta (r),y
        ldy #VERSION_AT
        ldx #0
number: stx tmp
        lda #11
        sta ink
        ldx count
        cpx line
        bne :+
        lda #12
        sta ink
:       lda tmp
        cmp version,x
        bne :+
        lda #1
        cpx line
        beq *+4
        lda #15
        sta ink
:       lda tmp
        clc
        adc #CH_0
        sta (q),y
        lda ink
        sta (r),y
        iny
        lda tmp
        cmp favourite,x
        beq :+
        lda #0
        beq :++
:       lda #7                          ; both in yellow
        sta (r),y
        dey
        sta (r),y
        iny
        lda #CH_MARK
:       sta (q),y
        iny
        iny
        ldx tmp
        inx
        cpx #VERSIONS
        bcc number
        rts
.endproc

.proc draw_name                         ; the version that is on
        ldx #NAME_ROW
        lda #2
        jsr place
        ldy line
        ldx line
        jsr now_or
        ldy #0
        clc
        adc #CH_0
        sta (q),y
        lda #1
        sta (r),y
        ldx #NAME_ROW
        lda #4
        jsr place
        lda #13
        sta ink
        lda #30
        sta width
        ldy line
        ldx line
        jsr now_or
        jsr text_of
        jsr print
        ldx line                        ; and its dragon
        lda weapon_ink,x
        sta $d027
        sta $d028
        rts
.endproc

.proc draw_status
        lda page
        bne out
        ldx #STATUS_ROW
        lda #1
        jsr place
        lda #7
        sta ink
        lda #12
        sta width
        lda #t_muted
        ldx muted
        bne :+
        lda song
        clc
        adc #t_tune0
        .assert t_tune3 = t_tune0 + 3 && t_share4 = t_share0 + 4, error, "numbers of the texts"
:       jsr print
        ldx #STATUS_ROW
        lda #13
        jsr place
        lda #13
        sta ink
        lda #12
        sta width
        lda heard + M_SHARE
        clc
        adc #t_share0
        jsr print
out:    rts
.endproc

.proc status                            ; how hot: ten lamps for the first dragon, or the second one if it is hotter
        lda page
        bne out
        lda heat
        cmp heat+1
        bcs :+
        lda heat+1
:       lsr
        lsr
        cmp shown_heat
        beq out
        sta shown_heat
        ldx #STATUS_ROW
        lda #30
        jsr place
        ldy #HEAT_FULL / 4 - 1
:       lda #CH_LAMP
        sta (q),y
        lda #11
        cpy shown_heat
        bcs :+
        lda lamp_ink,y
:       sta (r),y
        dey
        bpl :--
out:    rts
.endproc
lamp_ink: .byte 5, 5, 5, 13, 7, 7, 8, 8, 10, 2

.include "sounds-mixer.s"
.segment "RODATA"
.include "sounddemo.inc"
.include "weaponsounds.inc"
.include "levels.inc"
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
make_touched: rts
.include "game/stars.s"
.segment "CHARS"
        .incbin "soundchars.bin"
