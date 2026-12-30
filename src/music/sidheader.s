; ---------------------------------------------------------------------------
; The .sid files to listen to (PSID v2NG, all numbers in the header big-endian). See tools/sidrelease.py.
;
;   without -D ONE    all tunes in one file, as they are in the game: numbers 1 to 5 the stages, 6 the black hole, 7 the sad
;                     tune, 8 victory, 9 the menu, 10 the language menu, 11 and 12 the third stage easy and hard. The songs of the
;                     stages end with the silence behind the fall, the others go round for ever.
;   -D ONE=n          only number n; what would go round for ever fades out after ROUNDS rounds, and the file is silent from then
;                     on: so every player can find its end, even if it knows nothing about the length.
;
; init and play want nothing but RAM from $1000 on and the I/O chips, no ROM: any value of $01 with I/O will do. The variables
; lie behind the program, inside the file, so a player is free to use all the rest. Zero page: $FB-$FE.
; ---------------------------------------------------------------------------
.include "../config.inc"
.import tune_start, tune_step
.import tune, tune_level, shot_mode
.importzp TUNE_STAGE3, TUNE_HOLE, TUNE_SAD, TUNE_LANGUAGE
ROUNDS    = 2
FADE_STEP = 27                  ; calls for each of the 15 levels of loudness: 4 seconds
SONGS     = 12

.segment "HEADER"
        .byte "PSID"
        .dbyt 2, $7c, 0                 ; version, length of the header, load address: in front of the data
        .dbyt sid_init, sid_play
.ifdef ONE
        .dbyt 1, 1                      ; songs, the first one
        .dbyt 0, 1                      ; speed: one bit for every song, 1 = the timer of CIA 1, which sid_init sets
.else
        .dbyt SONGS, 1
        .dbyt 0, (1 << SONGS) - 1
.endif
.macro field s
        .assert .strlen(s) < 32, error, "a line of the header has 31 letters at most"
        .byte s
        .res 32 - .strlen(s), 0
.endmacro
        field "Zsirsarkany"             ; (tools/sidrelease.py writes its own title over it)
        field "BLZ & Claude"
        field "2026 BLZ & Claude"
        .dbyt %010100                   ; PAL (bits 2, 3), 6581 (bits 4, 5)
        .byte 0, 0                      ; the tune keeps to its own memory
        .dbyt 0                         ; no second SID
        .word $1000                     ; load address

.segment "SIDVAR"
hushed:   .res 1                          ; <> 0: silence from now on
rounds: .res 1                          ; left before it fades
volume: .res 1                          ; 0: it does not fade yet
wait:   .res 1

.segment "TOUR"
.proc sid_init                          ; A = number of the song, from 0
        ldx #<CIA_HALF_FRAME            ; 100 times a second, the first time in 10 ms
        stx $dc04
        ldx #>CIA_HALF_FRAME
        stx $dc05
        ldy #0
        sty hushed
        sty volume
        sty shot_mode
        ldx #ROUNDS
        stx rounds
.ifdef ONE
        lda #ONE - 1
.endif
        ldx #2                          ; the third stage: normal
        cmp #SONGS - 2
        bcc known
        dex                             ; 11: easy
        lsr                             ; (carry: 11 is an odd number from 0 on, so 12 it is)
        bcc :+
        ldx #3                          ; hard
:       lda #TUNE_STAGE3
known:  stx tune_level
        jmp tune_start
.endproc

.proc sid_play
        lda hushed
        bne out
        jsr tune_step
        bcs round
        lda volume
        bne fading
out:    rts
round:  lda tune
        cmp #TUNE_SAD
        bcc hush                        ; behind the end of a stage the player would begin the sad tune
.ifdef ONE
        dec rounds
        bne out
        lda #15
        sta volume
        lda #FADE_STEP
        sta wait
.endif
        rts
fading: dec wait
        bne out
        ldx #FADE_STEP
        stx wait
        sec
        sbc #1
        sta volume
        beq :+
        ldx tune
        cpx #TUNE_LANGUAGE
        beq :+
        ora #$10                        ; its filter
:       sta $d418
        lda volume
        bne out
hush:   ldx #$17                        ; (the volume stays: changing it would click)
        lda #0
:       sta $d400,x
        dex
        bpl :-
        inc hushed
        rts
.endproc
