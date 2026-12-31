; ---------------------------------------------------------------------------
; Fast loader, the C64's part. Included by loader.s.
;
; It works twice: the first program on the disk loads the language menu with it (globe.s), and the menu
; the language, the saved settings and the game. In between the drive keeps our program and waits; the menu
; fetches the flags from it by itself.
;
; fast_start   looks for a drive that can run our code and sends it (drive1541.s). It works
;              with plain KERNAL calls first and gives up at the least doubt: fast = 0 then.
; stage2       runs at $CA00, above everything the files cover: loads the files listed in
;              "files" to the addresses they carry and starts the game. Fast if it can, else
;              with the KERNAL's LOAD, also when the fast way breaks down half-way.
;
; The picture stays on. No interrupts, no timing against the raster except: every burst of
; 8 bytes starts right behind a badline, and is over before the next.
; ---------------------------------------------------------------------------
.include "drive1541.s"

SECOND  = $ff93
TKSA    = $ff96
UNLSN   = $ffae
UNTLK   = $ffab
LISTEN  = $ffb1
TALK    = $ffb4
CIOUT   = $ffa8
ACPTR   = $ffa5
READST  = $ffb7
SERIAL  = $dd00                 ; bits 0-1 stay 0: the VIC sees $c000-$ffff
ATN_LO  = $08
CLK_LO  = $10
DATA_LO = $20

.include "introdef.inc"
.include "filetype.inc"
PAGES   = $a000                 ; one page for every sector of the track, up to $bfff
BAR     = SCREEN + 22*40 + 10   ; the progress bar: 20 characters, 160 steps
BAR_LEN = 20
CH_BAR  = 240                   ; 9 characters, made by fast_start
MAX_BAD = 16                    ; that many damaged sectors, then the KERNAL may try

; the files, as listed in "names"
F_MENU = 0                      ; the first job is these two, the last one
F_SAVE = 1                      ; ... these two
F_GAME = 2
F_INTRO = 3                     ; the introduction (intro.s), may be missing
F_FLAGS = 4                     ; one for each continent
F_LOGO = 10                     ; these the game loads by itself (src/game/disk.s): LOGO, BLACK HOLE, HIGH SCORES-1, -2, STAGE-5
FILES = 15
PICTURES = FILES - F_LOGO
FLAGS_END = 10
LANGS_SLOW = $9003              ; where the menu has its own way of loading the language with the KERNAL

.segment "SPARE" : absolute
have:   .res 32                 ; sectors of this track that are here, in PAGES
next_t: .res 32                 ; the track and sector that follow them; track 0 = last
next_s: .res 32                 ; of the file, then the sector is the last index in use
first_t: .res FILES             ; per file: where it begins
first_s: .res FILES
blocks: .res FILES              ; 0 = not there
load_from: .res 1               ; which files to load
load_to: .res 1
now:    .res 1                  ; the one being loaded
nmi_old: .res 2
device: .res 1
fast:   .res 1
language: .res 1                ; the number of the chosen one, for the introduction
place_no: .res 1                ; and the line of the menu it was chosen from, + $80: a language can stand there for several countries
langs_todo: .res 1              ; <> 0: that has to be done, when the drive does not run our program
language_letters: .res 5        ; how its file is called behind LANGUAGE-, for the film loader where the KERNAL loads (src/film/kernel.s)
.segment "ZP2" : zeropage       ; BASIC's scratch area, the KERNAL does not need it
sum:    .res 1
count:  .res 1
track:  .res 1
want:   .res 1                  ; the sector that is needed next
want_t: .res 1                  ; and its track, 0 = the file is complete
bad:    .res 1                  ; $80: the last sector was damaged
arrived: .res 1                 ; sector waiting in the stack page, $ff = none
copy_s: .res 1                  ; next sector to copy
to:     .res 2                  ; where to, minus the index of the first byte
left:   .res 1                  ; blocks of this file not here yet
any:    .res 1                  ; $40: let the drive send what comes first
begin:  .res 1                  ; index of the first byte: 4 in a file's first sector, else 2
part:   .res 1
bursts: .res 1
phase:  .res 1                  ; 0 directory, 1 files
errors: .res 1
known:  .res 1                  ; 1: disk_id is valid
disk_id: .res 1
early:  .res 8                  ; first 8 bytes of a transfer, last one first
total:  .res 2                  ; blocks of all files
acc:    .res 2
pixels: .res 1
ptr:    .res 2

; ===========================================================================
.segment "STAGE2"
stage2: ldx #$ff
        txs
        lda #0
        ldx #ptr - errors
@zero:  sta errors,x
        dex
        bpl @zero
        ldx fast
        bne :+
        jmp slow
:       sta track
        sta phase
        ldx #$80                        ; the drive must not take the sector that it has sent last for one of ours: the
        stx bad                         ; introduction reads the save file's before it writes it
        ldx #$ff
        stx arrived
        lda first_t + F_MENU
        beq :+
        lda #0
        sta track                       ; (none)
        inc phase                       ; the second time we know where the files are
        jmp count_blocks
:       lda #18                         ; the directory comes first
        ldx #1

; --- a file that begins at track A, sector X ---
file:   sta want_t
        stx want
        stx copy_s
        ldy #4
        sty begin
        ldy #0
        cmp track
        beq :+
        jsr enter_track
:       jsr how

; --- which sector is needed now? Ask for it ---
follow: ldx want
        lda have,x
        beq ask
        dec left
        ldy next_s,x
        sty want
        lda next_t,x
        cmp track
        beq follow
        sta want_t
ask:    lda want_t
        beq keep                        ; the file is complete, the drive waits
        cmp track
        beq :+
        jsr how
        lda want_t
:       jsr send_byte
        lda want
        ora bad
        ora any
        jsr send_byte
        lda #0
        sta SERIAL
        ldx #0                          ; the drive answers "busy" at once
@busy:  bit SERIAL
        bvc keep
        dex
        bne @busy
        jmp give_up

; --- put away the sector that came, then copy what is due until the next one is ready ---
keep:   lda arrived
        bmi @copy
        ora #>PAGES
        sta @page+2
        ldx #$f7                        ; it lies upside down in the stack page
        ldy #3
@turn:  lda $0100,x
@page:  sta PAGES,y
        iny
        dex
        bne @turn
        lda $0100
        sta (ptr),y
        dex
        stx arrived
        .assert (PAGES & $1f00) = 0, error
@copy:  ldx copy_s
        lda have,x
        beq receive
        lda phase
        beq :+
        jsr copy_sector
        ldx copy_s
:       lda next_s,x
        sta copy_s
        lda next_t,x
        cmp track
        bne @leave
        lda want_t                      ; one per sector received, more would make the drive
        cmp track                       ; wait; but when the track is done: all the rest
        bne @copy
        beq receive
@leave: tax
        bne :+
        jmp file_end
:       jsr enter_track

; --- one sector: 33 bursts of 8 bytes into the stack page ---
receive:
hook:   bit intro_poll                  ; "jsr", while there are pages to turn
        ldy #4                          ; up to 2.9 s: motor start, long way of the head
        ldx #0
        stx part
@wait:  bit SERIAL
        bvs @ready
        inx
        bne @wait
        inc part
        bne @wait
        dey
        bne @wait
        jmp give_up
@ready: ldx #$ff
        txs
        inx
        stx sum
        stx part
        inx
        stx bursts
        ldy #0
@run:   ldx #DATA_LO
@burst: lda $d012                       ; the badlines are lines 51, 59, ... 243
        and #7
        cmp #3
        bne @burst
        nop                             ; from line start + 12 the VIC has the bus: the
        nop                             ; next access comes when the badline is over
        stx SERIAL                      ; 0: the drive locks on to these edges
        dec a:bursts
        sty SERIAL                      ; 10
        nop
        nop
        stx SERIAL                      ; 18
        nop
        nop
        sty SERIAL                      ; 26
        lda #$47
        sta count
        nop
        nop
@byte:  lda SERIAL                      ; 39; 50 cycles for each byte
        lsr
        lsr
        eor SERIAL                      ; + 8
        lsr
        lsr
        dec count
        bit count                       ; V until the eighth byte
        eor SERIAL                      ; + 24
        lsr
        lsr
        eor SERIAL                      ; + 32
        pha
        eor a:sum
        sta a:sum
        bvs @byte
        .assert >* = >@byte, error, "the loop must not cross a page"
        lda bursts
        bne @burst
        lda part
        bne all_here
        inc part
        ldx #7                          ; there are 264 bytes: save the first 8
@save:  lda $01f8,x
        sta early,x
        dex
        bpl @save
        lda #32
        sta bursts
        bne @run

; bytes: 0-3 the sector's header (8, checksum, sector, track), 4 = 7, then the 256 of the
; sector and their checksum, two more. Header: checksum ^ sector ^ track is the same on the
; whole disk (the two letters of the disk's ID).
all_here:
        ldx #$ff
        txs
        lda early+7
        eor early+6
        eor early+5
        eor early+4
        tax
        eor sum
        eor $01f8
        eor $01f9
        cmp #7
        bne damaged
        lda early+4
        cmp track
        bne damaged
        lda known
        bne :+
        inc known
        stx disk_id
:       cpx disk_id
        bne damaged
        ldx early+5
        cpx #21
        bcs damaged
        lda early+2
        sta next_t,x
        lda early+1
        sta next_s,x
        inc have,x
        stx arrived
        txa                             ; these six are not safe where they are: early is used
        ora #>PAGES                     ; again, and the top of the stack page by JSR
        sta ptr+1
        ldy #0
        sty ptr
        sty bad
        lda early
        ldy #2
        sta (ptr),y
        ldx #$ff
        ldy #251
:       lda $0100,x
        sta (ptr),y
        dex
        iny
        bne :-
        jmp follow

damaged:
        inc errors
        lda errors
        cmp #MAX_BAD
        bcs :+
        lda #$80
        sta bad
        jmp ask
:       jmp give_up

; --- a file is complete ---
file_end:
        lda phase
        bne next_file
        inc phase
        jsr find_files
count_blocks:                           ; for the bar
        ldx load_from
:       lda blocks,x
        clc
        adc total
        sta total
        bcc :+
        inc total+1
:       cpx load_to
        inx
        bcc :--
        lda #CH_BAR
        jsr bar
        ldx load_from
        bpl take_file                    ; always
next_file:
        inc now
        ldx now
        cpx load_to
        beq take_file
        bcs all_loaded
take_file:
        stx now
        lda blocks,x
        beq next_file                       ; nothing saved yet
        sta left
        ldy first_t,x
        lda first_s,x
        tax
        tya
        jmp file
all_loaded:
        lda load_from
        cmp #F_SAVE
        bne leave
        ldx #PICTURES - 1               ; for the game: where its pictures begin, and which disk this is
:       lda first_t + F_LOGO,x
        sta HANDOVER,x
        lda first_s + F_LOGO,x
        sta HANDOVER + PICTURES,x
        dex
        bpl :-
        lda disk_id
        sta HANDOVER + PICTURES * 2
        lda #$ff                        ; it stays there, for the game (src/game/disk.s)
        jsr send_byte                   ; 0: the drive may go; it restarts its DOS
        jsr hand_back
        lda #'B'
        sta HANDOVER + PICTURES * 2 + 1
        lda #'G'
        sta HANDOVER + PICTURES * 2 + 2
        lda first_t + F_SAVE            ; 0: there is no such file
        sta HANDOVER + PICTURES * 2 + 3
        lda first_s + F_SAVE
        sta HANDOVER + PICTURES * 2 + 4
leave:  ldx #47                         ; two texts of the language: the stack page is the only place that is left for them
:       lda LEFT_TITLES_AT,x            ; (langplace.inc)
        sta $01b0,x
        dex
        bpl :-
        jmp ENTRY                       ; the unpacker darkens the picture

; ---------------------------------------------------------------------------
give_up:                                ; the drive does not answer or cannot read
        ldx #$ff
        txs
        lda #ATN_LO | DATA_LO           ; its program restarts the DOS when it sees ATN
        sta SERIAL
        ldx #50
        jsr delay
        lda #0
        sta SERIAL
        ldx #200                        ; which takes a 1541 up to two seconds
        jsr delay
        jsr hand_back
        ldy #30
        sty part
@there: lda #0
        sta $90
        lda device
        jsr LISTEN
        jsr UNLSN
        jsr READST
        bpl slow
        ldx #10
        jsr delay
        dec part
        bne @there

; --- the KERNAL's way ---
slow:   lda #0                          ; "..." instead of the bar
        sta fast                        ; (the menu must not wait for a drive program that is not there)
        jsr bar
        ldx #2
:       lda dots
bar_dots: sta BAR + 8,x
        dex
        bpl :-
        lda langs_todo
        beq :+
        jmp LANGS_SLOW                  ; (and back to "slow")
:       ldx load_from
@file:  stx now
        clc
        lda own_at,x
        adc #<own_names
        tay
        lda own_length,x
        pha
        lda #>own_names
        adc #0
        sta ptr+1
        pla
        sty ptr
        ldx ptr
        ldy ptr+1
        jsr load
        bcc @good
        lda now                         ; (it does not matter if nothing has been saved)
        cmp #F_SAVE
        beq @good
        cmp #F_INTRO
        bne failed
        lda #F_SAVE                     ; no introduction: the game
        sta load_from
        lda #F_GAME
        sta load_to
        jmp slow
@good:  ldx now
        cpx load_to
        beq @done
        inx
        bne @file
@done:  lda load_from
        cmp #F_SAVE
        bne :++
        lda $dd0e                       ; has the KERNAL needed less than 65 ms for the whole game? Then it is an emulator that
        and #1                          ; answers LOAD itself, and the game may load whenever it likes: "F", else "G"
        eor #'G'
        sta HANDOVER + PICTURES * 2 + 1
        ldx #4                          ; (the KERNAL does not need its vectors any more)
:       lda language_letters,x
        sta HANDOVER,x
        dex
        bpl :-
:       jmp leave
failed: lda #2                          ; red border: not found, or damaged. Fire, space or
        sta $d020                       ; return tries again
@wait:  lda #$ff
        sta $dc00
        lda $dc00
        and #$10
        beq @again
        jsr GETIN
        cmp #' '
        beq @again
        cmp #13
        bne @wait
@again: lda #0
        sta $d020
        jmp slow
load:   jsr SETNAM
        lda #1
        ldx device
        ldy #1                          ; to the address in the file
        jsr SETLFS
        lda #$ff
        sta $dd04
        sta $dd05
        lda #$19
        sta $dd0e
        lda #0
        jsr LOAD
        bcs @end
        lda total                       ; LOAD does not notice when a file breaks off at a
        beq @end                        ; damaged sector: count its blocks if we know them
        stx ptr                         ; (C = 0)
        ldx now
        cpx #F_GAME + 1
        bcc :+
        ldx #F_GAME                     ; INTRO begins there, too
        clc
:       lda ptr
        sbc from_lo,x
        sta ptr
        tya
        sbc from_hi,x
        ldy #0
@block: iny
        sta ptr+1
        lda ptr
        sec
        sbc #254
        sta ptr
        lda ptr+1
        sbc #0
        bcc @count
        bne @block
        ldx ptr
        bne @block
@count: ldx now
        tya
        eor blocks,x
        cmp #1                          ; C = 1 if not equal
@end:   rts

; ---------------------------------------------------------------------------
how:    lda #0                          ; a short rest of a file: by its order. A long one: any
        ldx left                        ; sector that comes, a track takes three turns
        cpx #7
        bcs @any
        dex
        bne :+                          ; a single one (the save file): this one and no other, and also if the drive has
        lda #$20                        ; sent it before. It may lie on a track of the introduction
        .byte $2c
@any:   lda #$40
:       sta any
        rts

enter_track:
        sta track
        ldx #31
        lda #0
:       sta have,x
        dex
        bpl :-
        rts

send_byte:                              ; keeps X; 29 cycles or more from edge to edge
        sta count
        ldy #8
        lda #0
@bit:   sta part
        asl count
        bcc :+
        ora #DATA_LO
:       sta SERIAL                      ; the bit, then the edge that makes it valid
        eor #CLK_LO
        sta SERIAL
        and #CLK_LO
        dey
        bne @bit
        rts

delay:  lda $d012                       ; X times 10 ms (lines 0 and 256)
        bne delay
:       lda $d012
        beq :-
        dex
        bne delay
        rts

take_over:                              ; no interrupts, no RESTORE key, both lines free
        sei
        lda #0
        sta SERIAL
        lda $0318
        sta nmi_old
        lda $0319
        sta nmi_old + 1
        lda #<nothing
        sta $0318
        lda #>nothing
        sta $0319
        lda #$7f                        ; one timer NMI that is never acknowledged keeps the
        sta $dd0d                       ; line low: no other NMI can come
        lda #0
        sta $dd0e
        sta $dd05
        lda #8
        sta $dd04
        lda #$81
        sta $dd0d
        lda #$19
        sta $dd0e
        lda #$36                        ; RAM at $a000
        sta $01
        lda #$1b                        ; badlines where we expect them, no sprites
        sta $d011
        lda #0
        sta $d015
        rts
nothing: rti

hand_back:
        lda #0
        sta SERIAL
        lda #$37
        sta $01
        lda #$7f
        sta $dd0d
        lda $dd0d
        lda nmi_old
        sta $0318
        lda nmi_old + 1
        sta $0319
        cli
        rts

bar:    ldx #BAR_LEN - 1
bar_all: sta BAR,x
        dex
        bpl bar_all
        rts

; --- the introduction is there (src/intro.s has changed "hook", and the bar's place) ---
intro_poll:                             ; the KERNAL's ROM lies over it
        lda $01
        pha
        lda #$35
        sta $01
        jsr INTRO_POLL
        pla
        sta $01
        rts
intro_irq:                              ; while the KERNAL loads
        jsr intro_poll
        jmp $ea31

; --- copy sector X to its place, move the bar ---
copy_sector:
        txa
        ora #>PAGES
        sta @from+2
        sta ptr+1
        lda #0
        sta ptr
        ldy begin
        cpy #2
        beq @not_first
        ldy #2                          ; the file's address; index 4 goes there
        lda (ptr),y
        sec
        sbc #4
        sta to
        iny
        lda (ptr),y
        sbc #0
        sta to+1
@not_first:
        lda next_t,x                    ; the last sector ends early: shift both ends so
        bne @full                       ; that the index runs up to 255 just the same
        lda next_s,x
        eor #$ff
        .byte $2c
@full:  lda #0
        sta part
        lda #0
        sec
        sbc part
        sta @from+1
        bcs :+
        dec @from+2
:       lda to
        sec
        sbc part
        sta @dest+1
        lda to+1
        sbc #0
        sta @dest+2
        lda begin
        clc
        adc part
        tay
@from:  lda $ff00,y
@dest:  sta $ff00,y
        iny
        bne @from
        lda to
        clc
        adc #254
        sta to
        bcc :+
        inc to+1
:       lda #2
        sta begin
        lda acc                         ; every block is worth 160 / total steps
        clc
        adc #BAR_LEN * 8
        sta acc
        bcc bar_step
        inc acc+1
bar_step:  lda acc
        sec
        sbc total
        tay
        lda acc+1
        sbc total+1
        bcc bar_done
        sta acc+1
        sty acc
        lda pixels
        lsr
        lsr
        lsr
        tax
        cpx #BAR_LEN
        bcs bar_done
        lda pixels
        and #7
        adc #CH_BAR + 1                 ; (carry is clear)
bar_one: sta BAR,x
        inc pixels
        bne bar_step
bar_done: rts

; the KERNAL's way needs these when this program's lower part has long been written over
own_names:
own_menu:  .byte "MENU", FILE_SUFFIX
own_save:  .byte "SAVED", FILE_SUFFIX
own_game:  .byte "GAME", FILE_SUFFIX
own_intro: .byte "INTRO", FILE_SUFFIX
own_end:
own_at:     .byte 0, own_save - own_names, own_game - own_names, own_intro - own_names
own_length: .byte own_save - own_menu, own_game - own_save, own_intro - own_game, own_end - own_intro
        .assert F_MENU = 0 && F_SAVE = 1 && F_GAME = 2 && F_INTRO = 3, error, "own_names"
LEFT_TITLES_AT = $c500
HANDOVER = $0324                ; the KERNAL's vectors, not needed any more
dots:   .byte CH_DOT
from_lo: .lobytes $0801 - 3, $0334 - 3, $0801 - 3  ; their addresses, two bytes and a borrow lower
from_hi: .hibytes $0801 - 3, $0334 - 3, $0801 - 3

; ===========================================================================
.segment "CODE"
; --- look the files up in the directory, count their blocks. This is needed only once, before anything is loaded over it ---
find_files:
        lda #0
        sta first_t + F_SAVE
        ldx #FILES-1
@file:  stx part
        lda #>PAGES
        sta ptr+1
@page:  ldx ptr+1
        lda have - >PAGES,x
        beq @next_page
        lda #0
@entry: sta ptr
        ldy #2
        lda (ptr),y
        and #$bf                        ; complete, locked or not
        cmp #FILE_TYPE
        bne @next
        ldx part
        lda name_at,x
        tax
        ldy #5
@same:  lda names,x
        cmp #','
        beq @end
        cmp (ptr),y
        bne @next
        inx
        iny
        bne @same
@end:   lda (ptr),y
        cmp #$a0
        beq @found
@next:  lda ptr
        clc
        adc #32
        bcc @entry
@next_page:
        inc ptr+1
        lda ptr+1
        cmp #>PAGES + 19
        bne @page
        ldx part                        ; not there
        lda #0
        sta blocks,x
        cpx #F_INTRO                    ; the introduction, the flags and the saved file may be missing
        bcs @one_less
        cpx #F_SAVE
        beq @one_less
        jmp give_up                     ; the KERNAL has the last word
@found: ldx part
        ldy #3
        lda (ptr),y
        sta first_t,x
        iny
        lda (ptr),y
        sta first_s,x
        ldy #30
        lda (ptr),y
        sta blocks,x
@one_less:
        dex
        bmi :+
        jmp @file
:       rts

names:
name_0:  .byte "MENU,"
name_1:  .byte "SAVED,"
name_2:  .byte "GAME,"
name_3:  .byte "INTRO,"
name_4:  .byte "FLAGS-N.AMERICA,"               ; the continents of gfx/languages.txt, from west to east
name_5:  .byte "FLAGS-S.AMERICA,"
name_6:  .byte "FLAGS-EUROPE,"
name_7:  .byte "FLAGS-AFRICA,"
name_8:  .byte "FLAGS-ASIA,"
name_9:  .byte "FLAGS-OCEANIA,"
name_10: .byte "LOGO,"
name_11: .byte "BLACK HOLE,"
name_12: .byte "HIGH SCORES-1,"
name_13: .byte "HIGH SCORES-2,"
name_14: .byte "STAGE-5,"
        .assert * - names < 256, error, "too many names"
name_at: .repeat FILES, i
        .byte .ident(.sprintf("name_%d", i)) - names
        .endrepeat
.import __STAGE2_LOAD__, __STAGE2_RUN__, __STAGE2_SIZE__
.import __DRV_LOAD__
.import __DRVBOOT_LOAD__, __DRVBOOT_RUN__, __DRVBOOT_SIZE__
BOOT_LEN = 96
        .assert __DRVBOOT_SIZE__ <= BOOT_LEN, lderror, "first piece too long"

fast_start:
        ldx #0
        ldy #6
@move:  lda __STAGE2_LOAD__,x
@to:    sta __STAGE2_RUN__,x
        inx
        bne @move
        inc @move + 2
        inc @to + 2
        dey
        bne @move
        stx fast
        stx langs_todo
        stx first_t + F_MENU            ; the directory has not been read yet
        lda #F_MENU                     ; the first job: the menu, what was saved, and where the flags are
        sta load_from
        lda #F_SAVE
        sta load_to
        ldx $ba                         ; the drive this program came from
        cpx #8
        bcs :+
        ldx #8
:       stx device

        jsr bar_characters
        ldy #>$1802                     ; is this a 1541? The direction registers of its two
                                        ; port chips say so, whatever its ROM is
        jsr peek
        cmp #$1a
        bne @no
        ldy #>$1c02
        jsr peek
        cmp #$6f
        bne @no

        ldx #0                          ; our first piece, 32 bytes at a time
@write: stx p
        lda #'W'
        ldy #>__DRVBOOT_RUN__
        jsr command
        lda #32
        jsr CIOUT
@send:  ldx p
        lda __DRVBOOT_LOAD__,x
        jsr CIOUT
        inc p
        lda p
        and #31
        bne @send
        jsr UNLSN
        ldx p
        cpx #BOOT_LEN
        bne @write
        lda #'E'                        ; and start it
        ldx #<__DRVBOOT_RUN__
        ldy #>__DRVBOOT_RUN__
        jsr command
        jsr UNLSN
        jsr READST
        bne @no
        inc fast
        jsr take_over
        ldx #0
        ldy #0
@hello: bit SERIAL                      ; it pulls CLK, 0.7 s at most
        bvc @alive
        inx
        bne @hello
        iny
        bne @hello
@lost:  jmp give_up
@no:    jmp stage2
@alive: lda #DATA_LO
        sta SERIAL
@free:  bit SERIAL
        bvs @load
        inx
        bne @free
        beq @lost

@load:  lda #<__DRV_LOAD__              ; the rest of the drive's program
        sta p
        lda #>__DRV_LOAD__
        sta p+1
        ldx #0
@byte:  lda (p,x)
        jsr send_byte
        inc p
        bne :+
        inc p+1
:       lda p
        cmp #<(__DRV_LOAD__ + __DRV_SIZE__)
        bne @byte
        lda p+1
        cmp #>(__DRV_LOAD__ + __DRV_SIZE__)
        bne @byte
        lda #0
        sta SERIAL
@setup: inx                             ; it is busy with its tables for 3 ms
        bne @setup
@wait:  bit SERIAL
        bvs @no
        inx
        bne @wait
        beq @lost

.segment "HEAD"                         ; (there is room)
bar_characters:
        ldx #0                          ; characters for the bar: 0 to 8 columns lit
        ldy #0
@glyph: lda #0                          ; a thin one: it stands close to the text above it and the key below it
        sta FONT + CH_BAR*8,y
        sta FONT + CH_BAR*8 + 1,y
        sta FONT + CH_BAR*8 + 6,y
        sta FONT + CH_BAR*8 + 7,y
        lda #$ff
        sta FONT + CH_BAR*8 + 2,y
        sta FONT + CH_BAR*8 + 5,y
        lda columns,x
        sta FONT + CH_BAR*8 + 3,y
        sta FONT + CH_BAR*8 + 4,y
        tya
        clc
        adc #8
        tay
        inx
        cpx #9
        bne @glyph
        ldx #BAR_LEN - 1
        lda #7
@paint: sta COLOURS + (BAR - SCREEN),x
        dex
        bpl @paint
        rts
command:                                ; "M-" A, address Y/X to channel 15
        sta q
        stx q+1
        sty p+1
        lda #0
        sta $90
        lda device
        jsr LISTEN
        bcs nobody
        lda #$6f
        jsr SECOND
        jsr READST                      ; do not talk to a device that is not there
        bne nobody
        lda #'M'
        jsr CIOUT
        lda #'-'
        jsr CIOUT
        lda q
        jsr CIOUT
        lda q+1
        jsr CIOUT
        lda p+1
        jmp CIOUT

nobody: lda #0
        sta SERIAL
        jmp stage2                      ; (it sets the stack)

peek:   lda #'R'                        ; the drive's memory at $xx02
        ldx #$02
        jsr command
        jsr UNLSN
        jsr READST                      ; nobody there: do not wait for an answer
        bne @none
        lda device
        jsr TALK
        lda #$6f
        jsr TKSA
        jsr ACPTR
        pha
        jsr UNTLK
        pla
@none:  rts

.segment "CODE"
columns: .byte 0, $80, $c0, $e0, $f0, $f8, $fc, $fe, $ff
