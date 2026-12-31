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
; character sets 1 to 3: only a round and the picture on the screen use those (table_half; copy_sets repairs them). With that part
; the show begins, and its interrupt calls disk_frame as the game's does: the other part comes while it goes on.
;
; disk_want  what should be there: FILE_LOGO, FILE_HOLE or FILE_TABLE. Anybody can change it at any time
; disk_have  what is there, complete; NOTHING while it changes
; disk_save  1 = the saved file is to be written: disk_store has put it into DISK_OUT, the way it comes onto the disk (GCR). It
;            is always one block at the same place, so nothing else on the disk changes and nobody has to wait: 5 bytes
;            of the 330 go out in each frame, then the drive writes.
;            Before that the file's block is read: is it our disk, and is the file still there?
; What if there is no disk, or another one? Nobody waits (but see vortex.s, load_frame): it is tried again after a pause, which gets longer each time.
;            disk_missing is not 0 then. The drive keeps our program; its search ends by itself after 8 or 9 s.
; What if the drive has been reset, or switched off and on? Our program does not answer any more (disk_alive = LOST). As soon as something is wanted
;            the DOS gets a small piece of program that fetches ours again from the disk (src/start.s), one byte in each frame (revive).
; When SAVED is not on the disk, disk_quit gives the drive back to its DOS and the KERNAL saves it.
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
FILE_SAVED = 7                  ; only read to see that it is there, before it is written
NOTHING   = $ff
HANDOVER  = $0324               ; what the loader knows: tracks and sectors where the files begin, the disk, "BG"
AGAIN     = 38                  ; from a failure to the next try, in steps of 4 frames: 3 s. Then twice as long each time, up to 20 s
AGAIN_SOON = 8                  ; the same while a round waits for the disk
DISK_LINE = 280
BURSTS    = 2                   ; for each frame; 3 would be over in time as well
TRIES     = 10                  ; damaged blocks until we give up
PATIENCE  = 200                 ; frames until a block must be there: motor start, the whole way of the head. Then the disk counts as missing
HANGS     = 4                   ; so many times that: the drive will never come back by itself (another format, for example)
LOST      = $80                 ; disk_alive: a 1541, but our program is gone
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
gcr_full   = eight              ; <> 0: five bytes are ready to go out (the drive sends nothing at that time)
gcr_group  = eight + 1          ; the next four bytes to be encoded, 0 to 65
.assert unpack::class - unpack::src >= 10, error, "too few bytes in zero page"
.segment "BSS"
disk_end:   .res 1              ; <> 0: from this page on the file is still there (BLACK HOLE behind RED ZONE, see zone.s)
.segment "PAGE1"
disk_state: .res 1              ; 0 nothing to do, 1 ask for the block, 2 wait until it is ready, 3 fetch it
disk_want:  .res 1
disk_have:  .res 1
disk_fast:  .res 1              ; <> 0: the KERNAL loads in no time
disk_file:  .res 1              ; the one that is being loaded
disk_alive: .res 1              ; 1: our program is in the drive, LOST: it has been there, 0: this drive cannot run it
disk_pause: .res 1              ; until the next try, in steps of 4 frames
disk_rest:  .res 1              ; and how long it was the last time
disk_missing: .res 1            ; <> 0: nothing comes any more, or not from our disk
table_half: .res 1              ; bit 0: the second part of FILE_TABLE is there; bit 7: the first one is there, only the second has to come again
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

no_loader = disk_known + FILE_COUNT * 2 ; (the disk's ID, which only our program in the drive needs)

.segment "CODE2"
.proc disk_frame                        ; called by the interrupt at DISK_LINE; may use A, X and Y
        ldx disk_state
        beq :+
        jmp busy
:       lda disk_dying
        beq :+
        dec disk_dying
        bne out
        lda #BANK
        sta BUS
:       lda disk_alive
        beq out
        lda disk_pause
        beq :+
        lda frame
        and #3
        bne out
        dec disk_pause
out:    rts
:       ldx disk_want                   ; is what we have what we want?
        cpx disk_have
        bne :+
        lda disk_save
        beq out
:       bit BUS                         ; CLK is low: it still looks for something that somebody else has asked for
        bvs :+
        jmp patience
:       lda disk_alive
        bpl :+
        jmp revive
:       lda disk_save
        beq :+
        ldx #FILE_SAVED
        lda disk_file_t
        ldy disk_file_s
        jmp begin
:       cpx #FILE_TABLE                 ; (X = disk_want, and that is not disk_have)
        bne :+
        lda table_half
        lsr
        bcs :+
        inx
:       ldy disk_known + FILE_COUNT,x
        lda disk_known,x
        cpx #FILE_ZONE
        bcc :+
        ldy next_file+1
        lda next_file
:       cmp #0
        beq out
begin:  stx disk_file
        sta disk_track
        sty disk_sector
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
        rts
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
        jsr disk_answers
        bcs gone
        lda #PATIENCE
        sta disk_wait
        inc disk_state
        rts
gone:   jmp disk_lost

waiting: bit BUS
        bvs :+                          ; CLK is free: the block lies in the drive's memory
        jmp patience
:       lda #33
        sta disk_part
        txa
        sta disk_sum
        inc disk_state
        rts

complete: lda disk_sum                  ; 7 (the first byte of a data block) and the block with its check byte
        cmp #7
        bne damaged
        lda #0
        sta disk_bad
        sta disk_missing
        sta disk_rest
        ldx disk_file
        cpx #FILE_SAVED
        beq store
        jsr right_file
        bne rests                       ; no: the other one from the next frame on
        lda disk_to
        clc
        adc #254
        sta disk_to
        bcc :+
        inc disk_to+1
:       lsr disk_state                  ; 3 -> 1
        lda disk_next+1
        sta disk_sector
        lda disk_next
        sta disk_track
        beq done                        ; that was the last one
        lda disk_to+1
        cmp disk_end
        beq done                        ; the rest is still there. ZONE and FILM do not go on in the last page of the hole's place: this is another file
        cmp #>(__PACKED_RUN__ + $1200)  ; (somebody has copied the files to another disk, and next_file is wrong there)
        bcc :+
        cpx #FILE_ZONE
        bcs failed
:       lda disk_save                   ; in between, the saved file may go out
        bne store
        rts
done:   cpx #FILE_TABLE + 1
        bne :+
        inc table_half                  ; that was the first half of the show, the other one follows
        bpl rests
        dex                             ; or it has been there all the time
:       stx disk_have
        jmp finish
damaged: lda disk_missing               ; it has not found anything at all
        bne failed
        lda #$80
        sta disk_bad
        lda #1
        sta disk_state
        dec disk_tries
        beq failed
        rts
failed: jsr disk_failed
finish: lda #REST
        jsr disk_send
        lda #BANK
        sta BUS
rests:  lda #0
        sta disk_state
        sta disk_end
        rts

; --- writing: command $fe, the track, then DISK_OUT ---
store:  lda #WRITE
        jsr disk_send
        lda disk_file_t
        jsr disk_send
        lda #0
        sta gcr_full
        sta gcr_group
        lda #4
        sta disk_state
        bne freed
more:   dex
        bne written
        lda gcr_full                    ; not ready: in the next frame
        beq freed
        ldx #0
:       lda eight+2,x
        jsr disk_send
        inx
        cpx #5
        bne :-
        dec gcr_full
        lda gcr_group
        cmp #66
        bne freed
        inc disk_state
        lda #PATIENCE
        sta disk_wait
        jsr disk_answers
        bcc :+
        jmp disk_lost
freed:  lda #BANK
        sta BUS
:       rts
written: dex
        beq :+
        jmp revive_step
:       bit BUS                         ; CLK is free: done
        bvs :+
        jmp patience
:       lda disk_missing                ; or it has not found the place
        beq :+
        jmp failed
:       lda #REST                       ; or is CLK free because the drive has been reset? Then it is written once more
        jsr disk_send
        jsr disk_answers
        bcc :+
        jmp disk_lost
:       tya                             ; (0, from disk_send)
        sta disk_save
        lda disk_file
        cmp #FILE_SAVED
        bne :+
        jmp rests
:       lda #1                          ; go on with the pictures
        sta disk_state
        rts
.endproc

right_file:                             ; Z: disk_file is still what is wanted
        lda disk_file
        cmp #FILE_TABLE + 1
        bne :+
        lda #FILE_TABLE
:       cmp disk_want
        rts
patience:                               ; CLK is low: the drive is busy, but not for ever
        dec disk_wait
        bne :+
        lda #PATIENCE
        sta disk_wait
        inc disk_missing
        lda disk_missing
        cmp #HANGS
        bne :+
        jmp disk_leave
:       rts
.segment "LATE"
.proc disk_leave                        ; the drive's program goes when it sees ATN; here: while the game goes on
        lda #ATN_LO | DATA_LO | BANK
        sta BUS
        lda #50
        sta disk_dying
.endproc                                ; falls through
.proc disk_lost
        ldx #LOST
        stx disk_alive
        ldx #1
        stx disk_missing
        dex
        stx disk_state
        ldx #AGAIN_SOON
        stx disk_pause
        rts
.endproc
.proc disk_failed                       ; not this time. When once more?
        lda disk_file
        cmp #FILE_SAVED
        bne :+
        lda disk_missing                ; the disk is there, but that block is not what it should be: enough
        bne later
        sta disk_save
        inc unsaved
        rts
:       cmp #FILE_ZONE                  ; these two are not that important: be content with what is there
        bcc later
        cmp disk_want
        bne later
        lda disk_have
        sta disk_want
later:  lda #1
        sta disk_missing
        lda state
        cmp #S_LOAD
        lda #AGAIN_SOON
        bcs :++                         ; somebody waits for it
        lda disk_rest
        asl
        bcs :+
        adc #AGAIN
        bcc :++
:       lda #$ff
:       sta disk_rest
        sta disk_pause
        rts
.endproc
.proc disk_answers                      ; does our program say "busy"? Carry clear: yes
        lda #BANK
        sta BUS
        ldx #50
:       bit BUS
        bvc :+
        dex
        bne :-
        sec
        rts
:       clc
        rts
.endproc

; --- our program has gone, and something is wanted ---
revive: lda #REST                       ; or is it back? (The DOS does not listen to this)
        jsr disk_send
        jsr disk_answers
        bcs :+
        lda #1
        sta disk_alive
        rts
:       tya                             ; no: "words" for the DOS. (A = 0: disk_send leaves Y = 0)
        sta disk_place
        sta disk_next
        lda #PATIENCE
        sta disk_wait
        lda #6
        sta disk_state
        rts
; State 6: the commands in "words" for the DOS, one thing in each frame. disk_next counts them, for a command of n bytes: 0 the line ATN,
; 1 "listen", 2 the command channel, then the n bytes, n + 3 ATN again, n + 4 "unlisten": now it does what it has been told
.proc revive_step
        ldy disk_place
        ldx words,y
        beq over
        stx disk_part
        ldx #ATN_LO | BANK
        ldy disk_next
        beq edge
        lda save_device
        ora #$20
        dey
        beq send
        lda #$6f
        dey
        beq send
        cpy disk_part
        beq :+
        bcc :+
        dey
        cpy disk_part
        beq edge
        lda #$3f
send:   clc
        bcc say                         ; always
:       ldx #BANK                       ; one of its bytes. Carry: the last one
        php
        tya
        clc
        adc disk_place
        tay
        lda words,y
        plp
say:    jsr disk_dos
        bcs not_yet
        lda #PATIENCE
        sta disk_wait
        inc disk_next
        lda disk_next
        sec
        sbc disk_part
        cmp #5
        bne out
        lda #BANK
        sta BUS
        lda #0
        sta disk_next
        lda disk_place
        sec
        adc disk_part
        sta disk_place
out:    rts
edge:   txa
        ora #CLK_LO
        sta BUS
        inc disk_next
        rts
over:   lda #AGAIN_SOON                 ; the drive is busy now, and then our program should answer
        sta disk_pause
        txa
        sta disk_state
        rts
not_yet: bne nobody
        dec disk_wait
        bne out
nobody: lda #BANK                       ; there is no drive
        sta BUS
        lda #0
        sta disk_state
        jmp disk_failed::later
.endproc
.segment "CODE2"
; --- a byte for the DOS, as the KERNAL does it: A, X = the lines that stay as they are, carry = the last one. CLK is low when this begins and
; ends. Carry clear: it has been taken; else A = 0: the drive is busy, A <> 0: nobody is there. 1100 to 1700 cycles ---
.proc disk_dos
        sta disk_byte
        stx disk_size
        ror disk_sum                    ; bit 7: the last one
        txa
        ora #CLK_LO
        sta BUS
        tay                             ; Y = with CLK low
        nop
        nop
        nop
        bit BUS                         ; DATA is held by whoever listens
        bmi nobody
        stx BUS                         ; ready to send
        lda #0
        ldx #60
:       bit BUS                         ; and he is ready?
        bmi ready
        dex
        bne :-
        sty BUS                         ; no. But perhaps just now?
        ldx #30
:       dex
        bne :-
        bit BUS
        bmi bits
        sec                             ; (A = 0)
        rts
ready:  bit disk_sum
        bpl bits
        ldx #80                         ; the last one: we wait until he shows that he has noticed
:       bit BUS
        bpl :+
        dex
        bne :-
        beq nobody
:       ldx #80
:       bit BUS
        bmi bits
        dex
        bne :-
        beq nobody
bits:   ldx #8
bit_:   tya                             ; CLK low and the bit ...
        lsr disk_byte
        bcs :+
        ora #DATA_LO
:       sta BUS
        lda #12
:       sbc #1                          ; (about 60 cycles)
        bcs :-
        lda BUS                         ; (what we have written there)
        and #$3f & <~CLK_LO
        sta BUS                         ; ... and CLK high: it counts
        lda #6
:       sbc #1
        bcs :-
        dex
        bne bit_
        sty BUS
        ldx #120                        ; he has got it
        nop
        nop
:       bit BUS
        bpl taken
        dex
        bne :-
nobody: lda #1
        sec
        rts
taken:  rts                             ; carry is clear
.endproc
.segment "LATE2"
; the disk, please; then a piece of program that lies in the DOS's command buffer itself ($0200): it reads the block of FAST START, and if that is the
; right one it goes on in there (src/start.s)
.include "../start.inc"
words:  .byte 2, "I0"
        .byte word_end - word, "M-E", $05, $02
word    = * - 5
.org $0205
        lda #START_TRACK
        sta $06
        lda #START_SECTOR
        sta $07
        lda #$80
        sta $00
:       lda $00
        bmi :-
        ldx $0300 + START_BLOCK
        cpx #<START_MAGIC
        bne :+
        ldx $0301 + START_BLOCK
        cpx #>START_MAGIC
        beq :++
:       rts
:       jmp $0302 + START_BLOCK
        .assert * <= $022a, error, "the DOS's command buffer is not that long"
.reloc
word_end: .byte 0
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
        inx                             ; (0)
        jmp burst_there
        .segment "LATE"
burst_there:
        ldy disk_place
        lda disk_part
        cmp #33
        bne @data
        lda eight+5                     ; the next block
        sta disk_next
        lda eight+6
        sta disk_next+1
        lda eight+3                     ; the first burst: the block's header, is it the right one?
        cmp disk_track
        bne @other
        eor eight                       ; the four of them give the disk's ID
        eor eight+1
        eor eight+2
        cmp disk_known + FILE_COUNT * 2
        bne @other
        lda eight+2
        cmp disk_sector
        bne @other
        ldy disk_file
        cpy #FILE_SAVED
        bne @ours
        lda eight+7                     ; only a look: does it begin as our file does?
        eor #<SAVED
        eor eight+6
        eor #SAVE_SIZE + 3
        ora eight+5
        beq @nothing
@other: inc disk_sum
@nothing: ldy #0                        ; nothing of it is kept
        beq :++                         ; always
@ours:  jsr right_file
        bne @nothing
        lda #NOTHING                    ; from here on something else is there
        sta disk_have
        ldy #254
        ldx eight+5
        bne :+
        ldy eight+6                     ; the last block: index of the last byte in use, counted from the
        dey                             ; two bytes in front
:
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

.segment "BOOT2"
.proc disk_setup                        ; at the start; the opening picture is there already
        jsr film_stash                  ; (A = device number; calls take_save)
        lda #0
        sta disk_state
        sta disk_want                   ; FILE_LOGO
        sta disk_have
        sta disk_pause
        sta disk_rest
        sta disk_missing
        sta disk_alive
        sta disk_fast
        sta disk_save
        sta disk_dying
        sta disk_left
        sta disk_end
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
:       and #<~1                        ; "F" or "G": the loader has been here, so there is a disk that can be waited for. Else somebody has started
        eor #'F'                        ; GAME alone
        sta no_loader
        rts
.endproc

; ---------------------------------------------------------------------------
; Around saving. The KERNAL does the talking, as in src/fastload.s; interrupts are off.
; ---------------------------------------------------------------------------
.segment "CODE2"
K_UNLSN  = $ffae
K_LISTEN = $ffb1
ATN_LO   = $08

.proc disk_quit                         ; the same for save.s, which waits for it: disk_wait_dos is next
        lda disk_alive
        lsr                             ; (not if it is LOST)
        bcc out
        jsr disk_leave
        ldx #50
        jsr disk_delay
        lda #BANK
        sta BUS
        txa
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

.segment "CODE3"
.proc disk_delay                        ; X times 10 ms (lines 0 and 256)
        lda $d012
        bne disk_delay
:       lda $d012
        beq :-
        dex
        bne disk_delay
        rts
.endproc
.segment "CODE2"

.proc disk_wait_dos                     ; a 1541 needs up to two seconds
        lda disk_left
        beq out
        lda #0
        sta disk_left
        ldx #150
        jsr disk_delay
        lda #40
        sta disk_wait
:       txa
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
        bcs :+
out:    rts
:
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
        ldx #0
        stx disk_missing
        sta $dd04                       ; a timer that needs 65 ms
        sta $dd05
        lda #$19
        sta $dd0e
        txa
        jsr K_LOAD
        bcs :++                         ; not there: it is tried again
        lda disk_want
        sta disk_have
        eor #FILE_TABLE
        bne :+
        lda #1                          ; (both parts: table_fetch)
        sta table_half
:       lda $dd0e
        and #1                          ; still running?
        sta disk_fast
:       lda no_loader                   ; (then a round begins without its hole)
        bne :+
        rol disk_missing
:       jmp kernal_end
.endproc

; ---------------------------------------------------------------------------
; The saved file as it comes onto the disk: the data
; block: 7, the 256 bytes of the sector (0 and the index of the last byte in use, the address, the file, nothing), their
; check byte, 0, 0. Behind it the 5 bytes with which the header of its sector begins, to find the place. Every 4 bits become 5.
; ---------------------------------------------------------------------------
.segment "RODATA"
gcr_codes: .byte 10, 11, 18, 19, 14, 15, 22, 23, 9, 25, 26, 27, 13, 29, 30, 21
.segment "BEHIND3"
.proc disk_store                        ; the file is in SAVE_OUT
        lda disk_file_t
        sta OUT+83
        eor disk_file_s
        eor #8
        eor disk_known + FILE_COUNT * 2
        sta OUT+81
        lda disk_file_s
        sta OUT+82
        ldx #SAVE_SIZE + 3
        lda #0
:       eor OUT+1,x
        dex
        bpl :-
        sta OUT+77
        inc disk_save                   ; the interrupt does the rest
        rts
.endproc
.proc gcr_four                          ; the next four bytes: 0-17 the data, 18-63 nothing but 0, 64 and 65 the check byte and the header
        lda gcr_group
        cmp #18
        bcc small
        sbc #45
        cmp #21
        bcs zero
        cmp #19
        bcs small
zero:   lda #18
small:  asl
        asl
        tax
        ldy #0
        lda #8
        sta tmp+1
        lda #4
        sta tmp+2
next:   lda OUT,x
        inx
        stx save_x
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
        dec tmp+2
        bne next
        inc gcr_group
        inc gcr_full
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
        sta eight+2,y
        iny
        lda #8
        sta tmp+1
        pla
:       dex
        bne bit_
        rts
.endproc
.segment "SPARE"
.proc save_step                         ; once per frame while something is being written
        lda disk_state
        cmp #4
        bne :+
        lda gcr_full
        bne :+
        jsr behind
        jsr gcr_four
        jmp front_again
:       rts
.endproc
