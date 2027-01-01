"""filmnev.py VALT FOKOZAT JATEKOS(0|1) NEVGOMB : cartridge, az utolso film utan nev es NEVGOMB (return|tuz|stop): elindul-e a musor. VALT: a name for the files"""
import os, sys, ctypes
ctypes.windll.kernel32.SetProcessAffinityMask(ctypes.c_void_p(ctypes.windll.kernel32.GetCurrentProcess()), 0xFF00)
valt, fok, jat, gmb = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
src = open(os.path.dirname(os.path.abspath(__file__)) + '/film.py', encoding='utf-8').read(); src = src[:src.index("    say(vissza(), 'a film es a visszatoltes")]
src = src.replace("n = 'film-%s-%d-%s-%s' % (var, lap, l, mod)", "n = 'fn-%s-%d-%d-%s' % (valt, fok, jat, gmb)").replace("v.poke(A['set_go_on'], b'\\1\\4' + bytes([lap]))", "v.poke(A['set_go_on'], b'\\1\\4' + bytes([lap])); v.poke(A['set_players'], bytes([jat])); v.poke(A['set_level'], bytes([fok]))")
assert 'bytes([jat])' in src and 'fn-%s' in src
sys.argv = ['film13.py', 'cart', '2', 'hu', 'atugrik', '100000']
veg = '''
    A_ = lambda k: v.b(k) if k in A else None; al = lambda: {k: A_(k) for k in ('state', 'stage', 'lap', 'set_go_on', 'set_stage', 'set_lap', 'naming', 'shape_here', 'window_has', 'table_place', 'set_level')}
    say(vissza(), 'film utan %s' % al()); v.until(lambda: v.b('state') == 6, 600); v.run(60); say(v.b('naming') == 1, 'nevbeiras %s' % al())
    for g in ('b', 'l', 'z'): v.key(g); v.run(4); v.key(); v.run(8)
    w = v.checkpoint(A['take_shape'], A['take_shape']) if 0 else 0
    if gmb == 'tuz': v.joy(FIRE); v.run(4); v.joy(0)
    else: v.key(gmb); v.run(4); v.key()
    seen = []
    for k in range(400):
        v.run(1); q = (v.b('state'), v.b('naming'), v.b('shape_here'), v.b('window_has'), v.b('frame') if k in (150, 200, 399) else None)
        if not seen or q[:4] != seen[-1][1][:4]: seen.append((k, q))
    f = v.b('frame'); v.run(3); say(v.b('frame') != f, 'a program el a nev utan (%s); valtozasok: %s' % (hex(v.regs()['PC']), seen)); pic('utana')
except Exception as e: say(False, 'KIVETEL %r' % e)
finally: v.close()
'''
exec(compile(src + veg, 'filmnev', 'exec'))
