#!/usr/bin/env python3
"""The stray black hole of the arrival: 3 x 3 sprites, two pictures.   hole.py [PICTURE]"""
import sys, os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'common'))
from c64art import *
W, H, PHASES = 36, 63, 2
def hole(phase):                        # 0 nothing, 1 black, 2 the sprite's own colour, 3 white
    y, x = np.mgrid[0:H, 0:W]; X, Y = (x - 17.5) * 2, y - 31.; a = .22; u, v = X * np.cos(a) - Y * np.sin(a), X * np.sin(a) + Y * np.cos(a)
    r = np.hypot(u, v); out = np.zeros((H, W), int); noise = np.random.default_rng(5).random(64); t = np.arctan2(v, u); swirl = lambda k, s: noise[((t * k / np.pi + r * s - phase * k / 8) % 8).astype(int) * 7 % 64]
    light = np.zeros((H, W)); d = r - 18.5; light += np.exp(-(d / 2.2) ** 2) * 1.15                                                       # the thin ring around the shadow
    up = np.where(v < 0, 1, .62); d = np.hypot(u * .93, v) - 22.5; light += np.exp(-(np.abs(d) / np.where(d > 0, 5.5, 3)) ** 1.5) * .62 * up * (.75 + .5 * swirl(24, .5))    # the far side of the disc, bent over and under it
    q = np.hypot(u, v * 6.2); disc = np.clip((36 - q) / 14, 0, 1) * (q > 15) + 0.; front = np.exp(-(v / 3.4) ** 2) * np.clip((36.5 - np.abs(u)) / 12, 0, 1); band = np.maximum(disc * .8, front * 1.1) * (.8 + .4 * noise[((np.abs(u) * .9 + phase * 4 * np.sign(u)) % 16).astype(int)]) * np.where(u < 0, 1.12, .85); light = np.where(np.abs(v) < 5.5, np.maximum(light * (v < 1), band), light)
    dark = (r < 19); th = np.tile(BAYER4, (H // 4 + 1, W // 4 + 1))[:H, :W]; out[dark] = 1; out[(r < 27) & (r >= 19)] = 1
    out[light > .28 + .42 * th] = 2; out[light > .86 + .3 * th] = 3; edge = (r >= 24) & (out == 1); out[edge] = 0; return out
def sprites(): return b''.join(sprite(hole(p)[r * 21:r * 21 + 21, c * 12:c * 12 + 12]) for p in range(PHASES) for r in range(3) for c in range(3))
if __name__ == '__main__':
    open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'gen', 'hole.bin'), 'wb').write(sprites())
    if len(sys.argv) > 1:
        ims = []
        for p in range(PHASES):
            h = hole(p); c = np.zeros((H + 8, W + 8), int) + 6; own = np.repeat([8, 7, 8], 12)[None].repeat(H, 0); c[4:-4, 4:-4] = np.choose(h, [6, 0, own, 1]); ims.append(PAL[np.repeat(c, 2, 1)])
        Image.fromarray(np.hstack(ims)).resize((88 * 2 * 6, 71 * 6), 0).save(sys.argv[1])
