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
.import __BSS_RUN__, __BSS_SIZE__, __LATE_LOAD__, __LATE_RUN__
LATE_PAGES = 7
LATE_WAITS = $d000               ; in the RAM behind the I/O chips while the picture is shown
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
SPRITE_DATA:
        .incbin "sprites.bin"
.export SPRITE_DATA, DRAGON_DATA
.segment "DRAGONS"
DRAGON_DATA:
        .incbin "dragons.bin"

.include "level.s"
.include "irq.s"
.include "input.s"
.include "screen.s"
.include "stars.s"
.include "beam.s"
.include "rocks.s"
.include "pebbles.s"
.include "ship.s"
.include "picture.s"
.include "sprites.s"
.include "hole.s"
.include "planet.s"
.include "front.s"
.include "hud.s"
.include "title.s"
.include "over.s"

S_TITLE = 0
S_PLAY  = 1
S_QUIET = 2
S_OVER  = 3
S_PICTURE = 4
TITLE_BARS = 4
PICTURE_FRAMES = 700            ; the menu comes by itself after that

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
        lda #$34                        ; save what lies where the variables will be
        sta $01
        ldx #0
        ldy #LATE_PAGES
@from:  lda __LATE_LOAD__,x
@to:    sta LATE_WAITS,x
        inx
        bne @from
        inc @from+2
        inc @to+2
        dey
        bne @from
        lda #$35
        sta $01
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
        lda $dd02                       ; the VIC looks at $4000-$7fff
        ora #3
        sta $dd02
        lda #$ff
        sta sound
        lda #0
        sta $d017
        sta $d01d
        sta $d01b
        lda #COL_SHADE
        sta $d025
        lda #COL_LIGHT
        sta $d026
        lda #37                         ; any number will do
        sta rnd
        lda $d012
        sta rnd+1
        lda #$05
        sta high+1                      ; 500 points to beat
        lda #32
        sta back
        lda #$ff
        ldx #3
:       sta live_id,x
        dex
        bpl :-
        lda #1                          ; the second dragon starts red
        sta set_colour+1
        sta set_level                   ; normal
        jsr unfold_sprites
        jsr picture_start
        lda #S_PICTURE
        sta state
        lda #0                          ; the first bars go round until the game starts
        jsr music_init
        lda #TITLE_BARS
        sta music_loop_end
        lda #$3b
        sta screen_mode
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
state_lo: .lobytes title_frame-1, play_frame-1, quiet_frame-1, over_frame-1, picture_frame-1
state_hi: .hibytes title_frame-1, play_frame-1, quiet_frame-1, over_frame-1, picture_frame-1

frame_done:
        lda $d012                       ; when it was done, for test/load.py
        sta busy
        lda $d011
        sta busy+1
        inc ready                       ; the frame is complete
        jmp main

.segment "CODE"
.proc picture_frame
        inc over_time
        bne :+
        inc over_time+1
:       lda over_time
        cmp #<PICTURE_FRAMES
        lda over_time+1
        sbc #>PICTURE_FRAMES
        bcs over
        lda pressed
        ora pressed+1
        and #16
        bne over
        jmp frame_done
over:   lda #$0b                        ; blank while the memory gets its final order
        sta screen_mode
        sta $d011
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
        ldy #LATE_PAGES                 ; the last pictures to their final place
        ldx #0
page:   sei
        lda #$34
        sta $01
from:   lda LATE_WAITS,x
to:     sta __LATE_RUN__,x
        inx
        bne from
        lda #$35
        sta $01
        cli
        inc from+2
        inc to+2
        dey
        bne page
        jsr pebble_tables
        lda #0
        sta $7fff                       ; what the VIC shows in the opened borders
        lda #$c8
        sta $d016
        lda $dd00                       ; the VIC looks at $4000-$7FFF
        and #$fc
        ora #2
        sta $dd00
        jsr title_start
        lda #$ff
        sta $d015
        lda #0
        sta closed
        lda #$1b
        sta screen_mode
        jmp frame_done
.endproc

.proc play_start
        lda #S_PLAY
        sta state
        lda #COL_SKY
        sta $d021
        lda #0
        sta $d01b                       ; rocks in front of everything
        sta closed
        sta part
        sta bar
        sta eaten_count
        sta crash_count
        sta saved_count
        jsr fill_screen
        jsr clear_field
        jsr hole_reset
        jsr rocks_clear
        jsr beams_clear
        jsr ships_reset
        jsr pebbles_clear
        jsr clock_reset
        ldx #1                          ; full after the menu, else a bonus for the new round
@hp:    lda hp,x
        beq :+
        clc
        adc #HP_NEXT_ROUND
        cmp #HP_MAX
        bcc :++
:       lda #HP_MAX
:       sta hp,x
        dex
        bpl @hp
        lda set_level
        sta level
        lda #60
        sta hunter_in
        jsr planet_start
        lda #0
        sta front_on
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

.proc too_late                          ; carry set: the raster beam is already behind line A
        sta tmp
        lda $d011
        bmi early                       ; lines 256-311: the frame has just begun
        lda $d012
        cmp #FRAME_LINE
        bcs early
        cmp tmp
        rts
early:  clc
        rts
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
:       jsr planet_update
        jsr front_update
        jsr hud_update
        lda #LOAD_LINE                  ; the rest may wait for one frame when time is short,
        jsr too_late                    ; that is less visible than a frame that comes late
        bcc :+
        lda waited
        bne :+                          ; but not twice in a row
        inc waited
        jmp frame_done
:       lda #0
        sta waited
        jsr hole_update
        lda #PEBBLE_LINE
        jsr too_late
        bcs out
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
        jsr hunters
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
        jsr turn_warning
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

.proc turn_warning                      ; blinks while the front moves and somebody looks the wrong way
        lda bar
        cmp #FRONT_BAR - 1
        bcc no
        cmp #SWALLOW_BAR
        bcs no
        lda last_tick
        and #8
        beq off
        lda face
        ldy players
        dey
        beq :+
        and face+1
:       tay
        bne off
        print t_turn, 24, (40 - LEN_TURN) / 2, 7
no:     rts
off:    ldx #24
        jmp clear_row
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
:       lda bar
        cmp #HOLE_BAR + 2
        bne :+
        ldx #4                          ; the warning has gone
        jsr clear_row
:       lda bar
        cmp #FRONT_BAR
        bne :+
        jsr front_start
:       cmp #SWALLOW_BAR                ; the song is over before the front: lucky
        bne :+
        lda front_on
        beq :+
        jsr survived
:       lda bar
        cmp #HOLE_BAR
        bne :+
        jsr planet_stop
:       jsr hole_bar
        lda bar
        cmp #SILENT_BAR
        bcc done
        jmp quiet_start
done:   rts
.endproc

