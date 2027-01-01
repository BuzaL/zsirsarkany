#!/usr/bin/env python3
"""free.py [NAME ...]: how many bytes are free in every memory area of a linked program.

    python3 tools/free.py                      the game: disk, tape, cartridge
    python3 tools/free.py globe cfg/globe.cfg  another program: build/globe.map and its linker file

Reads the map file and the linker file of the last build; run `make`, `make cart` first. Every segment counts in the area
where it runs, or where it is loaded if it never moves. Areas that share memory (see cfg/game.cfg) are shown one by one.
"""
import os, re, sys
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GAME = (('disk', 'build/game.map', 'cfg/game.cfg'), ('tape', 'build/game-tape.map', 'build/game-tape.cfg'), ('cartridge', 'build/game-cart.map', 'build/game-cart.cfg'))

def areas(cfg):
    """name -> (start, size), segment -> area where it runs"""
    text = re.sub(r'#.*', '', open(cfg).read()); memory, segments = text.split('SEGMENTS', 1)
    place = {m[1]: (int(m[2], 16), int(m[3], 16)) for m in re.finditer(r'(\w+):\s*start\s*=\s*\$(\w+)\s*,\s*size\s*=\s*\$(\w+)', memory)}
    where = {}
    for name, body in re.findall(r'(\w+):\s*([^;{}]*load\s*=[^;{}]*);', segments):
        at = dict(re.findall(r'(load|run)\s*=\s*(\w+)', body)); where[name] = at.get('run', at['load'])
    return place, where

def used(mapfile):
    """segment -> (first, last address)"""
    text = open(mapfile).read(); text = text[text.index('Segment list'):text.index('Exports list')]
    return {m[1]: (int(m[2], 16), int(m[3], 16)) for m in re.finditer(r'^(\w+)\s+([0-9A-F]{6})\s+([0-9A-F]{6})\s+([0-9A-F]{6})', text, re.M) if int(m[4], 16)}

def table(title, mapfile, cfg):
    if not (os.path.exists(mapfile) and os.path.exists(cfg)): print('%s: no %s or %s, build it first' % (title, mapfile, cfg)); return
    place, where = areas(cfg); inside = {}
    for name, (a, b) in used(mapfile).items(): inside.setdefault(where.get(name), []).append((a, b, name))
    print('\n%s (%s)\n  %-11s %-11s %5s %5s  segments' % (title, os.path.relpath(mapfile, ROOT), 'area', 'memory', 'size', 'free'))
    for area, (start, size) in sorted(place.items(), key=lambda x: x[1]):
        if area in inside:
            print('  %-11s $%04X-$%04X %5d %5d  %s' % (area, start, start + size - 1, size, start + size - 1 - max(b for a, b, n in inside[area]), ' '.join(n for a, b, n in sorted(inside[area]))))

if __name__ == '__main__':
    os.chdir(ROOT)
    if len(sys.argv) > 2: table(sys.argv[1], 'build/%s.map' % sys.argv[1], sys.argv[2])
    elif len(sys.argv) == 2: [table(*g) for g in GAME if g[0].startswith(sys.argv[1])] or sys.exit(__doc__)
    else: [table(*g) for g in GAME]
