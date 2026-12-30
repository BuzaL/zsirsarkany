; What FAST START (src/start.s) leaves for the language menu (src/globe.s), where neither BASIC, the KERNAL's LOAD nor our loader and unpacker write
MARK_AT     = $02a7
MARK_LENGTH = 4
.macro start_mark
        .byte 'F' ^ $80, 'A' ^ $40, 'S' ^ $c0, 'T' ^ $a0
.endmacro
; the drive's part of it, for src/game/disk.s: where the block lies on the disk, and where that part begins in it, with two bytes to know it by
START_TRACK = 18
START_SECTOR = 2
START_BLOCK = $80
START_MAGIC = $c3a5
