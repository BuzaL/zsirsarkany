"""Where is a flag or a register known for certain, and what is superfluous because of that? Data flow over the whole program.

  J  jmp -> branch          C  superfluous clc / sec        L  superfluous lda/ldx/ldy #constant
  Z  superfluous cmp #0     T  jsr x / rts -> jmp x         R  jmp to an rts -> rts

  python folyam.py TREE [disk|tape|cart]        TREE: the repository with a complete build/
Careful: behind a jsr it only knows what holds at every rts of the routine; an operand that is written to is unknown.
A proposal is no proof: shared code may run in a film or from another bank as well. Try every change.
"""
import os, sys
import mini13

T = None
BR = {'bcc': ('C', 0), 'bcs': ('C', 1), 'bne': ('Z', 0), 'beq': ('Z', 1), 'bpl': ('N', 0), 'bmi': ('N', 1), 'bvc': ('V', 0), 'bvs': ('V', 1)}
KEYS = ('A', 'X', 'Y', 'C', 'Z', 'N', 'S')        # S: melyik regisztert tukrozi a Z es N


def join(a, b):
    if a is None:
        return b
    return tuple(x if x == y else T for x, y in zip(a, b))


class Flow:
    def __init__(s, b, skip=()):
        s.b = b
        # az azonos cimre futo atfedo szegmensek (PACKRUN, BOOT2 ...) kulon vilagok: csak a szegmensen beluli es a vilagos hivasok
        s.ins = [i for i in b.ins if i[0] not in skip]
        s.at = {}
        for i in s.ins:
            s.at.setdefault(i[1], []).append(i)
        s.smc = set()
        for i in s.ins:
            if i[2] in ('sta', 'stx', 'sty', 'inc', 'dec', 'asl', 'lsr', 'rol', 'ror') and i[3] in ('abs', 'absx', 'absy') and i[4] is not None:
                s.smc.add(i[4])
        s.targets = {}
        for i in s.ins:
            if i[3] == 'rel' or (i[2] in ('jmp', 'jsr') and i[3] == 'abs'):
                s.targets.setdefault(i[4], []).append(i)
        s.solve()

    def next(s, i):
        return s.pick(i[1] + i[5], i[0])

    def pick(s, addr, seg):
        c = s.at.get(addr)
        if not c:
            return None
        for i in c:
            if i[0] == seg:
                return i
        return c[0]

    def step(s, i, st):
        """allapot az utasitas utan"""
        A, X, Y, C, Z, N, S = st
        op, m, v = i[2], i[3], i[4]
        var = m != 'imm' or (i[1] + 1) in s.smc or (v is None)

        def nz(val):
            return (T, T) if val is T else (int(val == 0), val >> 7 & 1)
        imm = None if var else v & 255
        if op in ('lda', 'ldx', 'ldy'):
            z, n = nz(imm)
            r = op[2].upper()
            if r == 'A':
                A = imm
            elif r == 'X':
                X = imm
            else:
                Y = imm
            return A, X, Y, C, z, n, r
        if op in ('tax', 'tay', 'txa', 'tya', 'tsx'):
            src = {'tax': A, 'tay': A, 'txa': X, 'tya': Y, 'tsx': T}[op]
            z, n = nz(src)
            if op == 'tax':
                return A, src, Y, C, z if src is not T else (Z if S == 'A' else T), n if src is not T else (N if S == 'A' else T), 'AX'
            if op == 'tay':
                return A, X, src, C, z if src is not T else (Z if S == 'A' else T), n if src is not T else (N if S == 'A' else T), 'AY'
            if op == 'txa':
                return src, X, Y, C, z if src is not T else (Z if S == 'X' else T), n if src is not T else (N if S == 'X' else T), 'AX'
            if op == 'tya':
                return src, X, Y, C, z if src is not T else (Z if S == 'Y' else T), n if src is not T else (N if S == 'Y' else T), 'AY'
            return A, T, Y, C, T, T, 'X'
        if op in ('inx', 'dex', 'iny', 'dey'):
            d = 1 if op[0] == 'i' else -1
            r = op[2].upper()
            val = X if r == 'X' else Y
            val = T if val is T else (val + d) & 255
            z, n = nz(val)
            return (A, val, Y, C, z, n, 'X') if r == 'X' else (A, X, val, C, z, n, 'Y')
        if op in ('inc', 'dec'):
            return A, X, Y, C, T, T, T
        if op in ('and', 'ora', 'eor'):
            if imm is not None and A is not T:
                A = A & imm if op == 'and' else A | imm if op == 'ora' else A ^ imm
                z, n = nz(A)
                return A, X, Y, C, z, n, 'A'
            if op == 'and' and imm is not None:
                if imm == 0:
                    return 0, X, Y, C, 1, 0, 'A'
                return T, X, Y, C, T, 0 if imm < 128 else T, 'A'
            if op == 'ora' and imm:
                return T, X, Y, C, 0, 1 if imm >= 128 else T, 'A'
            return T, X, Y, C, T, T, 'A'
        if op in ('adc', 'sbc'):
            if imm is not None and A is not T and C is not T:
                t = A + imm + C if op == 'adc' else A + (imm ^ 255) + C
                A = t & 255
                z, n = nz(A)
                return A, X, Y, t >> 8, z, n, 'A'
            return T, X, Y, T, T, T, 'A'
        if op in ('cmp', 'cpx', 'cpy'):
            r = {'cmp': A, 'cpx': X, 'cpy': Y}[op]
            if imm is not None and r is not T:
                return A, X, Y, int(r >= imm), int(r == imm), (r - imm) >> 7 & 1, T
            if imm == 0:
                return A, X, Y, 1, T, T, {'cmp': 'A', 'cpx': 'X', 'cpy': 'Y'}[op]
            return A, X, Y, T, T, T, T
        if op in ('asl', 'lsr', 'rol', 'ror'):
            if m == 'acc':
                if A is not T and (op in ('asl', 'lsr') or C is not T):
                    c = A >> 7 if op in ('asl', 'rol') else A & 1
                    A = {'asl': A << 1 & 255, 'lsr': A >> 1, 'rol': (A << 1 | (C or 0)) & 255, 'ror': A >> 1 | (C or 0) << 7}[op]
                    z, n = nz(A)
                    return A, X, Y, c, z, n, 'A'
                n = 0 if op == 'lsr' else (C if op == 'ror' else T)
                return T, X, Y, T, T, n, 'A'
            return A, X, Y, T, T, 0 if op == 'lsr' else (C if op == 'ror' else T), T
        if op == 'bit':
            return A, X, Y, C, T, T, T
        if op == 'clc':
            return A, X, Y, 0, Z, N, S
        if op == 'sec':
            return A, X, Y, 1, Z, N, S
        if op == 'pla':
            return T, X, Y, C, T, T, 'A'
        if op == 'plp':
            return A, X, Y, T, T, T, T
        return st

    def solve(s):
        TOP = (T,) * 7
        s.summary = {}       # hivott cim -> (kilepo allapot, modositott regiszterek)
        for rnd in range(6):
            old = dict(s.summary)
            s.one_pass()
            if old == s.summary:
                break

    def one_pass(s):
        TOP = (T,) * 7
        st = {}
        work = []

        def push(i, state):
            if i is None:
                return
            k = id(i)
            n = join(st.get(k), state)
            if n != st.get(k):
                st[k] = n
                work.append(i)
        # belepesi pontok: minden, amire jsr/jmp mutat, es minden utasitas, amelyik elott nem utasitas all
        ends = set()
        prev = None
        entry = set()
        for i in s.ins:
            if prev is None or prev[1] + prev[5] != i[1] or prev[0] != i[0]:
                entry.add(id(i))
            elif prev[2] in ('jmp', 'rts', 'rti') and i[1] not in s.targets:
                entry.add(id(i))            # tablabol vagy fogott cimrol jon
            prev = i
        labels = s.b.code_labels
        for i in s.ins:
            if id(i) in entry or i[1] in labels:
                push(i, TOP)
        for t, l in s.targets.items():
            if any(x[2] == 'jsr' for x in l):
                for i in s.at.get(t, []):
                    push(i, TOP)
        while work:
            i = work.pop()
            cur = st[id(i)]
            op = i[2]
            if op in ('rts', 'rti', 'brk'):
                continue
            if op == 'jmp':
                if i[3] == 'abs':
                    push(s.pick(i[4], i[0]), cur)
                continue
            if op == 'jsr':
                su = s.summary.get(i[4])
                if su is None:
                    push(s.next(i), TOP)
                else:
                    ex, mod = su
                    n = list(ex)
                    if 'A' not in mod and n[0] is T:
                        n[0] = cur[0]
                    if 'X' not in mod and n[1] is T:
                        n[1] = cur[1]
                    if 'Y' not in mod and n[2] is T:
                        n[2] = cur[2]
                    if 'C' not in mod and n[3] is T:
                        n[3] = cur[3]
                    push(s.next(i), tuple(n))
                continue
            if op in BR:
                f, want = BR[op]
                if f == 'V':
                    push(s.pick(i[4], i[0]), cur)
                    push(s.next(i), cur)
                    continue
                k = KEYS.index(f)
                have = cur[k]
                for taken, tgt in ((True, s.pick(i[4], i[0])), (False, s.next(i))):
                    val = want if taken else 1 - want
                    if have is not T and have != val:
                        continue
                    n = list(cur)
                    n[k] = val
                    if f == 'Z' and val == 1 and cur[6]:
                        n[5] = 0
                        for r in cur[6]:
                            n['AXY'.index(r)] = 0
                    if f == 'N' and val == 1:
                        n[4] = 0
                    push(tgt, tuple(n))
                continue
            push(s.next(i), s.step(i, cur))
        s.st = st
        # osszefoglalok
        for t, l in s.targets.items():
            if not any(x[2] == 'jsr' for x in l):
                continue
            for e in s.at.get(t, [])[:1]:
                seen, todo, ex, mod, ok = set(), [e], None, set(), True
                while todo:
                    i = todo.pop()
                    if i is None:
                        ok = False
                        continue
                    if id(i) in seen:
                        continue
                    seen.add(id(i))
                    op = i[2]
                    if op in ('lda', 'txa', 'tya', 'and', 'ora', 'eor', 'pla') or op in ('adc', 'sbc') or (i[3] == 'acc'):
                        mod.add('A')
                    if op in ('ldx', 'tax', 'inx', 'dex', 'tsx'):
                        mod.add('X')
                    if op in ('ldy', 'tay', 'iny', 'dey'):
                        mod.add('Y')
                    if op in ('adc', 'sbc', 'cmp', 'cpx', 'cpy', 'asl', 'lsr', 'rol', 'ror', 'clc', 'sec', 'plp'):
                        mod.add('C')
                    if op == 'jsr':
                        su = s.summary.get(i[4])
                        mod |= su[1] if su else set('AXYC')
                        todo.append(s.next(i))
                    elif op == 'jmp':
                        todo.append(s.pick(i[4], i[0]) if i[3] == 'abs' else None)
                    elif op == 'rts':
                        c = st.get(id(i))
                        if c is None:
                            ok = False
                        else:
                            ex = c if ex is None else join(ex, c)
                    elif op == 'rti':
                        ok = False
                    elif op in BR:
                        todo.append(s.pick(i[4], i[0]))
                        todo.append(s.next(i))
                    else:
                        todo.append(s.next(i))
                if ok and ex is not None:
                    s.summary[t] = (ex, frozenset(mod))
                else:
                    s.summary.pop(t, None)


def code_labels(b):
    """cimek, amelyekre adat vagy azonnali operandus mutat (ugrotablak, <cimke)"""
    out = set()
    for mn, a in b.mods:
        if not a:
            continue
        ad = b.modaddr(mn)

        def syms(e):
            if e is None:
                return
            if e[0] == 'sym':
                try:
                    yield a.symval(e[1], ad)
                except mini13.AsmError:
                    pass
            elif e[0] in ('u', 'b', 'not'):
                for x in e[1:]:
                    if isinstance(x, tuple):
                        yield from syms(x)
        for sg in a.segs.values():
            for f in sg.frags:
                if f.kind in ('byte', 'word') or (f.kind == 'ins' and f.mode == 'imm'):
                    for v in syms(f.expr):
                        out.add(v)
    return out


def analyse(b):
    b.code_labels = code_labels(b)
    f = Flow(b)
    res = []
    for i in f.ins:
        c = f.st.get(id(i))
        op, m, v = i[2], i[3], i[4]
        if op == 'jsr':
            n = f.next(i)
            if n and n[2] == 'rts':
                free = n[1] not in f.targets and n[1] not in b.code_labels
                res.append(('T', 1 if free else 0, i, 'rts-re ugranak' if not free else ''))
        if op == 'jmp' and m == 'abs':
            t = f.pick(v, i[0])
            if v == i[1] + 3:
                res.append(('J', 3, i, 'a kovetkezo utasitasra ugrik'))
                continue
            if t and t[2] == 'rts':
                res.append(('R', 2, i, ''))
                continue
            d = v - (i[1] + 2)
            if c and -128 <= d <= 127 + 1:
                k = [n for n, val in zip(('C', 'Z', 'N'), c[3:6]) if val is not T]
                if k:
                    names = {('C', 0): 'bcc', ('C', 1): 'bcs', ('Z', 0): 'bne', ('Z', 1): 'beq', ('N', 0): 'bpl', ('N', 1): 'bmi'}
                    res.append(('J', 1, i, ' '.join(names[n, c[KEYS.index(n)]] for n in k) + f' tav {d}'))
        if c is None:
            continue
        if op == 'clc' and c[3] == 0 or op == 'sec' and c[3] == 1:
            res.append(('C', 1, i, 'a carry mar ' + str(c[3])))
        if op in ('lda', 'ldx', 'ldy') and m == 'imm' and (i[1] + 1) not in f.smc:
            r = c['AXY'.index(op[2].upper())]
            if r is not T and r == v & 255:
                res.append(('L', 2, i, f'{op[2].upper()} mar {r}'))
            elif v & 255 in [x for n, x in zip('AXY', c[:3]) if n != op[2].upper()]:
                o = [n for n, x in zip('AXY', c[:3]) if x == v & 255 and n != op[2].upper()][0]
                if op == 'lda' or (o == 'A'):
                    res.append(('L', 1, i, f'{o} = {v & 255}: atviheto (t{o.lower()}{op[2]})'))
        if op in ('cmp', 'cpx', 'cpy') and m == 'imm' and v == 0 and (i[1] + 1) not in f.smc and c[6] and op[-1].upper().replace('P', 'A') in c[6]:
            res.append(('Z', 2, i, 'a jelzok mar ezt mutatjak'))
    return f, res


def main():
    if len(sys.argv) < 2: sys.exit(__doc__)
    root = os.path.abspath(sys.argv[1]); v = sys.argv[2] if len(sys.argv) > 2 else 'disk'
    b = mini13.build(v, root)
    f, res = analyse(b)
    tot = {}
    for k, n, i, why in sorted(res, key=lambda r: (r[0], r[2][0], r[2][1])):
        if n:
            print(f"{k} {n} {i[0]:8} {i[1]:04x} {i[6]:16} {i[2]} {('$%04x' % (i[4] & 0xffff)) if i[4] is not None else '':6} {why} {i[7] if i[7] else ''}")
            tot[k, i[0]] = tot.get((k, i[0]), 0) + n
    print()
    for k in sorted(tot):
        print(k, tot[k])


if __name__ == '__main__':
    main()
