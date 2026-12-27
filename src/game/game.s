; ---------------------------------------------------------------------------
; ZSIRSARKANY - the game. One object file made of the parts included below.
;   title -> play -> silence -> game over -> play ...
; ---------------------------------------------------------------------------
.include "../config.inc"
.include "gfx.inc"
.include "settings.inc"
.import music_init, music_play, sfx_play, music_shot, shot_mode
.include "song.inc"
.import music_bar, music_tick, music_section, music_loop_end, music_loop_to
.import __BSS_RUN__, __BSS_SIZE__
.include "vars.s"

.segment "LOADADDR"
        .word $0801
.segment "EXEHDR"
        .word @next, 2026
        .byte $9e, "2061", 0            ; SYS 2061
@next:  .word 0
.segment "BOOTCODE"
        jmp start
.segment "CHARSET"
        .incbin "chars.bin"
.segment "SPRITES"
        .incbin "sprites.bin"

.include "level.s"
.include "irq.s"
.include "input.s"
.include "screen.s"
.include "stars.s"
.include "beam.s"
.include "rocks.s"
.include "pebbles.s"
.include "ship.s"
.include "hole.s"
.include "hud.s"
.include "title.s"
.include "over.s"

S_TITLE = 0
S_PLAY  = 1
S_QUIET = 2
S_OVER  = 3

.segment "BOOTCODE"
.export start
start:  sei
        ldx #$ff
        txs
        lda #$35                        ; RAM everywhere, only the chips stay visible
        sta $01
        lda #$7f
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        lda #0
        ldx #2                          ; clear the variables
:       sta 0,x
        inx
        cpx #$fb
        bne :-
        sta p
        lda #>__BSS_RUN__
        sta p+1
        ldx #>(__BSS_SIZE__ + 255)
        ldy #0
        tya
:       sta (p),y
        iny
        bne :-
        inc p+1
        dex
        bne :-
        ldx #0                          ; four copies of the fixed characters
:       lda CHARSET,x
        sta CHARSET+$800,x
        sta CHARSET+$1000,x
        sta CHARSET+$1800,x
        lda CHARSET+$100,x
        sta CHARSET+$900,x
        sta CHARSET+$1100,x
        sta CHARSET+$1900,x
        lda CHARSET+$200,x
        sta CHARSET+$a00,x
        sta CHARSET+$1200,x
        sta CHARSET+$1a00,x
        lda CHARSET+DYN*8-$100,x
        sta CHARSET+$800+DYN*8-$100,x
        sta CHARSET+$1000+DYN*8-$100,x
        sta CHARSET+$1800+DYN*8-$100,x
        inx
        bne :-
        lda $dd02                       ; the VIC looks at $4000-$7fff
        ora #3
        sta $dd02
        lda $dd00
        and #$fc
        ora #2
        sta $dd00
        lda #$ff
        sta sound
        sta $d015
        lda #$fe                        ; multicolour sprites, except the flame
        sta $d01c
        lda #0
        sta $d017
        sta $d01d
        sta $d01b
        lda #COL_SHADE
        sta $d025
        lda #COL_LIGHT
        sta $d026
        lda #$c8
        sta $d016
        lda #37                         ; any number will do
        sta rnd
        lda $d012
        sta rnd+1
        lda #$05
        sta high+1                      ; 500 points to beat
        lda #32
        sta back
        lda #1                          ; the second dragon starts red
        sta set_colour+1
        jsr hole_reset
        lda charset_bits
        sta $d018
        jsr title_start
        lda #$1b
        sta $d011
        lda ev_line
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

; --- one turn per frame ----------------------------------------------------------------
main:   lda ready                       ; wait until the last frame is on screen
        bne main
        lda front
        eor #32
        sta back
        lda #COL_BORDER
        sta border
        jsr read_input
        ldx state
        lda state_hi,x
        pha
        lda state_lo,x
        pha
        rts                             ; to the state's routine
state_lo: .lobytes title_frame-1, play_frame-1, quiet_frame-1, over_frame-1
state_hi: .hibytes title_frame-1, play_frame-1, quiet_frame-1, over_frame-1

frame_done:
        lda $d012                       ; when it was done, for test/load.py
        sta busy
        lda $d011
        sta busy+1
        inc ready                       ; the frame is complete
        jmp main

.segment "CODE"
.proc play_start
        lda #S_PLAY
        sta state
        lda #COL_SKY
        sta $d021
        lda #0
        sta $d01b                       ; rocks in front of everything
        sta part
        sta bar
        sta eaten_count
        sta crash_count
        jsr fill_screen
        jsr clear_field
        jsr hole_reset
        jsr rocks_clear
        jsr pebbles_clear
        jsr beams_clear
        jsr ships_reset
        jsr clock_reset
        ldx #1
grease_: lda grease,x                   ; grease saved from the last round is kept
        bmi :+
        cmp #START_GREASE
        bcs :++
:       lda #START_GREASE
        sta grease,x
:       dex
        bpl grease_
        lda #<planet_data
        ldx #>planet_data
        jsr print_from
        lda #PLANET_CHARS
        jsr load_picture_chars
        lda #33
        sta planet_at
        jsr draw_planet
        lda #0
        sei
        jsr music_init
        cli
        lda #$ff
        sta last_tick
        lda #24
        sta until_rock
        lda #1
        jsr stars_speed
        lda set_shot
        sta shot_mode
        jsr hud_draw
        print t_ready, 11, 16, 13
        rts
.endproc

.proc draw_planet
        lda #<planet_map
        sta q
        lda #>planet_map
        sta q+1
        lda #<planet_col
        sta u
        lda #>planet_col
        sta u+1
        lda #PLANET_W
        sta tmp
        lda #PLANET_H
        sta tmp+1
        ldx #3
        ldy planet_at
        jmp draw_map
.endproc

.proc play_frame
        jsr follow_song
        lda state
        cmp #S_PLAY
        bne out
        jsr ships_update
        jsr beams_update
        jsr big_spawn
        lda part
        cmp #HOLE_PART
        bcc :+
        jsr rocks_gravity
:       jsr rocks_update
        jsr rocks_hits
        jsr stars_update
        lda flying
        beq :+
        jsr clock_update
:       jsr hole_update
        jsr pebbles_update
out:    jmp frame_done
.endproc

; What the music does decides what the game does.
.proc follow_song
        lda music_tick
        cmp last_tick
        bne :+
        rts
:       sta last_tick
        tax
        and #7                          ; tick n+1 is due, so n = 1 is on the beat
        cmp #1
        bne no_beat
        jsr beat
no_beat:
        lda music_bar
        cmp bar
        beq same
        sta bar
        jsr new_bar
same:   lda flying
        beq :+
        jsr pebbles_spawn
        jsr rocks_spawn
:       rts
.endproc

.proc beat
        lda flying
        beq no
        ldx part
        cpx #HOLE_PART
        lda #<SCORE_BEAT
        bcc :+
        lda #<SCORE_BEAT_HOLE
:       sta tmp
        lda #0
        jsr add_score
        lda bar                         ; the warning blinks for two bars
        sec
        sbc #HOLE_BAR
        cmp #2
        bcs no
        lda last_tick
        and #8
        beq off
        print t_hole, 4, 14, 10
        rts
off:    ldx #4
        jmp clear_row
no:     rts
.endproc

.proc new_bar
        ldx music_section
        cpx part
        beq :+
        stx part
        lda lv_stars,x
        jsr stars_speed
        lda #1
        sta until_rock
:       jsr draw_tempo
        lda bar
        cmp #1
        bne :+
        ldx #11
        jsr clear_row
:       lda bar                         ; the planet falls behind
        cmp #HOLE_BAR
        bcs :+
        lda planet_at
        beq wipe
        dec planet_at
        jsr draw_planet
        lda planet_at
        clc
        adc #PLANET_W
        bne column
wipe:   lda planet_at
column: cmp #40
        bcs :+
        jsr wipe_planet
:       lda bar
        cmp #HOLE_BAR
        bcc done
        bne :+
        ldx #7                          ; make room: planet and rows 3-7
rows:   jsr clear_row
        dex
        cpx #2
        bne rows
:       lda bar
        cmp #HOLE_BAR + 2
        bne :+
        ldx #4
        jsr clear_row
:       jsr hole_bar
        lda bar
        cmp #SILENT_BAR
        bcc done
        jmp quiet_start
done:   rts
.endproc

.proc wipe_planet                       ; A = column
        tay
        ldx #3
:       jsr set_row
        lda p
        sta r
        lda p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta r+1
        lda #0
        sta (p),y
        stx save_x
        lda row_layer,x
        tax
        lda layer_colour,x
        sta (r),y
        ldx save_x
        inx
        cpx #3 + PLANET_H
        bne :-
        rts
.endproc
