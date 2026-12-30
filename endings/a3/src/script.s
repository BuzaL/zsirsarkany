; ---------------------------------------------------------------------------
; What happens in the first scene, line by line (part of stage.s). Times are in frames, 50 to a second.
; Places: BX, BY = the sprite place of his body, HX, HY = how far his head is from where it belongs, SQ = his belly (> 0 flat and
; wide, < 0 tall). "to" gives a spring a new goal, "push" gives it a shove.
; ---------------------------------------------------------------------------
.macro wait n
        .byte 0, n
.endmacro
.macro to what, where
        .byte 1, what, <(where)
.endmacro
.macro push what, how
        .byte 2, what, <(how)
.endmacro
.macro set variable, value              ; any variable of stage.s
        .byte 3, <(variable - vars), >(variable - vars), <(value)
.endmacro
.macro sound n
        .byte 4, n
.endmacro
.macro music n
        .byte 5, n
.endmacro
.macro say text, column, line, colours  ; colours: upper half * 16 + lower half
        .byte 6, text, column, line, colours
.endmacro
.macro unsay                            ; the last word goes away
        .byte 7
.endmacro
.macro bite column, line, big           ; 6 x 6 characters of the hole from there
        .byte 8, <(column), <(line), big
.endmacro
.macro spray n                          ; crumbs from his mouth
        .byte 9, n
.endmacro
.macro load_piece n                     ; in the background
        .byte 10, n + 1
.endmacro
.macro put_aside
        .byte 10, $ff
.endmacro
.macro until_loaded
        .byte 11
.endmacro
.macro close_iris
        .byte 12
.endmacro
.macro place what, where                ; at once
        .byte 13, what, <(where)
.endmacro

; ---- pieces of acting: subroutines with their own numbers
.macro play_part part, n0, n1, n2, n3, n4, n5, n6, n7
        .byte 14, <(part), >(part), <(n0), <(n1), <(n2), <(n3), <(n4), <(n5), <(n6), <(n7)
.endmacro
.macro part_over
        .byte 15
.endmacro
.macro to_n what, which                 ; "to" with one of the numbers
        .byte 16, what, which
.endmacro
.macro bite_n                           ; "bite" with the first three
        .byte 17
.endmacro
.macro once_more label                  ; as often as the last number says
        .byte 18, <(label), >(label)
.endmacro
.macro swing_back                       ; to 26 dots left of the place where he bites
        .byte 19
.endmacro
; column, line, size of the bite, place of the body, how often he chews
.macro slim_bite column, line, big, px, py, chews
        play_part slim_part, column, line, big, px, py, 0, 0, chews
.endmacro
; the same, and between them how far the head reaches
.macro fat_bite column, line, big, px, py, ox, oy, chews
        play_part fat_part, column, line, big, px, py, ox, oy, chews
.endmacro
.segment "RODATA"
slim_part:
        to_n BY, 4
        to BX, 96                       ; back...
        set mouth, 0
        wait 11
        set mouth, 1
        wait 6
        sound SFX_WHOOSH
        to_n BX, 3                      ; ...and forward
        wait 8
        bite_n
        spray 9
        sound SFX_CHOMP
        set mouth, 0
        set quake, 7
        wait 5
        to BX, 108
        wait 8
slim_chew: set mouth, 1
        sound SFX_CHEW
        push BY, -1
        wait 6
        set mouth, 0
        wait 7
        once_more slim_chew
        sound SFX_GULP
        push BY, 2
        wait 16
        part_over
fat_part:
        swing_back                      ; he leans back and opens up
        to_n BY, 4
        to HX, -10
        to HY, 0
        set head, HEAD_AJAR
        wait 7
        set head, HEAD_OPEN
        wait 5
        sound SFX_WHOOSH
        to_n BX, 3                      ; everything forward
        to_n HX, 5
        to_n HY, 6
        wait 8
        bite_n
        spray 10
        sound SFX_CHOMP
        set head, HEAD_CHEW
        set quake, 9
        wait 5
        swing_back
        to HX, 0
        to HY, 0
        wait 8
fat_chew: set head, HEAD_CHEW2
        sound SFX_CHEW
        push HY, 2
        wait 5
        set head, HEAD_CHEW
        push HY, -1
        wait 5
        once_more fat_chew
        set head, HEAD_SHUT
        sound SFX_GULP
        push HY, -2
        wait 5
        push SQ, 3                      ; it lands
        push BY, 2
        wait 5
        part_over
script: ; ---------------------------------------------------------------- he flees and does not get away
        place BX, 40
        place BY, 122
        to BX, 62
        to BY, 122
        set flap_on, 2
        set sky_v, 2
        set drip, 1
        set pull_far, 1
        set pull_x, 115                 ; the middle of the hole
        set pull_y, 95
        set mouth, 1
        wait 45
        to BX, 88
        wait 25
        to BX, 70
        set mouth, 0
        wait 30
        to BX, 104
        set mouth, 1
        set quake, 30
        wait 40
        to BX, 92
        wait 25
        set quake, 25
        to BX, 124
        wait 34
        ; ---- he stops: what is that noise? It is his stomach.
        music $ff
        set drip, 0
        set sky_v, 0
        set flap_on, 5
        set mouth, 0
        to BX, 112
        wait 40
        sound SFX_RUMBLE
        set quake, 19
        push BY, 1
        wait 45
        say T_QUESTION, 13, 6, $17
        sound SFX_WHAT
        wait 45
        unsay
        wait 8
        set pose, 1                     ; he looks back
        sound SFX_TICK
        wait 5
        set pose, 2
        wait 45
        ; ---- a cloud: it looks like...
        set cloud_x, 0
        sound SFX_WHAT
        set cloud_n, CLOUD_H
        wait 90
        sound SFX_RUMBLE
        set quake, 19
        wait 55
        set cloud_x, $80
        set cloud_n, CLOUD_H
        wait 12
        set pose, 3
        wait 5
        set pose, 4
        set mouth, 1
        say T_SHOUT, 13, 6, $78
        sound SFX_AHA
        push BY, -3
        wait 45
        unsay
        set mouth, 0
        wait 6
        say T_SHOUT, 28, 3, $1a         ; now the hole is startled
        sound SFX_BONK
        set quake, 19
        wait 38
        unsay
        wait 8
        ; ---------------------------------------------------------------- one bite, to try it
        music MUSIC_MENU
        slim_bite -1, 7, 0, 144, 152, 3
        wait 14
        say T_MMM, 9, 6, $17
        sound SFX_AHA
        push BY, -3
        set mouth, 1
        wait 34
        set mouth, 0
        unsay
        wait 6
        slim_bite 0, 4, 0, 150, 130, 2
        slim_bite 2, 7, 0, 160, 152, 1
        slim_bite 1, 1, 1, 156, 112, 1
        ; ---- it works at once
        to BX, 96
        to BY, 124
        set hover, 0
        wait 12
        sound SFX_RUMBLE
        set quake, 19
        wait 34
        set head, HEAD_WOW
        sound SFX_SWELL
        set flash_from, SLIM
        set flash_to, ONE
        set quake, 70
        set flash, 60
        push BY, -1
        wait 60
        sound SFX_POP
        push SQ, 4
        push HY, -3
        set quake, 12
        set hover, 1
        set flap_on, 3
        load_piece P_TWO_A              ; (where the slim one was)
        wait 26
        set head, HEAD_GRIN
        wait 26
        say T_NYAM, 3, 2, $1d
        fat_bite 4, -1, 1, 166, 110, 7, -5, 2
        unsay
        fat_bite 3, 4, 1, 168, 130, 8, 0, 2
        say T_CSAM, 1, 2, $13
        fat_bite 4, 7, 1, 174, 150, 8, 4, 3
        unsay
        fat_bite 7, -1, 1, 190, 110, 7, -5, 1
        ; ---- and once more
        until_loaded
        to BX, 96
        to BY, 122
        set head, HEAD_SHUT
        set flap_on, 200                ; (nothing may change while his sprites are put aside)
        wait 24
        sound SFX_RUMBLE
        set quake, 19
        put_aside
        until_loaded
        load_piece P_TWO_B
        sound SFX_SWELL
        wait 20
        until_loaded
        set head, HEAD_WOW
        set flash_from, HELD
        set flash_to, TWO
        set quake, 60
        set flash, 48
        to BX, 80
        to BY, 116
        wait 48
        sound SFX_POP
        push SQ, 5
        push HY, -4
        set quake, 16
        set flap_on, 2                  ; small wings, much to carry
        wait 30
        set head, HEAD_GRIN
        wait 25
        say T_HAM, 2, 1, $78
        fat_bite 6, 2, 1, 160, 116, 10, -2, 2
        unsay
        fat_bite 7, 6, 1, 166, 134, 10, 5, 1
        say T_ROPP, 2, 1, $17
        fat_bite 10, -1, 1, 188, 97, 9, -1, 1
        unsay
        fat_bite 10, 3, 1, 192, 122, 10, 2, 1
        ; ---------------------------------------------------------------- the rest goes down like a noodle
        to BX, 124
        to BY, 118
        to HX, 12
        set head, HEAD_WOW
        wait 26
        sound SFX_SLURP
        set quake, 72
        set slurp, 20
        wait 74
        to HX, 0
        set head, HEAD_FULL
        push SQ, 4
        wait 22
        set head, HEAD_CHEW
        wait 9
        set head, HEAD_CHEW2
        sound SFX_CHEW
        wait 9
        set head, HEAD_CHEW
        wait 9
        say T_GLUTTY, 1, 1, $1e
        set head, HEAD_SHUT
        sound SFX_GULP
        push HY, -3
        wait 8
        push SQ, 6
        push BY, 3
        set quake, 14
        wait 44
        unsay
        music $ff
        to BX, 104
        set head, HEAD_GRIN
        wait 50
        ; ---------------------------------------------------------------- silence... something is coming
        sound SFX_RUMBLE
        set quake, 19
        push SQ, -4
        wait 40
        set head, HEAD_WOW
        wait 26
        sound SFX_HICCUP
        push HY, -4
        push BY, -2
        wait 34
        set head, HEAD_FULL             ; he holds it back
        push SQ, 4
        to HX, -10
        to HY, 4
        set quake, 19
        wait 34
        set head, HEAD_BURP
        to HX, 12
        to HY, -6
        set pull_far, 1
        set pull_x, 158
        set pull_y, 40
        sound SFX_BURP
        set quake, 84
        say T_BURP, 22, 5, $78
        push SQ, -6
        .repeat 8
        spray 2
        wait 9
        .endrepeat
        wait 16
        unsay
        to HX, 0
        to HY, 0
        set head, HEAD_WOW              ; was that me?
        wait 40
        set head, HEAD_GRIN
        push SQ, 3
        wait 30
        close_iris
        wait 255
        wait 255

.segment "CODE"
.proc story
        lda fire
        beq :+
        lda #1
        sta scene_over
        rts
:       lda pause
        beq go
        dec pause
        beq go
        rts
go:     ldy #0
        lda (tale_at),y
        asl
        tax
        lda ops,x
        sta t
        lda ops+1,x
        sta t+1
        iny
        jmp (t)
.endproc
.segment "ZEROPAGE": zeropage
tale_at: .res 2
.segment "CODE"
; Every one finds Y = 1 at its first argument and leaves with "done", X = its length
ops:    .addr o_wait, o_to, o_push, o_set, o_sound, o_music, o_say, o_unsay, o_bite, o_spray, o_load, o_until, o_iris, o_place
        .addr o_part, o_over, o_to_n, o_bite_n, o_once_more, o_swing_back
o_wait: lda (tale_at),y
        sta pause
        lda #2
        jmp step_on                     ; and that is all for this frame
arg:    lda (tale_at),y
        iny
        rts
o_to:   jsr arg
        tax
        jsr arg
        sta goal,x
        jmp done
o_push: jsr arg
        tax
        jsr arg
        clc
        adc vel_hi,x
        sta vel_hi,x
        jmp done
o_set:  jsr arg
        clc
        adc #<vars
        sta s
        jsr arg
        adc #>vars
        sta s+1
        jsr arg
        sty t
        ldy #0
        sta (s),y
        ldy t
        jmp done
o_sound: jsr arg
        jsr sfx
        jmp done
o_music: jsr arg
        sty t
        sei
        jsr tune
        cli
        ldy t
        jmp done
o_say:  jsr arg
        sta last_id
        jsr arg
        sta last_c
        jsr arg
        sta last_r
        jsr arg
        sta word_col
        jsr start_word
        jmp done
o_unsay: lda #0
        sta word_col
        jsr start_word
        jmp done
o_bite: jsr arg
        sta bite_c
        jsr arg
        sta bite_r
        jsr arg
        beq :+
        lda #1
:       tax
        lda shape_lo,x
        sta bite_at
        lda shape_hi,x
        sta bite_at+1
        lda #6
        sta bite_on
        jmp done
o_bite_n: sty t+2
        lda numbers
        sta bite_c
        lda numbers+1
        sta bite_r
        lda numbers+2
        beq :+
        lda #1
:       tax
        lda shape_lo,x
        sta bite_at
        lda shape_hi,x
        sta bite_at+1
        lda #6
        sta bite_on
        ldy t+2
        jmp done
o_swing_back: lda numbers+3
        sec
        sbc #26
        sta goal+BX
        jmp done
o_to_n: jsr arg
        sta t
        jsr arg
        tax
        lda numbers,x
        ldx t
        sta goal,x
        jmp done
o_part: jsr arg
        pha
        jsr arg
        pha
        ldx #0
:       jsr arg
        sta numbers,x
        inx
        cpx #8
        bne :-
        tya
        jsr step_on
        lda tale_at
        sta back
        lda tale_at+1
        sta back+1
        pla
        sta tale_at+1
        pla
        sta tale_at
        jmp story::go
o_over: lda back
        sta tale_at
        lda back+1
        sta tale_at+1
        jmp story::go
o_once_more: dec numbers+7
        bne :+
        iny
        iny
        jmp done
:       jsr arg
        pha
        jsr arg
        sta tale_at+1
        pla
        sta tale_at
        jmp story::go
o_spray: jsr arg
        sta t+3
        tya
        pha
        jsr find_mouth_now
:       lda mouth_x
        sta t+1
        lda mouth_y
        sta t+2
        jsr new_crumb
        dec t+3
        bne :-
        pla
        tay
        jmp done
o_load: jsr arg
        sta load_want
        sta load_busy
        jmp done
o_until: lda load_busy
        beq done
        rts                             ; (once more in the next frame)
o_iris: ldx #24
        lda #23
:       sta iris_w,x
        dex
        bpl :-
        lda #28
        sta iris_r
        lda #30
        sta iris_hold
        lda #24
        sta iris_row
        sta iris
        lda #0
        sta sky_on
        jmp done
o_place: jsr arg
        tax
        jsr arg
        sta pos_hi,x
        sta goal,x
        lda #0
        sta vel_lo,x
        sta vel_hi,x
        sta pos_lo,x
done:   tya
        jsr step_on
        jmp story::go
step_on: clc
        adc tale_at
        sta tale_at
        bcc :+
        inc tale_at+1
:       rts
start_word:
        ldx last_id
        lda text_lo,x
        sta word
        lda text_hi,x
        sta word+1
        lda last_c
        sta word_c
        lda last_r
        sta word_r
        rts
find_mouth_now:                         ; without touching where the crumbs are drawn to
        lda pull_x
        pha
        lda pull_y
        pha
        jsr find_mouth
        lda pull_x
        sta mouth_x
        lda pull_y
        sta mouth_y
        pla
        sta pull_y
        pla
        sta pull_x
        rts
.segment "RODATA"
shape_lo: .lobytes bite_shapes, bite_shapes + 288
shape_hi: .hibytes bite_shapes, bite_shapes + 288
.segment "STAGEBSS"
mouth_x: .res 1
numbers: .res 8
back:    .res 2
mouth_y: .res 1
