; ---------------------------------------------------------------------------
; Keeps the table of high scores and the player's own settings on the disk, in the file SAVED. The
; loader puts it at SAVED before the game starts. Writing needs the KERNAL: its variables
; (pages 0, 2 and 3) are ours while the game runs, so ours are put aside for that time.
; Nothing happens when the program did not come from a disk drive.
; ---------------------------------------------------------------------------
SAVED      = $0334              ; free for programs, and the unpacker does not touch it
SAVE_SUM1  = 3 + 3 + SETTINGS     ; up to here as in the first versions, which had no table
SAVE_TABLE = SAVE_SUM1 + 1
SAVE_SIZE  = SAVE_TABLE + TABLE_SIZE + 1
ASIDE      = CHARSET + $800 + DYN*8     ; a hole's pictures: not in use outside of a round
K_RESTOR   = $ff8a
K_SETLFS   = $ffba
K_SETNAM   = $ffbd
K_OPEN     = $ffc0
K_CLOSE    = $ffc3
K_SAVE     = $ffd8
SAVE_FROM  = $fb                ; zero page: where the data begins

.segment "BSS"
save_device:  .res 1            ; the drive the game came from; less than 8: none
unsaved:      .res 1            ; <> 0: there is something new to save
saved_place:  .res 1            ; the line of the language menu + $80; directly behind it (src/film/film.inc)
.segment "RODATA"
save_magic:   .byte "ZS", SETTINGS         ; on the disk the line of the language menu stands in place of the first one
save_wipe:    .byte "S0:"
save_name:    .byte "SAVED", FILE_SUFFIX
SAVE_NAME_LEN = * - save_name

.segment "BOOT2"
.proc take_save                         ; start-up code: A = device number
        sta save_device
        ldx #<__NEAR_SIZE__             ; the variables behind the pointers
        lda #0
:       sta __NEAR_RUN__ - 1,x
        dex
        bne :-
        ldx #SETTINGS-1                 ; without a file: like the normal mode
        lda #2
:       sta custom,x
        dex
        bpl :-
        ldx #2
:       lda SAVED,x
        cmp save_magic,x
        bne no
        dex
        bne :-
        ldx #SAVE_SUM1-1
        jsr save_sum
        cmp SAVED + SAVE_SUM1
        bne no
        ldx #SETTINGS-1
:       lda SAVED+6,x
        cmp setting_max,x               ; (never trust a file)
        beq :+
        bcs no
:       dex
        bpl :--
        ldx #SETTINGS-1
:       lda SAVED+6,x
        sta custom,x
        dex
        bpl :-
        ldx #2
:       lda SAVED+3,x
        sta high,x
        dex
        bpl :-
        jmp take_table
no:     rts
.endproc
.segment "BOOT3"
.proc take_table
        ldx #SAVE_SIZE-2
        jsr save_sum
        cmp SAVED + SAVE_SIZE - 1
        bne no
        ldx #TABLE_SIZE-1
:       lda SAVED + SAVE_TABLE,x
        sta table,x
        dex
        bpl :-
no:     rts
.endproc

.ifndef TAPE
.ifndef CART
.segment "SPARE"
OUT:          .byte 7, 0, SAVE_SIZE + 3, <SAVED, >SAVED
SAVE_OUT:     .res 65, 0        ; the file: its own place is full of variables
              .byte 0, 0,  0, 0, 0, 0,  0, 0, 0, 0,  8, 0, 0, 0
.else
.segment "SAVEOUT"
SAVE_OUT:     .res 65
.endif
.assert SAVE_SIZE = 65, error, "SAVE_OUT has another size than the file"
.segment "CODE2"
.proc new_sum                           ; the same as save_sum for SAVE_OUT
        lda #$a5
        clc
:       eor SAVE_OUT,x
        rol
        dex
        bpl :-
        rts
.endproc
.endif
.segment "BOOT3"
.proc save_sum                          ; A = the check byte of what is there up to X
        lda #$a5
        clc
:       eor SAVED,x
        rol                             ; the order counts too
        dex
        bpl :-
        rts
.endproc

.segment "CODE2"
.ifdef CART                             ; save_game: cart.s
.elseif .defined(TAPE)
.proc save_game                         ; there is no disk
        rts
.endproc
.else
; --- the KERNAL needs its place: around everything it does for us. Interrupts are off ---
.proc kernal_begin
        ldx #0
        stx $d01a                       ; the picture stays, but no sprites and no sound
        stx $d015
        stx $d418
        lda #$1b
        sta $d011
:       lda $00,x                       ; our variables aside
        sta ASIDE,x
        lda $0200,x
        sta ASIDE+$100,x
        lda $0300,x
        sta ASIDE+$200,x
        lda #0
        sta $0200,x
        sta $0300,x
        cpx #2                          ; ($00 and $01 are the processor's port)
        bcc :+
        sta $00,x
:       inx
        bne :--
        rts
.endproc
.proc kernal_on
        lda #$37                        ; the KERNAL comes back
        sta $01
        jsr K_RESTOR
        jsr disk_wait_dos
        lda #<nmi                       ; the RESTORE key does nothing
        sta $0318
        lda #>nmi
        sta $0319
        lda #3
        sta $9a
        rts
.endproc
.proc kernal_end
        sei
        lda #$35
        sta $01
        ldx #2                          ; and ours back
:       lda ASIDE,x
        sta $00,x
        inx
        bne :-
:       lda ASIDE+$100,x
        sta $0200,x
        lda ASIDE+$200,x
        sta $0300,x
        inx
        bne :-
chips_again:                            ; (also src/film/kernel.s)
        lda #$7f
        sta $dc0d
        lda $dc0d
        lda #$ff
        sta $dc02
        sta $d015
        sta $d019
        lda #0                          ; (not txa: the film loader comes here with any X)
        sta $dc03
        lda #$1f
        sta $d418
        ldx event
        lda ev_line,x
        sta $d012
        lda #1
        sta $d01a
        cli
        rts
.endproc

.proc save_game                         ; takes a few seconds; the music is silent for that long
        lda unsaved
        bne :+
out:    rts
:       lda save_device
        cmp #8
        bcc out
@wait:  jsr save_step
        lda disk_state                  ; the last one is still on its way: it needs the same place
        and #6
        eor #4
        bne :+
        lda disk_missing
        beq @wait
        rts                             ; nothing goes on there: another time
:       lda #0
        sta unsaved
        ldx #2                          ; the file
:       lda save_magic,x
        sta SAVE_OUT,x
        lda high,x
        sta SAVE_OUT+3,x
        dex
        bpl :-
        lda saved_place
        sta SAVE_OUT
        ldx #SETTINGS-1
:       lda custom,x
        sta SAVE_OUT+6,x
        dex
        bpl :-
        ldx #SAVE_SUM1-1
        jsr new_sum
        sta SAVE_OUT + SAVE_SUM1
        ldx #TABLE_SIZE-1
:       lda table,x
        sta SAVE_OUT + SAVE_TABLE,x
        dex
        bpl :-
        ldx #SAVE_SIZE-2
        jsr new_sum
        sta SAVE_OUT + SAVE_SIZE - 1
        lda disk_alive
        beq by_kernal
        lda disk_file_t
        beq :+
        jsr behind
        jsr disk_store                  ; nobody has to wait
        jmp front_again
:
by_kernal:
        ldx #24
        jsr clear_row
        print t_saving, 24, 0, 1
        sei
        jsr disk_quit                   ; the drive needs its own DOS now
        jsr kernal_begin
        ldx #SAVE_SIZE-1
:       lda SAVE_OUT,x
        sta SAVED,x
        dex
        bpl :-
        jsr kernal_on
        lda #15                         ; the old file goes
        tay
        ldx save_device
        jsr K_SETLFS
        lda #SAVE_NAME_LEN + 1          ; (without the type)
        ldx #<save_wipe
        ldy #>save_wipe
        jsr K_SETNAM
        jsr K_OPEN
        php
        lda #15
        jsr K_CLOSE
        plp
        bcs :+                          ; no drive
        lda #1                          ; the new one comes
        tay
        ldx save_device
        jsr K_SETLFS
        lda #SAVE_NAME_LEN
        ldx #<save_name
        ldy #>save_name
        jsr K_SETNAM
        lda #<SAVED
        sta SAVE_FROM
        lda #>SAVED
        sta SAVE_FROM+1
        lda #SAVE_FROM
        ldx #<(SAVED + SAVE_SIZE)
        ldy #>(SAVED + SAVE_SIZE)
        jsr K_SAVE
:
        jmp kernal_end
.endproc
.endif
