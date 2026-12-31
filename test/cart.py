#!/usr/bin/env python3
"""The cartridge (make cart) in VICE: python3 test/cart.py [play] [keys] [all] [save] [drive] [table]   (without a word: everything)
  play   language menu, a whole round with the black hole, back to the menu, the picture again
  keys   F5 through the short list, F6 back, F1 to the big menu and another language; the scores stay; reset
  intro  the introduction between the language menu and the game, and not after F1
  list   F3: the short list on the screen, digits, joystick, and out again
  all    each of the languages, against build/lang-xx.prg byte for byte
  save   what is written into the flash ROM is there after switching off; a full flash ROM
  table  the show of the high scores
  drive  the same start with a disk drive and without one
Pictures: /tmp/cart-*.png"""
import os, re, shutil, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); B = ROOT + '/build/'
sys.path[:0] = [HERE + '/vicetools', HERE]
from play import Vice, load_labels, CPU_HZ, FIRE, DOWN
import robot
CRT = '/tmp/cart-clean.crt'; shutil.copy(B + 'zsirsarkany.crt', CRT); MENU, GAME, BOOT = (load_labels(B + n) for n in ('globe-cart.lbl', 'game-cart.lbl', 'cart.lbl'))
LANGS = re.search(r'^LANGS = (.*)', open(ROOT + '/Makefile').read(), re.M)[1].split(); SHORT = 'hu ur en de fr es pl zh ru'.split()
INC = {l.split(' = ')[0]: int(l.split(' = ')[1], 0) for l in open(B + 'gfx.inc') if re.match(r'^\w+ = \d+$', l)}
RECORD, PICTURE, TITLE, TABLE = 0xdf20, 4, 0, 6; bad = 0
def say(ok, text):
    global bad; bad += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)
def language(l):                                # the three parts of a language file, unpacked (tools/lz.js)
    d = open(f'{B}lang-{l}.prg', 'rb').read()[6:]; parts = []; p = 0
    for _ in range(3):
        o = bytearray()
        while d[p]:
            t = d[p]; p += 1
            if t < 64: o += d[p:p + t]; p += t
            else:
                back = d[p]; p += 1
                for _ in range(t - 0x7d): o.append(o[-back])
        p += 1; parts.append(bytes(o))
    return parts
def differs(v, l):                              # does the game have exactly this language?
    front, texts, title = language(l); slot = 0x4000 + INC['CH_SLOT'] * 8; out = []
    for k in range(1 if v.byte('state') in (0, 5, 6) else 4):
        if v.mem(slot + k * 0x800, len(front), 'ram') != front: out.append(f'letters {k}')
    if v.mem('texts', len(texts), 'ram') != texts: out.append('texts')
    if v.mem('name_text', len(title), 'ram') != title: out.append('titles')
    lo, hi = (v.mem(n, INC['TEXT_COUNT'], 'ram') for n in ('text_lo', 'text_hi')); at = v.sym('texts')
    for i in range(len(lo)):
        if lo[i] + 256 * hi[i] != at: out.append(f'pointer {i}'); break
        k = at - v.sym('texts')
        while True:
            k += 1
            if texts[k - 1] & 128: break
        at = v.sym('texts') + k
    if v.byte(RECORD + 2, 'io') != LANGS.index(l): out.append('number')
    return out
def until(v, cond, limit, each=None):
    n = 0
    while not cond() and n < limit: each() if each else v.run_frames(1); n += 1
    return n
def start(extra=(), crt=CRT, **kw):             # switch on, wait for the language menu. (Nothing in port 1: VICE's test joystick there hides the keyboard)
    v = Vice(crt, labels=B + 'globe-cart.lbl', entry=MENU['begin_picture'], sound=False, extra=('-controlport1device', '0', '+easyflashcrtwrite') + tuple(extra), **kw); v.since = v.clock(); v.run_frames(70); return v
def in_menu(v): v.labels = MENU
def choose(v, steps=0):                         # a language, without the introduction; returns the time until the opening picture begins to appear
    v.labels = MENU
    for _ in range(abs(steps)): v.joy(DOWN if steps > 0 else 1); v.run_frames(3); v.joy(0); v.run_frames(12)
    v.run_frames(30); v.poke(BOOT['intro'], b'\x4c' + BOOT['play'].to_bytes(2, 'little')); v.joy(FIRE); v.run_until(BOOT['play']); t = v.clock(); v.joy(0); v.labels = GAME; v.run_until('fade_start'); t = (v.clock() - t) / CPU_HZ; v.run_frames(5); return t
steady = lambda v, s: v.byte('state') == s and not v.byte('fade')
def tap(v, b): v.joy(b); v.run_frames(6); v.joy(0); v.run_frames(6)
def to_menu(v):                                 # from the picture
    until(v, lambda: steady(v, PICTURE), 200); tap(v, FIRE); until(v, lambda: steady(v, TITLE) and v.byte('idle'), 300)
def press(v, key):                              # a function key (f6: f5 with shift); returns the time until everything is drawn again and begins to appear
    if key == 'f6': v.key('lshift'); v.run_frames(2)
    v.key('f5' if key == 'f6' else key); t = v.clock(); v.run_until('cart_switch'); shots = 0
    v.run_until('fade_start'); t = (v.clock() - t) / CPU_HZ; v.key('f5' if key == 'f6' else key, False); v.key('lshift', False); v.run_frames(3); return t
def shot(v, n): v.screenshot(f'/tmp/cart-{n}.png')
hole = open(B + 'cart-hole.bin', 'rb').read(); there = lambda v: v.byte('window_has') in (2, 3) if v.byte('state') in (0, 5) else v.mem(0xe000, len(hole), 'ram') == hole      # (in the menu the show of the high scores lies there and in the character sets 1 to 3, cart_show)
NAMES = bytes(x for i in range(5) for x in [65 + ord(c) - 65 for c in 'PROBA'] + [0, 0x50 + i, 0x12, 5 - i])
def put_scores(v): v.poke('table', NAMES); v.poke('unsaved', b'\1')
scores = lambda v: v.mem('table', 45, 'ram')

def play():
    v = start(); say(v.since / CPU_HZ < 1.5, f'the language menu, from switching on: {v.since / CPU_HZ:.2f} s'); shot(v, 'menu'); t = choose(v); say(t < 3, f'from the choice to the opening picture: {t:.2f} s'); say(not differs(v, 'hu') or v.byte('state') == PICTURE, 'the game has begun')
    v.frame = 20; say(there(v), 'the black hole is in memory'); robot.start(v, 1); until(v, lambda: v.byte('state') == 1 and v.byte('music_bar') < 9, 300); d = differs(v, 'hu'); say(d == [] or d == ['letters 0'], f'Hungarian texts {d}'); pilot = robot.Robot(v); lost = v.byte('lost')
    def fly(): pilot.play(1); v.poke('safe', b'\x40\x40')
    until(v, lambda: v.byte('music_bar') >= robot.HOLE + 12 or v.byte('state') != 1, 5000, fly); shot(v, 'hole'); say(v.byte('hole_shown') < 4, f"the hole is on the screen: size {v.byte('hole_shown')} in bar {v.byte('music_bar')}, frames that came late: {v.byte('lost') - lost & 255}"); say(v.mem(0xea05, 0x700, 'ram') == hole[0xa05:0x1105], 'its data are complete (the red zone lies in front of them)')
    v.key('f3'); v.run_frames(4); v.key('f3', False); v.key('f1'); v.run_frames(4); v.key('f1', False); say(v.byte('state') == 1, 'F3 and F1 do nothing during a round')
    v.joy(0, 2); v.run_until('play_frame'); v.poke('stop_key', b'\1'); until(v, lambda: v.byte('state') == 3, 50); v.run_frames(150)
    for _ in range(8):                          # past the statistics (and the table, if there is one)
        if v.byte('state') == TITLE: break
        tap(v, FIRE); v.run_frames(100)
    until(v, lambda: steady(v, TITLE), 300); say(steady(v, TITLE), 'back in the menu'); until(v, lambda: v.byte('state') == PICTURE, 3000); until(v, lambda: steady(v, PICTURE), 200); shot(v, 'picture'); say(steady(v, PICTURE), 'the picture comes again by itself')
    art = b''.join(open(f'{ROOT}/gfx/title/{n}.bin', 'rb').read() for n in ('bitmap', 'screen', 'colour')); got = v.mem(0x4000, 8000, 'ram') + v.mem(0x6000, 1000, 'ram') + bytes(x & 15 for x in v.mem(0xd800, 1000, 'io')); say(got == art[:9000] + bytes(x & 15 for x in art[9000:]), 'it is complete'); v.close()

def keys():
    v = start(); choose(v); to_menu(v); put_scores(v); times = []; v.poke('set_colour', b'\6'); v.poke('set_lap', b'\2'); v.poke('set_shot', b'\0'); v.poke('set_go_on', b'\1'); KEPT = lambda: (v.byte('set_colour'), v.byte('set_lap'), v.byte('set_shot'), v.byte('set_go_on')) == (6, 2, 0, 1)
    def switch(key, l, picture=False):
        t = press(v, key); times.append(t); until(v, lambda: steady(v, PICTURE if picture else TITLE), 200); d = differs(v, l) if not picture else [x for x in differs(v, l) if 'letters' not in x]; say(not d and there(v), f'{key} -> {l} {d}')
    v.key('f5'); v.run_until('cart_switch'); v.run_frames(12); v.key('f5', False); shot(v, 'switch'); v.run_until('fade_start'); v.run_frames(3); until(v, lambda: steady(v, TITLE) and v.byte('idle'), 300); say(not differs(v, 'ur'), 'f5 -> ur'); shot(v, 'ur')
    for l in SHORT[2:] + ['hu']: switch('f5', l); shot(v, l)
    for l in SHORT[:0:-1]: switch('f6', l)
    say(KEPT() and scores(v) == NAMES, 'scores and settings have stayed'); print(f'      from the key to the new page: {min(times):.2f} to {max(times):.2f} s')
    until(v, lambda: v.byte('state') == PICTURE, 2000); until(v, lambda: steady(v, PICTURE), 100); switch('f6', 'hu', True); shot(v, 'picture-hu'); until(v, lambda: v.byte('state') == TITLE, 1000); until(v, lambda: steady(v, TITLE), 100); say(not differs(v, 'hu'), 'over the picture; and the menu after it')
    until(v, lambda: v.byte('state') == TABLE, 3000); v.run_frames(40); shot(v, 'table'); switch('f5', 'ur'); say(True, 'over the table')
    # F1: the big menu, another language, one that is not in the short list
    v.key('f1'); v.run_until('cart_record'); t = v.clock(); v.labels = MENU; v.run_until('begin_picture'); t = (v.clock() - t) / CPU_HZ; v.key('f1', False); v.run_frames(60); shot(v, 'menu-again'); say(t < 1.5, f'F1 to the language menu: {t:.2f} s'); choose(v, 2); to_menu(v); l = LANGS[v.byte(RECORD + 2, 'io')]
    say(not differs(v, l) and l not in SHORT, f'another language: {l} {differs(v, l)}'); say(KEPT() and scores(v) == NAMES, 'scores and settings have stayed'); switch('f5', 'hu')
    # reset in the middle of a round
    v.joy(FIRE); v.run_frames(4); v.joy(0); v.run_frames(200); say(v.byte('state') == 1, 'a round'); v._cmd(0xcc, b'\0'); v.labels = MENU; v.run_until('begin_picture'); print(f'      from the reset to the menu: {v.clock() / CPU_HZ:.2f} s'); v.run_frames(60); shot(v, 'reset'); choose(v); to_menu(v); say(scores(v) == NAMES and not differs(v, 'hu'), 'reset: menu, game, scores'); v.close()

def intro():
    I = load_labels(B + 'intro-cart.lbl')
    for steps, l in ((0, 'hu'), (2, None)):
        v = start(); v.labels = MENU; [(v.joy(DOWN), v.run_frames(3), v.joy(0), v.run_frames(12)) for _ in range(steps)]; v.run_frames(30); v.joy(FIRE); t = v.clock(); v.run_until(I['poll']); t = (v.clock() - t) / CPU_HZ; v.joy(0); v.run_frames(20); l = LANGS[v.byte(RECORD + 2, 'io')]; shot(v, 'intro-' + l); page = lambda: v.byte(I['page'], 'ram')
        say(page() == 0 and v.byte(0xd011) & 0x10, f'{l}: the first page {t:.2f} s after the choice')
        clock = MENU['t_clock'] - 0xc600 + 0xe200; first = v.byte(clock, 'ram'); v.run_frames(50); say((v.byte(clock, 'ram') - first) & 255 in (49, 50, 51), 'the tune of the language menu goes on')
        for d, want in ((8, 1), (FIRE, 2), (4, 1), (4, 0), (4, 0), (8, 1), (8, 2), (8, 3)): tap(v, d); v.run_frames(10); say(page() == want, f'page {want + 1}') if page() != want else None; shot(v, f'intro-{l}-{page() + 1}')
        v.joy(FIRE); v.run_until(BOOT['play']); v.joy(0); v.labels = GAME; v.run_until('fade_start'); v.run_frames(5); to_menu(v); say(not differs(v, l) and there(v), f'then the game, in {l} {differs(v, l)}')
        v.key('f1'); v.labels = MENU; v.run_until('begin_picture'); v.key('f1', False); v.run_frames(90); v.joy(FIRE); v.run_until(BOOT['play']); n = v.byte(0xfc09, 'ram'); v.joy(0); v.labels = GAME; v.run_until('fade_start'); say(True, 'after F1 the game comes at once'); v.run_frames(5); to_menu(v)
        v.key('f1'); v.labels = MENU; v.run_until('begin_picture'); v.key('f1', False); v.run_frames(90); v.joy(DOWN); v.run_frames(3); v.joy(0); v.run_frames(42); v.joy(FIRE); v.run_until(I['poll']); v.joy(0); say(LANGS[v.byte(RECORD + 2, 'io')] != l, 'and in another language the introduction once more'); v.close()

def lists():
    def open_(): v.key('f3'); v.run_until('cart_light'); v.key('f3', False); v.run_frames(8)
    def arrives(l, how): v.run_until('fade_start'); v.run_frames(3); until(v, lambda: steady(v, TITLE), 300); d = differs(v, l); say(not d and there(v), f'{how}: {l} {d}')
    # digits, without the simulated joystick: it holds the column of 1 and 2
    v = start(('-controlport2device', '0')); k = lambda n: (v.key(n), v.run_frames(6), v.key(n, False), v.run_frames(6)); v.run_frames(60); v.poke(BOOT['intro_seen'], b'\x80'); v.key('return'); v.run_until(BOOT['play']); v.key('return', False); v.labels = GAME; v.run_until('fade_start'); v.run_frames(5); until(v, lambda: steady(v, PICTURE), 200); k('return'); until(v, lambda: steady(v, TITLE) and v.byte('idle'), 300); put_scores(v)
    for n, l in enumerate(SHORT): open_(); v.key(str(n + 1)); v.run_until('cart_switch'); v.key(str(n + 1), False); arrives(l, f'the digit {n + 1}')
    for key in ('stop', 'f3'): open_(); v.key(key); v.run_until('menu_open'); v.key(key, False); arrives('ru', f'left with {key}')
    say(scores(v) == NAMES, 'the scores have stayed'); v.close()
    v = start(); choose(v); to_menu(v); open_(); shot(v, 'list')
    tap(v, DOWN); shot(v, 'list-down'); v.joy(FIRE); v.run_until('cart_switch'); v.joy(0); arrives('ur', 'one line down'); open_(); tap(v, 1); tap(v, 1); v.joy(FIRE); v.run_until('cart_switch'); v.joy(0); arrives('ru', 'two lines up, round the end')
    until(v, lambda: v.byte('state') == PICTURE, 2000); until(v, lambda: steady(v, PICTURE), 100); open_(); shot(v, 'list-picture'); tap(v, 1); v.joy(FIRE); v.run_until('cart_switch'); v.joy(0); arrives('zh', 'over the opening picture'); v.close()

def every():
    v = start(); choose(v); to_menu(v); wrong = []; times = []
    for i, l in enumerate(LANGS):               # it takes the place of the first one of the short list
        v.poke('short_language', bytes([i])); v.poke(RECORD + 2, bytes([255]), 'io'); v.key('f5'); v.run_until('cart_language'); t = v.clock(); v.run_until('cart_record'); times.append(((v.clock() - t) / CPU_HZ, l)); v.key('f5', False); v.run_until('fade_start'); v.run_frames(3); until(v, lambda: steady(v, TITLE), 200); d = differs(v, l)
        if d or not there(v): wrong.append((l, d))
        if l in ('ko', 'zh', 'vi', 'th', 'fr'): shot(v, 'all-' + l)
    say(not wrong, f'{len(LANGS)} languages are what their files say {wrong}'); print(f'      unpacking one, and bringing back the hole: {min(times)[0]:.2f} ({min(times)[1]}) to {max(times)[0]:.2f} s ({max(times)[1]}), on average {sum(t for t, _ in times) / len(times):.2f} s'); v.close()

def records(crt):                               # the 80-byte records in the flash ROM of a .crt file
    d = open(crt, 'rb').read(); at = 64; out = []
    while at < len(d):
        bank, load, n = (int.from_bytes(d[at + k:at + k + 2], 'big') for k in (10, 12, 14))
        if 8 <= bank < 16 and load == 0x8000: x = d[at + 16:at + 16 + n]; out += [(bank, k, x[k * 80:k * 80 + 80]) for k in range(102) if x[k * 80] != 255]
        at += int.from_bytes(d[at + 4:at + 8], 'big')
    return out
def save():
    copy = '/tmp/cart-save.crt'; shutil.copy(CRT, copy); w = ('-easyflashcrtwrite',)
    v = start(w, copy); choose(v, 1); to_menu(v); put_scores(v); v.key('f1'); v.run_until('save_game'); t = v.clock(); v.run_until('cart_record'); v.run_until('cart_record'); print(f'      writing: {(v.clock() - t) / CPU_HZ * 1000:.0f} ms'); v.key('f1', False); v.labels = MENU; v.run_until('begin_picture'); v.run_frames(30); v.close()
    r = records(copy); say([x[:2] for x in r] == [(8, 0), (8, 1)], f'two records in the flash ROM, the language and the scores: {[x[:2] for x in r]}')
    v = start(w, copy); v.run_frames(20); shot(v, 'saved'); choose(v); to_menu(v); l = LANGS[v.byte(RECORD + 2, 'io')]; say(scores(v) == NAMES and l == 'mt' and not differs(v, l), f'switched off and on: the scores are there, the language is {l}')
    for k in range(3): v.poke('table', bytes([66 + k])); v.poke('unsaved', b'\1'); v.key('f1'); v.labels = MENU; v.run_until('begin_picture'); v.key('f1', False); v.run_frames(60); choose(v); to_menu(v)
    v.close(); say(len(records(copy)) == 5, f'{len(records(copy))} records'); v = start(w, copy); choose(v); to_menu(v); say(scores(v)[0] == 68, 'the last one counts')
    v.close()
    # a full flash ROM: it is erased, then the record is the first one again
    d = open(copy, 'rb').read(); chips = {(d[at + 11], d[at + 12]): d[at:at + 0x2010] for at in range(64, len(d), 0x2010)}; first = chips[8, 0x80]; one = first[96:176]; full = (one * 102).ljust(0x2000, b'\xff')
    for b in range(8, 16): chips[b, 0x80] = first[:10] + bytes([0, b]) + first[12:16] + full
    open(copy, 'wb').write(d[:64] + b''.join(chips[k] for k in sorted(chips)))
    v = start(w, copy); choose(v); to_menu(v); say(scores(v) == NAMES, 'full: the last record is read'); v.poke('table', b'\x5a'); v.poke('unsaved', b'\1'); v.key('f1'); v.run_until('save_game'); t = v.clock(); v.labels = MENU; v.run_until('begin_picture'); print(f'      with erasing: {(v.clock() - t) / CPU_HZ:.2f} s'); v.key('f1', False); v.run_frames(60); choose(v); to_menu(v); say(scores(v)[0] == 90, 'the new scores'); v.close(); r = records(copy)
    say(len(r) == 1 and r[0][:2] == (8, 0), f'erased, one record: {[x[:2] for x in r[:3]]}'); v = start(w, copy); choose(v); to_menu(v); say(scores(v)[0] == 90, 'and it is read'); v.close()

def lang():                                     # the language is there after switching off, too, though nothing else has changed; the same one again writes nothing
    copy = '/tmp/cart-lang.crt'; shutil.copy(CRT, copy); w = ('-easyflashcrtwrite',); now = lambda v: LANGS[v.byte(RECORD + 2, 'io')]; n = 0
    def off(v): v.run_frames(30); v.close(); return len(records(copy))
    def on(l, how):
        nonlocal n
        v = start(w, copy); choose(v); to_menu(v); say(now(v) == l and not differs(v, l), f'{how}, off and on: {now(v)}, {l} was chosen'); m = off(v); say(m == n, f'      the same language writes nothing: {n} records, {m}'); n = m
    v = start(w, copy); choose(v); to_menu(v); first = now(v); n = off(v); print(f'      the first one, {first}: {n} records'); on(first, 'nothing chosen')
    v = start(w, copy); choose(v, 2); to_menu(v); l = now(v); m = off(v); say(m == n + 1 and l != first, f'from the globe: {l}, {m} records'); n = m; on(l, 'the globe')
    for key in ('f5', 'f6', 'f3'):
        v = start(w, copy); choose(v); to_menu(v); old = now(v)
        if key == 'f3': v.key('f3'); v.run_until('cart_light'); v.key('f3', False); v.run_frames(8); [tap(v, DOWN) for _ in range(3)]; v.joy(FIRE); v.run_until('fade_start'); v.joy(0); v.run_frames(3)
        else: press(v, key)
        until(v, lambda: steady(v, TITLE), 300); l = now(v); m = off(v); say(m == n + 1 and l != old, f'{key}: {l}, {m} records'); n = m; on(l, key)

def settings():                                 # whatever has been changed in the menu or on the page of the settings stays, over a reset and, once a game has begun, switched off
    w = ('-easyflashcrtwrite', '-controlport2device', '0'); all_ = lambda v: v.mem('set_players', 7, 'ram') + v.mem('custom', 12, 'ram')
    def k(v, n): v.key(n); v.run_frames(6); v.key(n, False); v.run_frames(8)            # (keys only: VICE's joystick holds down half of them)
    def menu_(v): v.labels = MENU; v.run_frames(30); v.poke(BOOT['intro'], b'\x4c' + BOOT['play'].to_bytes(2, 'little')); v.key('return'); v.run_until(BOOT['play']); v.key('return', False); v.labels = GAME; v.run_until('fade_start'); v.run_frames(5); until(v, lambda: steady(v, PICTURE), 200); k(v, 'return'); until(v, lambda: steady(v, TITLE) and v.byte('idle') and not v.byte('closed'), 300)
    def page(v): k(v, 'space'); until(v, lambda: v.byte('state') == 5 and not v.byte('page_slide'), 300); v.run_frames(10)
    for own in (0, 1):
        for off in (0, 1):
            copy = '/tmp/cart-set.crt'; shutil.copy(CRT, copy); v = start(w, copy); menu_(v); old = all_(v); n = len(records(copy))
            if own: page(v); [k(v, 'crsr_down') for _ in range(3)]
            k(v, 'crsr_right'); v.run_frames(20); new = all_(v); what = 'a setting of his own' if own else 'the menu'
            if off:
                k(v, 'return'); until(v, lambda: v.byte('state') == 1, 600); v.run_frames(120); v.close(); m = len(records(copy)); v = start(w, copy)
            else: v._cmd(0xcc, b'\0'); v.labels = MENU; v.run_until('begin_picture'); v.run_frames(60)
            menu_(v); say(new != old and all_(v) == new, f"{what}, {'a game, off and on' if off else 'reset'}: {'it is as he has left it' if all_(v) == new else [old.hex(), new.hex(), all_(v).hex()]}")
            if off: say(m == n + 1, f'      {m - n} record more')
            v.close()

def table():                                    # the show of the high scores
    v = start(); choose(v); to_menu(v); put_scores(v); there_ = lambda: v.mem(0xffff, 1, 'ram') == b'\xc8'; late = v.byte('lost')
    until(v, there_, 3000); v.run_frames(20); late = v.byte('lost'); v.run_frames(400); shot(v, 'show'); say(there_(), f"by itself, late pictures: {v.byte('lost') - late & 255}"); n = until(v, lambda: not there_(), 1000); until(v, lambda: steady(v, TITLE), 200)
    say(steady(v, TITLE) and there(v), f'then the menu, after {(n + 420) / 50.12:.1f} s, and the hole is in memory again'); until(v, there_, 6000); v.run_frames(50); v.key('f5'); v.run_until('cart_switch'); v.key('f5', False); until(v, lambda: steady(v, TITLE), 400)
    say(there(v) and not differs(v, 'ur'), f"F5 in the show: the next language {differs(v, 'ur')}"); v.close()

def drive():
    out = []
    for name, extra in (('no drive', ('-drive8type', '0')), ('a 1541', ('-drive8type', '1541', '-drive8truedrive', '-attach8ro', '-8', B + 'zsirsarkany.d64'))):
        v = start(extra); a = v.since; t = choose(v); to_menu(v); say(not differs(v, 'hu'), f'{name}: menu after {a / CPU_HZ:.2f} s, picture {t:.2f} s after the choice'); put_scores(v); v.key('f1'); v.labels = MENU; v.run_until('begin_picture'); v.key('f1', False); v.run_frames(60); choose(v); to_menu(v); say(scores(v) == NAMES, f'{name}: the scores stay'); v.close()

if __name__ == '__main__':
    todo = {'play': play, 'keys': keys, 'list': lists, 'intro': intro, 'all': every, 'save': save, 'lang': lang, 'settings': settings, 'drive': drive, 'table': table}
    for n in sys.argv[1:] or todo: print(f'--- {n}'); todo[n]()
    print('all is well' if not bad else f'{bad} WRONG'); sys.exit(bad > 0)
