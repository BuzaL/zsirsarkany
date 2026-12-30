; What FAST START (src/start.s) leaves for the language menu (src/globe.s), where neither BASIC, the KERNAL's LOAD nor our loader and unpacker write
MARK_AT     = $02a7
MARK_LENGTH = 4
.macro start_mark
        .byte 'F' ^ $80, 'A' ^ $40, 'S' ^ $c0, 'T' ^ $a0
.endmacro
