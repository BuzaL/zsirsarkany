; What the two loading programs on the tape share (src/tape.s, src/tape2.s). Everything lies above what the game covers while
; it loads; the VIC looks at $c000-$ffff.
SPRITES = $c400                 ; eight in a row in the lower border: 24 letters, below them the bar
LOADER  = $c600                 ; the loading routine
LINES   = $c700                 ; for every raster line what goes to $d011: this opens the lower border
SCREEN  = $cc00
BITMAP  = $e000
COLOURS = $d800
BAR     = SPRITES + 11*3        ; its left end
ENTRY   = $080d
; src/tape2.s changes these two places in the loading routine, when there is more than one language on the tape
HOOK    = LOADER + $88          ; bit $ffff: once for every byte
LEAVE   = LOADER + $a9          ; jmp ENTRY
KEYS    = $c800                 ; its own routine: which language has been chosen?
TAPE_KEEP = $2000               ; the first part of the game ends here; tools/tap.js, cfg/intro-tape.cfg
