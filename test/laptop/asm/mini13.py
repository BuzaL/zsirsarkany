"""mini65 - a ca65/ld65 kis reszhalmaza, eppen annyi, amennyi a Zsirsarkany game.s-ehez kell.

Celja: a jatekot a forrasbol byte-azonosan ujraepiteni (ca65 nelkul), hogy a hely-javaslatok
nyereseget a teljes program ujraforditasaval lehessen merni, es ne fejben.

  python mini65.py            -> mindharom valtozatot leforditja es osszeveti a build/*-raw.prg-vel
Mas scriptek a build(variant, src_root) fuggvenyt hasznaljak.
"""
import os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
HELY = os.environ.get("MINI_MAPS", ".")               # only for comparing with the maps of ld65
GEN = "build"       # a generalt .inc fajlok (ugyanaz a build, byte-azonos raw.prg)
WEAK_ABS = True
DIRS = []      # tovabbi mappak az .incbin-nek
VARIANTS = {'disk': ('game', {}), 'tape': ('game-tape', {'TAPE': 1}), 'cart': ('game-cart', {'TAPE': 1, 'CART': 1})}


class AsmError(Exception):
    pass


# ---------------------------------------------------------------- opcodes
OPS = {}


def _ops():
    t = """adc 69 65 75 -- 6d 7d 79 61 71 --
and 29 25 35 -- 2d 3d 39 21 31 --
asl -- 06 16 -- 0e 1e -- -- -- 0a
bit -- 24 -- -- 2c -- -- -- -- --
cmp c9 c5 d5 -- cd dd d9 c1 d1 --
cpx e0 e4 -- -- ec -- -- -- -- --
cpy c0 c4 -- -- cc -- -- -- -- --
dec -- c6 d6 -- ce de -- -- -- --
eor 49 45 55 -- 4d 5d 59 41 51 --
inc -- e6 f6 -- ee fe -- -- -- --
lda a9 a5 b5 -- ad bd b9 a1 b1 --
ldx a2 a6 -- b6 ae -- be -- -- --
ldy a0 a4 b4 -- ac bc -- -- -- --
lsr -- 46 56 -- 4e 5e -- -- -- 4a
ora 09 05 15 -- 0d 1d 19 01 11 --
rol -- 26 36 -- 2e 3e -- -- -- 2a
ror -- 66 76 -- 6e 7e -- -- -- 6a
sbc e9 e5 f5 -- ed fd f9 e1 f1 --
sta -- 85 95 -- 8d 9d 99 81 91 --
stx -- 86 -- 96 8e -- -- -- -- --
sty -- 84 94 -- 8c -- -- -- -- --
jsr -- -- -- -- 20 -- -- -- -- --"""
    modes = ['imm', 'zp', 'zpx', 'zpy', 'abs', 'absx', 'absy', 'indx', 'indy', 'acc']
    for ln in t.splitlines():
        f = ln.split()
        OPS[f[0]] = {m: int(c, 16) for m, c in zip(modes, f[1:]) if c != '--'}
    OPS['jmp'] = {'abs': 0x4c, 'ind': 0x6c}
    for n, c in dict(bpl=0x10, bmi=0x30, bvc=0x50, bvs=0x70, bcc=0x90, bcs=0xb0, bne=0xd0, beq=0xf0).items():
        OPS[n] = {'rel': c}
    for n, c in dict(brk=0, php=8, clc=0x18, plp=0x28, sec=0x38, rti=0x40, pha=0x48, cli=0x58, rts=0x60, pla=0x68,
                     sei=0x78, dey=0x88, txa=0x8a, tya=0x98, txs=0x9a, tay=0xa8, tax=0xaa, clv=0xb8, tsx=0xba,
                     iny=0xc8, dex=0xca, cld=0xd8, inx=0xe8, nop=0xea, sed=0xf8).items():
        OPS[n] = {'imp': c}


_ops()

# ---------------------------------------------------------------- lexer
TOK = re.compile(r'''\s*(?:
  (?P<str>"[^"]*")|(?P<chr>'.')|
  (?P<num>\$[0-9A-Fa-f]+|%[01]+|\d+)|
  (?P<dir>\.[A-Za-z_][A-Za-z0-9_]*)|
  (?P<id>@?[A-Za-z_][A-Za-z0-9_]*)|
  (?P<unn>:[+]+|:[-]+)|
  (?P<op>::|<<|>>|<>|<=|>=|&&|\|\||:=|[-+*/&|^~!<>=(),\#:\[\]{}])
)''', re.X)


def lex(line, where):
    out = []
    i = 0
    n = len(line)
    while True:
        while i < n and line[i] in ' \t\r\n\f':
            i += 1
        if i >= n or line[i] == ';':
            break
        m = TOK.match(line, i)
        if not m:
            raise AsmError(f"{where}: lex {line[i:]!r}")
        k = m.lastgroup
        v = m.group(k)
        ws = i > 0 and line[i - 1] in ' \t'
        if k == 'num':
            v = int(v[1:], 16) if v[0] == '$' else int(v[1:], 2) if v[0] == '%' else int(v)
        elif k == 'str':
            v = v[1:-1]
        elif k == 'chr':
            k, v = 'num', ord(v[1])
        elif k == 'dir':
            v = v.lower()
        out.append((k, v, ws))
        i = m.end()
    return out


# ':-' utan szamlalo is allhat, pl ":+ " ; a "::NAME" es ":++" kulonvalasztasa a TOK sorrendjebol jon (unn elobb)


class Sym:
    __slots__ = ('name', 'kind', 'val', 'seg', 'off', 'zp', 'expr', 'scope', 'where', 'link', 'weak')

    def __init__(s, name, scope):
        s.name = name
        s.scope = scope
        s.kind = None          # None: meg nincs, 'const', 'label', 'expr', 'import'
        s.zp = False
        s.link = None
        s.weak = False


class Scope:
    def __init__(s, name, parent):
        s.name, s.parent, s.syms, s.subs = name, parent, {}, {}


class Frag:
    __slots__ = ('off', 'size', 'kind', 'data', 'where', 'expr', 'op', 'mode', 'stack', 'pc')

    def __init__(s, off, size, kind, where):
        s.off, s.size, s.kind, s.where = off, size, kind, where


class Segment:
    def __init__(s, name):
        s.name, s.frags, s.size, s.zp = name, [], 0, False
        s.org = None


class Asm:
    def __init__(s, main, incdirs, defines, blobs, modname):
        s.incdirs, s.blobs, s.modname = incdirs, blobs, modname
        s.root = Scope('', None)
        s.scope = s.root
        s.segs = {}
        s.macros, s.defs = {}, {}
        s.unn = []             # nevtelen cimkek
        s.unnpos = 0
        s.cheap_id = 0
        s.cheap = {}
        s.segstack = []
        s.asserts = []
        s.exports = {}
        s.imports = {}
        s.order = []
        s.localn = 0
        s.cond = []
        s.org = None
        s.setseg('CODE')
        for k, v in defines.items():
            sy = s.define(k)
            sy.kind, sy.val = 'const', v
        s.file(main)
        assert not s.cond, 'nyitott .if'
        s.resolve_scopes()

    # ---- sources
    def find(s, name, cur):
        for d in [os.path.dirname(cur)] + s.incdirs:
            p = os.path.join(d, name)
            if os.path.exists(p):
                return p
        raise AsmError('nincs meg: ' + name)

    def file(s, path):
        with open(path, encoding='utf-8') as f:
            lines = f.read().split('\n')
        short = os.path.basename(path)
        toks = [(lex(l, f"{short}:{i+1}"), f"{short}:{i+1}") for i, l in enumerate(lines)]
        s.run(toks, path, ())

    def collect(s, toks, i, start, end):
        depth = 1
        body = []
        while i < len(toks):
            t = toks[i][0]
            d = t[0][1] if t and t[0][0] == 'dir' else None
            if d in start:
                depth += 1
            elif d in end:
                depth -= 1
                if depth == 0:
                    return body, i + 1
            body.append(toks[i])
            i += 1
        raise AsmError('nincs vege: ' + str(end))

    def run(s, lines, path, stack):
        i = 0
        while i < len(lines):
            t, where = lines[i]
            i += 1
            if not t:
                continue
            if len(t) > 2 and t[2][0] == 'dir' and t[2][1] in ('.repeat', '.if') and t[1][:2] == ('op', ':') and all(c[0] for c in s.cond):
                s.line(t[:2], where, path, stack)
                t = t[2:]
            if len(t) > 1 and t[0][:2] == ('op', ':') and t[1][0] == 'dir' and t[1][1] in ('.repeat', '.if') and all(c[0] for c in s.cond):
                s.line(t[:1], where, path, stack)
                t = t[1:]
            d = t[0][1] if t[0][0] == 'dir' else None
            # felteteles forditas
            if d in ('.if', '.ifdef', '.ifndef', '.ifblank', '.ifnblank'):
                if s.cond and not s.cond[-1][0]:
                    s.cond.append([False, True])
                else:
                    v = s.condition(d, t[1:], where)
                    s.cond.append([v, v])
                continue
            if d in ('.elseif', '.else'):
                c = s.cond[-1]
                outer = all(x[0] for x in s.cond[:-1])
                if not outer or c[1]:
                    c[0] = False
                else:
                    c[0] = True if d == '.else' else s.condition('.if', t[1:], where)
                    c[1] = c[0]
                continue
            if d == '.endif':
                s.cond.pop()
                continue
            if s.cond and not s.cond[-1][0]:
                # makro-definicio a kikapcsolt agban: at kell lepni
                continue
            if d in ('.repeat',):
                body, i = s.collect(lines, i, ('.repeat',), ('.endrepeat', '.endrep'))
                args = s.split(s.expand(t[1:]))
                n = s.const(args[0], where)
                var = args[1][0][1] if len(args) > 1 else None
                for k in range(n):
                    b = body if var is None else [([('num', k, x[2]) if x[0] == 'id' and x[1] == var else x for x in l], w) for l, w in body]
                    s.run(b, path, stack)
                continue
            if d in ('.macro', '.mac'):
                body, i = s.collect(lines, i, ('.macro', '.mac'), ('.endmacro', '.endmac'))
                params = [a[0][1] for a in s.split(t[2:]) if a]
                s.macros[t[1][1]] = (params, body, where)
                continue
            try:
                s.line(t, where, path, stack)
            except AsmError:
                raise
            except Exception as e:
                raise AsmError(f"{where}: {type(e).__name__}: {e} in {t}") from e

    def condition(s, d, t, where):
        if d in ('.ifdef', '.ifndef'):
            v = s.isdef(t)
            return v if d == '.ifdef' else not v
        if d in ('.ifblank', '.ifnblank'):
            return (not t) == (d == '.ifblank')
        return bool(s.const(s.expand(t), where))

    def isdef(s, t):
        name = t[0][1] if t[0][0] == 'id' else t[1][1]
        sc = s.scope
        while sc:
            if name in sc.syms and sc.syms[name].kind:
                return True
            sc = sc.parent
        return False

    def split(s, t, par=True):
        out, cur, depth, paren = [], [], 0, 0
        for x in t:
            if x[0] == 'op' and x[1] == '{':
                depth += 1
                continue
            if x[0] == 'op' and x[1] == '}':
                depth -= 1
                continue
            if par and x[0] == 'op' and x[1] in '()':
                paren += 1 if x[1] == '(' else -1
            if x[0] == 'op' and x[1] == ',' and depth == 0 and paren == 0:
                out.append(cur)
                cur = []
            else:
                cur.append(x)
        out.append(cur)
        return out if t else []

    def expand(s, t):
        """.define-ok behelyettesitese"""
        out = []
        i = 0
        while i < len(t):
            x = t[i]
            if x[0] == 'id' and x[1] in s.defs:
                params, body = s.defs[x[1]]
                i += 1
                if params is not None:
                    if t[i][1] != '(':
                        t = t[:i] + [('op', '(', False)] + t[i:] + [('op', ')', False)]
                    dep, j, args, cur = 1, i + 1, [], []
                    while True:
                        y = t[j]
                        if y[0] == 'op' and y[1] == '(':
                            dep += 1
                        if y[0] == 'op' and y[1] == ')':
                            dep -= 1
                            if dep == 0:
                                break
                        if y[0] == 'op' and y[1] == ',' and dep == 1:
                            args.append(cur)
                            cur = []
                        else:
                            cur.append(y)
                        j += 1
                    args.append(cur)
                    i = j + 1
                    m = dict(zip(params, args))
                    b = []
                    for y in body:
                        b += m[y[1]] if y[0] == 'id' and y[1] in m else [y]
                    out += s.expand(b)
                else:
                    out += s.expand(body)
                continue
            out.append(x)
            i += 1
        return out

    # ---- symbols
    def define(s, name, scope=None):
        sc = scope or s.scope
        sy = sc.syms.get(name)
        if sy is None:
            sy = sc.syms[name] = Sym(name, sc)
        return sy

    def lookup(s, name):
        sc = s.scope
        while sc:
            y = sc.syms.get(name)
            if y is not None and y.kind:
                return y
            sc = sc.parent
        return s.define(name)

    def resolve_scopes(s):
        def walk(sc):
            for sy in list(sc.syms.values()):
                if sy.kind is None:
                    p = sc.parent
                    while p:
                        q = p.syms.get(sy.name)
                        if q is not None and q.kind:
                            sy.link = q
                            break
                        p = p.parent
            for c in sc.subs.values():
                walk(c)
        walk(s.root)

    def label(s, name, where, cheapreset=True):
        if name.startswith('@'):
            sy = s.cheapsym(name)
        else:
            sy = s.define(name)
            if cheapreset:
                s.cheap_id += 1
        if sy.kind:
            raise AsmError(f"{where}: ketszer: {name}")
        sy.kind, sy.seg, sy.off, sy.zp, sy.where = 'label', s.seg, s.seg.size, s.seg.zp, where
        if s.org is not None:
            sy.kind, sy.expr = 'const', None
            sy.val = s.org[0] + s.seg.size - s.org[1]

    def cheapsym(s, name):
        k = (s.cheap_id, name)
        if k not in s.cheap:
            s.cheap[k] = Sym(name, None)
        return s.cheap[k]

    def setseg(s, name, zp=False):
        if name not in s.segs:
            s.segs[name] = Segment(name)
            s.segs[name].zp = zp or name == 'ZEROPAGE'
        s.seg = s.segs[name]

    # ---- expressions -> AST
    def expr(s, t, where):
        s.t, s.i, s.w = t, 0, where
        e = s.e_or()
        return e, s.i

    def full(s, t, where):
        e, i = s.expr(t, where)
        if i != len(t):
            raise AsmError(f"{where}: maradek {t[i:]} ebben: {t}")
        return e

    def pk(s):
        return s.t[s.i][1] if s.i < len(s.t) and s.t[s.i][0] in ('op', 'dir') else None

    def e_not(s):
        if s.pk() in ('!', '.not'):
            s.i += 1
            return ('not', s.e_not())
        return s.e_or()

    def e_or(s):
        if s.pk() in ('!', '.not'):
            s.i += 1
            return ('not', s.e_or())
        a = s.e_and()
        while s.pk() in ('||', '.or'):
            s.i += 1
            b = s.e_and() if s.pk() not in ('!', '.not') else s.e_or()
            a = ('b', 'or', a, b)
        return a

    def e_and(s):
        a = s.e_cmp()
        while s.pk() in ('&&', '.and', '.xor'):
            o = s.pk()
            s.i += 1
            b = s.e_cmp() if s.pk() not in ('!', '.not') else s.e_or()
            a = ('b', 'xor' if o == '.xor' else 'and', a, b)
        return a

    def e_cmp(s):
        a = s.e_add()
        while s.pk() in ('=', '<>', '<', '>', '<=', '>='):
            o = s.pk()
            s.i += 1
            a = ('b', o, a, s.e_add())
        return a

    def e_add(s):
        a = s.e_mul()
        while s.pk() in ('+', '-', '|'):
            o = s.pk()
            s.i += 1
            a = ('b', o, a, s.e_mul())
        return a

    def e_mul(s):
        a = s.e_un()
        while s.pk() in ('*', '/', '&', '^', '<<', '>>', '.mod'):
            o = s.pk()
            s.i += 1
            a = ('b', o, a, s.e_un())
        return a

    def e_un(s):
        o = s.pk()
        if o in ('+', '-', '~', '<', '>', '^'):
            s.i += 1
            a = s.e_un()
            if a[0] == 'n':
                v = a[1]
                return ('n', {'+': v, '-': -v, '~': ~v, '<': v & 255, '>': v >> 8 & 255, '^': v >> 16 & 255}[o])
            return ('u', o, a)
        k, v, _ = s.t[s.i]
        if o == '(':
            s.i += 1
            a = s.e_or()
            if s.pk() != ')':
                raise AsmError(f"{s.w}: ) hianyzik: {s.t}")
            s.i += 1
            return a
        if o == '*':
            s.i += 1
            return s.here()
        if k == 'num':
            s.i += 1
            return ('n', v)
        if k == 'unn':
            s.i += 1
            n = len(v) - 1
            return ('unn', len(s.unn) + (n - 1 if v[1] == '+' else -n))
        if k == 'str' and len(v) == 1:
            s.i += 1
            return ('n', ord(v))
        if k == 'dir':
            s.i += 1
            if v == '.definedmacro':
                s.i += 1
                nm = s.t[s.i][1]
                s.i += 2
                return ('n', int(nm in s.macros))
            if v == '.defined':
                assert s.pk() == '('
                s.i += 1
                nm = [s.t[s.i]]
                s.i += 1
                assert s.pk() == ')'
                s.i += 1
                return ('n', int(s.isdef(nm)))
            if v in ('.max', '.min'):
                s.i += 1
                x = s.e_or(); s.i += 1; y = s.e_or(); s.i += 1
                return ('n', (max if v == '.max' else min)(s.ev(x), s.ev(y)))
            if v == '.strlen':
                s.i += 1
                st = s.t[s.i][1]
                s.i += 2
                return ('n', len(st))
            if v == '.strat':
                s.i += 1
                st = s.t[s.i][1]
                s.i += 2
                e = s.e_or()
                s.i += 1
                return ('n', ord(st[s.ev(e)]))
            if v in ('.loword', '.lobyte', '.hibyte'):
                s.i += 1
                e = s.e_or()
                s.i += 1
                return ('b', '&', e, ('n', 0xffff)) if v == '.loword' else ('u', '<' if v == '.lobyte' else '>', e)
            if v == '.ident':
                s.i += 1
                assert s.t[s.i][1] == '.sprintf'
                s.i += 2
                fmt = s.t[s.i][1]
                s.i += 1
                vals = []
                while s.pk() == ',':
                    s.i += 1
                    vals.append(s.ev(s.e_or()))
                s.i += 2
                return s.symref(fmt % tuple(vals))
            raise AsmError(f"{s.w}: {v}?")
        if o == '::':
            s.i += 1
            nm = s.t[s.i][1]
            s.i += 1
            sy = s.root.syms.get(nm) or s.define(nm, s.root)
            return s.ref(sy)
        if k == 'id':
            s.i += 1
            if s.pk() == '::':
                path = [v]
                while s.pk() == '::':
                    s.i += 1
                    path.append(s.t[s.i][1])
                    s.i += 1
                sc = s.scope
                while sc and path[0] not in sc.subs:
                    sc = sc.parent
                for p in path[:-1]:
                    sc = sc.subs.get(p) if sc else None
                if sc and path[-1] in sc.syms and sc.syms[path[-1]].kind:
                    return s.ref(sc.syms[path[-1]])
                return ('path', tuple(path), s.scope)
            if v.startswith('@'):
                return ('sym', s.cheapsym(v))
            return s.symref(v)
        raise AsmError(f"{s.w}: kifejezes? {s.t[s.i:]} ebben {s.t}")

    def symref(s, name):
        # mint a ca65: a hivatkozas a sajat hatokorhoz kotodik; ha ott kesobb megis lesz ilyen cimke, az nyer,
        # addig a kulso azonos nevu (ha van) csak tipp a cimzesmod meretehez
        y = s.scope.syms.get(name)
        if y is not None and y.kind:
            return s.ref(y)
        q = s.lookup(name)
        if q.scope is s.scope or s.scope is s.root:
            return s.ref(q)
        weak = False                           # egy koztes hatokor mar hivatkozott ra: a ca65 ott elakad, a merete ismeretlen
        sc = s.scope.parent
        while sc and sc is not q.scope:
            if name in sc.syms:
                weak = True
            sc = sc.parent
        y = s.define(name)
        if q.kind:
            y.link = q
            y.weak = weak
        return ('sym', y)

    def ref(s, sy):
        if sy.kind == 'const':
            return ('n', sy.val)
        if sy.kind == 'expr':
            return sy.expr
        return ('sym', sy)

    def here(s):
        if s.org is not None:
            return ('n', s.org[0] + s.seg.size - s.org[1])
        return ('pc', s.seg, s.seg.size)

    def isconst(s, e):
        k = e[0]
        if k == 'n':
            return True
        if k == 'sym':
            y = e[1]
            while y.kind is None and y.link:
                y = y.link
            return y.kind == 'const' or (y.kind == 'expr' and s.isconst(y.expr))
        if k == 'u':
            return s.isconst(e[2])
        if k == 'not':
            return s.isconst(e[1])
        if k == 'b':
            if s.isconst(e[2]) and s.isconst(e[3]):
                return True
            if e[1] == '-' or e[1] in ('=', '<>', '<', '>', '<=', '>='):
                x, y = s.segoff(e[2]), s.segoff(e[3])
                return x is not None and y is not None and x[0] is y[0]
        return False

    def segoff(s, e):
        """(segment, eltolas), ha a kifejezes egy ismert cimke + allando"""
        if e[0] == 'pc':
            return e[1], e[2]
        if e[0] == 'sym':
            y = e[1]
            while y.kind is None and y.link:
                y = y.link
            if y.kind == 'label':
                return y.seg, y.off
        if e[0] == 'b' and e[1] in '+-':
            a, b = s.segoff(e[2]), s.segoff(e[3])
            if a and s.isconst(e[3]):
                return a[0], a[1] + (s.ev(e[3]) if e[1] == '+' else -s.ev(e[3]))
            if b and e[1] == '+' and s.isconst(e[2]):
                return b[0], b[1] + s.ev(e[2])
        return None

    def iszp(s, e):
        if s.isconst(e):
            return 0 <= s.ev(e) < 256
        k = e[0]
        if k == 'sym':
            y = e[1]
            if WEAK_ABS and y.weak: return False
            while y.kind is None and y.link:
                y = y.link
            return y.zp
        if k == 'pc':
            return e[1].zp
        if k == 'u' and e[1] in '<>^':
            return True
        if k == 'b' and e[1] == '-' and s.isweak(e[2]):     # (zone.s:275: a "tmp+4-i" abszolut lesz, 1 byte-tal hosszabb)
            return False
        if k == 'b' and e[1] in '+-':
            return (s.iszp(e[2]) and (s.isconst(e[3]) or s.iszp(e[3]))) or (s.iszp(e[3]) and s.isconst(e[2]))
        if k == 'b' and e[1] == '|':
            return s.iszp(e[2]) and s.iszp(e[3])
        return False

    def isweak(s, e):
        return e[0] == 'sym' and e[1].weak or e[0] == 'b' and (s.isweak(e[2]) or s.isweak(e[3]))

    def const(s, t, where):
        e = s.full(t, where)
        if not s.isconst(e):
            raise AsmError(f"{where}: nem allando: {t}")
        return s.ev(e)

    def ev(s, e, addr=None):
        k = e[0]
        if k == 'n':
            return e[1]
        if k == 'sym':
            return s.symval(e[1], addr)
        if k == 'pc':
            return (addr(s, e[1]) if addr else 0) + e[2]
        if k == 'u':
            v = s.ev(e[2], addr)
            o = e[1]
            return {'+': v, '-': -v, '~': ~v, '<': v & 255, '>': v >> 8 & 255, '^': v >> 16 & 255}[o]
        if k == 'not':
            return int(not s.ev(e[1], addr))
        if k == 'unn':
            sg, off = s.unn[e[1]]
            return (addr(s, sg) if addr else 0) + off if not isinstance(sg, int) else off
        if k == 'path':
            sc = e[2]
            first = e[1][0]
            while sc and first not in sc.subs:
                sc = sc.parent
            if sc is None:
                raise AsmError(f"nincs scope {e[1]}")
            for p in e[1][:-1]:
                sc = sc.subs[p]
            return s.symval(sc.syms[e[1][-1]], addr)
        a, b = s.ev(e[2], addr), s.ev(e[3], addr)
        o = e[1]
        if o == '+':
            return a + b
        if o == '-':
            return a - b
        if o == '*':
            return a * b
        if o == '/':
            q = abs(a) // abs(b)
            return q if (a < 0) == (b < 0) else -q
        if o == '.mod':
            return a - b * (abs(a) // abs(b) * (1 if (a < 0) == (b < 0) else -1))
        if o == '&':
            return a & b
        if o == '|':
            return a | b
        if o == '^':
            return a ^ b
        if o == '<<':
            return a << b
        if o == '>>':
            return a >> b
        return int({'=': a == b, '<>': a != b, '<': a < b, '>': a > b, '<=': a <= b, '>=': a >= b,
                    'and': bool(a) and bool(b), 'or': bool(a) or bool(b), 'xor': bool(a) != bool(b)}[o])

    def symval(s, sy, addr):
        while sy.kind is None and sy.link:
            sy = sy.link
        if sy.kind == 'const':
            return sy.val
        if sy.kind == 'label':
            return (addr(s, sy.seg) if addr else 0) + sy.off
        if sy.kind == 'expr':
            return s.ev(sy.expr, addr)
        if s.linker:
            v = s.linker(sy.name)
            if v is not None:
                return v
        raise AsmError(f"nincs ertelmezve: {sy.name} ({s.modname})")

    linker = None

    # ---- one line
    def ident(s, t, where):
        for i, x in enumerate(t):
            if x[:2] == ('dir', '.ident') and t[i + 1][1] == '(':
                d, j = 0, i + 1
                while True:
                    d += {'(': 1, ')': -1}.get(t[j][1], 0) if t[j][0] == 'op' else 0
                    if not d: break
                    j += 1
                q = t[i + 2:j]; assert q[0][1] == '.sprintf', where
                a = s.split(q[2:-1]); n = a[0][0][1] % tuple(s.const(s.expand(y), where) for y in a[1:])
                return s.ident(t[:i] + [('id', n, x[2])] + t[j + 1:], where)
        return t

    LONG = {'jeq': 'bne', 'jne': 'beq', 'jcc': 'bcs', 'jcs': 'bcc', 'jmi': 'bpl', 'jpl': 'bmi', 'jvs': 'bvc', 'jvc': 'bvs'}
    def long(s, op, t, where, path, stack):
        # a ca65 longbranch: ha a cel mar ismert es kozel van, rovid ag; kulonben fordított ag + jmp
        e = s.full(s.expand(t), where); y = e[1] if e[0] == 'sym' else None
        near = y is not None and y.kind == 'label' and y.seg is s.seg and s.seg.size + 2 - y.off <= 127
        if near: return s.instr({v: k for k, v in (('bne', 'bne'),)}.get(op) or {'bne': 'beq', 'beq': 'bne', 'bcs': 'bcc', 'bcc': 'bcs', 'bpl': 'bmi', 'bmi': 'bpl', 'bvc': 'bvs', 'bvs': 'bvc'}[s.LONG[op]], s.expand(t), where, stack)
        f = s.emit(2, 'ins', where, stack); f.op, f.mode, f.expr = s.LONG[op], 'rel', ('b', '+', ('pc', s.seg, s.seg.size - 2), ('n', 5))
        s.instr('jmp', s.expand(t), where, stack)

    def line(s, t, where, path, stack):
        if any(x[:2] == ('dir', '.ident') for x in t): t = s.ident(t, where)
        # cimke?
        while t:
            if t[0][0] == 'op' and t[0][1] == ':':
                s.unn.append((s.seg, s.seg.size) if s.org is None else (0, s.org[0] + s.seg.size - s.org[1]))
                t = t[1:]
                continue
            if t[0][0] == 'op' and t[0][1] == '::' and len(t) == 1:
                raise AsmError(where)
            if t[0][0] == 'id' and len(t) > 1 and t[1][0] == 'op' and t[1][1] == ':' and not (t[0][1] in OPS and t[1][2]):
                s.label(t[0][1], where)
                t = t[2:]
                continue
            break
        if not t:
            return
        k, v, _ = t[0]
        if t[0][:2] == ('op', '::') and len(t) > 2 and t[2][:2] == ('op', ':'):
            keep, s.scope = s.scope, s.root
            s.label(t[1][1], where)
            s.scope = keep
            return s.line(t[3:], where, path, stack) if len(t) > 3 else None
        if t[0][:2] == ('op', '::') and len(t) > 3 and t[2][:2] == ('op', '='):
            keep, s.scope = s.scope, s.root
            s.root.syms.setdefault(t[1][1], Sym(t[1][1], s.root))
            s.line(t[1:], where, path, stack)
            s.scope = keep
            return
        if k == 'id' and len(t) > 1 and t[1][0] == 'op' and t[1][1] in ('=', ':='):
            e = s.full(s.expand(t[2:]), where)
            sy = s.cheapsym(v) if v.startswith('@') else s.define(v)
            if sy.kind:
                raise AsmError(f"{where}: ketszer {v}")
            sy.where = where
            if s.isconst(e):
                sy.kind, sy.val = 'const', s.ev(e)
            else:
                sy.kind, sy.expr, sy.zp = 'expr', e, s.iszp(e)
            return
        if k == 'id' and len(t) > 1 and t[1] [:2] == ('dir', '.set'):
            val = s.const(s.expand(t[2:]), where)
            sy = s.cheapsym(v) if v.startswith('@') else s.define(v)
            sy.kind, sy.val = 'const', val
            return
        if k == 'dir':
            return s.directive(v, t[1:], where, path, stack)
        if k == 'id' and v in s.macros and v not in OPS:
            return s.macro(v, t[1:], where, path, stack)
        if k == 'id' and v in s.LONG and v not in s.macros: return s.long(v, t[1:], where, path, stack)
        if k == 'id' and v.lower() in OPS:
            return s.instr(v.lower(), s.expand(t[1:]), where, stack)
        if k == 'id' and v in s.defs:
            return s.line(s.expand(t), where, path, stack)
        raise AsmError(f"{where}: mi ez? {t}")

    def macro(s, name, args, where, path, stack):
        params, body, mw = s.macros[name]
        a = s.split(s.expand(args), False)
        m = {p: (a[i] if i < len(a) else []) for i, p in enumerate(params)}
        out = []
        for l, w in body:
            if l and l[0][0] == 'dir' and l[0][1] == '.local':
                for x in s.split(l[1:]):
                    s.localn += 1
                    m[x[0][1]] = [('id', f"LOCAL__{x[0][1]}__{s.localn}", False)]
                continue
            nl = []
            for x in l:
                if x[0] == 'id' and x[1] in m:
                    nl += m[x[1]]
                else:
                    nl.append(x)
            out.append((nl, w))
        s.run(out, path, stack + (where,))

    def directive(s, d, t, where, path, stack):
        if d == '.segment':
            zp = len(t) > 1 and any(x[1] == 'zeropage' for x in t[1:])
            s.setseg(t[0][1], zp)
            return
        if d == '.pushseg':
            s.segstack.append(s.seg)
            return
        if d == '.popseg':
            s.seg = s.segstack.pop()
            return
        if d in ('.proc', '.scope'):
            name = t[0][1] if t else f"__anon{len(s.scope.subs)}"
            if d == '.proc':
                s.label(name, where)
            c = Scope(name, s.scope)
            s.scope.subs[name] = c
            s.scope = c
            return
        if d in ('.endproc', '.endscope'):
            s.scope = s.scope.parent
            return
        if d == '.include':
            s.file(s.find(t[0][1], path))
            return
        if d == '.define':
            name = t[0][1]
            rest = t[1:]
            params = None
            if rest and rest[0][:2] == ('op', '(') and not rest[0][2]:
                j = next(i for i, x in enumerate(rest) if x[:2] == ('op', ')'))
                params = [x[1] for x in rest[1:j] if x[0] == 'id']
                rest = rest[j + 1:]
            s.defs[name] = (params, rest)
            return
        if d == '.undefine':
            s.defs.pop(t[0][1], None)
            return
        if d in ('.import', '.importzp'):
            for a in s.split(t):
                sy = s.define(a[0][1])
                if not sy.kind:
                    sy.kind, sy.zp = 'import', d == '.importzp'
            return
        if d in ('.export', '.exportzp'):
            for a in s.split(t):
                if len(a) > 1:
                    s.line(a, where, path, stack)
                s.exports[a[0][1]] = 1
            return
        t = s.expand(t)
        if d == '.assert':
            a = s.split(t)
            s.asserts.append((s.full(a[0], where), where, a[-1][0][1]))
            return
        if d == '.res':
            a = s.split(t)
            n = s.const(a[0], where)
            f = s.emit(n, 'raw', where, stack)
            f.data = bytes([s.const(a[1], where) & 255 if len(a) > 1 else 0]) * n
            return
        if d == '.align':
            n = s.const(s.split(t)[0], where); k = -s.seg.size % n
            if k: f = s.emit(k, 'raw', where, stack); f.data = bytes(k)
            return
        if d in ('.byte', '.byt', '.lobytes', '.hibytes'):
            for a in s.split(t):
                if len(a) == 1 and a[0][0] == 'str':
                    f = s.emit(len(a[0][1]), 'raw', where, stack)
                    f.data = a[0][1].encode('latin-1')
                    continue
                e = s.full(a, where)
                if d != '.byte':
                    e = ('u', '<' if d == '.lobytes' else '>', e)
                f = s.emit(1, 'byte', where, stack)
                f.expr = e
            return
        if d in ('.word', '.addr'):
            for a in s.split(t):
                f = s.emit(2, 'word', where, stack)
                f.expr = s.full(a, where)
            return
        if d == '.incbin':
            a = s.split(t)
            data = s.blobs(a[0][0][1], a, path)
            if len(a) > 1: o = s.const(a[1], where); data = data[o:o + s.const(a[2], where)] if len(a) > 2 else data[o:]
            f = s.emit(len(data), 'raw', where, stack)
            f.data = data
            return
        if d == '.org':
            s.org = (s.const(t, where), s.seg.size)
            return
        if d == '.ident_':
            return
        if d == '.reloc':
            s.org = None
            return
        if d in ('.macpack', '.charmap', '.feature', '.setcpu', '.p02', '.out', '.warning', '.list', '.linecont', '.autoimport'):
            return
        if d == '.error':
            raise AsmError(f"{where}: .error {t}")
        raise AsmError(f"{where}: direktiva {d}")

    def emit(s, size, kind, where, stack):
        f = Frag(s.seg.size, size, kind, where)
        f.stack = stack
        f.op = f.mode = f.expr = None
        f.pc = None if s.org is None else s.org[0] + s.seg.size - s.org[1]
        s.seg.frags.append(f)
        s.seg.size += size
        return f

    def instr(s, op, t, where, stack):
        modes = OPS[op]
        if 'imp' in modes:
            f = s.emit(1, 'ins', where, stack)
            f.op, f.mode = op, 'imp'
            return
        if not t or (len(t) == 1 and t[0][:2] == ('id', 'a')):
            f = s.emit(1, 'ins', where, stack)
            f.op, f.mode = op, 'acc'
            assert 'acc' in modes, where
            return
        force = None
        if len(t) > 1 and t[0][0] == 'id' and t[0][1] in ('a', 'z') and t[1][:2] == ('op', ':'):
            force = t[0][1]
            t = t[2:]
        if t[0][:2] == ('op', '#'):
            e = s.full(t[1:], where)
            f = s.emit(2, 'ins', where, stack)
            f.op, f.mode, f.expr = op, 'imm', e
            assert 'imm' in modes, where
            return
        if 'rel' in modes:
            e = s.full(t, where)               # ("*" az utasitas eleje)
            f = s.emit(2, 'ins', where, stack)
            f.op, f.mode, f.expr = op, 'rel', e
            return
        idx = None
        if len(t) >= 3 and t[-2][:2] == ('op', ',') and t[-1][0] == 'id' and t[-1][1].lower() in 'xy' and t[-1][1].lower():
            idx = t[-1][1].lower()
            t = t[:-2]
        if t[0][:2] == ('op', '('):
            # indirekt?
            dep = 0
            for j, x in enumerate(t):
                if x[:2] == ('op', '('):
                    dep += 1
                if x[:2] == ('op', ')'):
                    dep -= 1
                    if dep == 0:
                        break
            if j == len(t) - 1:
                inner = t[1:-1]
                if op == 'jmp':
                    f = s.emit(3, 'ins', where, stack)
                    f.op, f.mode, f.expr = op, 'ind', s.full(inner, where)
                    return
                if idx == 'y':
                    f = s.emit(2, 'ins', where, stack)
                    f.op, f.mode, f.expr = op, 'indy', s.full(inner, where)
                    return
                if len(inner) > 2 and inner[-1][:2] == ('id', 'x') and inner[-2][:2] == ('op', ','):
                    f = s.emit(2, 'ins', where, stack)
                    f.op, f.mode, f.expr = op, 'indx', s.full(inner[:-2], where)
                    return
        e = s.full(t, where)
        z, a = ('zp', 'abs') if not idx else ('zp' + idx, 'abs' + idx)
        zp = z in modes and force != 'a' and (s.iszp(e) or a not in modes)
        f = s.emit(2 if zp else 3, 'ins', where, stack)
        f.op, f.mode, f.expr = op, z if zp else a, e
        assert f.mode in modes, (where, f.mode)


# ---------------------------------------------------------------- linker
def parse_cfg(text):
    text = re.sub(r'#.*', '', text)
    out = {}
    for name, body in re.findall(r'(\w+)\s*\{([^}]*)\}', text):
        items = []
        for it in body.split(';'):
            it = it.strip()
            if not it:
                continue
            nm, attrs = it.split(':', 1)
            d = {}
            for a in attrs.split(','):
                k, v = a.split('=')
                d[k.strip()] = v.strip()
            items.append((nm.strip(), d))
        out[name] = items
    return out


def num(x):
    return int(x[1:], 16) if x[0] == '$' else int(x)


def make_cfg(variant, root):
    p = os.path.join(root, 'cfg', 'game.cfg')
    if variant == 'disk': return parse_cfg(open(p, encoding='utf-8').read())
    import subprocess, tempfile
    o = os.path.join(tempfile.mkdtemp(), 'c.cfg'); subprocess.run(['node', os.path.join(root, 'tools', variant + 'cfg.js'), p, o], check=True); t = open(o, encoding='utf-8').read(); os.remove(o); os.rmdir(os.path.dirname(o)); return parse_cfg(t)


def make_cfg_regi(variant, root):
    s = open(os.path.join(root, 'cfg', 'game.cfg'), encoding='utf-8').read()

    def swap(a, b):
        nonlocal s
        if s.count(a) != 1:
            raise AsmError('cfg: ' + a)
        s = s.replace(a, b)

    def line(rx):
        m = re.search(rx, s)
        return m.group(0)
    if variant == 'tape':        # tools/tapecfg.js
        swap('HOLES:    load = HOLEFILE, type = ro;', 'HOLES:    load = PACKED, run = PACKRUN, type = ro;')
        swap('HOLECODE: load = HOLEFILE, type = ro;', 'HOLECODE: load = PACKED, run = PACKRUN, type = ro;')
        for r in (r'  HOLEFILE:.*\n', r'  VORTEXA:  start.*\n', r'  VORTEXB:  start.*\n', r'  VORTEXA:  load.*\n', r'  VORTEXB:  load.*\n', r'  HOLEHEAD:.*\n', r'  ZONEFILE:.*\n'):
            swap(line(r), '')
        swap('ZONE:     load = ZONEFILE', 'ZONE:     load = LOW')
        swap('ZONE2:    load = ZONEFILE', 'ZONE2:    load = HIGH')
        take = []
        for n in ('B2', 'C2', 'C3'):
            l = line(r'  SHAPE_%s: .*\n' % n)
            swap(l, '')
            take.append(l)
        at = line(r'  SHAPE_B1: .*\n')
        swap(at, at + take[0].replace('load = SPRITES', 'load = PACKS'))
        at = line(r'  SHAPE_C1: .*\n')
        swap(at, at + take[1].replace('load = LATE2, run = EXTRARUN', 'load = SPRITES, run = IORUN') + take[2].replace('load = LATE2, run = LATE2RUN', 'load = HIGH'))
        s = re.sub(r'  SHOWFILE\d: .*\n', '', s)
        s = re.sub(r'  SHOW\w+: +(load|start).*\n', '', s)
    if variant == 'cart':        # tools/cartcfg.js
        swap('file = "build/hole.bin";', 'file = "build/cart-hole.bin";\n  UNLANG:   start = $C800, size = $07C0, file = "build/cart-unlang.bin";')
        for r in (r'  VORTEXA:  start.*\n', r'  VORTEXB:  start.*\n', r'  VORTEXA:  load.*\n', r'  VORTEXB:  load.*\n', r'  HOLEHEAD:.*\n'):
            swap(line(r), '')
        swap('  HOLES:    load = HOLEFILE, type = ro;', '  HOLES:    load = HOLEFILE, type = ro;\n  UNLANG:   load = UNLANG, type = rw, define = yes;')
    return parse_cfg(s)


class Built:
    pass


def map_modules(variant):
    base = VARIANTS[variant][0]
    txt = open(os.path.join(HELY, 'build', base + '.map')).read()
    mods, cur = {}, None
    for l in txt.split('Segment list:')[0].splitlines():
        m = re.match(r'(\S+\.o):', l)
        if m:
            cur = mods[m.group(1)] = {}
        m = re.match(r'\s+(\w+)\s+Offs=(\w+)\s+Size=(\w+)', l)
        if m:
            cur[m.group(1)] = (int(m.group(2), 16), int(m.group(3), 16))
    segs = {}
    for l in txt.split('Segment list:')[1].split('Exports list')[0].splitlines():
        m = re.match(r'(\w+)\s+([0-9A-F]{6})\s+([0-9A-F]{6})\s+([0-9A-F]{6})', l)
        if m:
            segs[m.group(1)] = (int(m.group(2), 16), int(m.group(4), 16))
    return mods, segs


def labels(variant):
    base = VARIANTS[variant][0]
    out = []
    for l in open(os.path.join(HELY, 'build', base + '.lbl')):
        f = l.split()
        if len(f) == 3:
            out.append((int(f[1], 16), f[2][1:]))
    return out


def build(variant, root, defs=(), objs=None, cfg_edit=None, only=None, cfg=None, elore=None):
    """root: teljes forrasfa, benne build/ a node-os keszitok kimenetevel. objs: tovabbi (nev, fajl, defs) modulok a jatek utan"""
    base, d0 = VARIANTS[variant]; src = os.path.join(root, 'src'); GEN = os.path.join(root, 'build')
    defs = {**(d0 if isinstance(d0, dict) else {k: 1 for k in d0}), **{k: v for k, v in (defs.items() if isinstance(defs, dict) else [(x, 1) for x in defs])}}
    cfg = parse_cfg(cfg) if cfg else make_cfg(variant, root)
    if cfg_edit: cfg_edit(cfg)
    empty_l, empty_r = {}, {}
    def file_layout(cfg, sizes):
        mem = {n: dict(d) for n, d in cfg['MEMORY']}
        load, run, cur = {}, {}, {}
        empty_l.clear()
        empty_r.clear()
        for n, d in cfg['SEGMENTS']:
            if n not in sizes:                  # ures: a cime ott van, ahol a tobbi tart
                for x, m in ((empty_l, d['load']), (empty_r, d.get('run', d['load']))):
                    if m in mem:
                        x[n] = cur.get(m, num(mem[m]['start']))
                continue
            al = num(d.get('align', '1'))
            lm, rm = d['load'], d.get('run', d['load'])
            for m in {lm, rm}:
                cur.setdefault(m, num(mem[m]['start']))
            if 'start' in d: cur[rm] = num(d['start'])
            if 'offset' in d: cur[rm] = num(mem[rm]['start']) + num(d['offset'])
            if rm != lm:
                r = (cur[rm] + al - 1) // al * al
                run[n] = r
                cur[rm] = r + sizes[n]
                load[n] = cur[lm]
                cur[lm] += sizes[n]
            else:
                r = (cur[lm] + al - 1) // al * al
                run[n] = load[n] = r
                cur[lm] = r + sizes[n]
        foff, pos = {}, 0
        for n, d in cfg['MEMORY']:
            if d.get('file') == '%O':
                foff[n] = pos
                pos += num(d['size']) if d.get('fill') == 'yes' else max(0, cur.get(n, num(d['start'])) - num(d['start']))
        return mem, load, run, cur, foff, pos


    def blobs(name, a, path):
        p = os.path.join(GEN, name)
        for q in [os.path.join(os.path.dirname(path), name)] + [os.path.join(d, name) for d in DIRS] + [p]:
            if os.path.exists(q): return open(q, 'rb').read()
        raise AsmError('blob ' + name)
    inc = ([elore] if elore else []) + [src, os.path.join(src, 'game'), GEN]; E = [elore] if elore else []
    if only is not None:                 # [(nev, fajl, defs, include-mappak)]
        mods = [(n, Asm(f, list(i or []) + [src, os.path.join(src, 'music'), GEN], dict(d), blobs, n)) for n, f, d, i in only]
    else:
        gd = dict(defs); mods = [('game.o', Asm(os.path.join(src, 'game', 'game.s'), inc, gd, blobs, 'game.o')), ('pictures.o', Asm(os.path.join(GEN, 'pictures.s'), [GEN], {}, blobs, 'pictures.o'))]
        g = {'WEAPON_SOUNDS': 1, 'WS_GAME': 1} if os.path.exists(os.path.join(src, 'music', 'weapon-sounds-game.s')) else {}
        for m in ('player', 'instruments', 'data') + (('lasers',) if os.path.exists(os.path.join(src, 'music', 'lasers.s')) else ()):
            mods.append((m + '.o', Asm(os.path.join(src, 'music', m + '.s'), E + [src, os.path.join(src, 'music'), GEN], dict(g), blobs, m + '.o')))
        if g: mods.append(('weapons.o', Asm(os.path.join(src, 'music', 'weapon-sounds-game.s'), E + [src, os.path.join(src, 'music'), GEN], {}, blobs, 'weapons.o')))
    sizes, modoff = {}, {}
    for n, d in cfg['SEGMENTS']:
        tot, have = 0, False
        for mn, a in mods:
            sz = a.segs[n].size if n in a.segs else 0
            if sz: modoff[mn, n] = tot; tot += sz; have = True
        if have: sizes[n] = tot
    known = {n for n, d in cfg['SEGMENTS']}
    for mn, a in mods:
        for n in a.segs:
            if n not in known and a.segs[n].size: raise AsmError(f'{mn}: nincs a cfg-ben: {n}')
    mem, load, run, cur, foff, flen = file_layout(cfg, sizes)
    b = Built()
    b.variant, b.sizes, b.run, b.load, b.mem, b.cur, b.cfg, b.mods, b.orig = variant, sizes, run, load, mem, cur, cfg, mods, None
    b.over = []
    for m, c in cur.items():
        end = num(mem[m]['start']) + num(mem[m]['size'])
        if c > end:
            b.over.append((m, c - end))

    exports = {}

    def modaddr(mn):
        def addr(a, seg):
            if seg.name not in run:
                return 0
            return run[seg.name] + modoff.get((mn, seg.name), 0)
        return addr

    def linker(name):
        if name in exports:
            mn, a = exports[name]
            return a.symval(a.root.syms[name], modaddr(mn))
        m = re.match(r'__(\w+)_(LOAD|RUN|SIZE|START|LAST)__$', name)
        if m:
            n, k = m.groups()
            if k == 'SIZE':
                return sizes.get(n, 0) if n in sizes or n not in mem else num(mem[n]['size'])
            if k in ('LOAD', 'RUN'):
                return (load if k == 'LOAD' else run).get(n, (empty_l if k == 'LOAD' else empty_r).get(n, 0))
            if k == 'START':
                return num(mem[n]['start'])
            return cur[n]
        return None
    for mn, a in mods:
        if a:
            a.linker = linker
            for e in a.exports:
                exports[e] = (mn, a)
    # kimenet
    img = {}
    b.ins = []
    b.errors = []
    for n in sizes:
        out = bytearray(sizes[n])
        for mn, a in mods:
            if (mn, n) not in modoff:
                continue
            mo = modoff[mn, n]
            ad = modaddr(mn)
            base_ = run[n] + mo
            for f in a.segs[n].frags:
                p = mo + f.off
                try:
                    if f.kind == 'raw':
                        out[p:p + f.size] = f.data
                    elif f.kind == 'byte':
                        v = a.ev(f.expr, ad)
                        if not -128 <= v <= 255 and not (v & 0xffff) >= 0xff80:
                            b.errors.append(f"{f.where}: byte {v}")
                        out[p] = v & 255
                    elif f.kind == 'word':
                        v = a.ev(f.expr, ad) & 0xffff
                        out[p:p + 2] = bytes((v & 255, v >> 8))
                    else:
                        c = OPS[f.op][f.mode]
                        out[p] = c
                        val = None
                        if f.expr is not None:
                            val = v = a.ev(f.expr, ad)
                            if f.mode == 'rel':
                                r = v - ((base_ + f.off if f.pc is None else f.pc) + 2)
                                if not -128 <= r <= 127:
                                    b.errors.append(f"{f.where} {f.stack}: ag tul messze {r}")
                                out[p + 1] = r & 255
                            elif f.size == 2:
                                if f.mode == 'imm' and not -128 <= v <= 255:
                                    b.errors.append(f"{f.where}: imm {v}")
                                if f.mode != 'imm' and not 0 <= v <= 255:
                                    b.errors.append(f"{f.where}: zp {v}")
                                out[p + 1] = v & 255
                            else:
                                out[p + 1] = v & 255
                                out[p + 2] = v >> 8 & 255
                        b.ins.append((n, base_ + f.off, f.op, f.mode, val, f.size, f.where, f.stack, mn))
                except AsmError as e:
                    b.errors.append(f"{f.where}: {e}")
        img[n] = bytes(out)
    for mn, a in mods:
        if a:
            for e, w, msg in a.asserts:
                try:
                    if not a.ev(e, modaddr(mn)):
                        b.errors.append(f"{w}: assert: {msg}")
                except (AsmError, IndexError, KeyError) as x:
                    b.errors.append(f"{w}: assert-kiertekeles: {x}")
    b.img, b.modaddr = img, modaddr
    # a fajl
    prg = bytearray(flen)
    for n, d in cfg['SEGMENTS']:
        if n in img and mem[d['load']].get('file') == '%O' and d['type'] not in ('bss', 'zp'):
            a = foff[d['load']] + load[n] - num(mem[d['load']]['start'])
            prg[a:a + len(img[n])] = img[n]
    b.prg = bytes(prg)
    b.foff = foff
    return b





BLOB_SIZES = {'show-fire.bin': 0x583 - 0x49a}      # (a .map-bol: SHOW1 merete)


def seg_at(b, pos):
    for n, d in b.cfg['SEGMENTS']:
        m = d['load']
        if n in b.img and m in b.foff:
            a = b.foff[m] + b.load[n] - num(b.mem[m]['start'])
            if a <= pos < a + b.sizes[n]:
                return n, pos - a
    return None, None



AREAS = {'LOW0': 'CODE3', 'LOW': 'x', 'HIGH': 'x', 'EXTRARUN': 'x', 'LATERUN': 'x', 'LATE2RUN': 'x', 'PAGE1': 'x', 'MVARS': 'x', 'VARS': 'x', 'IORUN': 'x', 'OLDBOOT': 'x'}
def free(b): return {m: num(b.mem[m]['start']) + num(b.mem[m]['size']) - b.cur.get(m, num(b.mem[m]['start'])) for m in AREAS if m in b.mem}
if __name__ == '__main__':
    root = os.path.abspath(sys.argv[1])
    for v in VARIANTS:
        b = build(v, root); print(v, len(b.prg), 'hibak', b.errors[:6], 'tulcsordul', b.over, 'szabad', free(b))
        if len(sys.argv) > 2:
            o = open(os.path.join(sys.argv[2], VARIANTS[v][0] + '-raw.prg'), 'rb').read(); print('   elteres a kesztol:', len(o) - len(b.prg), sum(x != y for x, y in zip(o, b.prg)))
