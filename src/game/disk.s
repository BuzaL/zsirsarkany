; ---------------------------------------------------------------------------
; Loads the big pictures from the disk while the game goes on (test/background.py). Not in the tape version, which has the hole
; from the start.
; The opening picture and the black hole share one place in memory (PACKED): the picture is there at the start and in the
; menu, the hole comes while the first bars of a round are played, the picture comes back from the end screen on.
; docs/HATTERTOLTES.md
;
; The other end is the program that the fast loader left in the drive (src/drive1541.s), which waits as long as it has to in
; front of each burst of 8 bytes. A burst takes 7 raster lines without badlines and sprites. There are 33 such lines in every
; frame: from DISK_LINE, when the lower score line is over, to line 1, where its sprites come round once more. So the raster
; interrupt at DISK_LINE fetches BURSTS of them, that is 16 bytes a frame or a block of the disk in 0.5 s. It costs about 1100
; cycles for each frame, and only while something is being loaded.
;
; The show of the high scores (show.s) is the third one to come there; it has a second part, which comes first and lies in the
; character sets 1 to 3: only a round and the picture on the screen use those (table_half; copy_sets repairs them).
;
; disk_want  what should be there: FILE_LOGO, FILE_HOLE or FILE_TABLE. Anybody can change it at any time
; disk_have  what is there, complete; NOTHING while it changes
; disk_save  1 = the saved file is to be written: disk_store has put it into DISK_OUT, the way it comes onto the disk (GCR). It
;            is always one block at the same place, so nothing else on the disk changes and nobody has to wait: 5 bytes
;            of the 330 go out in each frame, then the drive writes.
; When the disk cannot be read or that file is not there, disk_quit gives the drive back to its DOS; from then on the KERNAL
; loads and saves, as with any other drive.
; Drives that cannot run our program: disk_fetch loads the hole with the KERNAL in front of the first round, and the picture
; comes back only where the KERNAL has shown that it needs no time (an emulator that answers its calls itself).
; ---------------------------------------------------------------------------
FILE_LOGO = 0
FILE_HOLE = 1
FILE_TABLE = 2                  ; and + 1: its second part
FILE_VORTEX = 4                 ; the last stage, see vortex.s
FILE_COUNT = 5
FILE_ZONE = 5                   ; the red zone (zone.s): the loader does not know it, HOLE says where it begins (next_file),
FILE_FILM = 6                   ; and the film loader (film.s): VORTEX does
NOTHING   = $ff
HANDOVER  = $0324               ; what the loader knows: tracks and sectors where the files begin, the disk, "BG"
AGAIN     = 150                 ; frames from a failure to the next try
DISK_LINE = 280
BURSTS    = 2                   ; for each frame; 3 would be over in time as well
TRIES     = 10                  ; damaged blocks until we give up
PATIENCE  = 200                 ; frames until a block must be there: motor start, the whole way of the head
BUS       = $dd00
BANK      = 2                   ; the VIC looks at $4000-$7fff
CLK_LO    = $10
DATA_LO   = $20
WRITE     = $fe                 ; command: write a block
REST      = $ff                 ; command: switch the motor off and wait
; zero page: the 12 bytes of the picture's decruncher, which has nothing to unpack while the disk is busy
disk_to    = unpack::src        ; 2 bytes: where the current block goes
eight      = disk_to + 2        ; 8 bytes: what a burst brought
bits_left  = eight + 8
out_at     = eight              ; 2 bytes: what goes out next (the drive sends nothing at that time)
.assert unpack::class - unpack::src >= 10, error, "too few bytes in zero page"
.segment "PAGE1"
disk_state: .res 1              ; 0 nothing to do, 1 ask for the block, 2 wait until it is ready, 3 fetch it
disk_want:  .res 1
disk_have:  .res 1
disk_fast:  .res 1              ; <> 0: the KERNAL loads in no time
disk_file:  .res 1              ; the one that is being loaded
disk_alive: .res 1              ; <> 0: our program is in the drive
disk_pause: .res 1              ; frames until the next try
table_half: .res 1              ; 1 = the second part of FILE_TABLE is there
disk_known: .res FILE_COUNT * 2 + 1 ; from HANDOVER
disk_file_t: .res 1             ; the place of the saved file
disk_file_s: .res 1
disk_save:  .res 1
disk_left:  .res 1              ; 1 = and it has only just begun
disk_dying: .res 1              ; frames until ATN is released: the drive is on its way back to its DOS
disk_track: .res 1              ; the current block
disk_sector: .res 1
disk_bad:   .res 1              ; $80: it came damaged the last time
disk_tries: .res 1
disk_wait:  .res 1
disk_part:  .res 1              ; bursts still to come
disk_place: .res 1              ; index of the next byte in the block
disk_size:  .res 1              ; bytes of the file in this block, at most 254
disk_next:  .res 2              ; track and sector of the block after this one
disk_sum:   .res 1
disk_byte:  .res 1

.segment "CODE2"
.proc disk_frame                        ; called by the interrupt at DISK_LINE; may use A, X and Y
        ldx disk_state
        bne busy
        lda disk_dying
        beq :+
        dec disk_dying
        bne out
        lda #BANK
        sta BUS
:       lda disk_alive                  ; is what we have what we want?
        beq out
        bit BUS                         ; CLK is low: it still looks for something that somebody else has asked for
        bvc out
        lda disk_save
        beq :+
        jmp store
:
        lda disk_pause
        beq :+
        dec disk_pause
        rts
:       ldx disk_want
        cpx disk_have
        beq out
        cpx #FILE_TABLE
        bne :+
        lda table_half
        bne :+
        inx
:       stx disk_file
        ldy disk_known + FILE_COUNT,x
        lda disk_known,x
        cpx #FILE_ZONE
        bcc :+
        ldy next_file+1
        lda next_file
:       cmp #0
        beq out
        sta disk_track
        sty disk_sector
        lda #NOTHING
        sta disk_have
        lda #<PLACE
        sta disk_to
        .assert <PLACE = <(SHOW_REST - 2), error, "SHOW_REST must be the beginning of a page"
        lda #>PLACE
        cpx #FILE_TABLE + 1
        bne :+
        lda #>(SHOW_REST - 2)
:       sta disk_to+1
        lda #TRIES
        sta disk_tries
        ldx #0
        stx disk_bad
        inx
        stx disk_state
out:    rts
PLACE   = __PACKED_RUN__ - 2      ; the file begins with its address

busy:   dex
        beq ask
        dex
        beq waiting
        dex
        beq fetch
        jmp more
fetch:
        lda #BURSTS
        sta disk_wait
:       jsr burst
        dec disk_part
        beq complete
        dec disk_wait
        bne :-
        rts

ask:    lda disk_track
        jsr disk_send
        lda disk_sector
        ora disk_bad
        ora #$20                        ; this one and no other
        jsr disk_send
        lda #BANK
        sta BUS
        lda #PATIENCE
        sta disk_wait
        inc disk_state                  ; it answers "busy" long before the next frame
        rts

waiting: bit BUS
        bvs :+                          ; CLK is free: the block lies in the drive's memory
        dec disk_wait
        bne later
        jmp disk_leave                  ; no disk, or not ours
later:  rts
:       lda #33
        sta disk_part
        lda #0
        sta disk_sum
        inc disk_state
        rts

complete: lda disk_sum                  ; 7 (the first byte of a data block) and the block with its check byte
        cmp #7
        bne damaged
        lda #0
        sta disk_bad
        lda disk_to
        adc #253                        ; + 254: carry is set by the comparison
        sta disk_to
        bcc :+
        inc disk_to+1
:       lsr disk_state                  ; 3 -> 1
        lda disk_next+1
        sta disk_sector
        lda disk_next
        sta disk_track
        beq done                        ; that was the last one
        lda disk_to+1                   ; ZONE and FILM do not go on in the last page of the hole's place: this is another file
        cmp #>(__PACKED_RUN__ + $1200)  ; (somebody has copied the files to another disk, and next_file is wrong there)
        bcc :+
        lda disk_file
        cmp #FILE_ZONE
        bcs failed
:       jsr right_file
        beq still
        lda #0                          ; no: the other one from the next frame on
        sta disk_state
still:  lda disk_save                   ; in between, the saved file may go out
        beq :+
        jmp store
:       rts
done:   lda disk_file
        cmp #FILE_TABLE + 1
        bne :+
        inc table_half                  ; that was the first half of the show, the other one follows
        bne rests                       ; always
:       sta disk_have
        jmp finish
right_file:                             ; is it still what is wanted?
        lda disk_file
        cmp #FILE_TABLE + 1
        bne :+
        lda #FILE_TABLE
:       cmp disk_want
        rts
damaged: lda #$80
        sta disk_bad
        lda #1
        sta disk_state
        dec disk_tries
        beq failed
        rts
failed: lda #AGAIN
        sta disk_pause
        lda disk_file                   ; for these there is no second time: next_file is gone
        cmp #FILE_ZONE
        bcc finish
        lda #NOTHING
        sta disk_want
finish: lda #REST
        jsr disk_send
        lda #BANK
        sta BUS
rests:  lda #0
        sta disk_state
        rts

; --- writing: command $fe, the track, then DISK_OUT ---
store:  lda #WRITE
        jsr disk_send
        lda disk_file_t
        jsr disk_send
        lda #<DISK_OUT
        sta out_at
        lda #>DISK_OUT
        sta out_at+1
        lda #4
        sta disk_state
        bne freed
more:   dex
        bne written
        ldx #4                          ; from now on five bytes a frame
:       txa
        tay
        lda (out_at),y
        sta eight+2,x
        dex
        bpl :-
        ldx #0
:       lda eight+2,x
        jsr disk_send
        inx
        cpx #5
        bne :-
        lda out_at
        clc
        adc #5
        sta out_at
        bcc :+
        inc out_at+1
:       cmp #<(DISK_OUT + OUT_SIZE)
        bne freed
        lda out_at+1
        sbc #>(DISK_OUT + OUT_SIZE)     ; carry is set or not: it is the same page only at the end
        bne freed
        inc disk_state
        lda #PATIENCE
        sta disk_wait
freed:  lda #BANK
        sta BUS
        rts
written: bit BUS                        ; CLK is free: done
        bvs :+
        dec disk_wait
        bne freed                       ; (BUS is as it was)
        jmp disk_leave
:       lda #0
        sta disk_save
        lda #1                          ; go on with the pictures?
        sta disk_state
        lda disk_have
        cmp #NOTHING
        bne :+
        jsr right_file
        beq freed
:       jmp finish

.segment "BURST"                        ; (at the beginning of a page, because of the loop)
; --- 8 bytes ---
burst:  ldx #DATA_LO | BANK
        ldy #BANK
        stx BUS                         ; 0: the drive locks on to these edges
        nop
        nop
        nop
        sty BUS                         ; 10
        nop
        nop
        stx BUS                         ; 18
        nop
        nop
        sty BUS                         ; 26
        lda #$47
        sta bits_left
        nop
        nop
@byte:  lda BUS                         ; 39; 50 cycles for each byte, as in fastload.s
        lsr
        lsr
        eor BUS                         ; + 8
        lsr
        lsr
        dec bits_left
        bit bits_left                       ; V until the eighth byte
        eor BUS                         ; + 24
        lsr
        lsr
        eor BUS                         ; + 32
        pha
        nop
        nop
        nop
        nop
        bvs @byte
        .assert >* = >@byte, error, "the loop must not cross a page"
        ldx #7                          ; they come from the stack in the opposite order
:       pla
        eor #BANK                       ; (the last two bits of BUS)
        sta eight,x
        dex
        bpl :-
        inx
        ldy disk_place
        lda disk_part
        cmp #33
        bne @data
        lda eight+3                     ; the first burst: the block's header, is it the right one?
        cmp disk_track
        bne @other
        lda eight+2
        cmp disk_sector
        bne @other
        eor eight                       ; the four of them give the disk's ID
        eor eight+1
        eor eight+3
        cmp disk_known + FILE_COUNT * 2
        beq :+
@other: inc disk_sum
:       lda eight+5                     ; the next block
        sta disk_next
        lda eight+6
        sta disk_next+1
        ldy #254
        ldx eight+5
        bne :+
        tay                             ; the last block: index of the last byte in use, counted from the
        dey                             ; two bytes in front
:       sty disk_size
        ldy #0
        ldx #4                          ; from the 7 on, everything counts for the check byte
        lda disk_sum
:       eor eight,x
        inx
        cpx #7
        bne :-
        sta disk_sum
@data:  lda $01
        pha
        lda #$34                        ; RAM everywhere
        sta $01
@store: lda eight,x
        cpy #255                        ; two bytes behind the check byte mean nothing
        bcs @skip
        cpy disk_size
        bcs :+
        sta (disk_to),y
:       eor disk_sum
        sta disk_sum
        iny
@skip:  inx
        cpx #8
        bne @store
        pla
        sta $01
        sty disk_place
        rts
.segment "CODE2"
.endproc

.segment "BOOT2"
.proc disk_setup                        ; at the start; the opening picture is there already
        jsr film_stash                  ; (A = device number; calls take_save)
        lda #0
        sta disk_state
        sta disk_want                   ; FILE_LOGO
        sta disk_have
        sta disk_pause
        sta disk_alive
        sta disk_fast
        sta disk_save
        sta disk_dying
        sta disk_left
        sta table_half
        ldx #FILE_COUNT * 2             ; (where the KERNAL loads it is something else, for the film loader)
:       lda HANDOVER,x
        sta disk_known,x
        dex
        bpl :-
        lda HANDOVER + FILE_COUNT * 2 + 1
        cmp #'B'
        bne no
        lda HANDOVER + FILE_COUNT * 2 + 2
        cmp #'G'
        bne no
        lda HANDOVER + FILE_COUNT * 2 + 3
        sta disk_file_t
        lda HANDOVER + FILE_COUNT * 2 + 4
        sta disk_file_s
        inc disk_alive
        rts
no:     cmp #'F'                        ; the KERNAL has loaded the game in no time
        bne :+
        inc disk_fast
:       rts
.endproc

; ---------------------------------------------------------------------------
; Around saving. The KERNAL does the talking, as in src/fastload.s; interrupts are off.
; ---------------------------------------------------------------------------
.segment "CODE2"
K_UNLSN  = $ffae
K_LISTEN = $ffb1
ATN_LO   = $08

.proc disk_leave                        ; the drive's program goes when it sees ATN; here: while the game goes on
        lda #ATN_LO | DATA_LO | BANK
        sta BUS
        lda #50
        sta disk_dying
        lda #0
        sta disk_state
        sta disk_alive                  ; (what is half loaded: disk_have is NOTHING)
        lda disk_save                   ; not saved: the next time, by the KERNAL
        beq :+
        sta unsaved
        lda #0
        sta disk_save
:       rts
.endproc

.proc disk_quit                         ; the same for save.s, which waits for it: disk_wait_dos is next
        lda disk_alive
        beq out
        jsr disk_leave
        ldx #50
        jsr disk_delay
        lda #BANK
        sta BUS
        lda #0
        sta disk_dying
        lda #1
        sta disk_left
out:    rts
.endproc

.proc disk_send                         ; A to the drive; keeps X
        sta disk_byte                   ; 29 cycles or more from edge to edge
        ldy #8
        lda #BANK
@bit:   and #CLK_LO | BANK
        asl disk_byte
        bcc :+
        ora #DATA_LO
:       sta BUS                         ; the bit, then the edge that makes it valid
        eor #CLK_LO
        sta BUS
        dey
        bne @bit
        rts
.endproc

.proc disk_delay                        ; X times 10 ms (lines 0 and 256)
        lda $d012
        bne disk_delay
:       lda $d012
        beq :-
        dex
        bne disk_delay
        rts
.endproc

.proc disk_wait_dos                     ; a 1541 needs up to two seconds
        lda disk_left
        beq out
        lda #0
        sta disk_left
        ldx #150
        jsr disk_delay
        lda #40
        sta disk_wait
:       lda #0
        sta $90
        lda save_device
        jsr K_LISTEN
        jsr K_UNLSN
        lda $90
        bpl out
        ldx #10
        jsr disk_delay
        dec disk_wait
        bne :-
out:    rts
.endproc

K_LOAD = $ffd5
.segment "RODATA"                       ; (not behind the KERNAL, which reads them)
file_names:                             ; in the order of FILE_LOGO ...
name_0: .byte "LOGO", FILE_SUFFIX
name_1: .byte "BLACK HOLE", FILE_SUFFIX
name_2: .byte "HIGH SCORES-1", FILE_SUFFIX
name_3: .byte "HIGH SCORES-2", FILE_SUFFIX
name_4: .byte "STAGE-5", FILE_SUFFIX
name_5: .byte "RED ZONE", FILE_SUFFIX
name_6: .byte "FILM LOADER", FILE_SUFFIX
name_7:
file_at: .repeat 8, i
        .byte .ident(.sprintf("name_%d", i)) - file_names
        .endrepeat
.segment "CODE2"
.proc disk_fetch                        ; A = FILE_...
        ldx disk_alive
        bne out
        cmp disk_have
        beq out
        sta disk_want
        lda save_device
        cmp #8
        bcc out
        ldx disk_fast                   ; no time to read anything
        bne :+
        ldx #24
        jsr clear_row
        lda #CH_DOT                     ; "...", as in the loader
        sta SCREEN + 24*40 + 18
        sta SCREEN + 24*40 + 20
        sta SCREEN + 24*40 + 22
:       sei
        jsr kernal_begin
        jsr kernal_on
        lda #1                          ; to the address in the file
        tay
        ldx save_device
        jsr K_SETLFS
        ldy disk_want
        lda file_at,y
        clc
        adc #<file_names
        tax
        lda file_at + 1,y
        sec
        sbc file_at,y
        ldy #>file_names
        cpx #<file_names
        bcs :+
        iny
:
        jsr K_SETNAM
        lda #NOTHING
        sta disk_have
        sta $dd04                       ; a timer that needs 65 ms
        sta $dd05
        lda #$19
        sta $dd0e
        lda #0
        jsr K_LOAD
        bcs :+                          ; not there: the next round tries again
        lda disk_want
        sta disk_have
        lda $dd0e
        and #1                          ; still running?
        sta disk_fast
:       jmp kernal_end
out:    rts
.endproc

; ---------------------------------------------------------------------------
; The saved file as it comes onto the disk: the data
; block: 7, the 256 bytes of the sector (0 and the index of the last byte in use, the address, the file, nothing), their
; check byte, 0, 0. Behind it the 5 bytes with which the header of its sector begins, to find the place. Every 4 bits become 5.
; ---------------------------------------------------------------------------
.segment "DISKOUT"
OUT_SIZE = 325 + 5
DISK_OUT: .res OUT_SIZE
.segment "RODATA"
gcr_codes: .byte 10, 11, 18, 19, 14, 15, 22, 23, 9, 25, 26, 27, 13, 29, 30, 21
.segment "BEHIND3"
.proc disk_store                        ; the file is in SAVE_OUT
        lda #<DISK_OUT
        sta p
        lda #>DISK_OUT
        sta p+1
        lda #8
        sta tmp+1                       ; bits to go in the current byte
        lda #7
        jsr put
        lda #0
        sta tmp+2                       ; the check byte
        jsr put
        lda #SAVE_SIZE + 3              ; two for the address, and it counts from 0 with these two
        jsr put
        lda #<SAVED
        jsr put
        lda #>SAVED
        jsr put
        ldx #0
:       lda SAVE_OUT,x
        jsr put
        inx
        cpx #SAVE_SIZE
        bne :-
        ldx #256 - 4 - SAVE_SIZE
:       lda #0
        jsr put
        dex
        bne :-
        lda tmp+2
        jsr put
        lda #0
        jsr put
        lda #0
        jsr put
        lda #8                          ; header: 8, check byte, sector, track. All four together give the disk's ID
        jsr put
        lda disk_known + FILE_COUNT * 2
        eor #8
        eor disk_file_t
        eor disk_file_s
        jsr put
        lda disk_file_s
        jsr put
        lda disk_file_t
        jsr put
        inc disk_save                   ; the interrupt does the rest
        rts
put:    stx save_x
        pha
        eor tmp+2
        sta tmp+2
        pla
        pha
        lsr
        lsr
        lsr
        lsr
        jsr code
        pla
        and #15
        jsr code
        ldx save_x
        rts
code:   tax
        lda gcr_codes,x
        asl
        asl
        asl
        ldx #5
bit_:   asl
        rol tmp
        dec tmp+1
        bne :+
        pha
        lda tmp
        ldy #0
        sta (p),y
        lda #8
        sta tmp+1
        pla
        inc p
        bne :+
        inc p+1
:       dex
        bne bit_
        rts
.endproc
