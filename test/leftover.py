# Does any shot leave something on the screen?   python3 test/leftover.py [seconds for each weapon]
import sys, random; argv = sys.argv; SECS = int(argv[1]) if len(argv) > 1 else 60
import keys_lib as K
from keys_lib import V, AT, UP, DOWN, LEFT, RIGHT, FIRE
INC = {l.split(' = ')[0]: int(l.split(' = ')[1]) for l in open(K.ROOT + '/build/gfx.inc') if ' = ' in l}
lo, hi = INC['CH_BOMB'] + 1, INC['CH_BOX']; beam = range(INC['CH_BEAM'], INC['CH_BOMB']); bad = 0
def seen(v): s = v.c.ram[0x6000:0x63e8]; return [(i // 40, i % 40, int(c)) for i, c in enumerate(s) if (lo <= c < hi and c != INC['CH_FRONT']) or c in beam]
if __name__ == '__main__':
    for players in (1, 2):
        for colour in range(12):
            random.seed(colour + 100 * players); v = V(players, colours=(colour, (colour + 5) % 12)); found = 0; t = 0
            while t < SECS * 50:
                # play wildly, then let everything fly out and look
                for _ in range(random.randrange(5, 40)):
                    v.poke('hp', 90, 90); v.poke('heat', 0, 0); j = [random.choice((0, UP, DOWN, LEFT, RIGHT, LEFT | UP, RIGHT | DOWN)) | random.choice((0, FIRE, FIRE)) for _ in range(2)]
                    f = random.randrange(2, 30); v.hold(random.choice(((), (), ('lshift',), ('@',) if players == 2 else ('rshift',))), j[0], j[1] if players == 2 else 0, f); t += f
                    if v.byte('state') != 1 or v.byte('bar') > 60: break
                if v.byte('state') != 1 or v.byte('bar') > 60: v = V(players, colours=(colour, (colour + 5) % 12)); continue
                for _ in range(150):
                    v.hold((), 0, 0, 2); t += 2
                    if not any(v.byte('ob_on', i) for i in range(6)) and not v.byte('blast_step') and not any(v.byte('bm_on', i) for i in range(4)): break
                v.hold((), 0, 0, 3); s = seen(v) if not any(v.byte('ob_on', i) for i in range(6)) and not v.byte('blast_step') and not any(v.byte('bm_on', i) for i in range(4)) else []
                if s: found += 1; first = s if found == 1 else first; v = V(players, colours=(colour, (colour + 5) % 12)) if found < 5 else v
                if found >= 5: break
            bad += found; print(f'{players} players, colour {colour}:', found, first[:8] if found else '', flush=True)
    print('left over:', bad)
