#!/usr/bin/env python3
"""The tunnel of light (A1): six phases of a ring's way, each with two sets of characters (upper and lower half of the map).
Every place of the 52 x 32 map shows the same character in all phases; the 1664 places are joined into 2 x 255 characters.
Writes gen/tunnel-*.bin. Preview without the C64: tunnel.py picture.png"""
import sys, os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'common'))
from c64art import *
GEN = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'gen'); os.makedirs(GEN, exist_ok=True)
MW, MH, N = 52, 32, 6                   # map in characters, phases
CX, CY = 248., 128.                     # middle of the tunnel in the map
RINGS, SECTORS, SQUASH = 2.6, 12, 1.08  # rings per e-fold of the distance
STEPS = 8                               # steps of the distance per ring, for the colours
FIRST = 4.0                             # logarithmic distance of step 0
Y, X = np.mgrid[0:MH * 8, 0:MW * 8].astype(float)
R = np.maximum(np.hypot(X + .5 - CX, (Y + .5 - CY) * SQUASH), 4); A = np.arctan2((Y + .5 - CY) * SQUASH, X + .5 - CX) / (2 * np.pi) % 1
U = np.log(R) * RINGS
rc = np.maximum(np.hypot(np.arange(MW)[None] * 8 + 4 - CX, (np.arange(MH)[:, None] * 8 + 4 - CY) * SQUASH), 5)
DIST = np.clip(np.floor((np.log(rc) * RINGS - FIRST) * STEPS), 0, 95).astype(int)
radius_of = np.exp(((np.arange(96) + .5) / STEPS + FIRST) / RINGS)
LIM = [17, 38, 54, 84, 118, 160]        # seven zones from the middle to the edge
ZONE = np.digitize(radius_of, LIM)
def ramp(colours, limits): SEVEN.append(colours + [0]); return np.array(colours)[ZONE]
SEVEN = []
SETS = [ramp([1, 7, 7, 7, 8, 8, 9], LIM), ramp([1, 1, 7, 8, 8, 2, 9], LIM), ramp([1, 7, 8, 8, 2, 9, 9], LIM),     # fire: bright, plain, deep
        ramp([1, 1, 13, 3, 14, 14, 6], LIM), ramp([1, 13, 3, 14, 14, 4, 6], LIM), ramp([1, 1, 3, 14, 14, 6, 6], LIM),  # cold
        ramp([1, 1, 1, 1, 7, 15, 12], LIM), ramp([0] * 7, LIM), ramp([1] * 7, LIM)]                                  # the wave of light, darkness, all white
PLAIN = LUMA[SETS[1]][DIST]             # the brightness the dots are made for

def density():
    lum = np.kron(PLAIN, np.ones((8, 8))); d = np.zeros((N, MH * 8, MW * 8))
    for t in range(N):
        u = U - t / N; f = u % 1; tw = A * SECTORS + u; odd = np.floor(tw) % 2; v = tw % 1; w = np.maximum(.03, 1.1 * RINGS / R)
        ring = smooth(0, .08 + w, f) * (1 - smooth(.70 - w, .74, f)); edge = np.minimum(v, 1 - v); seam = smooth(.02, .02 + np.maximum(.05, SECTORS / 6.28 * 1.3 / R), edge)
        tex = ring * (.30 + .85 * odd * seam) * (.55 + .5 * f / .7); glow = np.clip(1.2 * np.exp(-R / 135) + .10, 0, 1)
        d[t] = np.clip((glow * tex * 1.15 + np.clip(1.9 - R / 11, 0, 1)) / lum, 0, 1)
    return d
def main():
    d = density(); V = d.reshape(N, MH, 8, MW, 8).transpose(1, 3, 0, 2, 4).reshape(MH * MW, -1); half = MH // 2 * MW
    names = np.zeros((MH, MW), int); chars = np.zeros((N, 2, 256, 8), np.uint8); weight = .4 + .6 * PLAIN.reshape(-1)
    for z in range(2):
        s = slice(z * half, (z + 1) * half); a, c, e = group(V[s], 255, 70, seed=3 + z, weight=weight[s], fair=.5); names[z * MH // 2:(z + 1) * MH // 2] = a.reshape(-1, MW)
        c = np.clip(.5 + (c - .5) * 1.35, 0, 1); on = c.reshape(255, N, 8, 8) > DITHER; chars[:, z, :255] = np.packbits(on, axis=3)[..., 0].transpose(1, 0, 2); print(f'half {z}: average error {e:.3f}')
    chars[:, :, 255] = 255
    pad = lambda m: np.hstack([m, np.zeros((MH, 64 - MW), int)]).astype(np.uint8).tobytes()
    out = lambda n, b: open(f'{GEN}/tunnel-{n}.bin', 'wb').write(bytes(b))
    out('map', pad(names)); out('dist', pad(DIST))
    for n, m in (('map', names), ('dist', DIST)): open(f'{GEN}/tunnel-{n}.lz', 'wb').write(pack(pad(m)))
    out('ramps', np.array(SEVEN).astype(np.uint8).tobytes() + ZONE.astype(np.uint8).tobytes())
    for b in range(3): out(f'chars{b}', chars[b * 2:b * 2 + 2].tobytes())        # one bank of the picture chip: two phases, two halves
    return names, chars
def picture(names, chars, ring_sets, turn, ox, oy):
    p = turn % N; col = np.zeros(96, int)
    for i in range(96):                                                          # one colour for a whole ring, by the place of its middle
        r = (i * 6 - turn * 8 + 7) // 48; mid = (r * 48 + turn * 8 - 7 + 27) // 6; col[i] = SETS[ring_sets(-r)][min(95, max(0, mid))]
    col = col[DIST]
    on = np.unpackbits(np.concatenate([chars[p, z][names[z * 16:z * 16 + 16]] for z in range(2)]), axis=2).reshape(MH, MW, 8, 8).transpose(0, 2, 1, 3).reshape(MH * 8, MW * 8)
    return PAL[np.where(on, np.kron(col, np.ones((8, 8), int)), 0)][oy:oy + 192, ox:ox + 304]
if __name__ == '__main__':
    n, c = main()
    if len(sys.argv) > 1:
        fire = lambda r: [0, 1, 2][r % 3]; mix = lambda r: [0, 1, 2, 3, 4, 5][r % 3 + (3 if r > 10 else 0)] if r != 10 else 6; cold = lambda r: 3 + r % 3
        rows = [[picture(n, c, fire, 24 + i, 40, 30) for i in (0, 1, 3)], [picture(n, c, mix, 6 * 13 + i * 5, 90, 20) for i in (0, 1, 2)], [picture(n, c, cold, 60 + i * 3, 60, 50) for i in range(3)]]
        Image.fromarray(np.vstack([np.hstack(r) for r in rows])).resize((1824, 1152), 0).save(sys.argv[1])
