"""The sounds of the weapons to choose from: the only place to change them.   python3 tools/sounds/table.py   writes build/weaponsounds.inc
A sound is a list of pieces, each piece (waveform, calls of 10 ms, pitch, slope, alt, mask, pulse, loudness); the engine and what the numbers mean:
src/music/weapon-sounds.s. In short: slope and pulse sweep count in 1/16 of the unit of the pitch's high byte (15 Hz) per call, alt is added to the pitch in the
calls picked by mask. S before a waveform: struck anew.

What the page's "copy" gives in its last line, one line of JSON: {"zs": "weapon-sounds", "v": 3, "versions": {...}, "music": ...}
  versions   {"fire": 1, "cone": 2, ...}: for each of the twelve WEAPONS (these names, this order) 0 = as it is now (laser: music_shot, cone: music_boom), 1-3 =
             sound fire1, fire2 ... of SOUNDS; or another weapon's sound by its name: "fire": "cone0", "gun": "laser2" (written by hand, the page does not offer it); "charge" n goes with chargingN and tappedN. unmarked: names of those that he has not marked with a star (then it is the
             version that was selected last)
  own        {"gun": 2, ...}: louder (+) or softer (-) than the others, -8 to +8, only where it is not 0; the shot's level for that weapon is shot + own, 1 to 15
  music      0-15, 15 = as in the game: level of melody, bass and drums; the chords have level music * chords / 15, rounded up
  chords     0-15, 10 = as in the game, 11-15 louder. What the levels make of the instrument tables: levels.py
  shot       0-15: WS_LEVEL. (The laser of now in PREMIX: PREMIX_LOUD = shot * 16, 9 = as in the game)
  share      PREMIX, how much of the chords' voice the shot gets: 0 = 1/4, 1 = 2/4, 2 = 3/4 (as in the game), 3 = nearly all (WS_FIRST=1), 4 = CLASSIC
  duck, tuned, grid   0 or 1: WS_DUCK, WS_TUNED, WS_GRID
python3 tools/sounds/table.py '<that line>'   writes build/weapons-game.inc: the chosen sounds and the instrument tables with his levels, and prints the constants"""
TRI, SAW, PUL, NOI = 0x11, 0x21, 0x41, 0x81; S = 8; RING, SYNC = 4, 2
NOW = 'now'                                        # version 0: what the game has now
# weapon (number in weapons.s): versions 1, 2, ...: (Hungarian, English, pieces)
SOUNDS = {
  'fire': [
    ('BÖFFENÉS', 'ROAR', [(NOI|S, 4, 0xc8, -127, 0, 0, 0, 0xf0), (NOI, 10, 0x90, -110, 0x20, 1, 0, 0xf1)]),
    ('MÉLY TOROK', 'DEEP THROAT', [(NOI|S, 2, 0x58, -48, 0, 0, 0, 0xf0), (PUL, 9, 0x0d, -7, 0x05, 1, 0x40, 0xf0), (NOI, 11, 0x20, -20, 0, 0, 0, 0xf1)]),
    ('SISTERGÉS', 'HISS', [(NOI|S, 6, 0x88, -80, 0x28, 2, 0, 0xf0), (NOI|S, 13, 0x58, -48, 0x20, 2, 0, 0xf1)]),
  ],
  'cone': [
    ('LÁNGCSÓVA', 'FLAME BURST', [(NOI|S, 5, 0x18, 72, 0, 0, 0, 0x90), (NOI, 17, 0x30, -24, 0x14, 2, 0, 0x91)]),
    ('PUFFANÁS', 'PUFF', [(PUL|S, 3, 0x12, -48, 0, 0, 0x80, 0xf0), (NOI|S, 24, 0x3c, -24, 0, 0, 0, 0xf2)]),
    ('ÖRVÉNYLŐ TŰZ', 'SWIRL', [(NOI|S, 10, 0x70, -40, 0x50, 4, 0, 0xf1), (NOI|S, 10, 0x28, -20, 0x18, 4, 0, 0xf1), (NOI|S, 13, 0x70, -40, 0x50, 4, 0, 0xf1)]),
  ],
  'ice': [
    ('ÜVEGCSENGÉS', 'GLASS', [(PUL|S, 18, 0x90, 12, 0x48, 1, 0x80, 0xf1)]),
    ('GYŰRŰZŐ JÉG', 'RINGING ICE', [(PUL|S, 2, 0xc8, 0, 0, 0, 0x80, 0x90), (TRI|RING|S, 12, 0xa8, -60, 0x30, 1, 0, 0x91)]),
    ('JÉGCSAPOK', 'ICICLES', [(PUL|S, 5, 0xc8, 0, 0, 0, 0x40, 0xf1), (PUL|S, 5, 0xa0, 0, 0, 0, 0x40, 0xf1), (PUL|S, 12, 0x78, 0, 0, 0, 0x40, 0xf1)]),
  ],
  'gun': [
    ('KATTOGÁS', 'TICKS', [(NOI|S, 1, 0xc0, 0, 0, 0, 0, 0x70), (PUL|S, 6, 0x50, -120, 0, 0, 0x40, 0x71)]),
    ('GÉPIES', 'MECHANICAL', [(PUL|S, 9, 0x58, -110, 0x24, 1, 0x40, 0xf1)]),
    ('SZÁRAZ PUFF', 'DRY PUFF', [(NOI|S, 3, 0x68, -80, 0, 0, 0, 0xf0), (NOI|S, 7, 0x34, -56, 0, 0, 0, 0xf1)]),
  ],
  'laser': [
    ('HOSSZÚ SUGÁR', 'LONG RAY', [(PUL|S, 5, 0xd8, -127, 0, 0, 0x81, 0x60), (PUL, 11, 0, -112, 0, 0, 0x81, 0x61)]),
    ('KETTŐS', 'DOUBLE', [(PUL|S, 6, 0xa0, -127, 0x50, 1, 0x20, 0xf0), (PUL, 14, 0, -80, 0x28, 1, 0x20, 0xf1)]),
    ('PIÚ', 'PEW', [(PUL|S, 3, 0x50, 127, 0, 0, 0x40, 0xf0), (PUL, 5, 0x70, -127, 0, 0, 0x40, 0xf0), (PUL, 9, 0x44, -80, 0, 0, 0x40, 0xe1)]),
  ],
  'wave': [
    ('LENGŐ HANG', 'SWAYING', [(PUL|S, 5, 0x40, 48, 0, 0, 0x80, 0xf0), (PUL, 9, 0, -52, 0, 0, 0x80, 0xf0), (PUL, 11, 0, 40, 0, 0, 0x80, 0xf1)]),
    ('KÉT HANG', 'TWO TONES', [(PUL|S, 24, 0x34, 0, 0x11, 4, 0x42, 0xd2)]),
    ('SZIRÉNA', 'SIREN', [(SAW|S, 10, 0x18, 48, 0, 0, 0, 0xf0), (SAW, 14, 0, -36, 0, 0, 0, 0xf2)]),
  ],
  'rocket': [
    ('SUHANÁS', 'WHOOSH', [(PUL|S, 4, 0x40, -127, 0, 0, 0x80, 0x90), (NOI|S, 18, 0x40, 120, 0, 0, 0, 0x92)]),
    ('HAJTÓMŰ', 'ENGINE', [(NOI|S, 5, 0x50, -80, 0, 0, 0, 0xf0), (PUL, 27, 0x08, 14, 0x06, 1, 0x30, 0xf2)]),
    ('TŰZIJÁTÉK', 'FIREWORK', [(NOI|S, 4, 0x40, -80, 0, 0, 0, 0xf0), (PUL|S, 24, 0x38, 48, 0x08, 1, 0x40, 0xf2)]),
  ],
  'plasma': [
    ('LEBEGŐ GOLYÓ', 'HOVERING', [(PUL|S, 30, 0x0a, 7, 0x06, 4, 0x25, 0xf2)]),
    ('BUBORÉK', 'BUBBLES', [(PUL|S, 28, 0x1c, 16, 0x1c, 4, 0x80, 0xf2)]),
    ('ÁRAM', 'CURRENT', [(PUL|S, 4, 0x12, 8, 0x24, 1, 0x21, 0x70), (PUL, 16, 0, 16, 0x24, 1, 0x21, 0x72)]),
  ],
  'shot': [
    ('DUPLA DÖRREJ', 'DOUBLE BANG', [(NOI|S, 7, 0x60, -120, 0, 0, 0, 0xf1), (NOI|S, 13, 0x30, -36, 0, 0, 0, 0xf1)]),
    ('LÖVÉS, TÁRAZÁS', 'BANG, RELOAD', [(NOI|S, 15, 0x48, -48, 0, 0, 0, 0xf1), (PUL|S, 4, 0x30, 0, 0x20, 1, 0x30, 0xa1), (PUL|S, 5, 0x40, 0, 0x28, 1, 0x30, 0xa1)]),
    ('MÉLY BUMM', 'LOW BOOM', [(PUL|S, 6, 0x28, -56, 0, 0, 0x80, 0x90), (NOI|S, 9, 0x24, -30, 0, 0, 0, 0x91)]),
  ],
  'seek': [
    ('SZONÁR', 'SONAR', [(PUL|S, 4, 0x40, 127, 0, 0, 0x80, 0x70), (PUL, 4, 0x60, 0, 0, 0, 0x80, 0x51), (PUL|S, 6, 0x60, 0, 0, 0, 0x80, 0x11)]),
    ('CSIPOGÁS', 'CHIRPS', [(PUL|S, 4, 0x48, 100, 0, 0, 0x40, 0xc0), (PUL|S, 4, 0x58, 100, 0, 0, 0x40, 0xb0), (PUL|S, 5, 0x68, 100, 0, 0, 0x40, 0xa1)]),
    ('CÉL BEMÉRVE', 'LOCKED ON', [(PUL|S, 14, 0x58, 0, 0x2c, 2, 0x80, 0xf1)]),
  ],
  'charge': [
    ('DOBBANÁS', 'THUMP', [(NOI|S, 3, 0x50, -80, 0, 0, 0, 0xf0), (PUL|S, 20, 0x18, -18, 0, 0, 0x80, 0xf1)]),
    ('KITÖRÉS', 'ERUPTION', [(SAW|S, 6, 0x60, -127, 0x20, 1, 0, 0xf0), (NOI, 16, 0x48, -44, 0, 0, 0, 0xf1)]),
    ('GONG', 'GONG', [(PUL|S, 30, 0x1a, 0, 0x0d, 1, 0x80, 0xf2)]),
  ],
  'mine': [
    ('KLANG ÉS CSIPP', 'CLANK AND BEEP', [(NOI|S, 1, 0x90, 0, 0, 0, 0, 0x70), (PUL|S, 7, 0x34, 0, 0x37, 1, 0x40, 0x71), (TRI|S, 8, 0x80, 0, 0, 0, 0, 0x71)]),
    ('KÉT CSIPP', 'TWO BEEPS', [(PUL|S, 6, 0x10, -20, 0x0a, 1, 0x80, 0xf1), (PUL|S, 6, 0x60, 0, 0, 0, 0x30, 0xb1), (PUL|S, 9, 0x60, 0, 0, 0, 0x30, 0xb1)]),
    ('CSOBBANÁS', 'PLOP', [(PUL|S, 8, 0x14, 90, 0, 0, 0x80, 0xf0), (NOI|S, 2, 0xa0, 0, 0, 0, 0, 0xd0), (PUL|S, 8, 0x90, 0, 0, 0, 0x20, 0xa1)]),
  ],
}
# The charged weapon has two more sounds in each version: while it charges (72 calls until it is ready), and the small shot of a tap
CHARGING = [
  [(TRI|S, 72, 0x10, 9, 0, 0, 0, 0xa0), (TRI, 8, 0x70, 0, 0, 0, 0, 0xa1)],
  [(PUL|S, 72, 0x0c, 7, 0x06, 2, 0x21, 0x10), (PUL|S, 5, 0x60, 0, 0, 0, 0x40, 0x11)],
  [(SAW|S, 72, 0x08, 5, 0x04, 1, 0, 0x70), (TRI|S, 10, 0x58, 0, 0x2c, 2, 0, 0xc1)],
]
TAPPED = [[(PUL|S, 9, 0x50, -90, 0, 0, 0x80, 0xf1)], [(PUL|S, 8, 0x60, -127, 0, 0, 0x40, 0x91)], [(NOI|S, 9, 0x60, -100, 0, 0, 0, 0xf1)]]
# What the cone has now, for another weapon: the medium rock's explosion of music_boom (fx_medium in instruments.s: the same pitches +-1, length and loudness,
# test: measure.py), but on the shots' voice. music_boom itself plays on the bass's: with held fire that voice would be the song's only in 34% of the calls
# (two dragons: 7%), and every shot would cut off the rocks' explosions
AGAIN = {'cone0': [(NOI|S, 10, 0x58, -92, 0, 0, 0, 0xf0), (NOI, 12, 0x20, -17, 0, 0, 0, 0xf2)]}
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
    for n, p in AGAIN.items(): out[n] = code(p)
    return out
def text():
    return '; generated by tools/sounds/table.py\n' + ''.join(f'ws_{n}: .byte {", ".join("$%02x" % x for x in b)}\n' for n, b in every().items())
def game(line):                                    # his settings -> (text for the assembler, options for ca65)
    import re, json, levels
    c = json.loads(line); assert c['zs'] == 'weapon-sounds' and c['v'] == 3 and c['shot'] > 0; shot = c['shot']; have = levels.shot(shot); all_ = every(); out = ['; generated by tools/sounds/table.py from ' + json.dumps(c, separators=(',', ':'))]; names = []
    def louder(b, own):                            # the correction for one weapon goes into its loudness bytes
        b = bytearray(b); want = levels.shot(max(1, min(15, shot + own)))
        for k in range(7, len(b), 8): n = b[k] >> 4; b[k] = min(range(16), key=lambda m: (abs(have[m] - want[n]), abs(m - n))) << 4 | b[k] & 15
        return b
    for w in WEAPONS:
        v = c['versions'][w]
        if isinstance(v, str): assert w != 'charge' and v in all_, f'{w}: no sound {v}'; all_[f'{w}{v}'] = all_[v]
        for n in ([w, 'charging', 'tapped'] if w == 'charge' else [w]) if v else []: names.append(f'ws_{n}'); out.append(f'ws_{n}: .byte ' + ', '.join('$%02x' % x for x in louder(all_[f'{n}{v}'], c.get('own', {}).get(w, 0))))
    src = open(os.path.dirname(os.path.abspath(__file__)) + '/../../src/music/instruments.s').read(); t = []
    for n in ('inst_wave', 'inst_ad', 'inst_sr', 'inst_pwspeed', 'inst_pwbase'):
        rows = re.search(rf'^{n}:((?:\s*\.byte [^\n]*\n){{3}})', src, re.M)[1]; t.append([int(x.strip().replace('$', '0x'), 0) for r in rows.strip().split('\n') for x in r.split(';')[0].replace('.byte', '').split(',')]); assert len(t[-1]) == 33
    new = levels.instruments(*t, c['music'], c['chords'])
    for n, a, b in zip(('inst_wave', 'inst_ad', 'inst_sr', 'inst_pwspeed', 'inst_pwbase'), t, new):
        if a != b: out.append(f'; instead of {n} in src/music/instruments.s:'); out += [';       .byte ' + ', '.join('$%02x' % x for x in b[i:i + 11]) for i in (0, 11, 22)]
    if levels.drum(c['music']) != 0x40: out.append(f'; and in player.s, borrowed: ora #${levels.drum(c["music"]):02x} instead of #$40')
    masks = [[1, 0, 0, 0], [1, 0, 1, 0], [1, 1, 1, 0], [1, 1, 1, 0], [1, 1, 1, 0]][c['share']]; out.append(f'; premix_mask: {masks}; {"CLASSIC only" if c["share"] == 4 else "PREMIX"}')
    return '\n'.join(out) + '\n', ['WEAPON_SOUNDS', f'WS_LEVEL={shot}', f'WS_FIRST={int(c["share"] == 3)}', f'WS_DUCK={c["duck"]}', f'WS_TUNED={c["tuned"]}', f'WS_GRID={c["grid"]}']
import os
if __name__ == '__main__' and len(__import__('sys').argv) > 1:
    import sys; os.chdir(os.path.dirname(os.path.abspath(__file__)) + '/../..'); t, o = game(sys.argv[1]); open('build/weapons-game.inc', 'w').write(t); print(t); print('ca65 ' + ' '.join('-D ' + x for x in o))
elif __name__ == '__main__':
    os.chdir(os.path.dirname(os.path.abspath(__file__)) + '/../..'); open('build/weaponsounds.inc', 'w').write(text())
    import json; json.dump({'weapons': WEAPONS, 'names': {w: [v[:2] for v in SOUNDS[w]] for w in WEAPONS}}, open('build/weaponsounds.json', 'w'))
    print(f'weapon sounds: {len(every())}, {sum(map(len, every().values()))} bytes')
