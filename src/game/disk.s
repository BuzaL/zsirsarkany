; ---------------------------------------------------------------------------
; Loads the big pictures from the disk while the game goes on; only with -D BACKGROUND (make background, test/background.py).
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
; disk_want  what should be there: FILE_LOGO or FILE_HOLE. Anybody can change it at any time
; disk_have  what is there, complete; NOTHING while it changes
; Saving needs the drive's own DOS: disk_quit before, disk_wait_dos and disk_install around it (save.s).
; Drives that cannot run our program: disk_fetch loads the hole with the KERNAL in front of the first round, and the picture
; does not come back.
; ---------------------------------------------------------------------------
FILE_LOGO = 0
FILE_HOLE = 1
NOTHING   = $ff
HANDOVER  = $0324               ; what the loader knows: tracks and sectors where the files begin, the disk, "BG"
DRIVE_CODE = $d000              ; the drive's program waits there, behind the I/O chips
AGAIN     = 150                 ; frames from a failure to the next try
DISK_LINE = 280
BURSTS    = 2                   ; for each frame; 3 would be over in time as well
TRIES     = 10                  ; damaged blocks until we give up
PATIENCE  = 200                 ; frames until a block must be there: motor start, the whole way of the head
BUS       = $dd00
BANK      = 2                   ; the VIC looks at $4000-$7fff
CLK_LO    = $10
DATA_LO   = $20
REST      = $ff                 ; command: switch the motor off and wait
; zero page: the 12 bytes of the picture's decruncher, which has nothing to unpack while the disk is busy
disk_to    = unpack::src        ; 2 bytes: where the current block goes
eight      = disk_to + 2        ; 8 bytes: what a burst brought
bits_left  = eight + 8
.assert unpack::class - unpack::src >= 10, error, "too few bytes in zero page"
.segment "PAGE1"
disk_state: .res 1              ; 0 nothing to do, 1 ask for the block, 2 wait until it is ready, 3 fetch it
disk_want:  .res 1
disk_have:  .res 1
disk_file:  .res 1              ; the one that is being loaded
disk_alive: .res 1              ; <> 0: our program is in the drive
disk_pause: .res 1              ; frames until the next try
disk_known: .res 5              ; from HANDOVER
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
        lda disk_alive                  ; is what we have what we want?
        beq out
        lda disk_pause
        beq :+
        dec disk_pause
        rts
:       ldx disk_want
        cpx disk_have
        beq out
        stx disk_file
        lda disk_known,x
        beq out
        sta disk_track
        lda disk_known+2,x
        sta disk_sector
        lda #NOTHING
        sta disk_have
        lda #<PLACE
        sta disk_to
        lda #>PLACE
        sta disk_to+1
        lda #TRIES
        sta disk_tries
        lda #0
        sta disk_bad
        lda #1
        sta disk_state
out:    rts
PLACE   = __PACKED_RUN__ - 2      ; the file begins with its address

busy:   dex
        beq ask
        dex
        beq waiting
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
        beq failed
        rts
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
        clc
        adc #254
        sta disk_to
        bcc :+
        inc disk_to+1
:       lda #1
        sta disk_state
        lda disk_next+1
        sta disk_sector
        lda disk_next
        sta disk_track
        beq done                        ; that was the last one
        lda disk_file                   ; is it still the right file?
        cmp disk_want
        beq still
        lda #0                          ; no: the other one from the next frame on
        sta disk_state
still:  rts
done:   lda disk_file
        sta disk_have
        jmp finish
damaged: lda #$80
        sta disk_bad
        lda #1
        sta disk_state
        dec disk_tries
        beq failed
        rts
failed: lda #AGAIN
        sta disk_pause
finish: lda #REST
        jsr disk_send
        lda #BANK
        sta BUS
        lda #0
        sta disk_state
        rts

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
        cmp disk_known+4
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
.endproc

.segment "BOOT2"
.proc disk_setup                        ; at the start; the opening picture is there already
        jsr take_save                   ; (A = device number)
        lda #0
        sta disk_state
        sta disk_want                   ; FILE_LOGO
        sta disk_have
        sta disk_pause
        sta disk_alive
        ldx #0
        lda #$34
        sta $01
        move_pages __DRV_LOAD__, DRIVE_CODE, 4
        lda #$35
        sta $01
        lda HANDOVER+5
        cmp #'B'
        bne no
        lda HANDOVER+6
        cmp #'G'
        bne no
        ldx #4
:       lda HANDOVER,x
        sta disk_known,x
        dex
        bpl :-
        inc disk_alive
no:     rts
.endproc

; ---------------------------------------------------------------------------
; Around saving. The KERNAL does the talking, as in src/fastload.s; interrupts are off.
; ---------------------------------------------------------------------------
.segment "CODE2"
K_SECOND = $ff93
K_CIOUT  = $ffa8
K_UNLSN  = $ffae
K_LISTEN = $ffb1
ATN_LO   = $08

.proc disk_quit                         ; the drive's program goes when it sees ATN
        lda disk_alive
        beq out
        lda #0
        sta disk_state                  ; (what was half loaded: disk_have is NOTHING)
        lda #ATN_LO | DATA_LO | BANK
        sta BUS
        ldx #50
        jsr disk_delay
        lda #BANK
        sta BUS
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
        lda disk_alive
        beq out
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

.import __DRVBOOT_LOAD__, __DRVBOOT_RUN__, __DRVBOOT_SIZE__, __DRV_SIZE__
BOOT_LEN = 96
        .assert __DRVBOOT_SIZE__ <= BOOT_LEN, lderror, "first piece too long"
.proc disk_install                      ; the program goes back into the drive
        lda disk_alive                  ; it was not there before either
        beq out
        lda #0
        sta disk_alive
        ldx #0                          ; its first piece, 32 bytes at a time
write:  stx p
        lda #'W'
        ldy #>__DRVBOOT_RUN__
        jsr command
        bne out
        lda #32
        jsr K_CIOUT
:       ldx p
        lda __DRVBOOT_LOAD__,x
        jsr K_CIOUT
        inc p
        lda p
        and #31
        bne :-
        jsr K_UNLSN
        ldx p
        cpx #BOOT_LEN
        bne write
        lda #'E'                        ; and start it
        ldx #<__DRVBOOT_RUN__
        ldy #>__DRVBOOT_RUN__
        jsr command
        bne out
        jsr K_UNLSN
        sei
        lda #BANK
        sta BUS
        ldx #0
        ldy #0
hello:  bit BUS                         ; it pulls CLK, 0.7 s at most
        bvc alive
        inx
        bne hello
        iny
        bne hello
out:    rts
alive:  lda #DATA_LO | BANK
        sta BUS
        jsr until_free
        bcs out
        lda #<DRIVE_CODE                ; the rest
        sta p
        lda #>DRIVE_CODE
        sta p+1
        ldx #0
next:   lda #$34
        sta $01
        lda (p,x)
        ldy #$37
        sty $01
        jsr disk_send
        inc p
        bne :+
        inc p+1
:       lda p
        cmp #<(DRIVE_CODE + __DRV_SIZE__)
        bne next
        lda p+1
        cmp #>(DRIVE_CODE + __DRV_SIZE__)
        bne next
        lda #BANK
        sta BUS
        ldx #1                          ; it is busy with its tables for a moment
        jsr disk_delay
        ldx #0
        jsr until_free
        bcs out
        lda #REST
        jsr disk_send
        lda #BANK
        sta BUS
        inc disk_alive
        rts
until_free:                             ; carry set: in vain
        ldy #0
:       bit BUS
        bvs free
        inx
        bne :-
        iny
        bne :-
        sec
        rts
free:   clc
        rts

command:                                ; "M-" A, address Y/X to channel 15; Z = 0: nobody there
        sta q
        stx q+1
        sty r
        lda #0
        sta $90
        lda save_device
        jsr K_LISTEN
        lda #$6f
        jsr K_SECOND
        lda $90
        bne :+
        lda #'M'
        jsr K_CIOUT
        lda #'-'
        jsr K_CIOUT
        lda q
        jsr K_CIOUT
        lda q+1
        jsr K_CIOUT
        lda r
        jsr K_CIOUT
        lda #0
:       rts
.endproc

K_LOAD = $ffd5
.segment "RODATA"
hole_name: .byte "HOLE"
.segment "CODE2"
.proc disk_fetch
        lda disk_alive
        bne out
        lda disk_have
        cmp #FILE_HOLE
        beq out
        lda save_device
        cmp #8
        bcc out
        ldx #24
        jsr clear_row
        lda #CH_DOT                     ; "...", as in the loader
        sta SCREEN + 24*40 + 18
        sta SCREEN + 24*40 + 20
        sta SCREEN + 24*40 + 22
        sei
        jsr kernal_begin
        jsr kernal_on
        lda #1                          ; to the address in the file
        tay
        ldx save_device
        jsr K_SETLFS
        lda #4
        ldx #<hole_name
        ldy #>hole_name
        jsr K_SETNAM
        lda #NOTHING
        sta disk_have
        lda #0
        jsr K_LOAD
        bcs :+                          ; not there: the next round tries again
        lda #FILE_HOLE
        sta disk_have
:       jmp kernal_end
out:    rts
.endproc
