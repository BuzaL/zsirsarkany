"""Shared by the artwork tools: C64 colours, sheets with a grid."""
import numpy as np
from PIL import Image
# Colodore palette by Philip "Pepto" Timmermann, https://www.colodore.com (values as shipped with VICE)
PAL = [0x000000, 0xffffff, 0x96282e, 0x5bd6ce, 0x9f2dad, 0x41b936, 0x2724c4, 0xeff347,
       0x9f4815, 0x5e3500, 0xda5f66, 0x474747, 0x787878, 0x91ff84, 0x6864ff, 0xaeaeae]
RGB = np.array([[c >> 16, c >> 8 & 255, c & 255] for c in PAL], float)
LIN = np.where(RGB / 255 <= 0.04045, RGB / 255 / 12.92, ((RGB / 255 + 0.055) / 1.055) ** 2.4)   # linear light
LUM = LIN @ [0.2126, 0.7152, 0.0722]
GRID, TICK = 16, 17                      # two extra palette entries that no picture may use
SHEET_PAL = [int(v) for c in RGB for v in c] + [70, 0, 70] + [255, 0, 255]

def sheet(tiles, columns, tick=0):
    """tiles: equal arrays of colour numbers. One-pixel grid lines between them, marks every 'tick' pixels."""
    h, w = tiles[0].shape; rows = -(-len(tiles) // columns)
    out = np.full((rows * (h + 1) + 1, columns * (w + 1) + 1), GRID, 'u1')
    for i, t in enumerate(tiles):
        y, x = i // columns * (h + 1) + 1, i % columns * (w + 1) + 1; out[y:y + h, x:x + w] = t
        if tick: out[y - 1, x:x + w:tick] = TICK; out[y:y + h:tick, x - 1] = TICK; out[y + h, x:x + w:tick] = TICK; out[y:y + h:tick, x + w] = TICK
    return out

def save(path, a):
    im = Image.fromarray(a, 'P'); im.putpalette(SHEET_PAL); im.save(path, optimize=True)

def rgb(a):                              # colour numbers -> picture for viewing
    return Image.fromarray(RGB.astype('u1')[a])
