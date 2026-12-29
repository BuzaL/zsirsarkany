; A language that is ready to use (LANG.1, LANG.2, LANG.3 on the disk): for src/langload.s and src/side.s, made by tools/langpack.js
READY      = $2000              ; number, mark and rest of the letters (20), the letters in front (136), the texts (1020), the titles (48), check byte
READY_SIZE = 1 + 20 + 136 + 1020 + 48 + 1
READY_SEED = $5a
SIDE_FAST  = $e000              ; src/side.s
SIDE_SLOW  = SIDE_FAST + 3
BLOCK      = $b600              ; what the drive sends: the header of the sector (4), 7, its 256 bytes, their check byte
