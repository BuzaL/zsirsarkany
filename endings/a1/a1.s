; ---------------------------------------------------------------------------
; Ending A1: "A tuloldal", the other side. A film between two laps of the game (docs/BEFEJEZES.md); with ALONE a program of its own.
; With FAREWELL (endings/bye/bye.s) it is another film, without the tunnel: the name of the game, the credits, the end.
; The tunnel: every place of the screen shows the same character all the time; the way of the rings is six phases of
; the characters (two banks' worth of switching, no CPU time at all). The CPU moves the middle of the tunnel (a new
; screen every second picture, single dots by scrolling) and gives every ring its colour behind the raster beam.
; ---------------------------------------------------------------------------
.ifndef FAREWELL
.define FILM_TEXT "end-a1-text.bin"
.endif
SPLIT_AT = 53                   ; when the time slides go on (the timer then says 39 less, see SLIDE)
ZONE_AT  = 12                   ; the timer when the last visible dots of a line are being shown

.ifdef FAREWELL
HAS_FLD = 1                     ; (the planet)
NO_SPLIT = 1
.endif
HAS_LEAVE = 1
OWN_UNPACK = 1
.ifdef ARRIVE
.define MORE_IRQS do_sky_frame, do_star, do_top, do_shade, do_fld, do_hole
.else
.define MORE_IRQS do_sky_frame, do_star, do_top, do_shade, do_fld, iq_hard
.endif
.include "engine.inc"
.include "song.inc"
.include "../../src/film/film.inc"
.ifndef FAREWELL
.include "copy.inc"
.endif
.include "gen/tunnel.inc"
.include "gen/sky.inc"
.ifdef ARRIVE
.include "gen/arrive.inc"
.include "gen/hole.inc"
.endif

.segment "LOADADDR"
        .word $0801
.segment "EXEHDR"
        .word nextline, 2026
        .byte $9e, "2061", 0
nextline: .word 0
        .assert * = $080d, lderror, "the film begins at $080d"
.ifdef ALONE
        jmp alone
.elseif .defined(ARRIVE)
        jmp which_one
.else
        jmp start
.endif

.segment "ZEROPAGE"
way:          .res 2            ; the way through the tunnel
way_wait:     .res 1
way_s:        .res 2            ; quarters of a dot
way_t:        .res 2
way_ds:       .res 1
way_dt:       .res 1
phase:        .res 1            ; 0-5
ring:         .res 1            ; number of the youngest ring
speed:        .res 1            ; wanted: 0 one phase in two pictures, 1 one in every picture
side:         .res 1            ; which of a bank's two screens
ready:        .res 1            ; <> 0: a pair of pictures waits to be shown
sub:          .res 1            ; pictures since the pair is on
p_d011:       .res 2            ; the pair: first and second picture
p_d016:       .res 2
p_d018:       .res 2
p_d018b:      .res 2
p_split:      .res 2
p_bank:       .res 1
p_x:          .res 2            ; middle of the tunnel as a sprite's place
p_y:          .res 2
q_d011:       .res 1            ; second picture of the pair that is on
q_d016:       .res 1
q_d018:       .res 1
q_d018b:      .res 1
q_split:      .res 1
q_x:          .res 1
q_y:          .res 1
mid_x:        .res 1            ; for the streaks
mid_y:        .res 1
scene:        .res 1            ; 0 the tunnel
cue:          .res 1            ; <> 0: the main program shall go on
spark:        .res 1            ; colour of the streaks
m_t:          .res 6
.segment "BSS"
st_way:       .res 4            ; streaks of light
st_step:      .res 4
st_next:      .res 1
st_now:       .res 1
pose_left:    .res 40
pose_right:   .res 40

.segment "PAGE"
tab:          .res 256          ; colours of the places

; --- the start: this part and the pictures in their first places are overwritten later -----------------
.segment "INIT"
start:  sei
        ldx #FILM_STACK
        txs
        cld
        lda #$35
        sta $01
        lda #0
        sta $d020
        sta $d021
        sta $d011
        sta $d015
        sta $d017
        sta $d01c
        sta $d01d
        sta $d01b
        sta $d418
        ldx #$f8
:       sta $02,x               ; (not the player's two bytes)
        dex
        bne :-
        sta $02
.ifndef FAREWELL
        lda #$34                ; RAM everywhere
        sta $01
        jsr move
        jsr turn
.endif
        lda #0                  ; variables
        tax
:       sta __BSS_RUN__,x
        sta __BSS_RUN__ + __BSS_SIZE__ - $100,x
        sta __BSS2_RUN__,x
        sta tab,x
        inx
        bne :-
        .assert __BSS_SIZE__ <= 512, lderror, "more variables than are cleared"
        .assert __BSS2_SIZE__ - 192 <= 256, lderror, "more variables than are cleared" ; (small_of and big_of are cleared when they are needed)
        lda #$35
        sta $01
        inc held                ; the fire that started the film
        jsr steady_timer
        .ifdef FAREWELL
        ldx #IRQS * 2 - 1
:       lda iq_vec,x
        sta iq_vec_lo,x
        dex
        bpl :-
        jmp farewell
        .else
        jmp tunnel
        .endif
        .import __BSS_RUN__, __BSS_SIZE__, __BSS2_RUN__, __BSS2_SIZE__

.ifndef FAREWELL
.proc move                      ; whole pages
        ldx #0
piece:  ldy #0
        lda from,x
        sta get+2
        lda to,x
        sta put+2
        lda pages,x
        sta m_t
get:    lda $ff00,y
put:    sta $ff00,y
        iny
        bne get
        inc get+2
        inc put+2
        dec m_t
        bne get
        inx
        cpx #PIECES
        bne piece
        rts
PIECES = 6
from:   .byte $48, $58, $88, $b4, $78, $78
to:     .byte $d0, $e0, $f0, $c3, $b8, $f8
pages:  .byte 8, 8, 8, 5, 8, 7
.endproc

.proc turn                      ; the lower half of the tunnel is the upper half turned upside down
        ldx #0                  ; bytes from right to left, in "tab" for now
:       txa
        ldy #8
:       lsr
        rol m_t
        dey
        bne :-
        lda m_t
        sta tab,x
        inx
        bne :--
        ldx #5
set:    stx m_t+4
        lda sets,x
        sta m_t+1
        lda turned,x
        sta m_t+3
        lda #0
        sta m_t
        sta m_t+2
        lda #8
        sta m_t+5
page:   ldy #0
dot:    lda (m_t),y
        tax
        tya
        eor #7
        tay
        lda tab,x
        sta (m_t+2),y
        tya
        eor #7
        tay
        iny
        bne dot
        inc m_t+1
        inc m_t+3
        dec m_t+5
        bne page
        ldx m_t+4
        dex
        bpl set
        .repeat 2, k            ; both maps: row 31 - y, column 61 - x
        .scope
        lda #<(map + k * $800)
        sta m_t
        lda #>(map + k * $800)
        sta m_t+1
        lda #<(map + k * $800 + 31 * 64)
        sta m_t+2
        lda #>(map + k * $800 + 31 * 64)
        sta m_t+3
        ldx #16
row:    stx m_t+5
        ldy #61
place:  lda (m_t),y
        sta m_t+4
        tya
        eor #63                 ; 63 - y ...
        tax
        dex                     ; ... - 2
        dex
        tya
        pha
        txa
        tay
        lda m_t+4
        sta (m_t+2),y
        pla
        tay
        dey
        bpl place
        lda m_t
        clc
        adc #64
        sta m_t
        bcc :+
        inc m_t+1
:       lda m_t+2
        sec
        sbc #64
        sta m_t+2
        bcs :+
        dec m_t+3
:       ldx m_t+5
        dex
        bne row
        .endscope
        .endrepeat
        rts
sets:   .byte $40, $50, $80, $a8, $d0, $e0
turned: .byte $48, $58, $a0, $b0, $d8, $e8
.endproc

.endif
; --- the end ----------------------------------------------------------------------------------------
.segment "CODE2"
.ifdef ARRIVE
which_one: lda film_skip        ; the farewell lies in the same file: it comes when a film has asked for this one
        bne farewell_
        jmp start
farewell_: jmp $ffff            ; (../common/join.py knows where)
.endif
skip_film: lda frame+1          ; fire: not in the first second
        bne :+
        lda frame
        cmp #50
        bcc not_yet
:       lda #1
        bne leave
ev_over:
        .ifdef ARRIVE
        lda #'4'                ; the campfire comes next: END4
        .else
        lda #0
        .endif
leave:  sei
        sta film_skip
        ldx #FILM_STACK
        txs
        lda #0
        sta $d01a
        sta $d011
        sta $d015
        sta $d020
        .ifdef ARRIVE
        sta $d021               ; (its music: hand_over)
        .else
        sta $d418
        .endif
        sta $dd0e
        lda #$ff
        sta $d019
        .ifdef ARRIVE
        jmp hand_over           ; (as long as the other one: the code behind this is timed to the cycle)
        .else
        jmp FILM_OVER
        .endif
not_yet: rts

.segment "CODE"
scene_frame:                    ; called by the frame's interrupt
        .ifndef FAREWELL
        lda scene
        beq pair_of_tunnel
        .endif
        rts
.ifndef FAREWELL
pair_of_tunnel:                 ; (what is set here is seen one picture later)
        ldx split_line          ; (its interrupt comes two lines before)
        dex
        dex
        stx iq_lo+2
        lda sub
        bne new
        inc sub                 ; the pair's second picture
        lda q_d011
        sta v_d011
        lda q_d016
        sta v_d016
        lda q_d018
        sta v_d018
        lda q_d018b
        sta v_d018b
        lda q_split
        sta v_split
        lda q_x
        sta mid_x
        lda q_y
        sta mid_y
        rts
new:    lda ready
        bne :+
        inc late                ; not ready: the old one stays
        rts
:       lda #0
        sta ready
        sta sub
        lda p_bank
        sta v_bank
        lda p_d011
        sta v_d011
        lda p_d011+1
        sta q_d011
        lda p_d016
        sta v_d016
        lda p_d016+1
        sta q_d016
        lda p_d018
        sta v_d018
        lda p_d018+1
        sta q_d018
        lda p_d018b
        sta v_d018b
        lda p_d018b+1
        sta q_d018b
        lda p_split
        sta v_split
        lda p_split+1
        sta q_split
        lda p_x
        sta mid_x
        lda p_x+1
        sta q_x
        lda p_y
        sta mid_y
        lda p_y+1
        sta q_y
        rts

.endif
scene_logic:
        .ifndef FAREWELL
        lda scene
        bne :+
        jsr do_flight
        jsr show_dragons
        jmp streaks
:
        .endif
        rts

.ifndef FAREWELL
.proc streaks                   ; four streaks of light fly out of the middle (sprites 4-7), two in every picture, two steps at a time
        lda frame
        and #1
        ora #2
        tax
each:   stx st_now
        lda st_step,x
        clc
        adc #2
        bmi :+                  ; (negative: it waits)
        cmp #16
        bcc :+
        lda st_next
        clc
        adc #5 * 16 + 11
        sta st_next
        lsr
        lsr
        lsr
        lsr
        sta st_way,x
        lda #0
:       sta st_step,x
        cmp #16
        bcc :+
        jmp none                ; (negative: it waits)
:
        tay
        asl
        asl
        asl
        asl
        ora st_way,x
        cpy #3
        tay
        lda #STREAK + 8         ; at first a dot
        bcc :+
        lda st_way,x
        and #7
        clc
        adc #STREAK
:       sta s_pic+4,x
        lda spark
        sta s_col+4,x
        txa
        asl
        sta l_t
        lda streak_x,y          ; halves of a dot, from the middle
        bmi left
        clc
        adc mid_x
        bcs none
        bcc :+
left:   clc
        adc mid_x
        bcc none
:       cmp #12
        bcc none
        cmp #172
        bcs none
        ldx l_t
        asl
        sta s_xy+8,x
        ldx st_now
        lda s_msb
        and not_bit+4,x
        bcc :+
        ora bit_of+4,x
:       sta s_msb
        tya                     ; the sine is the cosine four ways before
        sec
        sbc #4
        and #15
        sta l_t+1
        tya
        and #$f0
        ora l_t+1
        tay
        lda streak_x,y
        clc
        adc #64
        bmi none                ; too far above or below
        sec
        sbc #64
        asl
        sta l_t+1
        clc
        adc mid_y
        tay
        lda l_t+1
        bpl :+
        bcc none
        bcs :++
:       bcs none
:       sty l_t+1
        lda l_t+1
        cmp #30
        bcc none
        cmp #250
        bcs none
        ldy l_t
        sta s_xy+9,y
        lda s_en
        ora bit_of+4,x
        bne put
none:   ldx st_now
        lda s_en
        and not_bit+4,x
put:    sta s_en
        dex
        dex
        bmi :+
        jmp each
:       rts
.endproc

.endif
.segment "CODE2"
; --- events -------------------------------------------------------------------------
event_table: .word ev_nothing-1, ev_part-1, ev_boom-1, ev_sound-1, ev_speed-1, ev_paper-1, ev_colour0-1, ev_colour1-1, ev_spark-1, ev_light-1
        .word ev_reveal-1, ev_logo-1, ev_sea-1, ev_scroll-1, ev_dusk-1, ev_rise-1, ev_words-1, ev_glint-1, ev_over-1, ev_fade-1, ev_home-1
ev_nothing:                     ; 1: the end of the list, do not go on
        cmp #1
        bne stay
        lda ev_ptr
        sec
        sbc #3
        sta ev_ptr
        bcs stay
        dec ev_ptr+1
stay:   rts
ev_part: tax                    ; 0: the vortex (its melody at half speed, it gets faster on the way), 1: the tune for a victory. Arrival, farewell: the menu's
        .ifdef FAREWELL
        .ifndef ARRIVE
        lda film_skip           ; behind another film the loader's music goes on, it is the same tune
        cmp #2
        bne :+
        lda #$1f
        sta $d418
        rts
:
        .endif
        .endif
        .ifdef ARRIVE
        bne later
        lda #BAR_MENU           ; the loader plays the tune already, up to the end of a bar (wait_bar, src/film/kernel.s): go on with the next one
        sta l_t
        lda part_now
        cmp #MUSIC_MENU
        bne :+
        ldy music_bar
        iny
        cpy #BAR_MENU_END
        bcs :+
        sty l_t
:       ldx #0
        .endif
        lda tunes,x
        sei
        jsr music_part
        .ifdef ARRIVE
        lda l_t
        sta next_bar
        cli
; The gulps want bars 8 and 9 of the tune, whatever bar it has begun with. Its phrases are eight bars long and all end with A major, so there it can go anywhere:
; to where as many bars are left as are still wanted, and from there to bar 8
        sec
        sbc #BAR_MENU
        and #7
        tax
        lda where,x
        sta loop_to
        lda l_t
        jmp phrase
later:  cmp #2                  ; 1: once in every bar, the end of the phrase that is being played now; 2: the same, and then bar 8; 3: round and round again
        bcc :+
        lda #BAR_MENU + 8
        sta loop_to
        cpx #3
        bcs round
:       lda music_bar
phrase: sec
        sbc #BAR_MENU
        ora #7
        adc #BAR_MENU           ; (and the carry: one more)
        sta loop_end
        rts
round:  lda #BAR_MENU_LOOP
        sta loop_to
        lda #BAR_MENU_END
        sta loop_end
        rts
.import loop_end, loop_to, next_bar, music_bar, part_now
where:  .byte BAR_MENU + 8, BAR_MENU + 15, BAR_MENU + 6, BAR_MENU + 13, BAR_MENU + 4, BAR_MENU + 11, BAR_MENU + 2, BAR_MENU + 1
        .else
        cli
        rts
        .endif
.ifdef FAREWELL
tunes:  .byte MUSIC_MENU        ; (once, at the very beginning; in the arrival it gets faster and slower on the way, ev_speed)
.else
tunes:  .byte MUSIC_VORTEX, MUSIC_WIN
.endif
ev_boom: sei
        jsr music_boom
        cli
        rts
ev_sound: sei
        jsr sfx_play
        cli
        rts
ev_speed:
        .ifdef ARRIVE
        .import music_speed
        sta music_speed+1       ; from the next beat on the tune is as fast as that (arrive.py)
        .else
        sta speed
        .endif
        rts
ev_paper: ldx D011              ; below what can be seen
        bpl ev_paper
        ldx LINE
        cpx #40
        bcc ev_paper
        sta $d020
        sta $d021
        rts
ev_colour0: sta fly_col
        rts
ev_colour1: sta fly_col+1
        rts
ev_spark: sta spark
        rts
ev_light: inc cue
        rts

.ifndef FAREWELL
.proc use_tunnel_poses
        ldx #T_POSES - 1
:       lda T_POSE_LEFT,x
        sta pose_left,x
        lda T_POSE_RIGHT,x
        sta pose_right,x
        dex
        bpl :-
        rts
.endproc
; --- the tunnel ------------------------------------------------------------------
.segment "CODE2"
.segment "INIT"
tunnel:
        lda #4
        sta mo_every
        lda #<tunnel_way
        sta way
        lda #>tunnel_way
        sta way+1
        ldy #3
:       lda (way),y
        sta way_s,y
        dey
        bpl :-
        lda #4
        jsr way_on
        lda #1
        sta way_wait
        lda #13
        sta ring
        lda #>map
        sta map_page
        lda #>dist
        sta tint_page
        ldx #0
        txa
:       sta $d800,x             ; all dark
        sta $d900,x
        sta $da00,x
        sta $db00,x
        inx
        bne :-
        ldx #3
:       lda streak_first,x
        sta st_way,x
        lda streak_wait,x
        sta st_step,x
        dex
        bpl :-
        lda #<tunnel_flight
        ldy #>tunnel_flight
        jsr take_flight
        lda #<(tunnel_events + 1)
        sta ev_ptr
        lda #>(tunnel_events + 1)
        sta ev_ptr+1
        lda tunnel_events
        sta ev_wait
        jsr use_tunnel_poses
        lda #11
        sta $d025
        lda #1
        sta $d026
        lda #$0f
        sta $d01c
        lda #0                  ; two entries that stay where they are, one that moves
        sta iq_first
        ldx #3
:       lda iq0_lo,x
        sta iq_lo,x
        lda #0
        sta iq_hi,x
        lda iq0_do,x
        sta iq_do,x
        dex
        bpl :-
        lda #2
        sta v_bank
        lda #0                  ; no picture yet
        sta v_d011
        lda #1
        sta sub
        sta iq_strict           ; (the first pictures are much work: an entry that is late must not wait for the next picture, the tune would stand still)
        lda #3
        sta iq_end
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        lda #$ff
        sta $d019
        ldx #0
        stx iq_at
        jsr iq_arm
        lda #1
        sta $d01a
        jmp fly_through
.segment "CODE2"
.proc fly_through
        jsr next_pair           ; the first pair in full, then always half a pair ahead
        jsr copy_right          ; (the start is lost now)
        cli
loop:
mark0:  jsr copy_left
        jsr aim_colours
mark1:  lda cue                 ; (the event at the end)
        bne over
        inc ready
:       lda ready               ; until the frame's interrupt has taken it
        bne :-
mark2:  lda m_t+4               ; phase and youngest ring of the pair that has just come on
        pha
        lda m_t+5
        pha
        jsr next_pair
        jsr copy_right
        lda m_t+4
        sta m_t+2
        lda m_t+5
        sta m_t+3
        pla
        sta m_t+5
        pla
        sta m_t+4
        lda m_t+2
        pha
        lda m_t+3
        pha
        jsr ring_colours        ; (now, because here there is time to wait for the beam anyway)
        pla
        sta m_t+5
        pla
        sta m_t+4
mark3:
:       lda D011
        bmi :-
        lda LINE
        cmp #250
        bcs :-
        cmp #118
        bcc :-
mark4:  jsr copy_colours
        jmp loop
over:   jmp sky
.endproc
.proc way_on                    ; add A bytes to the way's address
        clc
        adc way
        sta way
        bcc :+
        inc way+1
:       rts
.endproc

.proc way_step                  ; the middle of the tunnel moves for one picture
        dec way_wait
        bne go
        lda #4
        sta way_wait
        ldy #0                  ; two numbers from -8 to 7
        lda (way),y
        pha
        .repeat 4
        cmp #$80
        ror
        .endrepeat
        sta way_ds
        pla
        and #15
        eor #8
        sec
        sbc #8
        sta way_dt
        lda #1
        jsr way_on
go:     ldx #0
        lda way_ds
        jsr add
        ldx #2
        lda way_dt
add:    ldy #0
        cmp #0
        bpl :+
        dey
:       clc
        adc way_s,x
        sta way_s,x
        tya
        adc way_s+1,x
        sta way_s+1,x
        rts
.endproc

.proc places                    ; X = 0, 1: this picture's scrolling, line of the split, middle for the sprites
        lda way_t+1
        sta m_t+1
        lda way_t
        lsr m_t+1
        ror
        lsr m_t+1
        ror
        sta m_t                 ; whole dots from the top
        lda way_s+1
        sta m_t+1
        lda way_s
        lsr m_t+1
        ror
        lsr m_t+1
        ror
        sta m_t+1               ; from the left
        txa
        bne :+                  ; the second picture keeps the first one's characters
        lda m_t
        clc
        adc #7
        lsr
        lsr
        lsr
        sta map_y
        asl
        asl
        asl
        sta m_t+2
        lda m_t+1
        clc
        adc #7
        lsr
        lsr
        lsr
        sta map_x
        asl
        asl
        asl
        sta m_t+3
:       lda m_t+2
        sec
        sbc m_t
        jsr limit
        ora #$10                ; 24 rows
        sta p_d011,x
        and #7
        clc
        adc #48 + 16 * 8 - 1
        sec
        sbc m_t+2
        sta p_split,x
        lda m_t+3
        sec
        sbc m_t+1
        jsr limit
        sta p_d016,x            ; 38 columns
        lda #176
        sec
        sbc m_t
        sec
        sbc #10
        sta p_y,x
        lda #<(272 - 12)
        sec
        sbc m_t+1               ; (0 to 96)
        ror                     ; halves; 272 - 12 is more than 255
        sta p_x,x
        rts
limit:  bpl :+                  ; 0-7
        lda #0
:       cmp #8
        bcc :+
        lda #7
:       rts
.endproc

.proc next_pair
        jsr way_step
        ldx #0
        jsr places
        jsr way_step
        ldx #1
        jsr places
        ldy phase               ; first picture
        ldx #0
        jsr chars
        lda phase
        lsr                     ; carry: odd, no full speed possible
        tay
        lda bank_bits,y
        sta p_bank
        lda speed
        beq slow
        bcs slow
        inc phase
        ldy phase
        ldx #1
        jsr chars
        jmp on
slow:   lda p_d018
        sta p_d018+1
        lda p_d018b
        sta p_d018b+1
on:     lda phase
        lsr
        tay
        lda bank_page,y         ; the screen that is not shown
        ldx side
        beq :+
        clc
        adc #4
:       sta to_page
        lda phase               ; (of the pair's last picture)
        sta m_t+4
        lda ring
        sta m_t+5
        inc phase
        lda phase
        cmp #6
        bne :+
        lda #0
        sta phase
        inc ring
:       lda side
        eor #1
        sta side
        jmp aim_screen
chars:  lda side
        lsr
        ror
        ror
        ror
        lsr                     ; screen 0 or 1: $10
        ora d018_top,y
        sta p_d018,x
        and #$f0
        ora d018_low,y
        sta p_d018b,x
        rts
.endproc
bank_bits: .byte 2, 1, 0
bank_page: .byte $60, $88, $c8
d018_top:  .byte $80, $84, $20, $2a, $24, $28
d018_low:  .byte $82, $86, $28, $2c, $26, $2a

.proc ring_colours              ; tab: every ring has one colour, which depends on how near it is
        lda m_t+4
        asl
        asl
        asl
        asl
        sta m_t                 ; column of the phase
        lda m_t+5
        sta m_t+1               ; the youngest ring first
        ldx #0
ring_:  ldy m_t+1
        lda rings,y             ; the ring's set of colours, eight bytes each
        asl
        asl
        asl
        sta m_t+3
        ldy m_t
        lda ring_starts+1,y
        sta m_t+2
        lda ring_mids,y
        tay
        lda ramps + 72,y        ; zone of its middle
        ora m_t+3
        tay
        lda ramps,y
        .repeat 8, k            ; (a ring has eight places at most; the next one overwrites what is too much)
        sta tab + k,x
        .endrepeat
        ldx m_t+2
        inc m_t
        dec m_t+1
        cpx #87                 ; (no place is farther)
        bcc ring_
        rts
.endproc
.endif
.include "sky.s"
.segment "INIT"
.ifdef FAREWELL
farewell:                       ; out of the dark into the light
        lda #11
        sta $d025
        lda #1
        sta $d026
        sta scene
        ldx #1
:       lda iq0_lo,x
        sta iq_lo,x
        lda iq0_do,x
        sta iq_do,x
        dex
        bpl :-
        lda #2
        sta v_bank
        sta iq_end
        lda #$0b
        sta v_d011
        lda #1                  ; (the first event is the light)
        sta ev_wait
        lda #<(dawn + 1)
        sta ev_ptr
        lda #>(dawn + 1)
        sta ev_ptr+1
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        lda #$ff
        sta $d019
        ldx #0
        jsr iq_arm
        lda #1
        sta $d01a
        cli
:       lda cue
        beq :-
        jmp sky
; what, how much, pictures until the next one (EV_PART, EV_PAPER, EV_LIGHT)
.ifdef ARRIVE
dawn:   .byte 0, EV_PART, 0, 1, EV_LIGHT, 0, 1, 0, 1, 255
.else
dawn:   .byte 0, EV_PART, 0, 12, EV_PAPER, 11, 5, EV_PAPER, 12, 5, EV_PAPER, 15, 5, EV_PAPER, 1, 5, EV_LIGHT, 0, 1, 0, 1, 255
.endif
.endif
.ifndef FAREWELL
streak_first: .byte 3, 9, 13, 6
streak_wait:  .byte $e8, $ed, $f2, $f7
.endif
iq0_lo: .byte 250, 94, 0
iq0_do: .byte IQ_FRAME, IQ_MUSIC, IQ_SPLIT, 0

.segment "DATA"
        .align 256
.ifndef FAREWELL
streak_x: .incbin "gen/streaks.bin", 0, 256
rings:  .incbin "gen/rings.bin"
ramps:  .incbin "gen/tunnel-ramps.bin"
.segment "STORE"
tunnel_events: .incbin "gen/tunnel-events.bin"
.segment "DATA"
tunnel_flight: .incbin "gen/tunnel-flight.bin"
.segment "MAPS"
map:    .incbin "gen/tunnel-map.bin"
        .res $400
dist:   .incbin "gen/tunnel-dist.bin"
        .res $400
.segment "SET0"
        .incbin "gen/tunnel-top0.bin"
.segment "SET1"
        .incbin "gen/tunnel-top1.bin"
.segment "SET2"
        .incbin "gen/tunnel-top2.bin"
.segment "SET3"
        .incbin "gen/tunnel-top3.bin"
.segment "SET4"
        .incbin "gen/tunnel-top4.bin"
.segment "SET5"
        .incbin "gen/tunnel-top5.bin"
.segment "SPRITES"
        .incbin "gen/tunnel-sprites.bin", 0, 26 * 64
ring_starts: .incbin "gen/ringplaces.bin", 0, 96 ; (only as long as the tunnel lasts)
ring_mids: .incbin "gen/ringplaces.bin", 96, 96
tunnel_way: .incbin "gen/tunnel-way.bin"

.endif
.ifdef FAREWELL
.segment "SPRITES"
        .incbin "gen/sky-old.bin"       ; (in their place already)
        .ifdef ARRIVE
        .assert (* - $4000) / 64 = HOLE, lderror, "the hole's sprites"
        .incbin "gen/hole.bin"
        .byte $ff               ; (not in the farewell: in the file for both, ../common/join.py, the hole lies there and begins with 0)
        .endif
.endif
; tools/film.js leaves out long rows of zeros, and what lay in the memory before stays there. So no part may begin or end with zeros
; that it needs.
.segment "INIT"
        .byte $ff
.segment "CODE2"
        .byte $ff
.segment "CODE4"
        .byte $ff
.segment "STORE"
        .byte $ff
.segment "STORE3"
        .byte $ff
.segment "DATA"
        .byte $ff
.ifdef ARRIVE
.segment "CODE4"
.proc hand_over                 ; the hole and the small dragons, for the next film: behind the chips
        lda #$34
        sta $01
        ldx #0
        stx z_t
        lda #>HANDOVER
        sta z_t+1
each:   lda #0                  ; its picture
        sta l_t
        lda list,x
        lsr
        ror l_t
        lsr
        ror l_t
        ora #$40
        sta l_t+1
        ldy #63
:       lda (l_t),y
        sta (z_t),y
        dey
        bpl :-
        lda z_t
        clc
        adc #64
        sta z_t
        bcc :+
        inc z_t+1
:       inx
        cpx #list_end - list
        bne each
        lda #$35
        sta $01
        ldx film_skip
        dex
        bne :+
        stx $d418               ; fire: the game follows
        jmp FILM_OVER
:       lda #<tune_goes_on      ; The tune is played on, by an interrupt of its own: the way back leaves room for it, and the film loader takes over (chain)
        sta $fffe
        lda #>tune_goes_on
        sta $ffff
        lda #<(312 * 63 / 2 - 1)
        sta $dc04
        lda #>(312 * 63 / 2 - 1)
        sta $dc05
        lda #$81
        sta $dc0d
        lda #$11
        sta $dc0e
        jmp FILM_OVER
list:   handover_list
list_end:
.endproc
tune_goes_on: pha
        txa
        pha
        tya
        pha
        lda $01
        pha
        lda #$35
        sta $01
        lda $dc0d
        jsr music_play
        pla
        sta $01
        pla
        tay
        pla
        tax
        pla
        rti
.endif

; --- the texts, one language: tools/film.js puts them here. How many pictures of letters, the pictures, then the lines
.ifndef ARRIVE
.segment "TEXT"
film_text:
.ifdef ALONE
        .incbin FILM_TEXT
.else
        .res $300
.endif
.endif
.ifdef ALONE                    ; to look at it without the game: what the loader would leave
.segment "ALONE"
alone:  sei
        ldx #0
        stx film_skip
:       lda stub,x
        sta FILM_OVER,x
        inx
        cpx #stub_end - stub
        bne :-
        jmp start
stub:   lda #$37                ; back to BASIC
        sta $01
        jmp $fce2
stub_end:
.endif
