"""Pieces of code that stand there more than once: candidates for a subroutine (jsr) or a common end (jmp), with what they bring.

  python ismetles.py TREE [disk|tape|cart] [at least so many bytes=3]
Subroutine: k pieces of L bytes: k*L - (3k + L + 1). Common end (rts/jmp/rti): (k-1)*(L-3).
Left out: what is jumped into from outside, branches out, goes below its own stack level, or has an operand that is written to.
A subroutine costs 12 cycles each time. Unrolled loops are in the list, too: they are meant to be fast.
"""
import os, sys
import mini13

ALWAYS = {'CODE', 'CODE2', 'CODE3', 'LATE', 'LATE2', 'EXTRA'}        # allandoan bent, mindig lathato
IRQ_SRC = ('irq.s', 'sounds.s')


def tokens(b, segs):
    out = []
    for i in b.ins:
        if i[0] in segs and i[8] == 'game.o':
            out.append(i)
    out.sort(key=lambda i: (i[0], i[1]))
    return out


def analyse(b, segs=ALWAYS, mingain=3, maxlen=60):
    ins = tokens(b, segs)
    n = len(ins)
    idx = {(i[0], i[1]): k for k, i in enumerate(ins)}
    smc = set()
    into = {}
    for i in b.ins:
        if i[2] in ('sta', 'stx', 'sty', 'inc', 'dec') and i[3] in ('abs', 'absx', 'absy'):
            smc.add(i[4])
        if i[3] == 'rel' or i[2] in ('jmp', 'jsr') and i[3] == 'abs':
            into.setdefault(i[4], []).append(i[1])
    code = getattr(b, 'code_labels', set())

    def adj(k):
        return k + 1 < n and ins[k][0] == ins[k + 1][0] and ins[k][1] + ins[k][5] == ins[k + 1][1]

    # kulcs: relativ agaknal a cel az utasitassorszamban merve (belso agak igy egyeznek)
    keys = []
    for k, i in enumerate(ins):
        if i[3] == 'rel':
            t = idx.get((i[0], i[4]))
            keys.append((i[2], 'rel', None if t is None else t - k))
        else:
            keys.append((i[2], i[3], i[4]))
    bad = [any((i[1] + d) in smc for d in range(1, i[5])) or i[6].startswith(IRQ_SRC) for i in ins]
    # suffix-rendezes a kulcsokon
    ids = {}
    seq = [ids.setdefault(k, len(ids)) for k in keys]
    order = sorted(range(n), key=lambda k: seq[k:k + maxlen])

    def lcp(a, c):
        l = 0
        while a + l < n and c + l < n and seq[a + l] == seq[c + l] and l < maxlen:
            if l and not (adj(a + l - 1) and adj(c + l - 1)):
                break
            if bad[a + l] or bad[c + l]:
                break
            l += 1
        return l
    cands = {}
    for x in range(n - 1):
        l = lcp(order[x], order[x + 1])
        for m in range(1, l + 1):
            cands.setdefault((tuple(seq[order[x]:order[x] + m])), set()).update((order[x], order[x + 1]))
    res = []
    for key, occ in cands.items():
        m = len(key)
        a = min(occ)
        L = sum(ins[a + j][5] for j in range(m))
        if L < 4:
            continue
        # belso feltetelek
        last = ins[a + m - 1]
        tail = last[2] in ('rts', 'rti') or last[2] == 'jmp'
        ok, depth = True, 0
        for j in range(m):
            i = ins[a + j]
            if i[3] == 'rel':
                t = keys[a + j][2]
                if t is None or not 0 <= t + j <= (m if not tail else m - 1):
                    ok = False
            if i[2] in ('rts', 'rti', 'jmp') and j < m - 1:
                ok = False if not tail else ok
            if i[2] in ('pha', 'php'):
                depth += 1
            if i[2] in ('pla', 'plp'):
                depth -= 1
                if depth < 0 and not tail:
                    ok = False
            if i[2] in ('tsx', 'txs'):
                ok = False
        if depth and not tail:
            ok = False
        if not ok:
            continue
        good = []
        lastend = -1
        for o in sorted(occ):
            if o < lastend:
                continue
            seg = ins[o][0]
            lo, hi = ins[o][1], ins[o + m - 1][1]
            clean = True
            for j in range(1, m):
                ad = ins[o + j][1]
                if ad in code or any(not lo <= f <= hi for f in into.get(ad, [])):
                    clean = False
            if clean:
                good.append(o)
                lastend = o + m
        k = len(good)
        if k < 2:
            continue
        g = (k - 1) * (L - 3) if tail else k * L - (3 * k + L + 1)
        if g >= mingain:
            res.append((g, L, k, tail, good, m))
    res.sort(key=lambda r: (-r[0], r[1]))
    used = set()
    out = []
    for g, L, k, tail, good, m in res:
        g2 = [o for o in good if not any(x in used for x in range(o, o + m))]
        k = len(g2)
        if k < 2:
            continue
        g = (k - 1) * (L - 3) if tail else k * L - (3 * k + L + 1)
        if g < mingain:
            continue
        for o in g2:
            used.update(range(o, o + m))
        out.append((g, L, k, tail, [ins[o] for o in g2], [ins[g2[0] + j] for j in range(m)]))
    out.sort(key=lambda r: -r[0])
    return out


def main():
    import folyam
    if len(sys.argv) < 2: sys.exit(__doc__)
    root = os.path.abspath(sys.argv[1]); v = sys.argv[2] if len(sys.argv) > 2 else 'disk'
    mg = int(sys.argv[3]) if len(sys.argv) > 3 else 3
    b = mini13.build(v, root)
    b.code_labels = folyam.code_labels(b)
    names = {}
    for l in open('%s/build/%s.lbl' % (root, mini13.VARIANTS[v][0])):
        if l.startswith('al '): names.setdefault(int(l.split()[1], 16), l.split()[2][1:])
    tot = 0
    for g, L, k, tail, occ, body in analyse(b, mingain=mg):
        tot += g
        print(f"+{g:3} byte  L={L} k={k} {'kozos veg' if tail else 'szubrutin'}: " + ', '.join(f"{o[6]}{'<' + o[7][-1] + '>' if o[7] else ''}[{o[0]}]" for o in occ))
        print('      ' + ' / '.join(f"{i[2]} {'#' if i[3] == 'imm' else ''}{names.get(i[4], '$%x' % (i[4] & 0xffff)) if i[4] is not None and i[3] != 'imm' else '$%x' % (i[4] & 255) if i[4] is not None else ''}{',' + i[3][-1] if i[3][-1] in 'xy' and i[3] != 'indy' else ''}" for i in body))
    print('osszesen (egymast nem atfedve, moho):', tot)


if __name__ == '__main__':
    main()
