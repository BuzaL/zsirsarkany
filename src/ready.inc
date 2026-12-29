; What src/langload.s and src/side.s share
SIDE_FAST  = $e000              ; src/side.s
SIDE_SLOW  = SIDE_FAST + 3
BLOCK      = $b600              ; what the drive sends: the header of the sector (4), 7, its 256 bytes, their check byte
