; Where the introduction (src/intro.s) lies while the game is loaded and unpacks itself, and how the others call it. $01 = $35 for all calls.
INTRO_TOP    = $E500            ; from here up to $FFF9; the packed game works below it (Makefile, tools/pack.js)
INTRO_CHARS  = $F000
INTRO_SCREEN = $F800
INTRO_CODE   = $FC00
INTRO_POLL   = INTRO_CODE       ; as often as possible: the keys for turning pages. Changes A, X, Y and $02-$10
INTRO_UNPACK = INTRO_CODE + 3   ; from here on interrupts do that, with the vectors behind the KERNAL
INTRO_WAIT   = INTRO_CODE + 6   ; (this one with $01 = $34) until the reader is through; then the screen is dark and the interrupts are off
INTRO_MARK   = INTRO_CODE + 9   ; "ZI": there is one
INTRO_DRAW   = INTRO_CODE + 11  ; page X (tape only)
