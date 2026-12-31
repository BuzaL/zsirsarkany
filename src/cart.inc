; What the cartridge's starting program (src/cart.s) and the game (src/game/cart.s) must agree on. EasyFlash: 64 banks of 16 KB.
CART_BANK  = $de00
CART_MODE  = $de02                      ; 7: the ROM lies at $8000-$bfff wherever $01 says $37; 5: nothing but ROM (to write)
CART_END   = $c000
EAPI_WRITE = $df80                      ; see src/eapi.s
EAPI_ERASE = $df83
EAPI_BANK  = $df86
; The cartridge has 256 bytes of RAM, which a reset leaves alone: from $df80 on they belong to the EAPI, below $df20 an Ultimate has
; registers. In between lies what must be known from one start to the next; the same bytes go into the flash ROM.
RECORD        = $df20                   ; "ZS", then
REC_LANGUAGE  = 2                       ; its number in the Makefile's list
REC_CONTINENT = 3                       ; its place in the language menu
REC_LINE      = 4
REC_MENU      = 5                       ; the settings of the game's menu, seven of them; $ff = none
REC_SAVED     = 12                      ; as in the file MENTES
REC_SHOT      = 77                      ; and one more. (A record of an older version has the shot in place of "after a fall" and that in place of the round: no harm)
REC_CHANGED   = 78                      ; <> 0: another language or country than in the flash ROM
REC_SUM       = 79                      ; check byte
REC_SIZE      = 80
.assert RECORD + REC_SIZE <= $df80, error, "RECORD is too long"
SAVE_BANK     = 8                       ; the records in the flash ROM: 64 KB, the second sector of the chip that shows at $8000
SAVE_RECORDS  = $2000 / REC_SIZE        ; in each bank
; the starting program, in bank 0; what the game needs of it are the first 512 bytes
BOOT_ROM      = $bb00
BOOT_COLD     = $0200
BOOT_AGAIN    = BOOT_COLD + 3           ; from the game
BOOT_PLAY     = BOOT_COLD + 6           ; to the game: A = language, X = continent, Y = line
BOOT_INTRO    = BOOT_COLD + 9           ; the same from the language menu: the introduction (src/intro.s) comes first, if BOOT_SEEN is not set
BOOT_SEEN     = BOOT_COLD + 12          ; $80: the reader knows it
