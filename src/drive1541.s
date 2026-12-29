; ---------------------------------------------------------------------------
; Fast loader, the part that runs in the 1541 (1 MHz 6502, 2 KB RAM). Included by
; fastload.s, sent to the drive when the player has chosen a language.
;
; It uses no routine of the drive's ROM: own head stepping, own GCR reading, own serial
; protocol. The only ROM things: "M-W"/"M-E" bring it in, $22 tells the track the head is
; on, and JMP ($FFFC) restarts the DOS at the end.
;
; What it does: the C64 names a track and the sector it needs next, the drive sends that
; sector or any other one of the track that comes by sooner and was not sent yet. So a
; track takes about three turns, whatever the interleave of the disk is.
;
; Bus, lines ATN / CLK / DATA (a drive output bit of 1 pulls the line low):
;   CLK low from the drive     busy
;   both free                  ready: for a command, or with a sector to send
;   command, C64 to drive      2 bytes (track or 0 = finish, needed sector + $80 if the
;                              last sector arrived damaged + $40: any other is
;                              as good, + $20: only this one), bit 7 first; DATA low = 1, valid when CLK changes
;   sector, drive to C64       33 bursts of 8 bytes, two bits at once on CLK and DATA. The
;                              C64 starts each burst right after a badline with three
;                              edges on DATA, the drive locks on to within 2.3 us
;   ATN low                    the C64 has given up: restart the DOS
; ---------------------------------------------------------------------------
BUS     = $1800                 ; VIA 1 port B
HEAD    = $1c00                 ; VIA 2 port B: stepper, motor, LED, density, sync
DISK    = $1c01                 ; VIA 2 port A: the byte under the head
CA2_CB2 = $1c0c
GROUPS  = 65                    ; 5 GCR bytes = 4 bytes; 65 of them in a data block

; Each GCR group is taken apart while it is read, into 8 table indexes, one per nybble.
; Every array has entries 1-65 for the data block (65 comes first) and 66 for the header.
ix_a    = $00                   ; aaaaa--- first byte, high nybble
ix_c    = $42                   ; --ccccc-
ix_d    = $84                   ; ddddd---
ix_g    = $0100                 ; gggg000g pushed on the stack
ix_h    = $0142                 ; ---hhhhh
ix_b    = $0600                 ; 0bb00bbb
ix_f    = $0642                 ; --fffff-
ix_e    = $0684                 ; ee000eee
TABLE   = $0700                 ; index to the four bits to put on the bus
T_A     = TABLE                 ; six tables, in the gaps of each other
T_B     = TABLE + 7
T_C     = TABLE + 121
T_E     = TABLE
T_G     = TABLE + 1
T_H     = TABLE

.segment "DRVZP" : zeropage
bits:   .res 1
bits2:  .res 1
limit:  .res 1
cur:    .res 1                  ; track under the head
trk:    .res 1                  ; track the C64 wants
need:   .res 1                  ; sector it needs next, bit 7: the last one was damaged
sector: .res 1
per_track: .res 1
stack:  .res 1
time:   .res 3                  ; until the search is given up
sent:   .res 32                 ; sectors of this track the C64 has already

; ---- the first piece, brought by M-W: fetches the rest ----
.segment "DRVBOOT"
.import __DRV_RUN__, __DRV_SIZE__
        sei
@quiet: ldx #0                          ; first let the bus come to rest for 3 ms: the C64 and
@still: lda BUS                         ; a second drive may still hold a line
        and #$85
        bne @quiet
        inx
        bne @still
        ldx #>(__DRV_SIZE__ + $ff)
        ldy #<-__DRV_SIZE__             ; so that Y ends at 0
        lda #$08
        sta BUS                         ; "here I am"
@hello: lda BUS
        lsr
        bcc @hello                      ; until the C64 pulls DATA
        lda #0
        sta BUS
@byte:  lda #1
        sta bits2
@low:   lda BUS                         ; see getbyte
        bmi @quit
        lsr
        and #2
        beq @low
        rol bits2
@high:  lda BUS
        lsr
        and #2
        bne @high
        rol bits2
        bcc @low
        lda bits2
@put:   sta __DRV_RUN__ - <-__DRV_SIZE__,y
        iny
        bne @byte
        inc @put+2
        dex
        bne @byte
        jmp drive
@quit:  jmp ($fffc)

; ---- the rest ----
.segment "DRV"
drive:  lda #$08                        ; busy
        sta BUS
        ldx #$ff
        txs
        inx
        stx trk
        lda $22
        bne @known                      ; the DOS does not know: any track will do, the
        lda #18                         ; first header read tells the truth
@known: sta cur
        lda #$ee                        ; read, byte ready sets the V flag
        sta CA2_CB2
        lda HEAD
        ora #$0c                        ; motor and LED on
        sta HEAD
        ldx #15                         ; the table: every GCR code in its six positions
@code:  lda gcr,x
        lsr
        lsr
        sta bits
        lda gcr,x
        and #3
        lsr
        ror
        ror
        ora bits
        tay
        lda pattern,x
        sta T_E,y
        tya
        lsr
        and #$60
        ora bits
        tay
        lda pattern,x
        sta T_B,y
        ldy gcr,x
        sta T_H,y
        tya
        asl
        tay
        lda pattern,x
        sta T_C,y
        tya
        asl
        asl
        tay
        lda pattern,x
        sta T_A,y
        tya
        asl
        adc #0
        tay
        lda pattern,x
        sta T_G,y
        dex
        bpl @code

next_command:
        lda #<-7                        ; how long the search may take: 8 to 9 s. Longer than the patience of any of our
        sta time + 2                    ; loaders on the C64: they take a sector that never comes for "not there"
        lda #0
        sta BUS                         ; ready
        jsr getbyte
        tax
        beq quit
        bpl :++
        cpx #$fe
        bne :+
        jmp write
:
        lda #$08                        ; $ff: motor and LED off until the next command. Busy, for a moment
        sta BUS
        jsr motor_off
        beq next_command                ; (always)
:       lda HEAD
        ora #$0c
        sta HEAD
        jsr getbyte
        sta need
        lda #$08
        sta BUS                         ; busy
        cpx trk
        beq @same
        stx trk
        ldx #31                         ; a new track: nothing sent yet
        lda #0
@clear: sta sent,x
        dex
        bpl @clear
        jsr seek
        jmp search
@same:  lda need
        bmi search                      ; damaged: it stays on the list
        ldx sector
        lda #$ff
        sta sent,x
        bne search                      ; (always)

getbyte:                                ; keeps X and Y
        lda #1
        sta bits
@low:   lda BUS                         ; CLK goes low: the bit is there. C64: at least 29
        bmi quit                        ; cycles from edge to edge, here at most 24
        lsr
        and #2
        beq @low
        rol bits
@high:  lda BUS                         ; CLK goes high: the next one
        lsr
        and #2
        bne @high
        rol bits
        bcc @low
        lda bits
        rts
quit:   jsr motor_off
        lda #0
        sta BUS
        jmp ($fffc)

search: jsr sync                        ; any sync mark
        ldy #1
        jsr read                        ; one group
        lda ix_a + 1
        cmp #$52                        ; starts like a header ($08)?
        bne search
        lda ix_h + 1                    ; its fourth byte: the track
        and #$1f
        tax
        lda T_H,x
        tax
        lda pattern,x                   ; the table is its own inverse
        sta bits
        ldx ix_g + 1
        lda T_G,x
        tax
        lda pattern,x
        asl
        asl
        asl
        asl
        ora bits
        cmp trk
        bne @wrong
        lda ix_f + 1                    ; the third byte: the sector
        and #$3e
        tax
        lda T_C,x
        tax
        lda pattern,x
        ldx ix_e + 1
        ldy T_E,x
        cpy #$0f                        ; pattern of 0
        beq :+
        ora #$10
:       cmp per_track
        bcs search
        sta sector
        tax
        lda need                        ; only one sector is wanted: again, too, if it came along with another file
        and #$20
        bne :+
        lda sent,x
        bne search
:       lda need                        ; (never BVS here: the disk sets V all the time)
        asl
        bmi @take                       ; most of this track is wanted: the first best
        lda need                        ; how far is the sector that is needed next?
        and #$1f
        sec
        sbc sector
        beq @take
        bcs :+
        adc per_track
:       tax
        lda need                        ; the language menu has no room for other sectors
        and #$20
        bne @again
        txa
        cmp #3
        bcc @again                      ; too near, reading this one would miss it
@take:  ldx #$84                        ; the header group goes along with the data
@copy:  lda ix_a + 1,x
        sta ix_a + 66,x
        lda ix_b + 1,x
        sta ix_b + 66,x
        txa
        sec
        sbc #$42
        tax
        bcs @copy
        lda ix_g + 1
        sta ix_g + 66
        lda ix_h + 1
        sta ix_h + 66
        jsr sync
        ldy #GROUPS
        jsr read
        jmp send
@wrong: cmp #42                         ; elsewhere: believe the header, go again
        bcs @again
        sta cur
        jsr seek
@again: jmp search

; ---- the next sync mark ----
sync:   lda BUS
        bmi out                         ; ATN: the C64 has given up
        bit HEAD
        bpl :+
        inc time                        ; nothing: there may be no such track (36-40, when somebody has copied only 35).
        bne sync                        ; The C64 has given up long before, but it wants to go on with other files
        inc time + 1
        bne sync
        inc time + 2
        bne sync
        pla
        pla
        jmp next_command
:       lda DISK
        clv
        rts
out:    jmp quit

; ---- read Y groups. 122 cycles for 5 bytes that take 130 at 300 rpm on the fastest tracks
; (0-17 per byte to spare, a byte stays readable for 26), good up to about 318 rpm ----
read:   tsx
        stx stack
        tya
        tax
        txs                             ; so that PHA stores at ix_g,x
@group: bvc *                           ; aaaaabbb
        clv
        lda DISK
        sta ix_a,x
        and #7
        sta bits
        bvc *                           ; bbcccccd
        clv
        lda DISK
        sta ix_c,x
        lsr                             ; d to the carry
        and #$60
        ora bits
        sta ix_b,x
        bvc *                           ; ddddeeee
        clv
        lda DISK
        ror                             ; ddddd eee, last e to the carry
        sta ix_d,x
        and #7
        sta bits
        bvc *                           ; efffffgg
        clv
        lda DISK
        ror                             ; ee fffff g, second g to the carry
        sta ix_f,x
        and #$c0
        ora bits
        sta ix_e,x
        lda ix_f,x
        and #1
        sta bits
        bvc *                           ; ggghhhhh
        clv
        lda DISK
        sta ix_h,x
        ror
        and #$f0
        ora bits
        pha
        dex
        bne @group
        ldx stack
        txs
        rts

; ---- head to track trk, 6.4 ms per half track, then the density ----
seek:   lda cur
        cmp trk
        beq @there
        bcs @out
        inc cur
        ldx #1
        bne @step
@out:   dec cur
        ldx #3
@step:  jsr half
        jsr half
        beq seek
@there: jsr rest                  ; let the head come to rest
        ldx #0
        lda trk
:       cmp zones,x
        bcs :+
        inx
        cpx #3
        bne :-
:       lda sectors,x
        sta per_track
        txa
        asl
        asl
        asl
        asl
        asl
        eor HEAD
        and #$60
        eor HEAD
        sta HEAD
        rts
motor_off:                              ; and the LED
        lda HEAD
        and #$f3
        jmp :+
half:
        txa
        clc
        adc HEAD
        eor HEAD
        and #3
        eor HEAD
:       sta HEAD
rest:   ldy #5
        lda #0
:       sec
        sbc #1
        bne :-
        dey
        bne :-
        rts                             ; Z set
zones:  .byte 31, 25, 18                ; density 0, 1, 2 from these tracks on, else 3
sectors: .byte 17, 18, 19, 21

; ---------------------------------------------------------------------------
; Send groups 66 to 1. All times here are exact: 203 cycles for a group, that is 4 * 50
; cycles of a PAL C64 (200 * 1.01497 = 202.99). The bit pairs of a byte go out at 0, 8, 24
; and 32; the bytes begin at 0, 50, 101 and 152 (even steps would be 50.75).
; ---------------------------------------------------------------------------
send:   ldy #66
        jmp burst_done
.macro second_pair                      ; 8 cycles
        asl
        and #$0f                        ; never touch the ATN acknowledge bit
        sta BUS
.endmacro
third:  lda ix_f + 1,y
        and #$3e
        tax
        lda T_C,x
        sta BUS                         ; 101
        second_pair
        ldx ix_e + 1,y
        nop
        nop
        lda T_E,x
        sta BUS
        second_pair
        bit bits
        lda ix_h + 1,y
        and #$1f
        tax
        lda T_H,x
        sta BUS                         ; 152
        second_pair
        ldx ix_g + 1,y
        nop
        nop
        lda T_G,x
        sta BUS
        second_pair
        cpy a:limit                     ; (one cycle more than the short form)
        bne first
burst_done:
        lda #0
        sta BUS                         ; free both lines
        tya
        beq sent_all
        sec
        sbc #2
        sta limit
        lda BUS
        bmi gone                        ; ATN
        lda #1
@go:    bit BUS                         ; 7 cycles: the start is known to +-3.5
        beq @go
        bit BUS                         ; free again at 10?
        beq :+
        nop
        nop
:       bit BUS                         ; pulled again at 18?
        bne first
        bit limit
first:  ldx ix_b,y
        lda T_B,x
        sta BUS                         ; 0
        second_pair
        lda ix_a,y
        and #$f8
        tax
        lda T_A,x
        sta BUS
        second_pair
        dey
        lda ix_d + 1,y
        and #$f8
        tax
        lda T_A,x
        sta BUS                         ; 50
        second_pair
        lda ix_c + 1,y
        and #$3e
        tax
        lda T_C,x
        sta BUS
        second_pair
        jmp third
gone:   jmp quit
sent_all:
        jmp next_command
; ---- $fe: write one sector. Then come the track, the 325 GCR bytes of the data block and the first 5 of the sector's header ----
WRITTEN = $0600                 ; 256 of them, the rest in RESTOF: the reading tables are not in use now
RESTOF  = $00
HEADER  = RESTOF + 325 - 256
write:  lda HEAD
        ora #$0c
        sta HEAD
        jsr getbyte
        sta trk
        ldx #0
:       jsr getbyte
        sta WRITTEN,x
        inx
        bne :-
:       jsr getbyte
        sta RESTOF,x
        inx
        cpx #325 - 256 + 5
        bne :-
        lda #$08                        ; busy
        sta BUS
        jsr seek
@find:  jsr sync
        ldx #0
:       bvc *
        clv
        lda DISK
        cmp HEADER,x
        bne @find
        inx
        cpx #5
        bne :-
        ldx #12                         ; the rest of the header and the gap behind it
:       bvc *
        clv
        dex
        bne :-
        lda HEAD
        and #$10                        ; write protected
        beq @done
        lda #$ff
        sta $1c03
        ldy #$ce                        ; write
        sty CA2_CB2
        sta DISK                        ; a new sync mark
        ldx #5
:       bvc *
        clv
        dex
        bne :-
:       lda WRITTEN,x
        bvc *
        clv
        sta DISK
        inx
        bne :-
:       lda RESTOF,x
        bvc *
        clv
        sta DISK
        inx
        cpx #325 - 256
        bne :-
        bvc *                           ; until the last one is out
        clv
        bvc *
        lda #$ee                        ; read
        sta CA2_CB2
        lda #0
        sta $1c03
@done:  jmp next_command
pattern:                                ; bits 3-0: not b0, not b2, not b1, not b3
        .byte $f,$7,$d,$5,$b,$3,$9,$1,$e,$6,$c,$4,$a,$2,$8,$0
gcr:    .byte 10, 11, 18, 19, 14, 15, 22, 23, 9, 25, 26, 27, 13, 29, 30, 21
