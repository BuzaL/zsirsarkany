# The player's booklet

Twelve pages in A5, in Hungarian and in English. The finished PDFs are with the release: <https://github.com/BuzaL/zsirsarkany/releases/tag/v33>. The ones with `print` / `nyomtathato` in their name are for paper: A4, both sides, turned on the short edge, actual size; fold and staple.

Here is what they are made from.

| File | What |
|---|---|
| `konyv.py`, `konyv_en.py` | the texts, the small drawings (SVG) and the layout |
| `betu.py` | the greasy letters as round strokes: A-Z, Hungarian accents, digits |
| `konyv3d.c` | renders the dragon, the letters, the tub and everything else; from `gfx/title/title3d.c` |
| `kepek.py`, `r3.py` | which pictures, from where, in which colour |
| `v/f1.jpg` ... `f5.jpg`, `kep*.png` | pictures of the game, from the two videos |

To make them again (Python 3 with Pillow, a C compiler, Edge or Chrome):

    gcc -O3 -march=native -ffast-math -fopenmp konyv3d.c -o konyv3d -lm       Windows: cl /O2 /fp:fast /arch:AVX2 /openmp konyv3d.c
    python kepek.py                                                          all pictures, about 6 minutes
    python pdf.py                                                            the four PDFs

The body text is set in Candara and Ink Free, which come with Windows; on another system the browser takes others, and the lines break differently. The font files are not in this repository and must not be added.

Drawings: BLZ and Claude. Licence: MIT, like the program.
