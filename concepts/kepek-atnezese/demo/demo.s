; ---------------------------------------------------------------------------
; Shows the proposals of concepts/kepek-atnezese in motion (the second demo; the first one is in git, commit 6939376). Every scene is a list of events that make.py writes (demo.inc, events.bin): who is there,
; when it shoots, turns, bursts. Speeds, wing beats, turning, wobble, shots, pebbles and the times of the pictures are those of the game (src/game).
; Fire, space, right: the next scene; left: the one before. A scene that is over goes on by itself.
; ---------------------------------------------------------------------------
.include "config.inc"
.include "song.inc"
.include "demo.inc"
.import music_init, music_play, music_part
.export state, players, naming, irq
.import __EVENTS_LOAD__, __EVENTS_RUN__, __EVENTS_SIZE__
CHARSET = $4000
SCREEN  = $4800
SPRITES = $4C00
FILMSCREEN = $5C00
BITMAP  = $6000
MASTER  = $8000
COLOURS = $d800
FIRST   = (SPRITES - CHARSET) / 64
BANDS = 6
SLOTS = 5
ACTORS = BANDS * SLOTS
DRAGONS = 5
BEAMS = 10
MOVERS = 36
TURN_FRAMES = 15

.segment "ZEROPAGE": zeropage
p:      .res 2
r:      .res 2
q:      .res 2
evp:    .res 2
tmp:    .res 4
ev:     .res 1                  ; interrupts: the next entry
front:  .res 1                  ; the half of the sprites that is shown: 0 or 30
back:   .res 1
frontb: .res 1                  ; the same for what every band has once: 0 or 6
backb:  .res 1
flip:   .res 1                  ; <> 0: the other half is ready
tick:   .res 1
frame:  .res 1
evwait: .res 1
scene:  .res 1
film:   .res 1                  ; <> 0: the scene of the film
held:   .res 1
stay:   .res 1                  ; so often a scene still repeats itself
me:     .res 1
cnt:    .res 1
flap:   .res 1
flap_step: .res 1
ink:    .res 1
split:  .res 1                  ; film: the line where the next row of the hole's sprites begins
kind:   .res 1                  ; what kind of scene: 1-n film (which hole), $80 doubled dragons, $40 narrow bands (the show)
slow:   .res 1                  ; so many frames for one of a turn
slow_n: .res 1
turn_now: .res 1                ; <> 0: a frame that counts for turning

.segment "BSS"
sx:     .res 60                 ; what the bands show, two halves
sy:     .res 60
sp_:    .res 60
sc:     .res 60
smsb:   .res 12
sen:    .res 12
smc:    .res 12
fx:     .res 6                  ; the free sprites 0-2, two halves
fy:     .res 6
fp:     .res 6
fc:     .res 6
a_on:   .res ACTORS
a_xl:   .res ACTORS             ; as in the game: units of two pixels, 1/256 of them
a_xh:   .res ACTORS
a_vl:   .res ACTORS
a_vh:   .res ACTORS
a_yl:   .res ACTORS
a_yh:   .res ACTORS
a_wl:   .res ACTORS             ; up and down
a_wh:   .res ACTORS
a_wob:  .res ACTORS             ; $80: it does not wobble; else its phase
a_q:    .res ACTORS             ; place in the lists of pictures
a_t:    .res ACTORS
a_col:  .res ACTORS
d_on:   .res DRAGONS            ; 0 nothing, 1 free sprites, 2 + n: in band n
d_set:  .res DRAGONS            ; its first picture
d_turns: .res DRAGONS           ; the first one of its turning
d_col:  .res DRAGONS
d_face: .res DRAGONS
d_turn: .res DRAGONS
d_open: .res DRAGONS            ; frames that the mouth stays open
d_shield: .res DRAGONS
d_sad:  .res DRAGONS
d_cx:   .res DRAGONS
d_ax:   .res DRAGONS            ; how often the sine is halved, $80: x goes on by itself (d_px: speed)
d_pxl:  .res DRAGONS
d_px:   .res DRAGONS
d_sxl:  .res DRAGONS
d_sxh:  .res DRAGONS
d_cy:   .res DRAGONS
d_ay:   .res DRAGONS
d_pyl:  .res DRAGONS
d_py:   .res DRAGONS
d_syl:  .res DRAGONS
d_syh:  .res DRAGONS
d_x:    .res DRAGONS
d_xl:   .res DRAGONS
d_y:    .res DRAGONS
m_on:   .res BEAMS
m_head: .res BEAMS
m_dir:  .res BEAMS
m_y:    .res BEAMS
c_set:  .res MOVERS             ; things of characters: 0 = none, else first picture of its eight places + 1 (in cell_left)
c_row:  .res MOVERS
c_at:   .res MOVERS
c_frac: .res MOVERS
c_v:    .res MOVERS
c_col:  .res MOVERS
hx:     .res 1
hy:     .res 1
hpic:   .res 1
hon:    .res 1
hpath:  .res 2
fd_x:   .res 2                  ; film: the dragon
fd_y:   .res 1
fd_p:   .res 1
fd_two: .res 1
state:  .res 1                  ; for the page in the browser: 1 = the stick is for flying
players: .res 1
naming: .res 1

.segment "LOADADDR"
        .word $0801
.segment "EXEHDR"
        .word nextline, 2026
        .byte $9e, "2061", 0
nextline: .word 0

.segment "LOWCODE"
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
        sta $d011
        sta $d015
        sta $d017
        sta $d01d
        sta $d01b
        sta $d020
        sta $d021
        ldx #2
:       sta $00,x
        inx
        bne :-
        lda #0
        tax
:       sta $0200,x
        sta $0300,x
        sta $0400,x
        sta $0500,x
        sta $0600,x
        sta $0700,x
        inx
        bne :-
        lda #11
        sta $d025
        lda #1
        sta $d026
        lda $dd00
        and #$fc
        ora #2
        sta $dd00
        lda #1
        sta state
        sta players
        lda #<__EVENTS_LOAD__           ; the scenes: behind the KERNAL
        sta p
        lda #>__EVENTS_LOAD__
        sta p+1
        lda #<__EVENTS_RUN__
        sta q
        lda #>__EVENTS_RUN__
        sta q+1
        ldx #>(__EVENTS_SIZE__ + 255)
        jsr copy_pages
        lda #MUSIC_MENU
        jsr music_part
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        lda #<nmi
        sta $fffa
        lda #>nmi
        sta $fffb
        lda #$ff
        sta held
        sta film
        lda #30
        sta back
        lda #6
        sta backb
        jsr scene_begin
        lda #1
        sta $d01a
        sta $d019
        cli

main:   lda tick
:       cmp tick
        beq :-
        inc frame
        jsr keys
        jsr events
        ldx #0
        dec slow_n
        bne :+
        ldx slow
        stx slow_n
:       stx turn_now
        jsr flapping
        lda film
        beq :+
        jsr film_step
        jmp main
:       jsr clear_back
        jsr dragons
        jsr actors
        jsr beams
        jsr movers
        inc flip
        jmp main

; --- a scene begins: everything goes, its events come ---
.proc scene_begin
        sei
        lda #0
        sta $d011                       ; dark for a moment
        sta $d015
        ldx #0
        txa
:       sta a_on,x
        inx
        cpx #ACTORS
        bne :-
        ldx #DRAGONS-1
:       sta d_on,x
        sta d_turn,x
        sta d_open,x
        sta d_shield,x
        sta d_sad,x
        dex
        bpl :-
        ldx #BEAMS-1
:       sta m_on,x
        dex
        bpl :-
        ldx #MOVERS-1
:       sta c_set,x
        dex
        bpl :-
        ldx #11
:       sta sen,x
        dex
        bpl :-
        sta flip
        sta hon
        sta front
        sta frontb
        sta fd_p
        sta ev
        ldx #5
:       sta fy,x
        dex
        bpl :-
        ldx #0
:       lda #0
        sta SCREEN,x
        sta SCREEN + $100,x
        sta SCREEN + $200,x
        sta SCREEN + $2e8,x
        lda #1
        sta COLOURS,x
        sta COLOURS + $100,x
        sta COLOURS + $200,x
        sta COLOURS + $2e8,x
        inx
        bne :-
        lda #30
        sta back
        lda #6
        sta backb
        ldx scene
        lda scene_lo,x
        sta evp
        lda scene_hi,x
        sta evp+1
        lda scene_film,x
        sta kind
        cmp #$40
        bcc @which
        lda #0
@which: cmp film
        beq @there
        sta film
        jsr pictures
@there: lda #1
        sta slow
        sta slow_n
        lda #0
        bit kind
        bpl @size
        lda #$ff                        ; everything twice as big
@size:  sta $d017
        sta $d01d
        ldx #ENTRIES - 1                ; where the bands begin
@bands: lda line_first,x
        bit kind
        bvc @band
        lda line_show,x
@band:  sta line,x
        dex
        bpl @bands
        lda film
        beq :+
        lda #6
:       sta $d020
        sta $d021
        lda #1
        sta evwait
        lda #0
        sta frame
        sta $d025
        lda film
        beq :+
        jsr film_colours
        jmp :++
:       lda #11
        sta $d025
:       jsr events
       ldx #ENTRIES - 1                ; begin with the frame's own interrupt
        lda film
        beq :+
        ldx #FENTRIES - 1
:       stx ev
        lda #250
        sta $d012
        lda #$1b
        sta $d011
        lda #$ff
        sta $d019
        cli
        rts
.endproc

.proc copy_pages                        ; from p to q, X pages
        ldy #0
:       lda (p),y
        sta (q),y
        iny
        bne :-
        inc p+1
        inc q+1
        dex
        bne :-
        rts
.endproc
.macro copy from, to, pages
        lda #<(from)
        sta p
        lda #>(from)
        sta p+1
        lda #<(to)
        sta q
        lda #>(to)
        sta q+1
        ldx #pages
        jsr copy_pages
.endmacro
.proc pictures                          ; the sprites of this kind of scene
        lda film
        bne :+
        copy MASTER, SPRITES, ((NORMAL_SPRITES * 64 + 255) / 256)
        rts
:       ldx #0                          ; each one from its place
        stx cnt
        lda #<SPRITES
        sta q
        lda #>SPRITES
        sta q+1
        ldx film
        lda film_lo-1,x
        sta r
        lda film_hi-1,x
        sta r+1
one:    ldy cnt
        lda (r),y
        cmp #$ff
        beq bits
        ldy #0
        sty p
        lsr
        ror p
        lsr
        ror p
        adc #>MASTER                    ; (carry is clear)
        sta p+1
        ldy #63
:       lda (p),y
        sta (q),y
        dey
        bpl :-
        lda q
        clc
        adc #64
        sta q
        bcc :+
        inc q+1
:       inc cnt
        bne one
bits:   lda #0                          ; the planet
        tax
:       sta BITMAP,x
        sta BITMAP + $100,x
        sta BITMAP + $200,x
        sta BITMAP + $300,x
        sta BITMAP + $400,x
        sta BITMAP + $500,x
        sta BITMAP + $600,x
        sta BITMAP + $700,x
        sta BITMAP + $1b00,x
        sta BITMAP + $1c00,x
        sta BITMAP + $1d00,x
        sta BITMAP + $1e00,x
        sta FILMSCREEN,x
        sta FILMSCREEN + $100,x
        sta FILMSCREEN + $200,x
        sta FILMSCREEN + $2e8,x
        inx
        bne :-
        copy PLANET_BITS, BITMAP + PLANET_ROW * 320, 20
        copy PLANET_SCREEN, FILMSCREEN + PLANET_ROW * 40, 3
        rts
.endproc
.proc film_colours
        lda #<PLANET_COLOURS
        sta p
        lda #>PLANET_COLOURS
        sta p+1
        lda #<(COLOURS + PLANET_ROW * 40)
        sta q
        lda #>(COLOURS + PLANET_ROW * 40)
        sta q+1
        ldx #PLANET_ROWS
row:    ldy #39
:       lda (p),y
        sta (q),y
        dey
        bpl :-
        lda p
        clc
        adc #40
        sta p
        bcc :+
        inc p+1
:       lda q
        clc
        adc #40
        sta q
        bcc :+
        inc q+1
:       dex
        bne row
        rts
.endproc

.segment "CODE"
; --- the stick in port 2, space, return, the cursor key ---
.proc keys
        ldx #$ff
        stx $dc02
        ldy #0
        sty $dc03
        lda #$7f                        ; space
        sta $dc00
        lda $dc01
        and #$10
        beq next
        lda #$fe                        ; return, cursor right
        sta $dc00
        lda $dc01
        and #2
        beq next
        lda $dc01
        and #4
        beq cursor
        lda #$ff
        sta $dc00
        lda #0
        sta $dc02
        lda $dc00
        ldx #$ff
        stx $dc02
        and #$1f
        cmp #$1f
        beq none
        lsr
        lsr
        lsr
        bcc back_                       ; left
        lsr
        bcc next
        lsr
        bcc next
none:   lda #0
        sta held
        rts
cursor: lda #$fd                        ; with shift: left
        sta $dc00
        lda $dc01
        and #$80
        beq back_
        lda #$bf
        sta $dc00
        lda $dc01
        and #$10
        beq back_
next:   ldx held
        bne out
        inc held
        lda #2
        sta stay
next_scene:
        ldx scene
        inx
        cpx #SCENES
        bcc :+
        ldx #0
:       stx scene
same:   pla
        pla
        jsr scene_begin
        jmp main
back_:  ldx held
        bne out
        inc held
        lda #2
        sta stay
        ldx scene
        bne :+
        ldx #SCENES
:       dex
        stx scene
        pla
        pla
        jsr scene_begin
        jmp main
out:    rts
.endproc

; --- events: [frames to wait] kind, numbers ---
.proc arg
        ldy #0
        lda (evp),y
        inc evp
        bne :+
        inc evp+1
:       rts
.endproc
.proc events
        dec evwait
        beq now
        rts
now:    jsr arg                         ; the kind
        asl
        tax
        lda kinds+1,x
        pha
        lda kinds,x
        pha
        rts                             ; it comes back to "done"
.endproc
done:   jsr arg                         ; frames to the next one
        sta evwait
        cmp #0
        beq events::now
        rts
kinds:  .word ev_end-1, ev_actor-1, ev_seq-1, ev_kill-1, ev_fire-1, ev_colour-1, ev_turn-1, ev_text-1, ev_dragon-1, ev_shield-1, ev_mover-1, ev_speed-1, ev_big-1, ev_hole-1, ev_char-1, ev_film-1, ev_wait-1, ev_clear-1, ev_ink-1, ev_sad-1, ev_slow-1, ev_cells-1
ev_wait: jmp done
ev_sad: jsr arg                         ; dragon, 0 or 1
        sta me
        jsr arg
        ldx me
        sta d_sad,x
        jmp done
ev_slow: jsr arg
        sta slow
        sta slow_n
        jmp done
ev_cells:                               ; from (lo, hi), how many: new dots for the characters of the levels' hole
        jsr arg
        sta p
        jsr arg
        sta p+1
        lda #<(CHARSET + CH_HOLE * 8)
        sta r
        lda #>(CHARSET + CH_HOLE * 8)
        sta r+1
        jsr arg
        tax
@cell:  ldy #7
:       lda (p),y
        sta (r),y
        dey
        bpl :-
        lda p
        clc
        adc #8
        sta p
        bcc :+
        inc p+1
:       lda r
        clc
        adc #8
        sta r
        bcc :+
        inc r+1
:       dex
        bne @cell
        jmp done
ev_ink: jsr arg
        sta hole_ink_now
        jmp done
ev_end: lda stay
        beq :+
        dec stay
        jmp keys::same
:       jmp keys::next_scene
ev_actor:                               ; slot, x, v lo hi, y, wobble, list, colour
        jsr arg
        tax
        stx me
        lda #1
        sta a_on,x
        jsr arg
        ldx me
        sta a_xh,x
        jsr arg
        ldx me
        sta a_vl,x
        jsr arg
        ldx me
        sta a_vh,x
        jsr arg
        ldx me
        sta a_yh,x
        lda #0
        sta a_wl,x
        sta a_wh,x
        jsr arg
        ldx me
        sta a_wob,x
        jsr arg
        ldx me
        sta a_q,x
        lda #1
        sta a_t,x
        dec a_q,x                       ; (it takes the next one at once)
        jsr arg
        ldx me
        sta a_col,x
        jmp done
ev_seq: jsr arg                         ; slot, list: another list of pictures (it bursts)
        tax
        stx me
        jsr arg
        ldx me
        sec
        sbc #1
        sta a_q,x
        lda #1
        sta a_t,x
        jmp done
ev_kill: jsr arg
        tax
        lda #0
        sta a_on,x
        jmp done
ev_speed:                               ; slot, vx lo hi, vy lo hi
        jsr arg
        tax
        stx me
        jsr arg
        ldx me
        sta a_vl,x
        jsr arg
        ldx me
        sta a_vh,x
        jsr arg
        ldx me
        sta a_wl,x
        jsr arg
        ldx me
        sta a_wh,x
        jmp done
ev_colour: jsr arg
        sta me
        jsr arg
        ldx me
        sta d_col,x
        jmp done
ev_shield: jsr arg
        sta me
        jsr arg
        ldx me
        sta d_shield,x
        jmp done
ev_turn: jsr arg
        tax
        lda #TURN_FRAMES
        sta d_turn,x
        lda d_face,x
        eor #1
        sta d_face,x
        jmp done
ev_dragon:                              ; number, then 14 values
        jsr arg
        sta me
        .macro take name
        jsr arg
        ldx me
        sta name,x
        .endmacro
        take d_on
        take d_set
        take d_turns
        take d_col
        take d_face
        take d_cx
        take d_ax
        take d_px
        take d_sxl
        take d_sxh
        take d_cy
        take d_ay
        take d_py
        take d_syl
        take d_syh
        lda #0
        sta d_xl,x
        jmp done
ev_fire: jsr arg
        sta me
        asl
        tax
        lda m_on,x
        beq :+
        inx
        lda m_on,x
        bne @no
:       ldy me
        lda #13
        sta d_open,y
        lda #20
        sta m_on,x
        lda d_y,y                       ; the mouth is 11 lines below the sprite's top
        sec
        sbc #39
        bit kind
        bpl :+
        clc
        adc #12
:       sta m_y,x
        lda d_face,y
        beq :+
        lda d_x,y
        sec
        sbc #12
        lsr
        lsr
        sta m_head,x
        lda #$ff
        sta m_dir,x
        jmp done
:       lda d_x,y
        clc
        adc #24 - 12
        bit kind
        bpl :+
        adc #24
:       lsr
        lsr
        sta m_head,x
        lda #1
        sta m_dir,x
@no:    jmp done
ev_mover:                               ; number, set, row, column, speed, colour
        jsr arg
        tax
        stx me
        jsr arg
        ldx me
        sta c_set,x
        jsr arg
        ldx me
        sta c_row,x
        jsr arg
        ldx me
        sta c_at,x
        lda #$ff
        sta c_frac,x
        jsr arg
        ldx me
        sta c_v,x
        jsr arg
        ldx me
        sta c_col,x
        jmp done
ev_text:                                ; row, column, colour, characters, 0
        jsr place
        jsr arg
        sta ink
:       jsr arg
        cmp #0
        beq :+
        cmp #255                        ; a blank
        bne @put
        lda #0
@put:   ldy #0
        sta (p),y
        lda ink
        sta (r),y
        inc p
        inc r
        bne :-
        inc p+1
        inc r+1
        bne :-
:       jmp done
ev_char:                                ; row, column, colour, character: a single one
        jsr place
        jsr arg
        sta ink
        jsr arg
        ldy #0
        sta (p),y
        lda ink
        sta (r),y
        jmp done
ev_clear: jsr arg                       ; a whole row
        jsr place_row
        ldy #39
        lda #0
:       sta (p),y
        dey
        bpl :-
        jmp done
ev_big:                                 ; row, column, colour above, below, four characters
        jsr place
        jsr arg
        sta ink
        jsr arg
        sta tmp+3
        ldy #0
        jsr two
        lda tmp+3
        sta ink
        ldy #40
        jsr two
        jmp done
two:    sty tmp+2
        jsr arg
        ldy tmp+2
        sta (p),y
        lda ink
        sta (r),y
        iny
        sty tmp+2
        jsr arg
        ldy tmp+2
        sta (p),y
        lda ink
        sta (r),y
        rts
ev_hole: jsr arg                        ; its first picture, the way
        sta hpic
        jsr arg
        sta hpath
        jsr arg
        sta hpath+1
        lda #1
        sta hon
        jmp done
ev_film: jsr arg                        ; the way of the dragon
        sta tmp
        sta q
        jsr arg
        sta q+1
        jmp done
place:  jsr arg                         ; row, column -> p, r
        jsr place_row
        jsr arg
        clc
        adc p
        sta p
        sta r
        bcc :+
        inc p+1
        inc r+1
:       rts
place_row: tax
        lda row_lo,x
        sta p
        sta r
        lda row_hi,x
        sta p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta r+1
        rts
row_lo: .repeat 25, i
        .byte <(SCREEN + i * 40)
        .endrepeat
row_hi: .repeat 25, i
        .byte >(SCREEN + i * 40)
        .endrepeat

.proc flapping
        inc flap
        lda flap
        cmp #7
        bcc :+
        lda #0
        sta flap
        inc flap_step
:       rts
.endproc

.proc clear_back
        ldx backb
        ldy #5
        lda #0
:       sta sen,x
        sta smsb,x
        lda #$ff
        sta smc,x
        lda #0
        inx
        dey
        bpl :-
        ldx back                        ; 30 or 0 -> 3 or 0
        beq :+
        ldx #3
:       sta fy,x
        sta fy+1,x
        sta fy+2,x
        rts
.endproc

; --- the dragons ---
.proc dragons
        ldx #DRAGONS-1
next:   stx me
        lda d_on,x
        bne :+
        jmp skip
:
        ; its way
        lda d_ax,x
        bpl swing
        lda d_xl,x                      ; straight on
        clc
        adc d_sxl,x
        sta d_xl,x
        lda d_cx,x
        adc d_sxh,x
        sta d_cx,x
        sta d_x,x
        jmp height
swing:  lda d_pxl,x
        clc
        adc d_sxl,x
        sta d_pxl,x
        lda d_px,x
        adc d_sxh,x
        sta d_px,x
        tay
        lda d_ax,x
        sta tmp
        jsr sine
        clc
        adc d_cx,x
        sta d_x,x
height: lda d_pyl,x
        clc
        adc d_syl,x
        sta d_pyl,x
        lda d_py,x
        adc d_syh,x
        sta d_py,x
        tay
        lda d_ay,x
        sta tmp
        jsr sine
        clc
        adc d_cy,x
        sta d_y,x
        ; its colour
        lda d_shield,x
        beq own
        dec d_shield,x
        lda frame
        lsr
        lsr
        lsr
        lsr
        and #1
        tay
        lda shimmer,y
        bne :+
own:    lda d_col,x
:       sta ink
        ; its pictures
        lda d_open,x
        beq :+
        dec d_open,x
:       lda d_turn,x
        bne :+
        jmp straight
:
        lda turn_now
        beq :+
        dec d_turn,x
:       sec                             ; 15 ... 1 -> 0, 1, 2
        lda #TURN_FRAMES
        sbc d_turn,x
        bne :+
        lda #1
:
        ldy #0
:       sec
        sbc #5
        bcc :+
        beq :+
        iny
        bne :-
:       lda d_face,x                    ; now to the left: from the one that looks right
        bne :+
        sty tmp
        lda #2
        sec
        sbc tmp
        tay
:       tya
        asl
        clc
        adc d_turns,x
        sta tmp+1
        adc #1
        sta tmp+2
        jmp show
sad:    lda frame                       ; as in the game: three steps, there and back
        lsr
        lsr
        lsr
        lsr
        and #3
        cmp #3
        bne :+
        lda #1
:       asl
        adc #6
        adc d_turns,x
        sta tmp+1
        adc #1
        sta tmp+2
        jmp show
straight:
        lda d_sad,x
        bne sad
        txa
        clc
        adc flap_step
        and #3
        tay
        lda wings,y
        clc
        adc d_set,x
        sta tmp+1                       ; the tail to the right
        ldy #3
        lda d_open,x
        cmp #5
        bcc :+
        iny
:       tya
        clc
        adc d_set,x
        sta tmp+2
        lda d_face,x
        beq show
        lda tmp+1                       ; to the left: five pictures on, the other way round
        clc
        adc #5
        pha
        lda tmp+2
        clc
        adc #5
        sta tmp+1
        pla
        sta tmp+2
show:   lda d_on,x
        cmp #1
        beq :+
        jmp banded
:       ldy #0                          ; the free sprites
        lda back
        beq :+
        ldy #3
:       lda ink
        sta fc+1,y
        sta fc+2,y
        lda tmp+1
        sta fp+1,y
        lda tmp+2
        sta fp+2,y
        lda d_y,x
        sta fy+1,y
        sta fy+2,y
        lda d_x,x
        jsr place_free
        sta fx+1,y
        bcc :+
        lda #2
        jsr all_bands
:       lda d_x,x
        clc
        adc #12
        jsr place_free
        sta fx+2,y
        bcc :+
        lda #4
        jsr all_bands
:       lda d_turn,x
        bne skip
        lda d_y,x
        sta fy,y
        jsr fire_picture
        sta fp,y
        lda ink
        sta fc,y
        jsr fire_place
        jsr place_free
        sta fx,y
        bcc skip
        lda #1
        jsr all_bands
skip:   ldx me
        dex
        bmi :+
        jmp next
:       rts
place_free:                             ; two pixels -> one, carry = ninth bit
        asl
        ora #0
        rts
all_bands:                              ; bit A in all six bands
        sta tmp
        stx tmp+3
        ldx backb
        .repeat 6, i
        lda smsb + i,x
        ora tmp
        sta smsb + i,x
        .endrepeat
        ldx tmp+3
        rts
fire_picture:                           ; the flame: two pictures for each side; and its colour in "ink"
        lda frame
        lsr
        and #3
        stx tmp+3
        tax
        lda flame_colour,x
        sta ink
        ldx tmp+3
        lda d_face,x
        asl
        sta tmp
        lda frame
        lsr
        and #1
        ora tmp
        clc
        adc #P_FLAME
        rts
fire_place: lda d_face,x
        bne :+
        lda d_x,x
        sec
        sbc #FLAME_BACK
        rts
:       lda d_x,x
        clc
        adc #12 + FLAME_BACK
        rts
banded: cmp #20                         ; 20 + n: doubled, in bands n and n + 1
        bcc single
        sbc #20
        pha
        jsr double
        pla
        clc
        adc #1
        jsr double
        jmp skip
single: sec                             ; in band A - 2
        sbc #2
        sta tmp+3
        clc
        adc backb
        sta q                           ; (index of the band)
        lda tmp+3
        asl
        asl
        adc tmp+3
        adc back
        tay                             ; its first sprite
        lda ink
        sta sc+1,y
        sta sc+2,y
        lda tmp+1
        sta sp_+1,y
        lda tmp+2
        sta sp_+2,y
        lda d_y,x
        sta sy+1,y
        sta sy+2,y
        sta sy,y
        lda #0
        sta tmp+3                       ; ninth bits
        lda d_x,x
        asl
        sta sx+1,y
        rol tmp+3
        lda d_x,x
        clc
        adc #12
        asl
        sta sx+2,y
        lda #0
        rol
        asl
        ora tmp+3
        asl                             ; bits 1, 2
        sta tmp+3
        lda #6
        sta tmp+2
        lda d_turn,x
        ora d_sad,x
        bne :+
        jsr keep_y
:       ldx q
        lda tmp+3
        asl
        asl
        asl
        ora smsb,x
        sta smsb,x
        lda tmp+2
        asl
        asl
        asl
        ora sen,x
        sta sen,x
        lda #$ff - 8
        sta smc,x
        jmp skip
double: sta tmp+3                       ; into band A
        clc
        adc backb
        sta q
        lda tmp+3
        asl
        asl
        adc tmp+3
        adc back
        tay
        lda d_col,x
        sta sc+1,y
        sta sc+2,y
        lda tmp+1
        sta sp_+1,y
        lda tmp+2
        sta sp_+2,y
        lda d_y,x
        sta sy+1,y
        sta sy+2,y
        sta sy,y
        lda #0
        sta cnt                         ; ninth bits
        lda d_x,x
        asl
        sta sx+1,y
        bcc :+
        lda #2 << 3
        sta cnt
:       lda d_x,x
        clc
        adc #24
        asl
        sta sx+2,y
        bcc :+
        lda cnt
        ora #4 << 3
        sta cnt
:       lda #6 << 3
        sta q+1
        lda d_turn,x
        ora d_sad,x
        bne :+++
        jsr fire_picture                ; the flame, twice as far away
        sta sp_,y
        lda ink
        sta sc,y
        lda d_face,x
        bne :+
        lda d_x,x
        sec
        sbc #2 * FLAME_BACK
        jmp :++
:       lda d_x,x
        clc
        adc #24 + 2 * FLAME_BACK
:       asl
        sta sx,y
        lda #0
        rol
        asl
        asl
        asl
        ora cnt
        sta cnt
        lda #7 << 3
        sta q+1
:       ldx q
        lda cnt
        sta smsb,x
        lda q+1
        sta sen,x
        lda #$ff - 8
        sta smc,x
        ldx me
        rts
keep_y: lda tmp+3
        pha
        jsr fire_picture
        sta sp_,y
        lda ink
        sta sc,y
        jsr fire_place
        asl
        sta sx,y
        pla
        sta tmp+3
        bcc :+
        inc tmp+3
:       lda #7
        sta tmp+2
        rts
.endproc
sine:   lda sinus,y                     ; halved tmp times; keeps X
        ldy tmp
        beq :++
:       cmp #$80
        ror
        dey
        bne :-
:       rts
wings:  .byte 0, 1, 2, 1
shimmer: .byte 3, 14
flame_colour: .byte 7, 8, 10, 7

; --- rocks and things ---
.proc actors
        ldx #ACTORS-1
next:   lda a_on,x
        bne :+
        jmp skip
:       dec a_t,x
        bne moves
        inc a_q,x
again:  ldy a_q,x
        lda list_time,y
        bne :+
        jmp ends
:
        sta a_t,x
moves:  lda a_xl,x
        clc
        adc a_vl,x
        sta a_xl,x
        lda a_xh,x
        adc a_vh,x
        sta a_xh,x
        cmp #178
        bcs out_
        cmp #2
        bcs :+
out_:   jmp away
:
        lda a_yl,x
        clc
        adc a_wl,x
        sta a_yl,x
        lda a_yh,x
        adc a_wh,x
        sta a_yh,x
        lda slot_band,x                 ; into its place
        clc
        adc backb
        sta tmp
        txa
        clc
        adc back
        tay
        lda a_wob,x
        bmi straight
        stx tmp+1
        lda frame
        lsr
        clc
        adc a_wob,x
        and #31
        tax
        lda wobble_small,x
        ldx tmp+1
        clc
        adc a_yh,x
        jmp :+
straight: lda a_yh,x
:       sta sy,y
        lda a_xl,x
        asl
        lda a_xh,x
        rol
        sta sx,y
        ldy tmp
        lda slot_bit,x
        bcc :+
        ora smsb,y
        sta smsb,y
        lda slot_bit,x
:       ora sen,y
        sta sen,y
        txa
        clc
        adc back
        tay
        sty tmp
        ldy a_q,x
        lda list_pic,y
        pha
        lda list_ink,y
        bne :+
        lda a_col,x
:       ldy tmp
        sta sc,y
        pla
        sta sp_,y
skip:   dex
        bmi :+
        jmp next
:       rts
ends:   lda list_pic,y                  ; back to where the list goes on, or it is over
        cmp #$ff
        beq away
        sta a_q,x
        jmp again
away:   lda #0
        sta a_on,x
        beq skip
.endproc
slot_band: .repeat BANDS, i
        .byte i, i, i, i, i
        .endrepeat
slot_bit: .repeat BANDS
        .byte 8, 16, 32, 64, 128
        .endrepeat

; --- shots: beam.s without what bends it ---
.proc beams
        ldx #BEAMS-1
next:   lda m_on,x
        beq skip
        txa
        eor frame
        lsr
        bcc skip
        jsr move
skip:   dex
        bpl next
        rts
move:   stx me
        lda m_y,x
        lsr
        lsr
        lsr
        jsr row_at
        lda m_y,x
        and #7
        sta tmp+2
        ; the tail goes: four columns behind it
        lda m_dir,x
        bmi :+
        lda m_head,x
        sec
        sbc #12
        jmp :++
:       lda m_head,x
        clc
        adc #12 - 3
:       sta cnt
        ldy #4
        sty tmp
@wipe:  ldy cnt
        cpy #40
        bcs :+
        lda #0
        sta (p),y
        lda tmp+2
        cmp #5
        bcc :+
        tya
        adc #39
        tay
        lda #0
        sta (p),y
:       inc cnt
        dec tmp
        bne @wipe
        ldx me
        lda m_dir,x                     ; on it flies
        asl
        asl
        clc
        adc m_head,x
        sta m_head,x
        dec m_on,x
        bne :+
        rts
:       lda frame
        lsr
        sta tmp+1
        lda m_head,x
        sta cnt
        ldx #0
@draw:  ldy cnt
        cpy #40
        bcs @over
        tya
        eor tmp+1
        lsr
        lda tmp+2
        rol
        clc
        adc #CH_BEAM
        sta (p),y
        lda beam_ink,x
        sta (r),y
        lda tmp+2
        cmp #5
        bcc @over
        tya
        eor tmp+1
        lsr
        lda tmp+2
        rol
        sec
        sbc #10
        clc
        adc #CH_BEAM_LOW
        pha
        tya
        clc
        adc #40
        tay
        pla
        sta (p),y
        lda beam_ink,x
        sta (r),y
@over:  stx tmp
        ldx me
        lda cnt
        sec
        sbc m_dir,x
        sta cnt
        ldx tmp
        inx
        cpx #13
        bne @draw
        ldx me
        rts
row_at: tay
        lda row_lo,y
        sta p
        sta r
        lda row_hi,y
        sta p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta r+1
        rts
beam_ink: .byte 1,1,1,7,7,7,7,8,8,10,8,2,2
.endproc

; --- pebbles and stars, all to the left; one pixel is the smallest step ---
.proc movers
        ldx #MOVERS-1
next:   lda c_set,x
        beq skip
        lda c_frac,x
        sta tmp
        sec
        sbc c_v,x
        sta c_frac,x
        bcc cell
        eor tmp
        and #$e0
        beq skip                        ; still on the same pixel
        jsr row
        jmp draw
cell:   jsr row
        ldy c_at,x                      ; what is in the old cells goes
        jsr wipe
        iny
        jsr wipe
        dec c_at,x
        bpl :+
        lda #39
        sta c_at,x
:       ldy c_at,x
        jsr dye
        cpy #39
        bcs draw
        iny
        jsr dye
draw:   lda c_frac,x
        lsr
        lsr
        lsr
        lsr
        lsr
        clc
        adc c_set,x
        stx me
        tax
        lda cell_left-1,x
        sta tmp
        lda cell_right-1,x
        sta tmp+1
        ldx me
        ldy c_at,x
        lda (p),y
        jsr free
        bcs :+
        lda tmp
        sta (p),y
:       cpy #39
        bcs skip
        iny
        lda (p),y
        jsr free
        bcs skip
        lda tmp+1
        sta (p),y
skip:   dex
        bmi :+
        jmp next
:       rts
wipe:   cpy #40
        bcs :+
        lda (p),y
        jsr free
        bcs :+
        lda #0
        sta (p),y
:       rts
dye:    lda (p),y                       ; letters keep their colour
        jsr free
        bcs :+
        lda c_col,x
        sta (r),y
:       rts
free:   cmp #0                          ; carry clear: nothing there, or one of these
        beq :+
        cmp #MOVER_CHARS
        rts
:       clc
        rts
row:    ldy c_row,x
        lda row_lo,y
        sta p
        sta r
        lda row_hi,y
        sta p+1
        clc
        adc #>(COLOURS - SCREEN)
        sta r+1
        rts
.endproc

; --- the film: the stray hole, one dragon that it swallows; both ways are lists: x, y, x, y ... ---
.proc film_step
        lda hon
        beq over
        lda hpath
        sta p
        lda hpath+1
        sta p+1
        ldy #0
        lda (p),y
        beq gone                        ; 0: the end of the way
        sta hx
        iny
        lda (p),y
        sta hy
        lda hpath
        clc
        adc #2
        sta hpath
        bcc :+
        inc hpath+1
:       lda q+1                         ; the dragon: x / 2, y, picture (0: none), two sprites?
        beq over
        ldy #0
        lda (q),y
        sta fd_x
        iny
        lda (q),y
        sta fd_y
        iny
        lda (q),y
        sta fd_p
        iny
        lda (q),y
        sta fd_two
        lda frame
        and #1
        bne over
        lda fd_y
        beq over
        lda q
        clc
        adc #4
        sta q
        bcc over
        inc q+1
over:   rts
gone:   sta hon
        rts
.endproc

; ---------------------------------------------------------------------------
; Interrupts
; ---------------------------------------------------------------------------
ENTRIES = 9
FENTRIES = 5
nmi:    rti
irq:    pha
        txa
        pha
        tya
        pha
        lda #1
        sta $d019
        lda film
        bne :+
        ldx ev
        lda do_hi,x
        pha
        lda do_lo,x
        pha
        rts
:       ldx ev
        lda fdo_hi,x
        pha
        lda fdo_lo,x
        pha
        rts
.macro next_line                        ; the next entry
        ldx ev
        inx
        cpx #ENTRIES
        bcc :+
        ldx #0
:       stx ev
        lda line,x
        sta $d012
.endmacro
line:   .byte 36, 50, 83, 116, 149, 182, 194, 215, 250
line_first: .byte 36, 50, 83, 116, 149, 182, 194, 215, 250
line_show: .byte 36, 50, 72, 104, 136, 168, 194, 200, 250
do_lo:  .lobytes do_music-1, band0-1, band1-1, band2-1, band3-1, band4-1, do_music-1, band5-1, do_frame-1
do_hi:  .hibytes do_music-1, band0-1, band1-1, band2-1, band3-1, band4-1, do_music-1, band5-1, do_frame-1
.repeat BANDS, b
.ident(.sprintf("band%d", b)):
        ldx front
        ldy frontb
        lda smsb + b,y
        sta $d010
        .repeat SLOTS, s
        lda sx + b * SLOTS + s,x
        sta $d006 + 2 * s
        lda sy + b * SLOTS + s,x
        sta $d007 + 2 * s
        lda sc + b * SLOTS + s,x
        sta $d02a + s
        .endrepeat
        lda smc + b,y
        and #$fe
        sta $d01c
        lda sen + b,y
        ora #7
        sta $d015
        .repeat SLOTS, s
        lda sp_ + b * SLOTS + s,x
        clc
        adc #FIRST
        sta SCREEN + $3fb + s
        .endrepeat
        next_line
        jmp out
.endrepeat
do_music: next_line
        cli
        jsr music_play
        jmp out
do_frame: next_line
        lda #0
        sta $d015
        lda flip
        beq :+
        lda back
        ldx front
        sta front
        stx back
        lda backb
        ldx frontb
        sta frontb
        stx backb
        lda #0
        sta flip
:       ldx #0
        lda front
        beq :+
        ldx #3
:       .repeat 3, s
        lda fx + s,x
        sta $d000 + 2 * s
        lda fy + s,x
        sta $d001 + 2 * s
        lda fc + s,x
        sta $d027 + s
        lda fp + s,x
        clc
        adc #FIRST
        sta SCREEN + $3f8 + s
        .endrepeat
        ldy frontb
        lda smsb,y
        and #7
        sta $d010
        lda #$1b
        sta $d011
        lda #$20
        sta $d018
        lda #8
        sta $d016
        inc tick
out:    pla
        tay
        pla
        tax
        pla
        rti

; the film: music, the third row of the hole, music, letters below the picture, the frame
.macro next_film
        ldx ev
        inx
        cpx #FENTRIES
        bcc :+
        ldx #0
:       stx ev
        lda fline,x
        sta $d012
.endmacro
fline:  .byte 36, 116, 194, 227, 250
fdo_lo: .lobytes fmusic-1, fsplit-1, fmusic-1, fletters-1, fframe-1
fdo_hi: .hibytes fmusic-1, fsplit-1, fmusic-1, fletters-1, fframe-1
fmusic: next_film
        cli
        jsr music_play
        jmp out
fsplit: lda film
        cmp #2
        bcc :+
        jmp fsplit_new
:       lda split                       ; (its line depends on where the hole is; it was set by the frame's interrupt)
        .repeat 3, s
        sta $d005 + 2 * s
        .endrepeat
        lda tmpi2                       ; its pictures: nobody shows them now
        clc
        adc #6
        .repeat 3, s
        sta FILMSCREEN + $3fa + s
        .if s < 2
        adc #1
        .endif
        .endrepeat
        next_film
        jmp out
; the new ones: two rows of the same sprites; while the chip shows the last line of the first row the pictures are changed, then the colours
fsplit_new:
        ldx tmpi2
        ldy tmpi2+1
        lda split                       ; (not hy: that is already the next one)
        sta $d005
        sta $d007
        sta $d009
:       cmp $d012
        beq :+
        bcs :-
:       nop
        nop
        stx FILMSCREEN + $3fa
        sty FILMSCREEN + $3fb
        iny
        sty FILMSCREEN + $3fc
hole_low1: lda #0
        sta $d02a
hole_low0: lda #0
        sta $d029
hole_low2: lda #0
        sta $d02b
        next_film
        jmp out
tmpi:   .byte 0
tmpi2:  .byte 0, 0
fletters: lda #$1b                       ; the last rows are letters
        ldx #8
        ldy #$20
        sta $d011
        stx $d016
        sty $d018
        lda #0
        sta $d015
        next_film
        jmp out
fframe: lda #$3b
        sta $d011
        lda #$78
        sta $d018
        lda #$18
        sta $d016
        lda #$ff
        sta $d01c
        lda hon
        bne :+
        lda fd_p
        beq :+
:       lda #0
        sta $d010
        lda film
        cmp #2
        bcc :+
        jmp hole_new
:       ldx hpic                        ; first picture of the hole; it turns
        lda frame
        and #8
        beq :+
        lda #9
:       clc
        adc ftab,x
        sta tmpi2
        ldx #0
        .repeat 6, s
        lda tmpi2
        clc
        adc #s
        sta FILMSCREEN + $3fa + s
        .endrepeat
        lda hx                          ; halves
        .repeat 3, s
        pha
        asl
        sta $d004 + 2 * s
        sta $d00a + 2 * s
        bcc :+
        lda $d010
        ora #(4 | 32) << s
        sta $d010
:       pla
        clc
        adc #12
        .endrepeat
        lda hy
        sta $d005
        sta $d007
        sta $d009
        clc
        adc #21
        sta $d00b
        sta $d00d
        sta $d00f
        clc
        adc #21
        sta split
        sec
        sbc #16
        sta fline + 1
        lda hole_ink_now
        .repeat 6, s
        sta $d029 + s
        .endrepeat
hole_there: lda fd_p                    ; the dragon
        sta FILMSCREEN + $3f8
        clc
        adc #1
        sta FILMSCREEN + $3f9
        lda fd_x
        asl
        sta $d000
        bcc :+
        lda $d010
        ora #1
        sta $d010
:       lda fd_x
        clc
        adc #12
        asl
        sta $d002
        bcc :+
        lda $d010
        ora #2
        sta $d010
:       lda fd_y
        sta $d001
        sta $d003
        lda #5
        sta $d027
        sta $d028
        lda #0
        ldx hon
        beq :+
        ldx film
        lda hole_on,x
:       ldx fd_p
        beq :+
        ora #1
        ldx fd_two
        beq :+
        ora #2
:       sta $d015
        next_film
        inc tick
        jmp out
hole_ink_now: .byte 8
hole_on:   .byte 0, $fc, $1c, $9c, $8c   ; which sprites; from kind 2 on: coarse, fine, small
hole_many: .byte 0, $ff, $ff, $03, $03   ; which in many colours
hole_two:  .byte 0, 0, 0, $80, $80       ; which twice as big: the black behind the light
hole_new:                               ; A = film
        tax
        lda hole_many,x
        sta $d01c
        lda hole_two,x
        sta $d017
        sta $d01d
        lda frame                       ; its phase: eight frames each
        lsr
        lsr
        lsr
        and #3
        cpx #2
        bne :+
        cmp #3                          ; the coarse one has three
        bne :+
        lda #1
:       tay
        lda #FILM_HOLE
        cpy #0
        beq :++
:       clc
        adc hole_step-2,x
        dey
        bne :-
:       sta FILMSCREEN + $3fa
        clc
        adc #1
        sta FILMSCREEN + $3fb
        adc #1
        sta FILMSCREEN + $3fc
        cpx #4
        beq :+
        adc #1
:       sta tmpi2
        clc
        adc #1
        sta tmpi2+1
        lda hole_black-2,x
        sta FILMSCREEN + $3ff
        lda #0
        sta $d02e
        txa                             ; colours: 6 for each kind
        asl
        clc
        adc hole_x3-2,x
        tay
        lda hole_colours,y
        sta $d029
        lda hole_colours+1,y
        sta $d02a
        lda hole_colours+2,y
        sta $d02b
        lda hole_colours+3,y
        sta hole_low0+1
        lda hole_colours+4,y
        sta hole_low1+1
        lda hole_colours+5,y
        sta hole_low2+1
        lda hx
        asl
        sta $d004
        lda #0
        rol
        asl
        asl
        sta tmpi
        lda hx
        clc
        adc #12
        asl
        sta $d006
        lda #0
        rol
        asl
        asl
        asl
        ora tmpi
        sta tmpi
        lda hx
        clc
        adc #24
        asl
        sta $d008
        lda #0
        rol
        asl
        asl
        asl
        asl
        ora tmpi
        sta tmpi
        lda hx
        clc
        adc hole_bx-2,x
        asl
        sta $d00e
        bcc :+
        lda #$80
        ora tmpi
        sta tmpi
:       lda tmpi
        sta $d010
        lda hy
        sta $d005
        sta $d007
        sta $d009
        sta $d00f
        clc
        adc #21
        sta split
        sec
        sbc #4
        sta fline + 1
        jmp hole_there
hole_step: .byte 6, 6, 4
hole_x3:   .byte 256 - 4, 0, 4             ; 6 * (kind - 2) - 2 * kind

.segment "CODE"
HOLECELLS: .incbin "holecells.bin"
.segment "EVENTS"
.include "tables.inc"
.segment "CHARS"
        .incbin "chars.bin"
.segment "PICS"
        .incbin "sprites.bin"
PLANET_BITS: .incbin "planet-bits.bin"
PLANET_SCREEN: .incbin "planet-screen.bin"
PLANET_COLOURS: .incbin "planet-colours.bin"
