; ---------------------------------------------------------------------------
; ZSIRSARKANY - the game. One object file made of the parts included below.
;   title -> play -> silence -> game over -> play ...
; ---------------------------------------------------------------------------
.include "../config.inc"
.include "gfx.inc"
.include "settings.inc"
.include "gamesounds.inc"         ; the weapons' sounds: tools/sounds/choose.py
.include "../music/weapon-vars.inc"
.import music_init, music_play, sfx_play, weapon_shot, music_part, music_boom, shot_mode
.include "song.inc"
.if .defined(CART) || (!.defined(TAPE))
WITH_PICTURE = 1                ; from tape it comes before the game
.endif
.import __BEHIND_LOAD__, __BEHIND_RUN__, __BEHIND_SIZE__
.import __BEHIND2_LOAD__, __BEHIND2_RUN__, __BEHIND2_SIZE__, __BEHIND3_LOAD__, __BEHIND3_RUN__, __BEHIND3_SIZE__
.import music_bar, music_tick, music_section, music_continue, music_scale, music_again, music_speed
.import __NEAR_RUN__, __NEAR_SIZE__
.ifndef CART
.import __SHAPE_B2_LOAD__, __SHAPE_B2_RUN__, __SHAPE_B2_SIZE__, __SHAPE_C1_LOAD__, __SHAPE_C1_RUN__, __SHAPE_C1_SIZE__, __SHAPE_C2_SIZE__
.endif
.import __BSS_RUN__, __BSS_SIZE__, __PACKED_LOAD__, __PACKED_RUN__, __LATE_LOAD__, __LATE_RUN__, __LATE2_LOAD__, __LATE2_RUN__, __SPARE_LOAD__, __SPARE_RUN__, __EXTRA_LOAD__, __EXTRA_RUN__
.include "vars.s"

.segment "LOADADDR"
        .word $0801
.segment "EXEHDR"
        .word @next, 2026
        .byte $9e, "2061", 0            ; SYS 2061
@next:  .word 0
.segment "BOOTCODE"
        jmp start
; --- one turn per frame ----------------------------------------------------------------
main:   ldx #$ff                        ; whoever left something on the stack: gone
        txs
:       lda ready                       ; wait until the last frame is on screen
        bne :-
        lda front
        eor #32
        sta back
        jsr read_input
.ifdef CART
        jsr cart_keys
.endif
        jsr to_state
frame_done:
        inc ready                       ; the frame is complete
turn_done:
        lda $d012                       ; when it was done, for test/load.py
        sta busy
        lda $d011
        sta busy+1
        jmp main
.segment "CODE3"
to_state:
.ifndef TAPE
        jsr save_step
.endif
        ldx state
        lda state_hi,x
        pha
        lda state_lo,x
        pha
        rts                             ; to the state's routine, which comes back to frame_done with an rts
.segment "BOOTCODE"
state_lo: .lobytes title_frame-1, play_frame-1, quiet_frame-1, calm_frame-1, picture_frame-1, settings_frame-1, table_frame-1
.ifndef TAPE
          .lobytes load_frame-1
.endif
state_hi: .hibytes title_frame-1, play_frame-1, quiet_frame-1, calm_frame-1, picture_frame-1, settings_frame-1, table_frame-1
.ifndef TAPE
          .hibytes load_frame-1
.endif

.assert * <= $0858, error, "OLDBOOT (cfg/game.cfg) must begin behind this"
.segment "CHARSET"
        .incbin "chars.bin"
.segment "SPRITES"
SPRITE_DATA:
        .incbin "sprites.bin"
.export SPRITE_DATA
.segment "DRAGONS"
DRAGON_DATA:  .res DR_SWALLOW * 64          ; the chosen dragon, unpacked (shapes.s)

.include "level.s"
.include "irq.s"
.include "input.s"
.include "screen.s"
.include "texts.s"
.include "stars.s"
.include "weapons.s"
.include "beam.s"
.include "orbs.s"
.include "rocks.s"
.include "pebbles.s"
.include "ship.s"
.include "picture.s"
.include "sprites.s"
.include "shapes.s"
.include "unlz.s"
.include "stages.s"
.include "hole.s"
.include "vortex.s"
.include "planet.s"
.include "front.s"
.include "zone.s"
.include "blast.s"
.include "hud.s"
.include "title.s"
.include "settings.s"
.include "../filetype.inc"
.include "save.s"
.ifndef TAPE
.include "disk.s"
.endif
.include "calm.s"
.include "ask.s"
.include "tally.s"
.include "table.s"
.ifdef WITH_PICTURE
.include "show.s"
.endif
.ifdef CART
.include "cart.s"
.endif
.include "film.s"
.include "sound.s"

S_TITLE = 0
S_PLAY  = 1
S_QUIET = 2
S_CALM  = 3                     ; the round is over: see calm.s
S_PICTURE = 4
S_SETTINGS = 5
S_TABLE = 6
S_LOAD  = 7                     ; not from tape: waits for the hole, see vortex.s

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
        jsr arrange_memory
        sta main_bank                   ; ($35)
        lda $ba                         ; the device number, for save.s
        pha
        lda #0
        ldx #2                          ; clear the variables
:       sta 0,x
        inx
        cpx #$fb
        bne :-
        sta p
        lda #>__BSS_RUN__
        sta p+1
        ldx #>(__BSS_RUN__ + __BSS_SIZE__ + 255) - >__BSS_RUN__     ; (from the start of the page)
        ldy #0
        tya
:       sta (p),y
        iny
        bne :-
        inc p+1
        dex
        bne :-
        ldx #TABLE_SIZE-1               ; the first names, until take_save finds others
:       lda first_names,x
        sta table,x
        dex
        bpl :-
        pla
.ifdef CART
        jsr cart_saved
.endif
.ifdef TAPE
        jsr take_save                   ; (needs $0200-$03ff as it was)
.else
        jsr disk_setup                  ; (calls take_save first)
.endif
        jsr star_table                  ; (before its own place is cleared)
        ldx #0
        move_pages __EXTRA_LOAD__, __EXTRA_RUN__, 4
        txa                             ; empty live sprites and score lines
        ldy #$7a
:       sty clear+2
clear:  sta $7a00,x
        sta $0200,x                     ; and the variables in these two pages
        sta $0300,x
        inx
        bne clear
        iny
        bpl :-
        sta $d017                       ; (A is still 0)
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
        lda #32
        sta back
        lda #$ff
        sta sound
        sta last_entry
        sta split_colour
        ldx #3
:       sta live_id,x
        sta live_old,x
        dex
        bpl :-
        lda #1                          ; the second dragon starts red
        sta set_colour+1
        sta set_level                   ; normal
        sta set_shot                    ; premix
        lda $dd02                       ; the VIC looks at $4000-$7FFF. (Not while the RAM behind the I/O chips is there: code lies
        ora #3                          ; in it)
        sta $dd02
        lda $dd00
        and #$fc
        ora #2
        sta $dd00
        jsr menu_music
        jsr blank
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
.ifdef CART
        jsr cart_begin
.endif
        lda #1
        sta $d01a
        sta $d019
        cli
.if .defined(TAPE) && (!.defined(CART))
        jsr picture_open
.else
        jsr first_screen
.endif
        jmp main

.segment "CODE"
.proc menu_music                        ; goes round until the game starts
        jsr take_shape
        lda #MUSIC_MENU
.endproc                                ; falls through
play_part:                              ; the tune A
        sei
        jsr music_part
        cli
        rts
fire_hit:                               ; Z clear: a button has gone down
        lda pressed
        ora pressed+1
        and #16
        rts

.proc to_menu                           ; from the game or the end screen
        jsr hide_all
        lda state                       ; (the table has it already)
        cmp #S_TABLE
        beq :+
        jsr score_entered
:       jsr save_game
        jsr menu_music
        jsr menu_open
        jmp frame_done
.endproc

.proc the_end                           ; the last round has been survived, its film has been seen: a name in the high scores, then the menu,
        jsr score_entered               ; which begins with the first stage again
        lda #0
        sta set_stage
        sta set_lap
        ldy #2
        cpx #TABLE_SIZE
        bne :+
        pla                             ; (play_start has been called by somebody who goes on with frame_done)
        pla
        jmp to_menu
:
.ifndef TAPE
        sty disk_want                   ; behind the name the show
        .assert FILE_TABLE = 2, error, "FILE_TABLE"
.endif
        jmp table_open
.endproc

.proc play_start                        ; a round from its first bar
        lda round
        cmp #LAPS * STAGES
        bcs the_end
        cmp #STAGES                     ; only the first round has the first stage: the others begin with the second one
        beq :+
        cmp #2 * STAGES
        .assert LAPS = 3, error, "play_start knows three rounds"
        bne :++
:       inc round
:
        lda #0
        sta back_part
        ldx #TALLY_SIZE-1
:       sta tally,x
        dex
        bpl :-
        jsr clock_reset
.endproc                                ; falls through
.proc play_on                           ; the same round, from the beginning of the part back_part of the song
.ifdef CART
        lda window_has                  ; the show or the red zone lies where the hole is needed again
        beq :+
        jsr cart_hole
:       ldx #0                          ; and the show's other part in the character sets, also when a language has come since then
        jsr copy_sets
.elseif .defined(TAPE)
        lda #0                          ; its characters are made anew in every round
        sta zone_state
        sta zone_step
.endif
        jsr stage_start
.ifndef TAPE
        ldx #FILE_HOLE                  ; time enough: it comes after 54 seconds
        lda stage
        cmp #VORTEX
        bne :+
        ldx #FILE_VORTEX
:       stx disk_want
        txa
        jsr disk_fetch                  ; only if it cannot come in the background
.endif
        lda #S_PLAY
        sta state
.ifndef TAPE
:       lda disk_state                  ; one block of the show may still be on its way into the character sets
        cmp #3
        beq :-
:       ldx #0                          ; it lies where the sets are, also when its other half came or began to come after it
        stx table_half
        stx disk_end                    ; (and all of it, not only the beginning: see "over" in show.s)
        jsr copy_sets
        txa                             ; (0 again)
.else
        lda #0
.endif
        sta fade
        sta border
        sta $d020
        .assert COL_SKY = 0, error, "COL_SKY"
        sta $d021
        sta $d01b                       ; rocks in front of everything
        sta blast_step
        sta front_on
        sta won
        sta closed
        sta part
        sta bar
        sta saved_count
        jsr fill_screen
        jsr clear_field
        jsr hole_reset
        jsr rocks_clear
        jsr beams_clear
        jsr ships_reset
        ldx #2
:       lda score,x
        sta score_from,x
        dex
        bpl :-
.ifndef TAPE
        jsr hole_wanted
.endif
        jsr choose_weapons
        jsr pebbles_clear
        ldx #1                          ; full after the menu, else a bonus for the new round
@hp:    lda hp,x
        bne @more
        lda round                       ; who fell in the last round comes back with a little
        beq :+
        lda #0
@more:  clc
        adc #HP_NEXT_ROUND
        cmp #HP_MAX
        bcc :++
:       lda #HP_MAX
:       sta hp,x
        dex
        bpl @hp
        jsr mode_settings
        jsr lap_settings
        jsr magnet_range
        lda #60
        sta hunter_in
        lda stage
        cmp #VORTEX
        beq :+
        jsr planet_start
        bne :++                         ; always (planet_start ends with lda #PLANET_GONE)
:       jsr vortex_start
:
        lda back_part
        bne :+
        jsr stage_music
        bpl :++                         ; always (stage_music: A = 0 or 1)
:       lda stage
        sei
        jsr music_continue
        jsr stage_scale
        cli
:       jsr which_bar
        sta ready_bar
        lda #$ff
        sta last_tick
        lda #24
        sta until_rock
        lda #1
        jsr stars_speed
        lda set_shot
        sta shot_mode
        jsr hud_draw
        lda stage                       ; the name of the round
        clc
        adc #t_stage0
        tax
        jsr text_from
        lda #7
        ldx #9
        ldy #13
        jsr print_at
        jsr print_round
        print_last t_ready, 11, 16, 13
.endproc

; The fuse of the vacuum bomb spits sparks: three lines in the top right corner of its sprite, four pictures
BOMB_DATA = $4000 + SPR_BOMB * 64
fuse_top:       .byte $30, $cc, $30, $00
fuse_middle:    .byte $fc, $30, $fc, $3c
fuse_low:       .byte $30, $cc, $30, $30

.proc fuse_burns
        lda frame
        lsr
        lsr
        and #3
        tay
        lda fuse_top,y
        sta BOMB_DATA + 2
        lda fuse_middle,y
        sta BOMB_DATA + 5
        lda fuse_low,y
        sta BOMB_DATA + 8
        rts
.endproc

.proc bomb_keys
        ldx players
next:   dex
        bmi done
        lda bomb_hit,x
        ora bomb_wait,x
        beq next
        lda ship_mode,x
        bne next
        jsr bomb_fire
        bpl next                        ; always (bomb_fire ends with A = 0 or 1)
done:   rts
.endproc

.ifdef CART
.segment "CODE2"                        ; (room for the sounds, sound.s)
.endif
.proc push_rocks                        ; a new bar: when the song gets faster, so does every rock
        ldx bar
        lda #0
        ldy stage                       ; (they come as fast as they should)
        cpy #VORTEX
        beq done
        cpx #HOLE_BAR                   ; near the hole gravity does that
        bcs :+
        jsr tempo_now
        sec
        sbc #FIRST_TEMPO
        bcs :+
        lda #0
:       sta tmp                         ; times m_tempo
        lda #0
        ldy m_tempo
        beq :++
:       clc
        adc tmp
        dey
        bne :-
:       tay
        sec
        sbc tempo_push
        sty tempo_push
        bcc done
        beq done
        sta tmp
        ldx #ROCKS-1
:       clc                             ; all four parts of a big one alike; free places do not matter
        lda r_vl,x
        adc tmp
        sta r_vl,x
        bcc :+
        inc r_vh,x
:       dex
        bpl :--
done:   rts
.endproc
.segment "CODE"

.proc play_frame
        lda stop_key
        beq :+
        jmp give_up
        ; first, while the beam is in the border: the red front must not tear
:       jsr front_update
        jsr hole_moves                  ; and the hole that flies must not, either
        jsr follow_song
        lda state
        cmp #S_PLAY
        beq :+
        rts
:       jsr ships_update
        jsr big_spawn
        lda #1
        sta count                       ; (see "attract")
        lda fall_way
        beq :+
        jsr rocks_gravity
:       jsr attract
        lda stage
        cmp #VORTEX
        bne :+
        jsr vortex_rocks
:       jsr rocks_update
        jsr hole_spin
        inc ready                       ; the sprites of this frame are complete and may be shown. Everything below only
                                        ; changes characters and variables: it may take longer than the frame does
        jsr hole_prepare
        jsr cool_down
        jsr beams_update
        jsr rocks_hits
        jsr orbs_hits
        jsr bomb_keys
        jsr fuse_burns
        jsr blast_update
        lda flying
        beq :+
        jsr clock_update
:       lda stage
        cmp #VORTEX
        beq :+
        no_time_then :+                 ; a planet that stands still for a frame is not noticed either
        jsr planet_update
:       jsr planet_bends
        jsr hud_update
        jsr orbs_move
        jsr background_waits
        bcs :+
        lda stage                       ; (in the vortex every other frame will do)
        eor #VORTEX
        bne @stars
        lda frame
        lsr
        bcs :+
@stars: lda ready                       ; a star that stands still for a frame is not noticed, a late frame is
        ora waited                      ; (but not twice in a row, see below)
        beq :+
        jsr stars_update
:       jsr zone_there                  ; the embers behind the red front
        bne :+
        jsr zone_frame_
:       lda ready                       ; the rest may wait for one frame when time is short,
        bne :+                          ; that is less visible than a frame that comes late
        lda waited
        bne :+                          ; but not twice in a row
        inc waited
        bne out                         ; always
:       lda #0
        sta waited
        jsr hole_update
        lda stage
        cmp #VORTEX
        bne :+
        jsr vortex_moves
        jsr vortex_draw
        jmp out
:       lda ready                       ; the same for the pebbles, but not with two dragons: it would happen too often
        ora first_slot
        beq out
        jsr background_waits
        bcs out
        jsr pebbles_update
out:    jmp turn_done
.endproc

.segment "CODE2"
.proc give_up                           ; RUN/STOP: the game ends here, with the table of the round and, if it is good enough,
        jsr front_stop                  ; a name in the high scores. Once more RUN/STOP: straight to the menu
        lda #MUSIC_SAD
        jsr play_part
        ldx #1
next:   lda ship_mode,x
        cmp #M_HIDDEN
        beq :+
        lda #M_SAD
        sta ship_mode,x
:       dex
        bpl next
        inx
        stx saved_count
        stx won
        inx
        stx stop_wait
        lda #SCENE_TALLY
        jmp calm_start
.endproc
.segment "CODE"

; What the music does decides what the game does.
.proc follow_song
        lda music_tick
        cmp last_tick
        bne :+
        rts
:       ldx last_tick
        dex
        stx tmp
        sta last_tick
        tax                             ; tick n+1 is due, so n = 1 is on the beat (or 2: a fast song may be a tick ahead)
        dex
        txa
        eor tmp
        and #$18
        beq no_beat
        jsr beat
no_beat:
        jsr which_bar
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
        jsr brave
        jsr turn_warning
        lda bar                         ; the warning blinks for two bars
        sec
        sbc #HOLE_BAR
        cmp #2
        bcs no
        lda last_tick
        and #8
        beq off
        print_last t_hole, 4, 14, 10
off:    ldx #4
        jmp clear_row
no:     rts
.endproc

.segment "RODATA"
brave_lo: .lobytes SCORE_BRAVE
brave_hi: .hibytes SCORE_BRAVE
BRAVE_STEPS = * - brave_hi
.segment "LATE2"
.proc brave                             ; extra points on every beat for staying close to the hole
        lda hole_shown
        bmi done
        ldx players
next:   dex
        bmi done
        lda ship_mode,x
        bne next
        lda stage
        cmp #VORTEX
        bne :+
        jsr vortex_far                  ; there it counts to all sides
        jmp steps
:       lda hole_x
        sec
        sbc #24                         ; the nose
        sbc ship_xh,x
        bcc behind
steps:
        lsr
        lsr
        lsr
        lsr
        cmp #BRAVE_STEPS
        bcs next
        tay
        bcc :+
behind: ldy stage                       ; it may be the other side of the hole that flies on
        cpy #3
        bcc close
        eor #$ff
        sbc #24 - 1                     ; carry is clear
        bcs steps
close:  ldy #0
:       lda brave_lo,y
        sta tmp
        lda brave_hi,y
        jsr add_score
        jmp next
done:   rts
.endproc

.segment "CODE"
.proc turn_warning                      ; blinks while the front moves and somebody looks the wrong way
        lda bar
        cmp #HOLE_BAR + 2               ; as soon as "black hole!" has gone
        bcc no
        cmp #SWALLOW_BAR
        bcs no
        lda last_tick
        and #8
        beq off
        ldx players                     ; does anybody still flying look the wrong way?
@who:   dex
        bmi off
        lda ship_mode,x
        bne @who
        lda face,x                      ; 0 = right; fall_way: 1 = right
        clc
        adc #1
        cmp fall_way
        bne @who
        print t_turn, 24, 0, 7
no:     rts
off:    lda STILL_COLOURS + 24*40 + 19  ; only if it is there: else the row belongs to the stars, or to the embers
        cmp #7
        bne no
        ldx #24
        jmp clear_row
.endproc

.proc new_bar
        ldx music_section
        cpx part
        beq :+
        stx part
        jsr random
        and #15
        sta rock_tint
        ldx part
        lda lv_stars,x
        jsr stars_speed
        lda #1
        sta until_rock
:       jsr stage_bar
        jsr faster_bar
        jsr draw_tempo
        jsr push_rocks
        ldx bar
        dex
        cpx ready_bar
        bne :+
        ldx #7
@rows:  jsr clear_row
        inx
        inx
        cpx #12
        bcc @rows
        lda stage
        cmp #VORTEX
        bne :+
        lda #VX_SIZE                    ; the picture of the hole: comes as soon as the disk has brought it
        jsr hole_load
:       lda bar
        cmp #HOLE_BAR + 2
        bne :+
        ldx #4                          ; the warning has gone
        jsr clear_row
:       lda bar
        cmp #FRONT_BAR
        bne :+
        lda stage                       ; not in every round
        beq :+
        cmp #3
        beq :+
        jsr front_start
:       lda bar
        cmp #SWALLOW_BAR                ; the song is over, before the front or without one: survived
        bne :+
        lda flying
        beq :+
        jsr survived
:       lda bar
        cmp #HOLE_BAR
        bne :+
        jsr planet_stop
:
.ifndef TAPE
        jsr hole_due
.endif
        lda stage
        cmp #3
        bne :+
        jsr hole_enters
        jmp :++
:       jsr hole_bar
:
        lda bar
        cmp #SILENT_BAR
        bcc done
        lda won                         ; (the front has just let somebody go: these are the bars of the victory tune)
        bne done
        jmp round_lost
done:   rts
.endproc

