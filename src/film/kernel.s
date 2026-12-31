; ---------------------------------------------------------------------------
; The film loader. A lap is complete: the game (src/game/film.s) has loaded this file to $E000 while the table of the round was on
; the screen, and jumps here. It keeps what the game will need again, loads the film and starts it. When the film is over, its reader
; in page 2 brings this file back, and it loads the game. docs/BEFEJEZES.md
;
; Both are unpacked while they come: "getbyte" gives the unpacker the next byte, block after block, and the drive looks for the
; next block while the last one is being unpacked. So nothing has to wait in memory, and there is no pause behind the loading.
; A film may ask for another one behind it, with the digit of its name in film_skip: then the reader brings this file back, and "chain" loads
; that one instead of the game.
; Meanwhile the interrupts play the game's music, move the stars and let the dragon fly along at the end of the bar.
;
; Three places to load from:
;   the program that the fast loader has left in the drive (src/drive1541.s). It sends the blocks in the order of the file
;   a KERNAL that loads in no time (an emulator that answers LOAD itself: fast = 0). It brings the whole file at once, below $D000
;   the cartridge's ROM (CART)
;
; $E000 this program (its end, the dragon's pictures, moves to $F200 before the screen comes there), $EC00 screen, $F000 characters,
; $F088 variables, $F100 one block
; ---------------------------------------------------------------------------
.include "film.inc"
.include "../filetype.inc"
.include "langfile.inc"
.ifdef CART
.include "film-game-cart.inc"
.include "unlang.inc"
.include "../cart.inc"
ITEM_FILM = CL_ITEMS + 6                ; this file, see src/game/cart.s
ITEM_END = CL_ITEMS + 9                 ; the films in the directory of the ROM, see tools/cart.js
.else
.include "film-game.inc"
.endif
.include "song.inc"
LONG_BITS  = 3
SHORT_BITS = 3
.include "decrunch.inc"
.ifndef CART
.import __OVER_LOAD__, __OVER_SIZE__
.endif
.import __ONCE_LOAD__, __ONCE_SIZE__, __READER_LOAD__, __READER_RUN__, __READER_SIZE__, __TAIL_LOAD__, __TAIL_RUN__, __TAIL_SIZE__
.ifdef CART
.import __ROMREADER_LOAD__, __ROMREADER_RUN__, __ROMREADER_SIZE__, __ROMTAIL_LOAD__, __ROMTAIL_RUN__, __ROMTAIL_SIZE__
.endif
.import __SLOWREADER_LOAD__, __SLOWREADER_RUN__, __SLOWREADER_SIZE__, __SLOWTAIL_LOAD__, __SLOWTAIL_RUN__, __SLOWTAIL_SIZE__
MOVED    = $e010                        ; 256 bytes, see SPRITE_DATA
BUFFER   = $f100                        ; the block: two bytes track and sector of the next one, 254 bytes of the file
SCREEN   = $ec00
CHARS    = $f000
ASIDE    = G_ASIDE                      ; the game's page 2, as long as it can still go on without a film; behind it the VIC
SPRITES  = $f200
SPRITE_1 = (SPRITES - $c000) / 64       ; three tails, the head
SERIAL   = $dd00                        ; bits 0-1 stay 0: the VIC sees $c000-$ffff
CLK_LO   = $10
DATA_LO  = $20
REST     = $ff                          ; command to the drive: motor off
DAMAGED  = $80
FILM_ENTRY = $080d                      ; every film's
TEXT_LONGEST = 768                      ; the texts of a film (tools/filmtext.js)
ENGLISH  = 1                            ; for a language that is not there
.ifdef CART
TEXT_RAW = LANG_RAW                     ; the unpacked language
.else
TEXT_RAW = $5e00                        ; the same; the other ones of LANGUAGES come in front of it, above the music that plays. A film that LOAD brings at
                                        ; once begins behind it, and all films want their texts below it
.assert TEXT_RAW - TOGETHER_FRONT >= $2500 && TEXT_RAW + LANG_RAW_MOST <= $6c00, error, "TEXT_RAW: no room"
.endif
THIS_ONE = $20                          ; and no other sector
SAVE_SIZE = 65                          ; of the file SAVED
TRIES    = 10                           ; damaged blocks until we give up, if we still can
DRAGON_Y = 147                          ; the first line whose sprites take cycles; no burst may lie there
QUIET_1  = DRAGON_Y - 8                 ; from here ... (a burst begins in line 139 at the latest, and only who sees 138 is sure to see 139)
QUIET_2  = DRAGON_Y + 22                ; ... to here none may begin
BAR_ROW  = 13
BAR_COL  = 2
BAR_LEN  = 20
LINE_A   = 295                          ; interrupts: the pictures move, the music plays
LINE_B   = 139                          ; the music once more, just where the dragon's sprites leave no time for a burst
BELOW    = 250                          ; the first line below the picture
STARS    = 16
CH_STAR  = 1                            ; a dot at each of the eight places
CH_BAR   = 9                            ; one to eight dots of the bar

.segment "ZEROPAGE": zeropage           ; the game does not miss these if there is no film after all
ptr:    .res 2
from_at: .res 2                         ; the next block of a file that is in memory already
part:   .res 1
snd:    .res 1
bursts: .res 1
trk:    .res 1                          ; the block that is wanted
sct:    .res 1
bits:   .res 1
place:  .res 1                          ; next byte in the block
ip:     .res 2                          ; for the interrupt
n:      .res 1
.segment "LATER": zeropage
src:    .res 2                          ; (only "decrunch_main" believes in it)
dst:    .res 2
bitbuf: .res 1
from:   .res 2
len:    .res 2
offs:   .res 2
class:  .res 1
rest:   .res 2
flags:  .res 1
head    = G_save_x - 1                  ; 8 bytes: a block's header and what the end of the transfer writes over

.segment "VARS"
offset_width: .res 16
offset_lo:    .res 16
offset_hi:    .res 16
tune_on:  .res 1
which:    .res 1                        ; the next interrupt
beat:     .res 1
goal:     .res 1                        ; length of the bar in dots, where it should be
shown:    .res 1                        ; and where it is
acc:      .res 2
total:    .res 1                        ; blocks of the file
fast:     .res 1
dragons:  .res 1
star_col: .res STARS
star_dot: .res STARS
stack:    .res 1
files     = SCREEN + 1000               ; (cleared with it) track, sector and length of the film, of GAME, of this file, of LANGUAGES and LANGUAGE-LAST
        .assert files + 5 * 3 <= SCREEN + $3f8, error, "there are the sprites' pictures"
digit:    .res 1
sum:      .res 1
colours:  .res 2
vectors:  .res 6
fails:    .res 1
which_text: .res 1                      ; its number in LANGUAGES, 0 for a file of its own
chain:    .res 1                        ; <> 0: the digit of the film that comes behind the last one
homeward: .res 1                        ; 1 = the game is being loaded, not a film
kept_at:  .res 1
entry:    .res 2

.segment "LOADADDR"
        .word FILM_KERNEL
.segment "CODE"
        jmp film_in
        jmp film_out
        .assert * = FILM_KERNEL + 6, lderror, "the reader and the game jump to these two"
        .res MOVED - FILM_KERNEL - 6
SPRITE_DATA: .incbin "film-dragon.bin"  ; the dragon's pictures, until open_screen has put them into their place; then the segment MOVED lies here
        .assert SPRITE_DATA = MOVED, lderror, "MOVED: see cfg/film.cfg"

.proc leave                             ; the loader's part is over
.ifndef CART
        lda fast
        beq @out
        lda trk                         ; the drive may still hold a block that nobody needs
        beq @rest
        jsr receive_again
@rest:  lda #REST
        jsr send
        lda #0
        sta SERIAL
@out:
.endif
        jsr below                       ; (a dragon that is just being drawn would go on with other dots)
        sei
        lda #0
        sta $d01a
        sta $d015
        sta $d418
        lda #$0b
        sta $d011
        inc $d019
        rts
.endproc

.proc classes                           ; 48 bytes: the widths of the offset classes and where each begins
        ldx #0
:       jsr getbyte
        sta offset_width,x
        inx
        cpx #48
        bne :-
        rts
.endproc

.proc skip                              ; A + 256 * X bytes
        sta rest
        stx rest + 1
next:   lda rest
        ora rest + 1
        beq out
        lda rest
        bne :+
        dec rest + 1
:       dec rest
        jsr getbyte
        jmp next
out:    rts
.endproc

.proc getbyte                           ; the next byte of the file to A; Y = 0; keeps X and the carry
        ldy place
        lda BUFFER,y
        ldy #0
        inc place
        beq more
        rts
more:   php                             ; that was the last one of its block
        pha
        txa
        pha
        lda $01
        pha
        lda #$35
        sta $01
        jsr next_block
        pla
        sta $01
        pla
        tax
        pla
        plp
        ldy #0
        rts
.endproc

.proc unpack                            ; to dst; the RAM is visible everywhere, only "more" and the interrupts need the chips
        lda #$80
        sta bitbuf
go_on:  lda #$34                        ; (another one behind it)
        sta $01
        ldy #0
        decrunch_main
finish: lda #$35
        sta $01
        rts
        decrunch_subs
copy_literals:                          ; len bytes of the file
        lda len
        beq chunk
        inc len + 1                     ; (counts to 0 twice)
chunk:  ldx place                       ; what there is of it in this block
        ldy #0
:       lda BUFFER,x
        sta (dst),y
        iny
        inx
        beq block
        dec len
        bne :-
        dec len + 1
        bne :-
        stx place
        jsr advance
        jmp over_
block:  jsr advance
        jsr getbyte::more
        dec len
        bne chunk
        dec len + 1
        bne chunk
over_:  lda src                         ; (what decrunch_main expects)
        sta from
        lda src + 1
        sta from + 1
        rts
advance: tya
        ldy #0
        clc
        adc dst
        sta dst
        bcc :+
        inc dst + 1
:       rts
.endproc

.ifdef CART
.proc next_block
        lda #2
        sta place
        jmp memory_block
.endproc
.else
.proc next_block
        lda #2
        sta place
        lda fast
        beq slow
        lda trk
        beq out                         ; there is no other one
:       jsr receive_again
        bcc fast_block
        lda #2                          ; the drive cannot read it: red border, and once more, for ever
        sta $d020
        bne :-                          ; always
slow:   jmp memory_block
out:    rts
.endproc

.proc receive_again                     ; a few times
        lda #TRIES
        sta fails
again:  jsr receive
        bcc :+
        lda part                        ; nothing has come at all: no disk
        beq :+
        lda #DAMAGED | THIS_ONE
        jsr ask
        dec fails
        bne again
        sec
:       rts
.endproc

.proc fast_block                        ; the block has come: ask for the next one at once
        lda #0
        sta $d020
        lda BUFFER
        sta trk
        beq :+
        lda BUFFER + 1
        sta sct
        lda #THIS_ONE
        jsr ask
:
.endproc                                ; falls through
.endif
.proc progress                          ; one block more: the bar
        lda acc
        clc
        adc #BAR_LEN * 8
        sta acc
        bcc :+
        inc acc + 1
:       lda acc
        cmp total
        lda acc + 1
        sbc #0
        bcc out
        lda acc
        sbc total
        sta acc
        bcs :+
        dec acc + 1
:       lda goal
        cmp #BAR_LEN * 8
        beq out
        inc goal
        bne :--
out:    clc
        rts
.endproc

.ifdef CART
.proc memory_block
        ldx #2
        jsr rom_read
        jmp progress
.endproc
.else
.proc memory_block
        ldy #2
        lda from_at                     ; (the file's first byte belongs to place 2)
        sec
        sbc #2
        sta ptr
        lda from_at + 1
        sbc #0
        sta ptr + 1
        lda $01                         ; (GAME lies behind the chips, too)
        pha
        lda #$34
        sta $01
:       lda (ptr),y
        sta BUFFER,y
        iny
        bne :-
        pla
        sta $01
        lda from_at
        clc
        adc #254
        sta from_at
        bcc :+
        inc from_at + 1
:       jmp progress
.endproc
.endif

.ifndef CART
.proc open_file                         ; file X of "files": its first block, and the address in front is skipped
        lda files,x
        sta trk
        lda files + 1,x
        sta sct
        lda files + 2,x
        sta total
.endproc                                ; falls through
.proc open_block                        ; the same for the file that begins at trk, sct
        lda #THIS_ONE
        jsr ask
        lda #4
        sta place
        jsr receive_again
        bcs :+
        jmp fast_block
:       rts
.endproc

.endif
; ================================================================ a film is over: back into the game, or another film
.proc film_out
        sei
.ifndef CART
        lda HANDOVER_AT + 11            ; "B": our program is in the drive
        eor #'F'
.else
        lda #0
.endif
        sta fast
        ldx film_skip
        cpx #'2'
        bcs :+
        ldx #0
:       stx chain
        txa
        beq @here
.ifndef CART
        bmi @all
        lda fast                        ; the reader has brought only what the way back needs. The rest, too: it is still at the right block
        beq @all
        txa
        ora #$80
        sta film_skip
        lda #>(__OVER_LOAD__ + __OVER_SIZE__ + 255)
        sta enough + 1
        jmp fetch
@all:   txa
        and #$7f
        sta chain
.endif
        lda #2
        sta film_skip
@here:
        lda #1
        sta homeward
        lda film_players
        sta dragons
        ldx #1
:       lda film_colours,x
        sta colours,x
        dex
        bpl :-
        ldx #0
        stx dst + 1
        stx tune_on
        stx ptr
        lda chain                       ; on the way home the music has to wait for the game's own, "from_disk"
        beq screen
        cmp #'4'                        ; the arrival's tune is still being played, by an interrupt of its own (hand_over, endings/a1/a1.s): it goes on
        beq goes_on
        lda #>FILM_MUSIC + 1            ; has the film left the music alone? (Its first page holds two bytes that the player changes)
        sta ptr + 1
        txa
        sta G_which_part + 1            ; (and here is one more)
        tay
.ifndef CART
FAST_IS = 'B' ^ 'F'                     ; what film_out has made of the letter
        lda fast                        ; 0: the KERNAL loads with the interrupt off, a tune would be cut off after its first note. Then the sum is wrong
.else
FAST_IS = 0
.endif
add:    clc
        adc (ptr),y
        iny
        bne :+
        inc ptr + 1
:       cpy #<FILM_MUSIC_END
        bne add
        ldx ptr + 1
        cpx #>FILM_MUSIC_END
        bne add
        cmp #<(MUSIC_SUM + FAST_IS)
        bne screen
        lda #MUSIC_MENU
        jsr G_music_part
goes_on: inc tune_on
        cli
screen: jsr open_screen
        lda chain
        beq home
        jmp chain_in
.ifndef CART
home:   ldx #5
:       lda way_back,x
        sta files + 3,x
        dex
        bpl :-
        lda fast
        bne from_disk
        sei                             ; all of it at once, to its own address; the interrupts need what the KERNAL covers
        lda #0
        sta tune_on                     ; (it comes over the music)
        sta $d418
again:  ldx #name_game - names
        jsr load_named
        bcs again
        cli
        ldx #47
:       lda $0801 + PACKED_CLASSES - 2,x
        sta offset_width,x
        dex
        bpl :-
        lda #$34                        ; the packed bytes move up, so that they end where this program begins
        sta $01
        ldx #>(PACKED_SIZE + 255)
        ldy #0
move:   dey
get:    lda $0801 + PACKED_BYTES - 2 + PACKED_SIZE - 256,y
put_:   sta FILM_KERNEL - 256,y
        tya
        bne move
        dec get + 2
        dec put_ + 2
        dex
        bne move
        lda #$35
        sta $01
        lda #<(FILM_KERNEL - PACKED_SIZE)
        sta from_at
        lda #>(FILM_KERNEL - PACKED_SIZE)
        sta from_at + 1
        lda #GAME_BLOCKS
        sta total
        lda #2
        sta place
        jsr memory_block
        jmp here
from_disk:
        dec tune_on                     ; $ff: it begins as soon as GAME has brought it, "tune". The film's has other levels (tools/film.js)
        ldx #3
        jsr open_file
        lda #GAME_BLOCKS                ; (behind them there is something that is not needed now)
        sta total
        lda #<(PACKED_CLASSES - 2)
        ldx #>(PACKED_CLASSES - 2)
        jsr skip
        jsr classes
        lda #<(PACKED_BYTES - PACKED_CLASSES - 48)
        ldx #>(PACKED_BYTES - PACKED_CLASSES - 48)
        jsr skip
here:   lda #<$0801
        sta dst
        lda #>$0801
        sta dst + 1
        jsr unpack
        jsr leave
        ldx #$ff
        txs
        lda G_device_again
        ldy fast
        bne :+
        lda slow_device + 1
:       sta $ba
        jmp $080d
.else
home:   jmp over                        ; (the next film is always there)
.endif
.endproc
; ================================================================ what is to be seen
.proc open_screen
        jsr below
        lda #$0b
        sta $d011
        lda #0
        sta $d015
        sta $d017
        sta $d01b
        sta $d01d
        sta $d020
        sta $d021
        sta $d010
        sta goal
        sta shown
        sta acc
        sta acc + 1
        ldx #0
:       lda SPRITE_DATA,x               ; (their place becomes the screen)
        sta SPRITES,x
.ifndef CART
        lda __OVER_LOAD__,x             ; (on the way home nobody needs what comes here)
        sta MOVED,x
.endif
        inx
        bne :-
        txa
:
        sta SCREEN,x
        sta SCREEN + $100,x
        sta SCREEN + $200,x
        sta SCREEN + $2ee,x             ; (and "languages")
        inx
        bne :-
        ldy #0                          ; stars at eight places, the bar
        ldx #7
        lda #0
:       sta CHARS,y
        iny
        cpy #CH_BAR*8 + 64
        bne :-
:       txa
        asl
        asl
        asl
        tay
        lda dots,x
        sta CHARS + CH_STAR*8 + 3,y
        lda filled,x
        sta CHARS + CH_BAR*8 + 2,y
        sta CHARS + CH_BAR*8 + 3,y
        sta CHARS + CH_BAR*8 + 4,y
        sta CHARS + CH_BAR*8 + 5,y
        dex
        bpl :-
        ldx #STARS - 1
star:   lda star_first,x
        sta star_col,x
        and #7
        sta star_dot,x
        lda row_lo,x
        sta ptr
        lda row_hi,x
        clc
        adc #>($d800 - SCREEN)
        sta ptr + 1
        txa
        and #3
        tay
        lda star_ink,y
        ldy #39
:       sta (ptr),y
        dey
        bpl :-
        dex
        bpl star
        ldx #BAR_LEN - 1
:       lda flame,x
        sta $d800 + BAR_ROW*40 + BAR_COL,x
        dex
        bpl :-
        ldx #7                          ; the dragons: tail and head each
        lda #DRAGON_Y
:       sta $d000,x
        dex
        dex
        bpl :-
        lda colours
        sta $d027
        sta $d028
        lda colours + 1
        sta $d029
        sta $d02a
        lda #11
        sta $d025
        lda #1
        sta $d026
        lda #$ff
        sta $d01c
        lda #SPRITE_1 + 3
        sta SCREEN + $3f9
        sta SCREEN + $3fb
        jsr fly
        lda SERIAL
        and #$fc
        sta SERIAL
        lda $dd02
        ora #3
        sta $dd02
        lda #$bc                        ; screen $ec00, characters $f000
        sta $d018
        lda #8
        sta $d016
        ldx dragons
        lda places - 1,x
        sta $d015
        jsr below
.endproc                                ; falls through
.proc irq_on
        sei                             ; (the arrival's interrupt may still be at work)
        lda #<irq
        sta $fffe
        lda #<nothing
        sta $fffa
        lda #>irq
        sta $ffff
        sta $fffb
        .assert >irq = >nothing, lderror, "irq and nothing: not in one page"
        lda #$7f
        sta $dc0d
        lda $dc0d
        lda #0
        sta which
        lda #<LINE_A
        sta $d012
        lda #$9b                        ; (and here the screen is on)
        sta $d011
        lda #1
        sta $d01a
        sta $d019
        cli
        rts
.endproc
.proc below                             ; wait for the lines below the picture
:       lda $d012
        cmp #BELOW
        bcc :-
        rts
.endproc
nothing: rti

.proc irq
        pha
        txa
        pha
        tya
        pha
        lda $01
        pha
        lda #$35
        sta $01
        lda which                       ; (next_line tells the VIC that we have come)
        eor #1
        sta which
        beq second
        lda #LINE_B
        ldx #$1b
        jsr next_line
        jsr stars
        jsr fly
        jmp tune
second: lda #<LINE_A
        ldx #$9b
        jsr next_line
tune:   lda tune_on
        beq :+
        lda homeward
        beq play
        lda dst + 1
        cmp #$bf
        bcs quiet                       ; the game's file is close to the music's variables: silence
        ldx tune_on
        bpl play
        cmp #>FILM_MUSIC_END + 1        ; is it there?
        bcc :+
        lda #1
        sta tune_on
        lda #MUSIC_MENU
        jsr G_music_part
        jmp :+
quiet:  lda #0
        sta tune_on
        sta $d418
        beq :+
play:   jsr G_music_play
:
done:   pla
        sta $01
        pla
        tay
        pla
        tax
        pla
        rti
.endproc

.proc next_line
        sta $d012
        stx $d011
        lda #1
        sta $d019
        rts
.endproc

.proc stars                             ; every second one of them in each frame
        inc beat
        lda beat
        and #1
        ora #STARS - 2
        tax
next:   lda row_lo,x
        sta ip
        lda row_hi,x
        sta ip + 1
        ldy star_col,x
        lda #0
        sta (ip),y
        txa                             ; four speeds
        lsr
        and #3
        clc
        adc #1
        adc star_dot,x
        cmp #8
        bcc :+
        sbc #8
        dec star_col,x
        bpl :+
        pha
        lda #39
        sta star_col,x
        pla
:       sta star_dot,x
        ldy star_col,x
        clc
        adc #CH_STAR
        sta (ip),y
        dex
        dex
        bpl next
        rts
.endproc

.proc fly                               ; the bar grows, the dragon keeps in front of it
        ldx shown
        cpx goal
        beq still
        inc shown
        txa
        lsr
        lsr
        lsr
        tay
        txa
        and #7
        clc
        adc #CH_BAR
        sta SCREEN + BAR_ROW*40 + BAR_COL,y
still:  ldx #3
        ldy #6
        lda #0
        sta part_msb + 1
one:    lda shown
        clc
        adc ahead,x
        sta $d000,y
        rol part_msb + 1
        dey
        dey
        dex
        bpl one
part_msb: lda #0
        sta $d010
        lda beat                        ; the wings
        lsr
        lsr
        lsr
        and #3
        tax
        lda wing,x
        sta SCREEN + $3f8
        lda wing + 1,x
        sta SCREEN + $3fa
        rts
.endproc
.segment "RODATA"
dots:       .byte $01, $02, $04, $08, $10, $20, $40, $80    ; they fly to the left
filled:     .byte $80, $c0, $e0, $f0, $f8, $fc, $fe, $ff
places:     .byte $03, $0f
wing:       .byte SPRITE_1, SPRITE_1 + 1, SPRITE_1 + 2, SPRITE_1 + 1, SPRITE_1
AHEAD = 24 + BAR_COL * 8 - 3
ahead:      .byte AHEAD, AHEAD + 24, AHEAD + 54, AHEAD + 78
flame:      .byte 9, 9, 9, 9, 2, 2, 2, 2, 2, 8, 8, 8, 8, 8, 10, 10, 7, 7, 7, 7
star_ink:   .byte 11, 12, 15, 1
star_first: .byte 3, 30, 17, 9, 36, 22, 12, 28, 6, 33, 19, 25, 1, 14, 38, 21
.macro star_rows f
        f SCREEN + 40*0, SCREEN + 40*2, SCREEN + 40*3, SCREEN + 40*5, SCREEN + 40*6, SCREEN + 40*8, SCREEN + 40*9, SCREEN + 40*11, SCREEN + 40*15, SCREEN + 40*16, SCREEN + 40*18, SCREEN + 40*19, SCREEN + 40*20, SCREEN + 40*22, SCREEN + 40*23, SCREEN + 40*24
.endmacro
row_lo:     star_rows .lobytes
row_hi:     star_rows .hibytes

.ifndef CART
.segment "CODE"
.proc load_named                        ; the file with this name (names + X), by the KERNAL. Carry set: not there. Y = 0
        ldy #0
:       lda names,x                     ; (the KERNAL's ROM lies over it)
        beq :+
        sta slow_buffer,y
        inx
        iny
        bne :-
:       lda #','
        sta slow_buffer,y
        lda #'S'
        sta slow_buffer + 1,y
        .assert FILE_TYPE = $81, error, "SEQ files, please"
        iny
        iny
        tya
        ldx #<slow_buffer
        jmp slow_load
.endproc
.segment "RODATA"
names:                                  ; "directory" looks for the first five
name_film:  .byte "FILM-"
name_digit: .byte "1", 0
name_game:  .byte "GAME", 0, "FILM LOADER", 0
name_first: .byte "LANGUAGES", 0
name_last:  .byte "LANGUAGE-LAST", 0
name_own:   .byte "LANGUAGE-", 0, 0, 0, 0, 0, 0
.endif
; Up to here the way back needs this file: it does not load the rest again (FILM_HALF)
HALF_END:
.segment "EARLY"
.proc film_in
        sei
        tsx
        stx stack
        ldx #0                          ; page 2 aside: if there is no film, the game goes on with it
:       lda $0200,x
        sta ASIDE,x
        inx
        bne :-
        ldx #$2e
:       lda $d000,x
        sta ASIDE + $100,x
        dex
        bpl :-
        ldx #3
:       lda $fffa,x
        sta vectors,x
        lda $fffc,x                     ; (two of them mean nothing)
        sta vectors + 2,x
        dex
        bpl :-
        lda G_set_players               ; the dragons
        sta dragons
        inc dragons
        ldx #1
:       ldy G_set_players + 1,x
        lda G_dragon_colours,y
        sta colours,x
        dex
        bpl :-
.ifdef CART
        lda #0
        sta fast
        ldx #<(__ROMREADER_SIZE__)
:       lda __ROMREADER_LOAD__ - 1,x
        sta __ROMREADER_RUN__ - 1,x
        dex
        bne :-
.else
        lda G_disk_alive
        sta fast
        bne @fast
        ldx #4                          ; the letters of the language's file: SLOWTAIL comes over them. (Here nobody goes back to the game)
:       lda G_disk_known,x
        sta HANDOVER_AT,x
        dex
        bpl :-
        ldx #<(__SLOWREADER_SIZE__)     ; (before the screen comes to where they lie)
:       lda __SLOWREADER_LOAD__ - 1,x
        sta __SLOWREADER_RUN__ - 1,x
        dex
        bne :-
        ldx #<(__SLOWTAIL_SIZE__)
:       lda __SLOWTAIL_LOAD__ - 1,x
        sta __SLOWTAIL_RUN__ - 1,x
        dex
        bne :-
        beq @there                      ; always
@fast:  jsr take_reader
@there:
.endif
        ldx #0
        stx homeward
        inx
        stx tune_on
.ifndef CART
        lda fast
        beq @other
.endif
        lda G_lap                       ; the last film: from here on the menu's tune. The arrival goes on with it ("wait_bar", ev_part in endings/a1/a1.s)
:       cmp #3
        bcc :+
        sbc #3
        bcs :-
:       cmp #2
        bne @other
        lda #MUSIC_MENU
        jsr G_music_part
@other: jmp film_in_2
.endproc
.segment "ONCE"
        .assert __ONCE_LOAD__ + __ONCE_SIZE__ <= SCREEN, lderror, "too long: the screen comes there while it is still needed"
; ================================================================ from the game
.ifdef CART
.proc film_in_2                         ; nothing can go wrong here
        jsr open_screen
        jsr pack_up
        lda #ITEM_FILM                  ; where this file is: it has to come back when another film follows
        jsr rom_line
        lda from_at
        sta kernel_copy + 1
        lda from_at + 1
        sta kernel_copy + 2
        lda rom_bank
        sta kernel_bank
        jsr texts_from_rom
        lda G_lap                       ; laps: A3, A1, the last film, A3 ...
:       cmp #3
        bcc :+
        sbc #3
        bcs :-
:       adc #'1'
open:   sta digit
        clc
        adc #ITEM_END - '1'
        jsr rom_line
        jsr rom_first
        jmp show
.endproc
.proc rom_line                          ; line A of the directory: from_at, rom_bank, total (Z: 0)
        asl
        asl
        sta from_at
        lda #$80
        adc #0
        sta from_at + 1
        lda #0
        sta rom_bank
at:     ldx #$fc                        ; the line that from_at points to
        jsr rom_read
        lda BUFFER + $fc
        sta from_at
        lda BUFFER + $fd
        sta from_at + 1
        lda BUFFER + $fe
        sta rom_bank
        lda BUFFER + $ff                ; blocks
        sta total
        rts
.endproc
.proc rom_first                         ; the first block of the file at from_at
        lda #4                          ; (here the file has its address)
        sta place
        jmp memory_block
.endproc
.proc texts_from_rom
        lda #ITEM_END + 4               ; where the languages' files are listed
        jsr rom_line
        lda film_language
        asl
        asl
        sta from_at                     ; (the list begins with a page)
        bcc :+
        inc from_at + 1
:       jsr rom_line::at
        jsr rom_first
        jmp text_take
.endproc
.proc chain_in                          ; the film "chain" behind another one. If it is not there: the game
        lda chain
        clc
        adc #ITEM_END - '1'
        jsr rom_line
        beq :+                          ; (sta total: the flags are still those of its length)
        dec homeward
        jsr texts_from_rom
        lda chain
        jmp film_in_2::open
:       jmp film_out::home
.endproc
.else
.proc film_in_2
        jsr open_screen
        lda fast
        bne :+
        jmp slow_in
:
        lda G_disk_known + 10           ; the disk's ID
        sta disk_id + 1
        lda G_save_device
        sta G_device_again
        lda G_lap                       ; laps: A3, A1, A2, A3 ...
:       cmp #3
        bcc :+
        sbc #3
        bcs :-
:       adc #'1'
look:   sta digit
        sta name_digit
        jsr directory
        bcs no_film
        lda files
        bne :+
        lda digit                       ; not on this disk: the first one, if that is there
        cmp #'1'
        beq no_film
        lda #'1'
        bne look
:       ldx #5
:       lda files + 3,x                 ; the way back
        sta way_back,x
        dex
        bpl :-
        ldx #0
        jsr open_file
        bcs no_film
        jsr pack_up                     ; from here on there is no way back but by loading
go_on:  jsr texts_from_disk
:       jsr forget
        ldx #0
        jsr open_file
        bcs :-
        jmp show

no_film: sei
        lda #0
        sta $d015
        ldx #0
:       lda ASIDE,x
        sta $0200,x
        inx
        bne :-
        ldx #$2e
:       lda ASIDE + $100,x
        cpx #$19                        ; (writing there means something else)
        beq :+
        cpx #$1a
        beq :+
        sta $d000,x
:       dex
        bpl :--
        lda $dd00
        and #$fc
        ora #2
        sta $dd00
        lda $d011
        and #$7f                        ; (bit 7 is the line that the beam is in)
        sta $d011
        ldx #5
:       lda vectors,x
        sta $fffa,x
        dex
        bpl :-
        ldx stack
        txs
        jsr G_chips_again
        jmp G_quiet_start
.endproc

.segment "OVER"
.proc chain_in                          ; the film "chain" behind another one. If it is not there: the game
        sta name_digit
        sta digit
        dec homeward
        lda fast
        beq slow
        lda #<(FILM_KERNEL - 4)         ; the reader changes itself: ready for the end of this film
        sta put + 1
        lda #>(FILM_KERNEL - 4)
        sta put + 2
        lda #>(HALF_END + 255)
        sta enough + 1
        jsr directory
        bcs none
        lda files
        beq none
        jmp film_in_2::go_on
slow:   sei
        sta tune_on                     ; (the file lies over the music's variables)
        sta $d418
        sta $d01a
        jsr texts_by_kernal
        jsr load_film
        bcs :+
        jmp slow_here
:       jsr irq_on
none:   inc homeward
        jmp film_out::home
.endproc
.segment "ONCE"


.proc slow_in                           ; the whole film at once
        jsr pack_up
        sei
        lda #0
        sta $d01a
        sta tune_on                     ; (the KERNAL loads with the interrupt off: the last note would go on and on)
        sta $d418
        lda G_save_device
        sta slow_device + 1
        lda #1
        sta total
        jsr texts_by_kernal
        lda FILM_INFO
        sec
:       sbc #3
        bcs :-
        adc #3                          ; 1, 2, 0
        bne :+
        lda #3
:       ora #'0'
again:  sta digit
        jsr load_film
        bcc :+
        lda digit
        cmp #'1'
        beq none
        lda #'1'
        bne again
none:   jmp FILM_OVER
:
here:   lda $cffe                       ; its last two bytes: where it begins
        sta from_at
        lda $cfff
        sta from_at + 1
        lda #(29000 / 254)
        sta total
        jsr irq_on                      ; (without music: the file lies over its variables)
        lda #2
        sta place
        jsr memory_block
        jmp show
.endproc
slow_here = slow_in::here

.endif

.proc text_take                         ; the file's first block is there
        lda #4 + LANG_HEAD
        sta place
        jsr classes
.ifdef CART
        lda #<TEXT_RAW
        sta dst
        lda #>TEXT_RAW
        sta dst + 1
        jmp unpack
.else
        ldx which_text
        lda #<TEXT_RAW                  ; LANGUAGES: the ones in front of it, too
        sec
        sbc front_lo,x
        sta dst
        lda #>TEXT_RAW
        sbc front_hi,x
        sta dst + 1
        jsr unpack
:       dec which_text
        bmi :+
        jsr unpack::go_on
        jmp :-
:       rts
together_front
.endif
.endproc
; ================================================================ the film's file, see tools/film.js
.proc show
        jsr getbyte
        sta flags
        lsr
        bcs :+
        lda #0                          ; other music comes to its place
        sta tune_on
        sta $d418
:       lsr
        bcs :+
        jmp pieces
:
        jsr getbyte                     ; the texts go there: they have come with the language
        sta dst
        jsr getbyte
        sta dst + 1
        lda digit                       ; "1", "2", "3"
        asl
        tax
        lda TEXT_RAW + TEXTS_AT + 2 - 2 * '1',x
        clc
        adc #<TEXT_RAW
        sta from
        lda TEXT_RAW + TEXTS_AT + 3 - 2 * '1',x
        adc #>TEXT_RAW
        sta from + 1
        ldx #>TEXT_LONGEST
        .assert <TEXT_LONGEST = 0, error, "whole pages"
:       lda (from),y
        sta (dst),y
        iny
        bne :-
        inc from + 1
        inc dst + 1
        dex
        bne :-
pieces: jsr classes                     ; the same for all of them
piece:  jsr getbyte
        sta dst
        jsr getbyte
        sta dst + 1
        ora dst
        beq done
        jsr unpack
        jmp piece
done:   lda #<FILM_ENTRY
        sta entry                       ; (test/film.py waits for that)
        lda #>FILM_ENTRY
        sta entry + 1
        lda film_skip                   ; 2 = our music may go on in this film; 3 if there is none
        beq from_game
        lda tune_on
        bne go
        inc film_skip
from_game: lda digit
        cmp #'3'                        ; the arrival begins with a new bar of the tune
        bne go
        jsr wait_bar
go:
        jsr leave
        jmp FILM_ENTRY
.endproc

; --- the bar of the tune that is being played goes to its end ---
.ifdef CART
.segment "CODE"
.else
.segment "OVER"
.endif
.proc wait_bar
        lda tune_on
        beq out
:       lda G_music_tick
        beq :-
:       lda G_music_tick
        bne :-
out:    rts
.endproc
.segment "ONCE"
.ifndef CART
; --- the language's file (tools/langfile.js): its texts for the films, unpacked to TEXT_RAW. The first languages lie together in LANGUAGES; of the
; others the last one that was chosen is on this side (LANGUAGE-LAST). If it is another one: English.
; This is moved to the place of the dragon's pictures as soon as the screen opens ---
.segment "OVER"
.proc forget                            ; the drive may hold a block that nobody needs
        lda trk
        beq :+
        jmp receive_again
:       rts
.endproc
.proc is_first                          ; carry clear: it lies in LANGUAGES. which_text is right then, else 0
        ldx film_language
        cpx #LANGS_TOGETHER
        bcc :+
        ldx #0
:       stx which_text
        rts
.endproc
.proc texts_from_disk
        jsr is_first
        bcc first
        ldx #12                         ; LANGUAGE-LAST
        jsr try
        beq found
        ldx #ENGLISH
        stx which_text
first:  ldx #9
        jsr try
        lda files + 9
        beq text_none
found:  jmp text_take
try:    stx n
        lda files,x
        beq no
        jsr forget
        ldx n
        jsr open_file
        bcs no
        jsr getbyte                     ; which one is it?
        cmp film_language               ; Z: it is the right one
        rts
no:     lda #1
        rts
.endproc
.proc text_none                         ; no letters, no texts
        lda #0
        tax
:       sta TEXT_RAW + TEXTS_AT,x
        inx
        bne :-
        rts
.endproc
.proc texts_by_kernal
        jsr is_first
        bcc first
        ldx #4                          ; its own file: LANGUAGE- and what the loader has handed over
:       lda HANDOVER_AT,x
        sta name_own + 9,x
        dex
        bpl :-
        ldx #name_own - names
        jsr try
        beq found
        ldx #name_last - names
        jsr try
        beq found
        ldx #ENGLISH
        stx which_text
first:  ldx #name_first - names
        jsr try
        lda n
        beq text_none                   ; not even that one is there
found:  lda #<(LANG_AT - 2)             ; (as if its address were there)
        sta from_at
        lda #>(LANG_AT - 2)
        sta from_at + 1
        jsr memory_block
        jmp text_take
try:    jsr load_named
        lda #0
        sta n
        bcs no
        inc n
        lda LANG_AT
        cmp film_language
        rts
no:     lda #1
        rts
.endproc
.segment "ONCE"
.proc load_film                         ; FILM- and the digit, by the KERNAL
        lda digit
        sta name_digit
        ldx #name_film - names
        jmp load_named
.endproc
; --- the directory: films, GAME, this file and those of the languages --- carry set: the drive does not answer
.proc directory
        lda #0
        sta files
        sta files + 3
        lda #18
        sta trk
        lda #1
        sta sct
sector: lda #THIS_ONE
        jsr ask
        jsr receive_again
        bcs out
        lda #0                          ; its eight entries
entry_: sta place
        tay
        lda BUFFER + 2,y
        cmp #FILE_TYPE
        bne next
        ldx #0                          ; the names; n: three bytes for each file
        stx n
name:   ldy place
:       lda names,x
        beq ends
        cmp BUFFER + 5,y
        bne other
        iny
        inx
        bne :-                          ; always
ends:   lda BUFFER + 5,y
        cmp #$a0
        bne other
        ldy place
        ldx n
        lda BUFFER + 3,y
        sta files,x
        lda BUFFER + 4,y
        sta files + 1,x
        lda BUFFER + 30,y
        sta files + 2,x
        bcs next                        ; always
other:  lda names,x                     ; to the next name
        beq :+
        inx
        bne other
:       inx
        lda n
        clc
        adc #3
        sta n
        cmp #5 * 3
        bne name
next:   lda place
        clc
        adc #32
        bcc entry_
        lda BUFFER + 1
        sta sct
        lda BUFFER
        sta trk
        beq :+
        jmp sector
:       clc
out:    rts
.endproc


.endif
.ifndef CART
.segment "EARLY"
.proc take_reader
        ldx #0
:       lda __READER_LOAD__,x
        sta __READER_RUN__,x
        inx
        bne :-
        rts
.endproc
.segment "ONCE"

.endif
.proc film_facts                        ; what the film may want to know
        ldx G_lap
        inx
        stx film_lap
        lda dragons
        sta film_players
        ldx #1
:       lda colours,x
        sta film_colours,x
        dex
        bpl :-
        ldx #2
:       lda G_last_name + 6,x           ; the score
        sta film_score,x
        dex
        bpl :-
        ldx #4
:       lda G_lap_rocks,x
        sta film_rocks,x
        dex
        bpl :-
        lda #0
        sta film_skip
        cli
        rts
.endproc
.ifdef CART
; ================================================================ what the game needs again. The rest lies in RECORD already
.proc pack_up
        sei
        tsx                             ; nobody goes back to the game; take the way to our caller along
        lda $0101,x
        tay
        lda $0102,x
        ldx #FILM_STACK
        txs
        pha
        tya
        pha
        ldx #<(__ROMTAIL_SIZE__)        ; (the stack was there)
:       lda __ROMTAIL_LOAD__ - 1,x
        sta __ROMTAIL_RUN__ - 1,x
        dex
        bne :-
        ldy #1                          ; (the mark comes last, when the film is over)
entry_: lda list,x
        sta ptr
        lda list + 1,x
        sta ptr + 1
        lda list + 2,x
        sta n
        sty bits
        ldy #0
:       lda (ptr),y
        sty snd
        ldy bits
        sta FILM_KEPT_ROM,y
        inc bits
        ldy snd
        iny
        cpy n
        bne :-
        ldy bits
        inx
        inx
        inx
        cpx #KEPT_ENTRIES_ROM * 3
        bne entry_
        lda RECORD + REC_LANGUAGE
        sta film_language
        jmp film_facts
round       = G_round
hp          = G_hp
bombs       = G_bombs
last_name   = G_last_name
unsaved     = G_unsaved
list:   kept_list_rom
.endproc
.else
; ================================================================ what the game needs again
.proc pack_up
        sei
        lda fast                        ; --- what the disk's loader hands over: first, because the stack comes there ---
        beq @slow
        ldx #10
:       lda G_disk_known,x
        sta HANDOVER_AT,x
        dex
        bpl :-
        lda #'B'
        sta HANDOVER_AT + 11
        lda #'G'
        sta HANDOVER_AT + 12
        lda G_disk_file_t
        sta HANDOVER_AT + 13
        lda G_disk_file_t + 1
        sta HANDOVER_AT + 14
        jmp @stack
@slow:  lda #'F'
        sta HANDOVER_AT + 11
@stack:
        tsx                             ; nobody goes back to the game; take the way to our caller along
        lda $0101,x
        tay
        lda $0102,x
        ldx #FILM_STACK
        txs
        pha
        tya
        pha
        ldx #0                          ; --- the numbers of kept_list ---
        stx kept_at
        lda #FILM_MARK
        jsr keep
        lda #FILM_MARK2
        jsr keep
entry_: lda list,x
        sta ptr
        lda list + 1,x
        sta ptr + 1
        lda list + 2,x
        sta n
        ldy #0
:       lda (ptr),y
        jsr keep
        iny
        cpy n
        bne :-
        inx
        inx
        inx
        cpx #KEPT_ENTRIES * 3
        bne entry_
        ldx #47                         ; --- the language ---
:       lda G_name_text,x
        sta $01b0,x
        dex
        bpl :-
        ldx #3
:       lda mark,x
        sta $0300,x
        dex
        bpl :-
        ldx #0                          ; (the texts lie at $0400 as they came)
:       lda $4000 + CH_SLOT*8,x
        sta $0375,x
        inx
        cpx #136
        bne :-
        ldx #LETTER_SLOTS*8 - 136 - 1
:       lda $4000 + CH_SLOT*8 + 136,x
        sta $0304,x
        dex
        bpl :-
        lda G_language_no
        sta KEPT_LANGUAGE
        sta film_language
        ldx #2                          ; --- the saved file ---
:       lda magic,x
        sta $0334,x
        lda G_table + 6,x
        sta $0337,x
        dex
        bpl :-
        ldx #11
:       lda G_custom,x
        sta $033a,x
        dex
        bpl :-
        ldx #17
        jsr check
        sta $0346
        ldx #SAVE_SIZE - 1 - 19 - 1
:       lda G_table,x
        sta $0347,x
        dex
        bpl :-
        ldx #SAVE_SIZE - 2
        jsr check
        sta $0334 + SAVE_SIZE - 1
        lda fast
        beq @info
        ldx #<(__TAIL_SIZE__)           ; the second part of the reader
:       lda __TAIL_LOAD__ - 1,x
        sta __TAIL_RUN__ - 1,x
        dex
        bne :-
@info:  jmp film_facts
keep:   sty bits
        ldy kept_at
        inc kept_at
        cpy #16
        bcs :+
        sta FILM_KEPT_1,y
        ldy bits
        rts
:       sta FILM_KEPT_2 - 16,y
        ldy bits
        rts
check:  lda #$a5                        ; as save_sum
        clc
:       eor $0334,x
        rol
        dex
        bpl :-
        rts
round       = G_round
hp          = G_hp
bombs       = G_bombs
set_players = G_set_players
set_shot    = G_set_shot
last_name   = G_last_name
unsaved     = G_unsaved
list:   kept_list
mark:   language_mark
magic:  .byte "ZS", 12
.endproc

.endif
.ifdef CART
; ================================================================ page 2 in the cartridge version
.segment "ROMREADER"
        sei                             ; a film ends with jmp FILM_OVER
        ldx #FILM_STACK
        txs
        lda film_skip                   ; another film? This file once more, out of the ROM
        cmp #'2'
        bcs :+
        jmp over
:
        lda #$37
        sta $01
        lda kernel_bank
        sta CART_BANK
        ldy #0
        ldx #>(__ONCE_LOAD__ + __ONCE_SIZE__ - FILM_KERNEL + 255)
kernel_copy: lda $8000,y                     ; (what is written there goes to the RAM below the KERNAL)
        sta FILM_KERNEL,y
        iny
        bne kernel_copy
        lda #$35                        ; (behind the arrival the tune goes on)
        sta $01
        cli
        inc kernel_copy + 2
        inc kernel_copy + 5
        sei
        lda #$37
        sta $01
        dex
        bne kernel_copy
        lda #$35
        sta $01
        jmp FILM_KERNEL + 3
kernel_bank: .byte 0
rom_bank: .byte 0
; bytes from bank rom_bank, address from_at, to BUFFER, from place X to the end of the page
.proc rom_read
        ldy #0
slice:  sei
        lda rom_bank
        sta CART_BANK
        lda #$37
        sta $01
:       lda (from_at),y
        sta BUFFER,x
        inc from_at
        bne :+
        inc from_at + 1
        lda from_at + 1
        cmp #>CART_END
        bne :+
        lda #$80
        sta from_at + 1
        inc rom_bank
        lda rom_bank
        sta CART_BANK
:       inx
        txa
        and #63                         ; the interrupts have to wait for 64 bytes only
        bne :--
        lda #$35
        sta $01
        cli
        cpx #0
        bne slice
        rts
.endproc
.segment "ROMTAIL"
; Like the choice of a language in the menu: src/cart.s starts the game, which finds the round and the points in FILM_KEPT_ROM
over:   lda #$37
        sta $01
        ldx #0
        stx $d01a
        stx $d015
        stx $d418
        stx CART_BANK
        lda #$0b
        sta $d011
        lda #FILM_MARK
        sta FILM_KEPT_ROM
:       lda BOOT_ROM,x
        sta BOOT_COLD,x
        lda BOOT_ROM + $100,x
        sta BOOT_COLD + $100,x
        inx
        bne :-
        lda RECORD + REC_LANGUAGE
        ldx RECORD + REC_CONTINENT
        ldy RECORD + REC_LINE
        jmp BOOT_PLAY
.else
; ================================================================ page 2: the reader. It stays while the film runs
.segment "READER"
        sei                             ; a film ends with jmp FILM_OVER
        ldx #FILM_STACK
        txs
        jmp over
way_back: .res 6                        ; track, sector, length of GAME and of the loader's own file
G_device_again: .byte 8

; --- the drive is to look for block trk, sec; A = DAMAGED, THIS_ONE ---
.proc ask
        pha
        lda trk
        jsr send
        pla
        ora sct
        jsr send
        lda #0
        sta SERIAL
        tax                             ; it answers "busy" at once
:       bit SERIAL
        bvc :+
        dex
        bne :-
:       rts
.endproc
.proc send                              ; A to the drive; keeps X; 29 cycles or more from edge to edge
        sta snd
        ldy #8
        lda #0
bit_:   sta part
        asl snd
        bcc :+
        ora #DATA_LO
:       sta SERIAL                      ; the bit, then the edge that makes it valid
        eor #CLK_LO
        sta SERIAL
        and #CLK_LO
        dey
        bne bit_
        rts
.endproc

; --- block trk, sec to BUFFER. Carry set: nothing comes, or always damaged ---
.proc receive
        ldx #0                          ; up to 4 s: motor start, long way of the head
        ldy #0
        lda #7
        sta part
wait:   bit SERIAL
        bvs ready
        inx
        bne wait
        iny
        bne wait
        dec part
        bne wait
        sec
        rts
ready:  ldy #$fb                        ; so the sector's own 256 bytes begin at 0; the header goes round the end
        lda #33
        sta bursts
next:   ldx #DATA_LO
wait_:  cli                             ; between two bursts the interrupts have their turn
        nop
        sei
        lda $d012
        cmp #QUIET_1                    ; not beside the sprites
        bcc :+
        cmp #QUIET_2
        bcc wait_
:       and #7                          ; the badlines are lines 51, 59, ... 243. (The last burst ends in the next badline: that is
        cmp #3                          ; what we have just read, and a second look would be too late)
        beq go
:       lda $d012
        and #7
        cmp #3
        bne :-
go:     lda #0
        stx SERIAL                      ; 0: the drive locks on to these edges
        dec a:bursts
        sta SERIAL                      ; 10
        nop
        nop
        stx SERIAL                      ; 18
        nop
        nop
        sta SERIAL                      ; 26
        lda #$47
        sta bits
        nop
        nop
byte_:  lda SERIAL                      ; 39; 50 cycles for each byte
        lsr
        lsr
        eor SERIAL                      ; + 8
        lsr
        lsr
        dec bits
        bit bits                        ; V until the eighth byte
        eor SERIAL                      ; + 24
        lsr
        lsr
        eor SERIAL                      ; + 32
        sta BUFFER,y
        iny
        nop
        nop
        bvs byte_
        .assert >* = >byte_, error, "the loop must not cross a page"
        lda bursts
        beq all
        cmp #32
        bne next
        ldx #7                          ; the last burst will write over the first three bytes: keep them, and the header
:       dey
        lda BUFFER,y
        sta head,x
        dex
        bpl :-
        ldy #3
        jmp next
all:    cli
        lda BUFFER                      ; the check byte
        pha
        ldx #2
:       lda head + 5,x
        sta BUFFER,x
        dex
        bpl :-
        pla
        ldy #0
:       eor BUFFER,y
        iny
        bne :-
        tax
        bne damaged
        lda trk                         ; the header: 8, check byte, sector, track. The four of them give the disk's ID
        eor sct
        eor head + 1
        eor head
disk_id_: cmp #0
        bne damaged
        clc
        rts
damaged: sec
        rts
.endproc
disk_id = receive::disk_id_

; --- a film is over: this file comes back ---
.segment "TAIL"
over:   lda #$35
        sta $01
        lda #$0b                        ; (without a picture there are no badlines)
        sta $d011
        lda #0
        sta $d01a
        sta $d015
        sta SERIAL
        lda way_back + 3
        sta trk
        lda way_back + 4
        sta sct
fetch:  cli                             ; (behind the arrival the tune goes on)
        lda #THIS_ONE
        jsr ask
        jsr receive
        bcs fetch
        ldy #2
:       lda BUFFER,y
put:    sta FILM_KERNEL - 4,y           ; (two bytes in the block, two more at the beginning of the file)
        iny
        bne :-
        dec put + 1                     ; 254 further
        dec put + 1
        inc put + 2
        lda BUFFER + 1
        sta sct
        lda BUFFER
        sta trk
        lda put + 2
enough: cmp #>(HALF_END + 255)          ; (what comes behind that only for another film)
        bcc fetch
        jmp FILM_KERNEL + 3

; ================================================================ page 2 where the KERNAL loads in no time
.segment "SLOWREADER"
        jmp slow_over
; the file whose name begins at X (in page 2) and has A letters; carry set: not there
slow_load:
        sei
        stx slow_name + 1
        sta slow_length + 1
        ldx #31
:       lda $0314,x                     ; the KERNAL's vectors lie there
        sta slow_kept,x
        dex
        bpl :-
        lda #$37
        sta $01
        jsr $ff8a                       ; RESTOR
        lda #0
        sta $9d                         ; no messages
        lda #1
        ldy #1                          ; to the address in the file
slow_device: ldx #8
        jsr $ffba                       ; SETLFS
slow_length: lda #0
slow_name: ldx #<slow_kernel
        ldy #>slow_kernel
        .assert >slow_kernel = >slow_buffer, error, "both in page 2"
        jsr $ffbd                       ; SETNAM
        lda #0
        jsr $ffd5                       ; LOAD
        sei
        lda #$35
        sta $01
        jmp slow_loaded
slow_kernel: .byte "FILM LOADER", FILE_SUFFIX
SLOW_KERNEL = * - slow_kernel
slow_kept = $02a7                       ; (the KERNAL does not use these)
slow_buffer = slow_kept + 32            ; the longest name: 16 letters
.segment "SLOWTAIL"
slow_loaded:
        ldx #31
:       lda slow_kept,x
        sta $0314,x
        dex
        bpl :-
        rts
slow_over: sei
        ldx #FILM_STACK
        txs
        lda #0
        sta $d01a
        sta $d015
        sta $d418
        lda #$0b
        sta $d011
:
        ldx #<slow_kernel
        lda #SLOW_KERNEL
        jsr slow_load
        bcs :-
        jmp FILM_KERNEL + 3
.endif
