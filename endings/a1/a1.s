; ---------------------------------------------------------------------------
; Ending A1: "A tuloldal", the other side. A program of its own.
; The tunnel: every place of the screen shows the same character all the time; the way of the rings is six phases of
; the characters (two banks' worth of switching, no CPU time at all). The CPU moves the middle of the tunnel (a new
; screen every second picture, single dots by scrolling) and gives every ring its colour behind the raster beam.
; ---------------------------------------------------------------------------
SPLIT_AT = 53                   ; when the time slides go on (the timer then says 39 less, see SLIDE)
ZONE_AT  = 12                   ; the timer when the last visible dots of a line are being shown
HAS_FLD = 1
.define MORE_IRQS do_sky_frame, do_star, do_top, do_shade, do_fld
.include "engine.inc"
.include "song.inc"
.include "copy.inc"
.include "gen/tunnel.inc"
.include "gen/sky.inc"

tab = $0400                     ; colours of the places, a page
.segment "LOADADDR"
        .word $0801
.segment "EXEHDR"
        .word nextline, 2026
        .byte $9e, "2061", 0
nextline: .word 0
        jmp start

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

.segment "CODE"
start:  sei
        lda #$35
        sta $01
        ldx #$ff
        txs
        cld
        lda #0
        sta $d020
        sta $d021
        jsr steady_timer
        jsr first_time
restart:
        ldx #$fd
        lda #0
:       sta $02 - 1,x
        dex
        bne :-
        sta $d020
        sta $d021
        sta $d015
        sta $d017
        sta $d01c
        sta $d01d
        sta $d01b
        sta shot_mode
        jmp tunnel

.segment "INIT"
.proc first_time                ; the third bank's characters came in four pieces, the sprites once for all three banks
        lda #$34
        sta $01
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
        cpx #8
        bne piece
        lda #$35
        sta $01
        rts
from:   .byte $60, $88, $b8, $c0, $78, $78, $68, $70
to:     .byte $d0, $d8, $e0, $e8, $b8, $f8, $f0, $05
pages:  .byte 8, 8, 8, 8, 8, 7, 8, 3
.endproc
.segment "CODE"
scene_frame:                    ; called by the frame's interrupt
        lda scene
        beq pair_of_tunnel
        rts
pair_of_tunnel:                 ; (what is set here is seen one picture later)
        lda split_line
        sec
        sbc #2
        sta iq_lo+2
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

scene_logic:
        lda scene
        bne :+
        jsr do_flight
        jsr show_dragons
        jmp streaks
:       rts

.proc streaks                   ; four streaks of light fly out of the middle (sprites 4-7)
        ldx #3
each:   stx st_now
        lda st_step,x
        clc
        adc #1
        cmp #16
        bne :+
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
        bmi :+
        jmp each
:       rts
.endproc

.segment "CODE2"
; --- events -------------------------------------------------------------------------
event_table: .word ev_nothing-1, ev_part-1, ev_boom-1, ev_sound-1, ev_speed-1, ev_paper-1, ev_colour0-1, ev_colour1-1, ev_spark-1, ev_light-1
        .word ev_reveal-1, ev_logo-1, ev_sea-1, ev_scroll-1, ev_dusk-1, ev_rise-1, ev_words-1, ev_glint-1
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
ev_part: sei
        jsr music_part
        cli
        rts
ev_boom: sei
        jsr music_boom
        cli
        rts
ev_sound: sei
        jsr sfx_play
        cli
        rts
ev_speed: sta speed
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
kept:   .byte 0                 ; <> 0: a part of the first bank is at $c000
.proc tunnel
        lda kept
        beq :++
        dec kept
        ldx #0
:       .repeat 8, i
        lda $c000 + i * 256,x
        sta $4000 + i * 256,x
        .endrepeat
        inx
        bne :-
:       ldx #0                  ; the sprites may have been overwritten under the sky
:       .repeat 7, i
        lda $f800 + i * 256,x
        sta $7800 + i * 256,x
        .endrepeat
        inx
        bne :-
        lda #<map
        ldx #>map
        jsr lz_to
        lda #<lz_map
        ldy #>lz_map
        jsr unpack
        lda #<dist
        ldx #>dist
        jsr lz_to
        lda #<lz_dist
        ldy #>lz_dist
        jsr unpack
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

        jsr next_pair           ; the first pair in full, then always half a pair ahead
        jsr copy_right
        cli
loop:
mark0:  jsr copy_left
        jsr ring_colours
        jsr aim_colours
mark1:  lda cue                 ; (the event at the end)
        bne over
        inc ready
:       lda ready               ; until the frame's interrupt has taken it
        bne :-
mark2:  jsr next_pair
        jsr copy_right
mark3:
:       lda D011
        bmi :-
        lda LINE
        cmp #250
        bcs :-
        cmp #87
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
        ldy #0
        lda (way),y
        sta way_ds
        iny
        lda (way),y
        sta way_dt
        lda #2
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
bank_page: .byte $60, $88, $c0
d018_top:  .byte $80, $84, $20, $2a, $04, $08
d018_low:  .byte $82, $86, $28, $2c, $06, $0a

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
        cpx m_t+2
        bcs :++
:       sta tab,x
        inx
        cpx m_t+2
        bcc :-
:       inc m_t
        dec m_t+1
        cpx #87                 ; (no place is farther)
        bcc ring_
        rts
.endproc
.include "sky.s"
.segment "STORE1"
streak_first: .byte 3, 9, 13, 6
streak_wait:  .byte $e8, $ed, $f2, $f7
iq0_lo: .byte 250, 94, 0
iq0_do: .byte IQ_FRAME, IQ_MUSIC, IQ_SPLIT, 0

.segment "DATA"
        .align 256
streak_x: .incbin "gen/streaks.bin", 0, 256
rings:  .incbin "gen/rings.bin"
ramps:  .incbin "gen/tunnel-ramps.bin"
ring_starts: .incbin "gen/ringplaces.bin", 0, 96
ring_mids: .incbin "gen/ringplaces.bin", 96, 96
tunnel_way: .incbin "gen/tunnel-way.bin"
tunnel_events: .incbin "gen/tunnel-events.bin"
tunnel_flight: .incbin "gen/tunnel-flight.bin"
.segment "STORE3"
lz_map: .incbin "gen/tunnel-map.lz"
.segment "DATA"
lz_dist: .incbin "gen/tunnel-dist.lz"
.segment "MAPS"
map:    .res $800
dist:   .res $800
.segment "CHARS0"
        .incbin "gen/tunnel-chars0.bin"
.segment "CHARS1A"
        .incbin "gen/tunnel-chars1.bin", 0, $800
.segment "CHARS1B"
        .incbin "gen/tunnel-chars1.bin", $800, $1800
.segment "PIECE0"
        .incbin "gen/tunnel-chars2.bin", 0, $800
.segment "PIECE1"
        .incbin "gen/tunnel-chars2.bin", $800, $800
.segment "PIECE2"
        .incbin "gen/tunnel-chars2.bin", $1000, $800
.segment "PIECE3"
        .incbin "gen/tunnel-chars2.bin", $1800, $800
.segment "SPRITES"
        .incbin "gen/tunnel-sprites.bin", 0, 26 * 64
lz_last = * + $4000             ; (used in the second bank's copy)
        .incbin "gen/sky-last.lz"
