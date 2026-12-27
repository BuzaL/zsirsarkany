; The front of a listening .sid with three versions: PSID header and the switch between them (see tools/variants.py)
.include "config.inc"
.include "head.inc"                     ; I1..I3, P1..P3: init and play of the versions; .define TITLE
.macro field s
        .byte s
        .res 32 - .strlen(s), 0
.endmacro
.segment "HEADER"
        .byte "PSID"
        .dbyt 2, $7c, 0, init, play, 3, 1, 0, 7
        field TITLE
        field "BLZ & Claude"
        field "2026 BLZ & Claude"
        .dbyt $0014                     ; PAL, 6581
        .byte 0, 0
        .dbyt 0
        .word $0fc0
.segment "MUSIC"
init:   tax
        lda #<CIA_HALF_FRAME
        sta $dc04
        lda #>CIA_HALF_FRAME
        sta $dc05
        lda plo,x
        sta go2+1
        lda phi,x
        sta go2+2
        lda ilo,x
        sta go+1
        lda ihi,x
        sta go+2
go:     jmp $ffff
play:
.if DELAY > 0                           ; only in the copies for recording, see wav() in variants.py
wait:   lda #DELAY
        beq go2
        dec wait+1
        rts
.endif
go2:    jmp $ffff
ilo:    .lobytes I1, I2, I3
ihi:    .hibytes I1, I2, I3
plo:    .lobytes P1, P2, P3
phi:    .hibytes P1, P2, P3
        .res $40 - (* - init), 0
