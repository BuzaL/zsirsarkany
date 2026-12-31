; Where the game and the introduction look for the parts of a language (src/game/texts.s, src/intro.s); the shared code is in src/langtake.inc
LEFT_NUMBER = $03fd                     ; for the films between the laps (src/film/film.inc)
LEFT_PLACE  = LEFT_NUMBER + 1           ; place_no (src/fastload.s), for the game: it goes into SAVED
LEFT_MARK   = $0300                     ; the mark, then the last 16 bytes of the letters
LEFT_FRONT  = $0375                     ; their first 136
FRONT       = $03fd - LEFT_FRONT
.if .defined(TAPE) || .defined(CART)
LEFT_TITLES = $01b0
.else
LEFT_TITLES = $c500                     ; (behind the tables of the globe; from $c600 on is the tune) the loader puts them into the stack page at the very end, "leave" in fastload.s
.endif
texts       = $0400
TEXT_PART   = 1020
.assert FRONT = 136 && 20 + FRONT + TEXT_PART + 48 = TEXTS_AT, error
.ifndef LONG_BITS
LONG_BITS  = 3
SHORT_BITS = 3
.include "decrunch.inc"
.endif
