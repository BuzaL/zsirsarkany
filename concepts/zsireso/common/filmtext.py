#!/usr/bin/env python3
"""filmtext.py OUT.bin texts/hu.txt [texts/xx.txt]: the texts of a film as docs/BEFEJEZES.md describes them, for a look at the film without the game.
The order is that of the first file. Letters of gfx/font.txt only; for the game tools/film.js does this, for every language."""
import sys, os, re; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from c64art import font
read = lambda f: dict(re.findall(r'^(\w+)\s*=\s*"(.*)"', open(f, encoding='utf8').read(), re.M))
out, first, *more = sys.argv[1:]; names = list(read(first)); text = read(more[0] if more else first); F = font(); lines = [text[n] for n in names]
used = sorted(set(''.join(lines)) - {' '}); b = bytes([len(used)]) + b''.join(bytes(np.packbits(F[c].astype(np.uint8), axis=1)[:, 0]) for c in used) + b''.join(bytes(255 if c == ' ' else used.index(c) + 1 for c in l) + b'\0' for l in lines)
assert len(b) <= 768, len(b); open(out, 'wb').write(b); print(out, len(b), 'bytes,', len(used), 'letters')
