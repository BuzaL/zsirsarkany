; What the game, the film loader (src/film/kernel.s) and the films (endings/) must agree on. See docs/BEFEJEZES.md
FILM_READER = $0200             ; reads blocks for the loader, and at its beginning: the way back into the game
FILM_OVER   = FILM_READER       ; the end of a film: jmp FILM_OVER
; $0158-$07FF: the game's bundle, not a film's. The stack may go down from FILM_STACK
FILM_STACK  = $57               ; ldx #FILM_STACK / txs
; What a film may want to know (it lies in the bundle: read it, do not write it)
FILM_INFO     = $01e0
film_lap      = FILM_INFO + 0   ; laps that are complete: 1, 2, 3, ...
film_players  = FILM_INFO + 1   ; 1 or 2
film_colours  = FILM_INFO + 2   ; the C64 colours of the two dragons
film_score    = FILM_INFO + 4   ; 6 decimal digits, low byte first
film_rocks    = FILM_INFO + 7   ; rocks and pebbles shot in this lap, both dragons together, 16 bits
film_falls    = FILM_INFO + 9   ; how often a dragon has fallen
film_grease   = FILM_INFO + 10  ; drops of grease eaten, 16 bits
film_language = FILM_INFO + 12  ; number in the Makefile's list LANGS: 0 = Hungarian, 1 = English
film_skip     = FILM_INFO + 13  ; how the player left the last film: 1 = with fire. '3', '4': FILM-3, FILM-4 shall come instead of the game.
                                ; When a film begins: 0, or if another one has asked for it: 2, the loader's music
                                ; (MUSIC_MENU) is on and may go on: set the volume, call music_play; 3, there is none
FILM_KERNEL = $e000             ; $E000-$F2FF: the loader, while anything is being loaded
FILM_MUSIC  = $1000             ; the game's music up to FILM_MUSIC_END (build/film-game.inc), its variables: $C100-$C15F
; --- between the loader and the start of the game (src/game/film.s) ---
HANDOVER_AT = $0324             ; as the disk's loader leaves it: see src/game/disk.s
FILM_KEPT_1 = $0314             ; what the game needs again: 16 bytes here,
FILM_KEPT_2 = $01ee             ; the rest there (behind FILM_INFO, before the stack)
FILM_MARK   = $a3               ; the first two of them: a film has just been shown
FILM_MARK2  = $3a
KEPT_LANGUAGE = $03fd           ; the language's number, from the menu too
KEPT_PLACE    = $03fe           ; the line of the menu it was chosen from + $80 (from there only)
.macro kept_list                ; address, length
        .word round
        .byte 1
        .word hp
        .byte 2
        .word bombs
        .byte 2
        .word set_players       ; and colours, level, what comes after a fall, stage
        .byte 6
        .word set_shot
        .byte 1
        .word last_name         ; and the score
        .byte 9
        .word unsaved                   ; and saved_place
        .byte 2
.endmacro
KEPT_ENTRIES = 7
; The cartridge has 256 bytes of RAM that nobody clears; behind RECORD (src/cart.inc) there are 16 left
FILM_KEPT_ROM = $df70           ; the mark, then these
.macro kept_list_rom
        .word round
        .byte 1
        .word hp
        .byte 2
        .word bombs
        .byte 2
        .word last_name
        .byte 9
        .word unsaved
        .byte 1
.endmacro
KEPT_ENTRIES_ROM = 5
