; A .sid for listening to one laser sound: tools/render_shots.py assembles it with
; -D MODE=0..1 (2 = no shots at all, to compare). The field, from the dodging on, two players.
;   song 1  player 1 fires four times, a bar of rest, player 2 fires four times
;   song 2  both fire at exactly the same moments
;   song 3  autofire for three bars, player 2 half an interval later
; Before every burst there is a bar of music without shots.
.include "config.inc"
.include "song.inc"
.import music_init, music_play, music_shot, music_bar, music_scale, music_again, shot_mode
AUTOFIRE = 26                           ; calls between two shots, as in the game
FIRST    = 7                            ; the first shot, calls after the bar line
.segment "HEADER"
        .byte "PSID"
        .dbyt 2, $7c, 0
        .dbyt init, play
        .dbyt 3, 1
        .dbyt 0, 7
.macro field s
        .byte s
        .res 32 - .strlen(s), 0
.endmacro
.if MODE = SHOT_CLASSIC
        field "Zsirsarkany classic"
.elseif MODE = SHOT_PREMIX
        field "Zsirsarkany premix 2"
.else
        field "Zsirsarkany music only"
.endif
        field "BLZ & Claude"
        field "2026 BLZ & Claude"
        .dbyt $0014
        .byte 0, 0
        .dbyt 0
        .word $1000
.segment "MUSICVAR"
song:   .res 1
now:    .res 1                          ; what is happening in this bar
time:   .res 2                          ; per player: calls until the next shot
left:   .res 2                          ; per player: shots left
.segment "MUSIC"
init:   asl
        asl
        sta song
        lda #<CIA_HALF_FRAME
        sta $dc04
        lda #>CIA_HALF_FRAME
        sta $dc05
        lda #0
        sta now
        sta left
        sta left+1
.if MODE < 2
        lda #MODE
        sta shot_mode
        lda #0
.endif
        sta music_scale
        lda #BAR_ZIG
        jsr music_init
        lda #255                        ; the field again and again
        sta music_again
        rts

play:
.if MODE < 2
        ldx #0
        jsr fire
        ldx #1
        jsr fire
.endif
        jsr music_play
        lda music_bar                   ; a new plan for this bar?
        sec
        sbc #BAR_ZIG
        and #3
        ora song
        tay
        lda plan,y
        cmp now
        beq done
        sta now
        asl                             ; two bytes for each plan: shots of player 1, 2
        tay
        lda shots,y
        sta left
        lda shots+1,y
        sta left+1
        lda #FIRST
        sta time
        sta time+1
        cpy #4*2
        bne done
        adc #AUTOFIRE/2-1               ; (carry is set)
        sta time+1
done:   rts

fire:   lda left,x
        beq done
        dec time,x
        bne done
        dec left,x
        lda #AUTOFIRE
        sta time,x
        txa
        jmp music_shot
plan:   .byte 0,1,0,2,  0,3,0,3,  0,4,4,4
shots:  .byte 0,0, 4,0, 0,4, 5,5, 255,255
