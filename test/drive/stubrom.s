; ---------------------------------------------------------------------------
; A stand-in for the 1541's DOS ROM, for tests in VICE only. Written from public
; descriptions of the bus and of the drive's chips; it holds no Commodore code.
;
;   ca65 stubrom.s && ld65 -C stubrom.cfg -o stubrom.bin stubrom.o
;
; (NAME,S opens a SEQ file, as with the real one.)
; It knows:  LISTEN, TALK, UNLISTEN, UNTALK, OPEN and reading channel 0 (a PRG by its name,
; "*" = the first), the command channel with M-R, M-W, M-E, I and UJ, the status "00, OK". While a program that came by M-E runs,
; the job queue of the disk controller works: $80 in $00-$04 reads a block, track and sector from $06-$0f, to $0300, $0400 ...; the timer's
; interrupt looks at it, as in the real one. After a reset it refuses ($0b, another disk) until "I" has read the disk's ID ($12, $13).
; Like the real one it needs about a second after a reset, keeps the head's track in $22,
; and leaves $1A in $1802 and $6F in $1C02. All else is missing: no other jobs, no error texts,
; no writing. What our loader does with a real DOS is not proven by it.
; ---------------------------------------------------------------------------
BUS   = $1800
HEAD  = $1c00
cur   = $22
.zeropage
        .res $40                        ; keep clear of $22
dev:    .res 1
addressed: .res 1                       ; 1 listen, 2 talk
second: .res 1
byte:   .res 1
eoi:    .res 1
n:      .res 1
len:    .res 1                          ; of what is in cmd
name_n: .res 1
tmp:    .res 1
t:      .res 1
s:      .res 1
raw:    .res 2
out:    .res 2
bitbuf: .res 1
nbits:  .res 1
tries:  .res 1
answer: .res 2                          ; what channel 15 says
answer_n: .res 1
sum:    .res 1
fail:   .res 1
hi:     .res 1
jx:     .res 1                          ; the job
jp:     .res 2
jn:     .res 1
wrap:   .res 1                          ; <> 0: the raw bytes go on at $01bb behind the end of the page
.bss
cmd:    .res 48                         ; $0200
name:   .res 20
type:   .res 1                          ; $82 PRG, $81 SEQ
RAWBUF  = $0300                         ; 330 bytes
HEADER  = $0450                         ; 10 bytes
DATA    = $0500                         ; 260 bytes

.code
reset:  sei
        cld
        ldx #$45
        txs
        lda #0
        sta $12
        sta $13
        sta wrap
        sta BUS
        lda #$7f
        sta $1c0e
        lda #$1a
        sta $1802
        lda #$0c
        sta HEAD
        lda #$6f
        sta $1c02
        lda #0
        sta $1c03
        sta $1803
.ifdef D1571                            ; the 1570/71 has side and 1/2 MHz switches there
        sta $1801                       ; first side, 1 MHz as a 1571 is at power-on
        lda #$24
        sta $1803
.endif
        lda #$ee
        sta $1c0c
        lda #18
        sta cur                         ; (VICE starts with the head there)
        ldx #4                          ; about 1.3 s, motor and LED on
        ldy #0
        lda #0
@wait:  sec
        sbc #1
        bne @wait
        dey
        bne @wait
        dex
        bne @wait
        lda HEAD
        and #$f3
        sta HEAD
        jsr find_track                  ; after a reset nobody knows where the head is
        lda BUS                         ; device number from the jumpers
        lsr
        lsr
        lsr
        lsr
        lsr
        and #3
        ora #8
        sta dev
        lda #0
        sta addressed
        sta name_n
        jsr ok_status

idle:   lda BUS
        bpl idle

; --- attention: command bytes ---
attention:
        lda #$12                        ; DATA low, acknowledge
        sta BUS
        lda #0
        sta len
@next:  jsr get
        bcs @end
        lda byte
        cmp #$3f
        beq @unlisten
        cmp #$5f
        beq @untalk
        and #$1f
        cmp dev
        beq @me
        lda byte
        cmp #$60
        bcc @next                       ; somebody else
        lda addressed
        beq @next
        lda byte
        sta second
        jmp @next
@me:    lda byte
        and #$60
        cmp #$20
        beq @listen
        cmp #$40
        bne @sec
        lda #2
        .byte $2c
@listen: lda #1
        sta addressed
        jmp @next
@sec:   lda byte                        ; $68 etc. can look like our number
        sta second
        jmp @next
@unlisten:
        lda addressed
        cmp #1
        bne @untalk
        lda #0
        sta addressed
        jsr wait_atn_end
        jsr execute
        jmp idle
@untalk: lda #0
        sta addressed
        jmp @next
@end:   lda addressed                   ; ATN is free again
        beq @free
        cmp #2
        beq @talk
        lda #$02
        sta BUS                         ; hold DATA: busy
        ldx #0
        stx n
@data:  jsr get                         ; data bytes
        bcs @stop
        ldx n
        cpx #48
        bcs @data
        lda byte
        sta cmd,x
        inc n
        jmp @data
@stop:  jmp attention_again
@free:  lda #0
        sta BUS
        jmp idle
@talk:  jmp talk
attention_again:
        jmp attention

wait_atn_end:
        lda BUS
        bmi wait_atn_end
        lda #0
        sta BUS
        rts

; --- one byte from the bus. C = 1: ATN changed (free while in commands, low in data) ---
get:    lda BUS
        and #$80
        sta tmp                         ; ATN as it is now
        ldx addressed
        lda #0
        sta eoi
@ready: jsr atn_same
        bne changed
        lda BUS                         ; the talker frees CLK
        and #4
        bne @ready
        lda tmp                         ; we free DATA
        beq :+
        lda #$10
:       sta BUS
        ldy #0
@start: jsr atn_same
        bne changed
        lda BUS
        and #4
        bne bits
        iny
        cpy #10                         ; more than 200 us: the last byte
        bne @start
        lda #1
        sta eoi
        lda BUS
        and #$10
        ora #2
        sta BUS
        jsr us60
        lda BUS
        and #$10
        sta BUS
@start2: jsr atn_same
        bne changed
        lda BUS
        and #4
        beq @start2
bits:  ldx #8
@bit:   lda BUS                         ; CLK high: the bit counts
        and #4
        bne @bit
        lda BUS
        lsr
        php
        lda #0
        plp
        bcs :+
        lda #$80
:       lsr byte
        ora byte
        sta byte
@low:   lda BUS
        and #4
        beq @low
        dex
        bne @bit
        lda BUS
        and #$10
        ora #2
        sta BUS                         ; taken
got:
        clc
        rts
changed:
        sec
        rts
atn_same:
        lda BUS
        and #$80
        cmp tmp
        rts
us60:   ldy #14                         ; 80 us with the call
:       dey
        bne :-
        rts

; --- do what channel 15 or OPEN brought ---
execute:
        lda n
        beq @done
        sta len
        lda #0
        sta n
        lda second
        and #$f0
        cmp #$f0
        beq @open
        lda second
        cmp #$6f
        bne @done
        lda cmd
        cmp #'M'
        beq @memory
        cmp #'I'
        beq @init
        cmp #'U'
        bne @done
        jmp ($fffc)
@done:  rts
@init:  lda HEAD                        ; "I0": is there a disk, and which one?
        ora #$0c
        sta HEAD
        ldy #0                          ; (the motor needs 0.3 s)
        ldx #0
:       pha
        pla
        dex
        bne :-
        dey
        bne :-
        lda #18
        sta t
        lda #0
        sta s
        jsr sector
        bcs :+
        lda DATA+1+$a2
        sta $12
        lda DATA+1+$a3
        sta $13
:       lda HEAD
        and #$f3
        sta HEAD
        rts
@open:  ldx #$82                        ; a program, if the name does not end with ",S"
        stx type
        ldx #0
:       lda cmd,x
        cmp #','
        beq :+
        sta name,x
        inx
        cpx len
        bne :-
        stx name_n
        rts
:       stx name_n
        lda cmd+1,x
        cmp #'S'
        bne :+
        dec type
:       rts
@memory:
        lda cmd+3
        sta answer
        sta out
        lda cmd+4
        sta answer+1
        sta out+1
        lda cmd+2
        cmp #'R'
        beq @read
        cmp #'W'
        beq @write
        cmp #'E'
        bne @done
        lda #$40                        ; the timer runs, 8 ms
        sta $1c0b
        lda #0
        sta $1c04
        lda #$20
        sta $1c05
        lda #$c0
        sta $1c0e
        lda $1c04
        cli
        jsr :+
        sei
        lda #$7f
        sta $1c0e
        lda HEAD
        and #$f3
        sta HEAD
        rts
:       jmp (answer)
@read:  ldx len
        lda #1
        cpx #6
        bcc :+
        lda cmd+5
:       sta answer_n
        rts
@write: ldy #0
:       lda cmd+6,y
        sta (out),y
        iny
        cpy cmd+5
        bne :-
        rts
ok_status:
        lda #<ok
        sta answer
        lda #>ok
        sta answer+1
        lda #ok_end - ok
        sta answer_n
        rts
ok:     .byte "00, OK,00,00", 13
ok_end:

; --- we are the talker ---
talk:   lda #0                          ; the C64 pulls DATA and frees CLK, we take CLK
        sta BUS
@turn:  lda BUS
        bmi @atn
        and #4
        bne @turn
        lda #8
        sta BUS
        jsr us60
        lda second
        and #$0f
        cmp #$0f
        beq @status
        jsr send_file
        jmp @over
@status:
        ldy #0
        sty n
@next:  ldy n
        lda (answer),y
        sta byte
        iny
        sty n
        cpy answer_n
        lda #0
        bcc :+
        lda #1
:       sta eoi
        jsr put
        bcs @atn
        lda eoi
        beq @next
        jsr ok_status
@over:  lda #0
        sta BUS
        jmp idle
@atn:   jmp attention

; send byte, eoi = 1 for the last one. C = 1: interrupted by ATN
put:    lda #0
        sta BUS                         ; free CLK: ready
@ready: lda BUS
        bmi @atn
        lsr
        bcs @ready
        lda eoi
        beq @go
@e1:    lda BUS                         ; the listener notices: DATA low, then free
        bmi @atn
        lsr
        bcc @e1
@e2:    lda BUS
        bmi @atn
        lsr
        bcs @e2
@go:    lda #8
        sta BUS
        jsr us60                        ; (a badline may hold up the C64 here)
        ldx #8
@bit:   lda #8
        lsr byte
        bcs :+
        lda #10
:       sta BUS
        jsr us60
        lda BUS
        bmi @atn
        and #2
        sta BUS
        jsr us60
        lda #8
        sta BUS
        dex
        bne @bit
@ack:   lda BUS
        bmi @atn
        lsr
        bcc @ack
        jsr us60
        jsr us60
        clc
        rts
@atn:   sec
        rts

; --- a PRG file: find it, send its blocks ---
send_file:
        lda HEAD
        ora #$0c
        sta HEAD
        lda #18
        sta t
        lda #1
        sta s
@dir:   jsr sector
        bcs @end
        lda #0
@entry: sta tmp
        tax
        lda DATA+3,x                    ; (DATA+0 is the $07, so everything is one on)
        and #$87
        cmp type
        bne @no
        ldy #0
@cmp:   lda name,y
        cmp #'*'
        beq @found
        cmp DATA+6,x
        bne @no
        inx
        iny
        cpy name_n
        bne @cmp
        lda DATA+6,x
        cmp #$a0
        beq @found
@no:    lda tmp
        clc
        adc #32
        bcc @entry
        lda DATA+2
        sta s
        lda DATA+1
        sta t
        bne @dir
@end:   lda HEAD
        and #$f3
        sta HEAD
        rts                             ; nothing to send: the C64 sees a timeout
@found: ldx tmp
        lda DATA+4,x
        sta t
        lda DATA+5,x
        sta s
@block: jsr sector
        bcs @end
        ldy #0
        sty eoi
        ldy #2
@send:  sty n
        lda DATA+1,y
        sta byte
        lda DATA+1
        bne :+
        cpy DATA+2
        bne :+
        inc eoi
:       jsr put
        bcs @end
        lda eoi
        bne @end
        ldy n
        iny
        bne @send
        lda DATA+1
        sta t
        lda DATA+2
        sta s
        jmp @block

; --- sector t, s to DATA; C = 1: not readable ---
sector: jsr seek
        lda #200
        sta tries
@again: dec tries
        beq @bad
        lda tries                       ; a pause that varies, or this loop could keep in step
        asl                             ; with the disk and meet the same sectors for ever
        asl
        adc tries
        and #15
        tax
        ldy #100
:       dey
        bne :-
        dex
        bpl :-
        ldx #10
        jsr read_raw                    ; header? Read what follows at once, look later:
        ldx #9                          ; decoding is slow here
:       lda RAWBUF,x
        sta HEADER,x
        dex
        bpl :-
        ldx #0
        jsr read_raw
        ldx #8
        lda #<HEADER
        ldy #>HEADER
        jsr decode
        lda DATA
        cmp #8
        bne @again
        lda DATA+1
        eor DATA+2
        eor DATA+3
        eor DATA+4
        eor DATA+5
        bne @again
        lda DATA+3
        sta cur
        cmp t
        bne sector
        lda DATA+2
        cmp s
        bne @again
        ldx #0
        lda #<RAWBUF
        ldy #>RAWBUF
        jsr decode
        lda DATA
        cmp #7
        bne @again
        lda #0
        ldx #0
@sum:   eor DATA+1,x
        inx
        bne @sum
        eor DATA+257
        bne @again
        clc
        rts
@bad:   sec
        rts

; X raw bytes after the next sync mark, 0 = 325
read_raw:
        stx hi
        ldy #0
        ldx #0
@sync:  bit HEAD
        bpl @found
        inx
        bne @sync
        iny
        cpy #20
        bne @sync                       ; 45 ms without a sync mark: no disk
        lda #0
        sta DATA
        sta RAWBUF
        sta tries
        inc tries
        rts
@found: lda $1c01
        clv
        ldy #0
@a:     bvc *
        clv
        lda $1c01
        sta RAWBUF,y
        iny
        cpy hi
        bne @a
        lda hi
        bne @done
@b:     bvc *
        clv
        lda $1c01
        sta RAWBUF+256,y
        iny
        cpy #69
        bne @b
@done:  rts

; X bytes from A/Y to DATA, 0 = 258. Bit by bit, slow and simple
decode: stx n
        sta raw
        sty raw+1
        lda #<DATA
        sta out
        lda #>DATA
        sta out+1
        lda #0
        sta nbits
        sta tmp
        jsr @some
        lda n
        bne @x
        lda #2
        sta n
        inc out+1
        jsr @some
@x:     rts
@some:  ldy #0
@byte:  jsr nyb
        asl
        asl
        asl
        asl
        sta hi
        jsr nyb
        ora hi
        sta (out),y
        iny
        cpy n
        bne @byte
        rts
nyb:    lda #0
        ldx #5
@bit:   dec nbits
        bpl @have
        pha
        tya
        pha
        ldy #0
        lda (raw),y
        sta bitbuf
        inc raw
        bne :+
        inc raw+1
        lda wrap
        beq :+
        lda #$bb
        sta raw
        lda #$01
        sta raw+1
        lda #0
        sta wrap
:       pla
        tay
        lda #7
        sta nbits
        pla
@have:  asl bitbuf
        rol
        dex
        bne @bit
        tax
        lda codes,x
        rts

; --- the head ---
seek:   lda cur
        cmp t
        beq @there
        bcs @out
        inc cur
        ldx #1
        bne @step
@out:   dec cur
        ldx #3
@step:  jsr half
        jsr half
        jmp seek
@there: lda t
        ldx #0
        cmp #31
        bcs @set
        ldx #$20
        cmp #25
        bcs @set
        ldx #$40
        cmp #18
        bcs @set
        ldx #$60
@set:   stx tmp
        lda HEAD
        and #$9f
        ora tmp
        sta HEAD
        rts
half:   txa
        clc
        adc HEAD
        and #3
        sta tmp
        lda HEAD
        and #$fc
        ora tmp
        sta HEAD
        ldy #12
        lda #0
:       sec
        sbc #1
        bne :-
        dey
        bne :-
        rts

; after a reset: which track is this? Try the four densities
find_track:
        lda HEAD
        ora #4
        sta HEAD
        lda #4
        sta fail
@speed: lda #24
        sta tries
@again: ldx #10
        jsr read_raw
        ldx #8
        lda #<RAWBUF
        ldy #>RAWBUF
        jsr decode
        lda DATA
        cmp #8
        bne @no
        lda DATA+1
        eor DATA+2
        eor DATA+3
        eor DATA+4
        eor DATA+5
        bne @no
        lda DATA+3
        sta cur
        jmp @end
@no:    dec tries
        bne @again
        lda HEAD
        clc
        adc #$20
        sta tmp
        lda HEAD
        eor tmp
        and #$60
        eor HEAD
        sta HEAD
        dec fail
        bne @speed
@end:   lda HEAD
        and #$fb
        sta HEAD
        rts
codes:  .repeat 32, i                   ; GCR
        .if i = 10
        .byte 0
        .elseif i = 11
        .byte 1
        .elseif i = 18
        .byte 2
        .elseif i = 19
        .byte 3
        .elseif i = 14
        .byte 4
        .elseif i = 15
        .byte 5
        .elseif i = 22
        .byte 6
        .elseif i = 23
        .byte 7
        .elseif i = 9
        .byte 8
        .elseif i = 25
        .byte 9
        .elseif i = 26
        .byte 10
        .elseif i = 27
        .byte 11
        .elseif i = 13
        .byte 12
        .elseif i = 29
        .byte 13
        .elseif i = 30
        .byte 14
        .elseif i = 21
        .byte 15
        .else
        .byte 0
        .endif
        .endrepeat
; --- the disk controller ---
irq:    pha
        txa
        pha
        tya
        pha
        lda $1c04                       ; (that is the acknowledgement)
        ldx #4
@job:   lda $00,x
        bpl @next
        stx jx
        jsr job
        ldx jx
        sta $00,x
@next:  dex
        bpl @job
        pla
        tay
        pla
        tax
        pla
        rti
JHEAD   = $0150
JOUT    = $0160
job:    cmp #$80
        beq :+
        lda #$0f
        rts
:       lda HEAD
        ora #$0c
        sta HEAD
        txa
        asl
        tax
        lda $06,x
        sta t
        lda $07,x
        sta s
        cld
        lda #250
        sta fail
@again: dec fail
        bne :+
        lda #$02                        ; no header
        rts
:       jsr seek
        lda #<JHEAD
        sta jp
        lda #>JHEAD
        sta jp+1
        lda #10
        jsr jraw                        ; its data at once, look later: decoding is slow here
        bcs @again
        lda #0
        sta jp
        lda jx
        clc
        adc #3
        sta jp+1
        lda #0
        jsr jraw
        bcs @again
        lda fail                        ; a pause that varies, see "sector"
        and #15
        tax
        ldy #100
:       dey
        bne :-
        dex
        bpl :-
        lda #<JHEAD
        sta raw
        lda #>JHEAD
        sta raw+1
        lda #<JOUT
        sta jp
        lda #>JOUT
        sta jp+1
        lda #8
        jsr jdec
        lda JOUT
        cmp #8
        bne @again
        lda JOUT+3
        cmp t
        beq :+
        sta cur
        jmp @again
:       lda JOUT+2
        cmp s
        bne @again
        lda JOUT+5
        cmp $12
        bne @other
        lda JOUT+4
        cmp $13
        beq :+
@other: lda #$0b
        rts
@retry: jmp @again
:       lda jx
        clc
        adc #3
        sta raw+1
        sta jp+1
        lda #0
        sta raw
        lda #$ff                        ; the 7 in front of the data
        sta jp
        dec jp+1
        ldy #0
        lda (jp),y
        pha
        sta wrap
        inc wrap
        lda #1
        sta wrap
        lda #0
        sta nbits
        lda #1
        jsr jdec1
        ldy #0
        lda (jp),y
        sta tmp
        pla
        sta (jp),y
        lda tmp
        cmp #7
        bne @retry
        lda #0
        sta jp
        inc jp+1
        lda #0
        jsr jdec1
        lda #0
        tay
:       eor (jp),y
        iny
        bne :-
        sta tmp
        lda #<JOUT
        sta jp
        lda #>JOUT
        sta jp+1
        lda #1
        jsr jdec1
        lda JOUT
        cmp tmp
        bne @retry
        lda #1
        rts
jsync:  ldx #0
        ldy #0
:       bit HEAD
        bpl :+
        inx
        bne :-
        iny
        cpy #20
        bne :-
        sec
        rts
:       clc
        rts
jraw:   sta jn                          ; A bytes behind the next sync mark to (jp), 0 = 325, the last 69 of them to $01bb
        jsr jsync
        bcs @no
        lda $1c01
        clv
        ldy #0
:       bvc *
        clv
        lda $1c01
        sta (jp),y
        iny
        cpy jn
        bne :-
        lda jn
        bne @ok
        ldx #0
:       bvc *
        clv
        lda $1c01
        sta $01bb,x
        inx
        cpx #69
        bne :-
@ok:    clc
@no:    rts
jdec:   ldx #0
        stx nbits
jdec1:  sta jn                          ; A bytes from (raw) to (jp), 0 = 256
        ldy #0
@byte:  jsr nyb
        asl
        asl
        asl
        asl
        sta hi
        jsr nyb
        ora hi
        sta (jp),y
        iny
        cpy jn
        bne @byte
        rts
.segment "VECTORS"
        .word reset, reset, irq
