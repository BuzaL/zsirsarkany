; A loader as a disk could have one: prints with CHROUT, waits for a key with GETIN, loads by KERNAL calls.
        .word $0801
        .org $0801
        .word next, 10
        .byte $9e, "2061", 0
next:   .word 0
start:  ldx #0
:       lda text,x
        beq wait
        jsr $ffd2
        inx
        bne :-
wait:   jsr $ffe4
        cmp #'1'
        beq hu
        cmp #'2'
        beq en
        lda $dc00                       ; or fire on port 2
        and #$10
        bne wait
hu:     lda #<name1
        ldy #>name1
        jmp load
en:     ldx #5
        stx len+1
        lda #<name2
        ldy #>name2
load:   tax
len:    lda #11
        pha                             ; the loaded program overwrites this one: finish from the stack page
        pla
        jsr $ffbd
        lda #1
        ldx #8
        ldy #1
        jsr $ffba
        ldx #tail_end - tail - 1
:       lda tail,x
        sta $0334,x
        dex
        bpl :-
        jmp $0334
tail:   lda #0
        jsr $ffd5
        bcs *                           ; error: stay here
        jmp 2061
tail_end:
name1:  .byte "ZSIRSARKANY "
name2:  .byte "ZENE*       "
text:   .byte 147, 5, "1 MAGYAR", 13, "2 ENGLISH", 13, 0
