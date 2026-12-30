"""The sounds of the weapons to choose from: the only place to change them.   python3 tools/sounds/table.py   writes build/weaponsounds.inc
A sound is a list of pieces, each piece (waveform, calls of 10 ms, pitch, slope, alt, mask, pulse, loudness); the engine and what the numbers mean:
src/music/weapon-sounds.s. In short: slope and pulse sweep count in 1/16 of the unit of the pitch's high byte (15 Hz) per call, alt is added to the pitch in the
calls picked by mask. S before a waveform: struck anew."""
TRI, SAW, PUL, NOI = 0x11, 0x21, 0x41, 0x81; S = 8; RING, SYNC = 4, 2
NOW = 'now'                                        # version 0: what the game has now
# weapon (number in weapons.s): versions 1, 2, ...: (Hungarian, English, pieces)
SOUNDS = {
  'fire': [
    ('BÖFFENÉS', 'ROAR', [(NOI|S, 3, 0x60, -64, 0, 0, 0, 0xf0), (NOI, 13, 0x34, -30, 0x0c, 1, 0, 0xf1)]),
    ('MÉLY TOROK', 'DEEP THROAT', [(NOI|S, 2, 0x58, -48, 0, 0, 0, 0xf0), (PUL, 9, 0x0d, -7, 0x05, 1, 0x40, 0xf0), (NOI, 11, 0x20, -20, 0, 0, 0, 0xf1)]),
    ('SISTERGÉS', 'HISS', [(NOI|S, 6, 0x88, -80, 0x28, 2, 0, 0xf0), (NOI|S, 13, 0x58, -48, 0x20, 2, 0, 0xf1)]),
  ],
  'cone': [
    ('LÁNGCSÓVA', 'FLAME BURST', [(NOI|S, 4, 0x30, 80, 0, 0, 0, 0xf0), (NOI, 26, 0x50, -36, 0x14, 1, 0, 0xf2)]),
    ('PUFFANÁS', 'PUFF', [(PUL|S, 3, 0x12, -48, 0, 0, 0x80, 0xf0), (NOI|S, 24, 0x3c, -24, 0, 0, 0, 0xf2)]),
    ('ÖRVÉNYLŐ TŰZ', 'SWIRL', [(NOI|S, 10, 0x70, -40, 0x50, 4, 0, 0xf1), (NOI|S, 10, 0x28, -20, 0x18, 4, 0, 0xf1), (NOI|S, 13, 0x70, -40, 0x50, 4, 0, 0xf1)]),
  ],
  'ice': [
    ('ÜVEGCSENGÉS', 'GLASS', [(PUL|S, 18, 0x90, 12, 0x48, 1, 0x80, 0xf1)]),
    ('GYŰRŰZŐ JÉG', 'RINGING ICE', [(TRI|RING|S, 4, 0xd8, -127, 0, 0, 0, 0xf0), (TRI|RING, 17, 0, -56, 0x04, 1, 0, 0xf1)]),
    ('JÉGCSAPOK', 'ICICLES', [(PUL|S, 5, 0xc8, 0, 0, 0, 0x40, 0xf1), (PUL|S, 5, 0xa0, 0, 0, 0, 0x40, 0xf1), (PUL|S, 12, 0x78, 0, 0, 0, 0x40, 0xf1)]),
  ],
  'gun': [
    ('KATTOGÁS', 'TICKS', [(NOI|S, 2, 0x80, 0, 0, 0, 0, 0xf0), (PUL|S, 7, 0x2c, -72, 0, 0, 0x40, 0xf1)]),
    ('GÉPIES', 'MECHANICAL', [(PUL|S, 9, 0x58, -110, 0x24, 1, 0x40, 0xf1)]),
    ('SZÁRAZ PUFF', 'DRY PUFF', [(NOI|S, 3, 0x68, -80, 0, 0, 0, 0xf0), (NOI|S, 7, 0x34, -56, 0, 0, 0, 0xf1)]),
  ],
  'laser': [
    ('HOSSZÚ SUGÁR', 'LONG RAY', [(PUL|S, 4, 0xc0, -127, 0, 0, 0x81, 0xf0), (PUL, 18, 0x90, -112, 0, 0, 0x81, 0xf1)]),
    ('KETTŐS', 'DOUBLE', [(PUL|S, 6, 0xa0, -127, 0x50, 1, 0x20, 0xf0), (PUL, 14, 0, -80, 0x28, 1, 0x20, 0xf1)]),
    ('PIÚ', 'PEW', [(PUL|S, 3, 0x50, 127, 0, 0, 0x40, 0xf0), (PUL, 5, 0x70, -127, 0, 0, 0x40, 0xf0), (PUL, 9, 0x44, -80, 0, 0, 0x40, 0xe1)]),
  ],
  'wave': [
    ('LENGŐ HANG', 'SWAYING', [(PUL|S, 5, 0x40, 48, 0, 0, 0x80, 0xf0), (PUL, 9, 0, -52, 0, 0, 0x80, 0xf0), (PUL, 11, 0, 40, 0, 0, 0x80, 0xf1)]),
    ('KÉT HANG', 'TWO TONES', [(PUL|S, 24, 0x34, 0, 0x11, 4, 0x42, 0xd2)]),
    ('SZIRÉNA', 'SIREN', [(SAW|S, 10, 0x18, 48, 0, 0, 0, 0xf0), (SAW, 14, 0, -36, 0, 0, 0, 0xf2)]),
  ],
  'rocket': [
    ('SUHANÁS', 'WHOOSH', [(NOI|S, 14, 0x14, 84, 0, 0, 0, 0xf0), (NOI, 20, 0, -52, 0, 0, 0, 0xf2)]),
    ('HAJTÓMŰ', 'ENGINE', [(NOI|S, 5, 0x50, -80, 0, 0, 0, 0xf0), (PUL, 27, 0x08, 14, 0x06, 1, 0x30, 0xf2)]),
    ('TŰZIJÁTÉK', 'FIREWORK', [(NOI|S, 4, 0x40, -80, 0, 0, 0, 0xf0), (PUL|S, 24, 0x38, 48, 0x08, 1, 0x40, 0xf2)]),
  ],
  'plasma': [
    ('LEBEGŐ GOLYÓ', 'HOVERING', [(PUL|S, 30, 0x0a, 7, 0x06, 4, 0x25, 0xf2)]),
    ('BUBORÉK', 'BUBBLES', [(PUL|S, 28, 0x1c, 16, 0x1c, 4, 0x80, 0xf2)]),
    ('ÁRAM', 'CURRENT', [(PUL|S, 28, 0x0e, 6, 0x1c, 1, 0x21, 0xf2)]),
  ],
  'shot': [
    ('DUPLA DÖRREJ', 'DOUBLE BANG', [(NOI|S, 7, 0x60, -120, 0, 0, 0, 0xf1), (NOI|S, 13, 0x30, -36, 0, 0, 0, 0xf1)]),
    ('LÖVÉS, TÁRAZÁS', 'BANG, RELOAD', [(NOI|S, 15, 0x48, -48, 0, 0, 0, 0xf1), (PUL|S, 4, 0x30, 0, 0x20, 1, 0x30, 0xa1), (PUL|S, 5, 0x40, 0, 0x28, 1, 0x30, 0xa1)]),
    ('MÉLY BUMM', 'LOW BOOM', [(PUL|S, 3, 0x18, -64, 0, 0, 0x80, 0xf0), (NOI|S, 16, 0x20, -14, 0, 0, 0, 0xf1)]),
  ],
  'seek': [
    ('SZONÁR', 'SONAR', [(PUL|S, 4, 0x50, 100, 0, 0, 0x80, 0xf0), (PUL, 5, 0x70, 0, 0, 0, 0x80, 0xc1), (PUL|S, 11, 0x70, 0, 0, 0, 0x80, 0x91)]),
    ('CSIPOGÁS', 'CHIRPS', [(PUL|S, 4, 0x48, 100, 0, 0, 0x40, 0xc0), (PUL|S, 4, 0x58, 100, 0, 0, 0x40, 0xb0), (PUL|S, 5, 0x68, 100, 0, 0, 0x40, 0xa1)]),
    ('CÉL BEMÉRVE', 'LOCKED ON', [(PUL|S, 14, 0x58, 0, 0x2c, 2, 0x80, 0xf1)]),
  ],
  'charge': [
    ('DOBBANÁS', 'THUMP', [(NOI|S, 3, 0x50, -80, 0, 0, 0, 0xf0), (PUL|S, 20, 0x18, -18, 0, 0, 0x80, 0xf1)]),
    ('KITÖRÉS', 'ERUPTION', [(SAW|S, 6, 0x60, -127, 0x20, 1, 0, 0xf0), (NOI, 22, 0x28, -18, 0, 0, 0, 0xf1)]),
    ('GONG', 'GONG', [(PUL|S, 30, 0x1a, 0, 0x0d, 1, 0x80, 0xf2)]),
  ],
  'mine': [
    ('KLANG ÉS CSIPP', 'CLANK AND BEEP', [(NOI|S, 1, 0x90, 0, 0, 0, 0, 0xf0), (PUL|S, 12, 0x52, 0, 0x37, 1, 0x40, 0xe1), (TRI|S, 12, 0x80, 0, 0, 0, 0, 0xf1)]),
    ('KÉT CSIPP', 'TWO BEEPS', [(PUL|S, 6, 0x10, -20, 0x0a, 1, 0x80, 0xf1), (PUL|S, 6, 0x60, 0, 0, 0, 0x30, 0xb1), (PUL|S, 9, 0x60, 0, 0, 0, 0x30, 0xb1)]),
    ('CSOBBANÁS', 'PLOP', [(PUL|S, 8, 0x14, 90, 0, 0, 0x80, 0xf0), (NOI|S, 2, 0xa0, 0, 0, 0, 0, 0xd0), (PUL|S, 8, 0x90, 0, 0, 0, 0x20, 0xa1)]),
  ],
}
# The charged weapon has two more sounds in each version: while it charges (72 calls until it is ready), and the small shot of a tap
CHARGING = [
  [(TRI|S, 72, 0x10, 9, 0, 0, 0, 0xa0), (TRI, 8, 0x70, 0, 0, 0, 0, 0xa1)],
  [(PUL|S, 72, 0x0c, 7, 0x06, 2, 0x21, 0x60), (PUL, 8, 0x60, 0, 0, 0, 0x40, 0x61)],
  [(SAW|S, 72, 0x08, 5, 0x04, 1, 0, 0x70), (TRI|S, 10, 0x58, 0, 0x2c, 2, 0, 0xc1)],
]
TAPPED = [[(PUL|S, 9, 0x50, -90, 0, 0, 0x80, 0xf1)], [(PUL|S, 8, 0x48, -90, 0, 0, 0x40, 0xd1)], [(NOI|S, 9, 0x60, -100, 0, 0, 0, 0xf1)]]
WEAPONS = ['fire', 'cone', 'ice', 'gun', 'laser', 'wave', 'rocket', 'plasma', 'shot', 'seek', 'charge', 'mine']  # numbers 0 to 11, src/game/weapons.s

def code(pieces):
    out = []
    for wave, calls, pitch, slope, alt, mask, pulse, loud in pieces:
        assert 0 < calls < 256 and 0 <= pitch < 256 and -128 <= slope < 128 and 0 <= alt < 256 and pitch + alt < 512, (wave, calls, pitch, slope)
        swap = lambda b: (b & 15) << 4 | b >> 4 & 15; out += [wave, calls, pitch, swap(slope), alt, mask, swap(pulse), loud]
    level = (loud >> 4) - (calls // (loud & 15) if loud & 15 else 0); assert level <= 9, f'ends too loud, that clicks: {level}, {pieces}'
    return bytes(out + [0])
def every():                                       # name of the label -> bytes
    out = {}
    for w in WEAPONS:
        for n, (_, _, p) in enumerate(SOUNDS[w]): out[f'{w}{n + 1}'] = code(p)
    for n in range(3): out[f'charging{n + 1}'] = code(CHARGING[n]); out[f'tapped{n + 1}'] = code(TAPPED[n])
    return out
def text():
    return '; generated by tools/sounds/table.py\n' + ''.join(f'ws_{n}: .byte {", ".join("$%02x" % x for x in b)}\n' for n, b in every().items())
if __name__ == '__main__':
    import os; os.chdir(os.path.dirname(os.path.abspath(__file__)) + '/../..'); open('build/weaponsounds.inc', 'w').write(text())
    import json; json.dump({'weapons': WEAPONS, 'names': {w: [v[:2] for v in SOUNDS[w]] for w in WEAPONS}}, open('build/weaponsounds.json', 'w'))
    print(f'weapon sounds: {len(every())}, {sum(map(len, every().values()))} bytes')
