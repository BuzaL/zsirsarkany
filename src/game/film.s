; ---------------------------------------------------------------------------
; A lap is complete: a film (endings/) comes behind the table of the round. While the table is on the screen, disk.s loads
; the film loader (src/film/kernel.s); a button starts that instead of the next round. It loads the film, and then this
; program again. What must not get lost lies in the "bundle" meanwhile (docs/BEFEJEZES.md); the language, the table and what the
; disk's loader hands over look there as after the first start, the rest is kept_list (src/film/film.inc).
; No film: on tape, with a drive that needs a KERNAL that takes its time, or when the disk is not there any more.
; ---------------------------------------------------------------------------
.include "../film/film.inc"
.segment "TITLES"                       ; (not cleared at the start)
language_no:  .res 1                    ; its number in the Makefile's list
lap_rocks:    .res 2                    ; since the lap has begun, see film_rocks
lap_falls:    .res 1
lap_grease:   .res 2

.import ws_left
.macro no_weapon                        ; the player goes on, but the film's program comes over the sounds of the weapons (sound.s): not one more call
        lda #0
        sta shots
        sta ws_left
.endmacro
.ifdef CART
.segment "CODE"
.proc film_go                           ; the button behind the table of a round that has been survived. Everything is in the ROM
        lda stage
        cmp #VORTEX
        beq :+
        jmp quiet_start
:       jsr cart_record                 ; the settings and the scores
        lda #ITEM_FILM
        ldx #<FILM_KERNEL
        ldy #>FILM_KERNEL
        jsr cart_fetch
        no_weapon
        jmp FILM_KERNEL
.endproc
.proc first_screen                      ; the end of the start: the opening picture, or the next round after a film
        ldx #4
        lda #0
:       sta lap_rocks,x
        dex
        bpl :-
        lda FILM_KEPT_ROM
        cmp #FILM_MARK
        beq :+
        jmp picture_open
:       inx                             ; (0)
        stx FILM_KEPT_ROM               ; only once
        inx
.ifdef FILM_KEYS
        jmp picture_open                ; (no round goes on)
.endif
        ldy #0
entry_: lda list,y
        sta p
        lda list + 1,y
        sta p+1
        lda list + 2,y
        sta count
        tya
        pha
        ldy #0
:       lda FILM_KEPT_ROM,x
        sta (p),y
        inx
        iny
        cpy count
        bne :-
        pla
        clc
        adc #3
        tay
        cpy #KEPT_ENTRIES_ROM * 3
        bne entry_
        inc round
        jmp no_menu
list:   kept_list_rom
.endproc
.elseif .not .defined(TAPE)
.segment "LATE"
.proc film_want                         ; this round has been survived
        lda stage                       ; behind the last stage the film, behind the one before it the last stage
        ldx #FILE_FILM
        cmp #VORTEX
        beq :+
        ldx #FILE_VORTEX
        cmp #VORTEX - 1
        bne out
:       stx disk_want
        txa
        ldx disk_fast
        beq out
        jmp disk_fetch
out:    rts
.endproc
.segment "LATE"
.proc film_go                           ; the button behind the table of a round that has been survived
        lda disk_have
        cmp #FILE_FILM
        beq go
        lda disk_missing                ; no disk: no film
        bne no_film
        lda disk_state                  ; it is still coming
        bne out
no_film: jmp quiet_start
go:     lda #$4c                        ; it begins with two jumps, else it is another file (somebody has copied the files to
        cmp FILM_KERNEL                 ; another disk, and next_file is wrong there)
        bne no_film
        cmp FILM_KERNEL + 3
        bne no_film
        no_weapon
        jmp FILM_KERNEL                 ; (which goes on with quiet_start if there is no film)
out:    rts
.endproc

.segment "BOOT2"
film_box:     .res 25
.proc film_stash                        ; at the start, before the variables of pages 2 and 3 are cleared. Keeps A
        pha
        ldx #15
:       lda FILM_KEPT_1,x
        sta film_box,x
        dex
        bpl :-
        ldx #8
:       lda FILM_KEPT_2,x
        sta film_box + 16,x
        dex
        bpl :-
        lda KEPT_LANGUAGE
        sta language_no
        lda KEPT_PLACE                  ; (after a film the right one follows from film_box)
        sta saved_place
        ldx #4
        lda #0
:       sta lap_rocks,x
        dex
        bpl :-
        pla
        jmp take_save
.endproc
.proc first_screen                      ; the end of the start: the opening picture, or the next round after a film
        lda film_box
        cmp #FILM_MARK
        bne picture
        lda film_box + 1
        cmp #FILM_MARK2
        bne picture
        ldx #NOTHING                    ; the opening picture has not come this time
        stx disk_have
        ldx #2
        ldy #0
entry_: lda list,y
        sta p
        lda list + 1,y
        sta p+1
        lda list + 2,y
        sta count
        tya
        pha
        ldy #0
:       lda film_box,x
        sta (p),y
        inx
        iny
        cpy count
        bne :-
        pla
        clc
        adc #3
        tay
        cpy #KEPT_ENTRIES * 3
        bne entry_
        inc round
        jmp no_menu
picture: lda #<$d020
        sta unpack::stripes + 1
        jmp picture_open
list:   kept_list
.endproc
.endif
.if .not (.defined(TAPE) .and (.not .defined(CART)))
.ifdef CART
.segment "CODE"                         ; (a language has been unpacked over BOOT2)
.else
.segment "BOOT2"
.endif
.proc no_menu                           ; what the menu does for a game that begins there (menu_open)
        ldx #0
        jsr copy_sets
        stx $7fff
        txa                             ; what the film has left there must not be seen when the screen is switched on,
        jsr fill_screen                 ; nor the characters themselves: $d018 is 0 until the first frame is complete
        lda #((SCREEN & $3c00) >> 6)
        sta $d018
        lda #$c8
        sta $d016
        jsr hud_clear
        lda #$ff
        sta split_colour
        sta sprites_low
        sta sprites_top
        lda #$1b
        sta screen_mode
        jmp play_start
.endproc
.endif
