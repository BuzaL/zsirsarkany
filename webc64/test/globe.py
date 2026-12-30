"""The language menu on the finished page, in Chromium, with a real keyboard: globe.py PAGE.html [GLOBE.lbl] [TIMES [SEED]]
Pages through the languages with the arrow keys, quickly, slowly, held down, two at once, let go outside of the page, after a click on the page's own buttons:
nothing may be chosen. Then with a saved language (the menu goes on by itself, but not once somebody has paged). Then Enter chooses one."""
import base64, os, random, sys
from playwright.sync_api import sync_playwright
HERE = os.path.dirname(os.path.abspath(__file__)); args = [a for a in sys.argv[1:] if not a.isdigit()]; numbers = [int(a) for a in sys.argv[1:] if a.isdigit()]; page = os.path.abspath(args[0]); lbl = args[1] if len(args) > 1 else HERE + '/../../build/globe.lbl'
M = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(lbl) if l.startswith('al ')}; TIMES = (numbers + [200])[0]; r = random.Random((numbers + [0, 1])[1] if len(numbers) > 1 else 1); bad = 0
def say(ok, text):
    global bad; bad += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)
def saved(number):                                    # what the page keeps: the address, then the file (tools/mentes.js)
    b = [number, 0x53, 12, 0, 0, 1] + [2] * 12
    def check(b):
        a, c = 0xa5, 0
        for v in reversed(b): a ^= v; c, a = a >> 7, (a << 1 | c) & 255
        return a
    b.append(check(b)); b += [0] * 45; b.append(check(b)); return base64.b64encode(bytes([0x34, 3] + b)).decode()
with sync_playwright() as p:
    b = p.chromium.launch(args=['--autoplay-policy=user-gesture-required']); cx = b.new_context(viewport={'width': 1280, 'height': 800})
    def start(way, keep=None):
        pg = cx.new_page(); pg.goto('file://' + page); pg.evaluate('(t) => t ? localStorage.setItem("zsirsarkany-c64-mentes", t) : localStorage.removeItem("zsirsarkany-c64-mentes")', keep); pg.reload(); pg.wait_for_function('() => window.c64 && !document.querySelector("#go").disabled')
        if way == 'click': pg.click('#go')
        else: pg.focus('#go'); pg.keyboard.press(way)
        pg.wait_for_function('() => window.c64.where() === "globe"'); pg.wait_for_timeout(300); return pg
    peek = lambda pg, n: pg.evaluate('(a) => window.c64.core.peek(a)', M[n]); ARROWS = ['ArrowRight', 'ArrowDown', 'ArrowLeft', 'ArrowUp']
    for way in ('click', 'Enter', 'Space'):
        pg = start(way); seen, chosen, last = set(), None, []
        for k in range(TIMES):
            how = r.choice(('quick', 'quick', 'slow', 'held', 'two', 'roll', 'button', 'away')); a, c = r.choice(ARROWS), r.choice(ARROWS); last = (last + [(how, a)])[-6:]
            if how == 'quick': pg.keyboard.press(a, delay=r.randrange(1, 40)); pg.wait_for_timeout(r.randrange(0, 60))
            elif how == 'slow': pg.keyboard.press(a, delay=r.randrange(80, 250)); pg.wait_for_timeout(r.randrange(100, 700))
            elif how == 'held':
                for _ in range(r.randrange(5, 25)): pg.keyboard.down(a); pg.wait_for_timeout(33)      # (from the second one on: the keyboard repeats)
                pg.keyboard.up(a)
            elif how == 'two': pg.keyboard.down(a); pg.keyboard.down(c); pg.wait_for_timeout(r.randrange(5, 200)); pg.keyboard.up(a); pg.wait_for_timeout(r.randrange(0, 50)); pg.keyboard.up(c)
            elif how == 'roll': [pg.keyboard.press(x, delay=15) for x in r.sample(ARROWS, 4)]
            elif how == 'button': n = r.choice(('#sound', '#mode', '#sound')); pg.click(n) if pg.locator(n).is_visible() else None; pg.keyboard.press(a); pg.click(n) if n == '#mode' and pg.locator(n).is_visible() else None
            else: pg.keyboard.down(a); pg.evaluate('() => window.dispatchEvent(new Event("blur"))'); pg.wait_for_timeout(50); pg.keyboard.up(a)
            seen.add((peek(pg, 'cont'), peek(pg, 'item')))
            if peek(pg, 'leaving') or pg.evaluate('() => window.c64.where()') != 'globe': chosen = k; break
        say(chosen is None and len(seen) > min(20, TIMES // 5), f'started with {way}: {TIMES} times an arrow key, {len(seen)} languages' + ('' if chosen is None else f': one was chosen at number {chosen}, after {last}')); 
        pg.wait_for_timeout(6000); say(not peek(pg, 'leaving'), '      six seconds later nothing has been chosen, either')
        if way == 'click': pg.keyboard.press('Enter', delay=80); pg.wait_for_timeout(400); say(peek(pg, 'leaving') or pg.evaluate('() => window.c64.where()') != 'globe', '      Enter chooses one')
        pg.close()
    cx = b.new_context(viewport={'width': 1280, 'height': 800}, has_touch=True)      # a computer with a touch screen: the picture's right half is the button's zone for a finger, but not for the mouse
    pg = start('click'); box = pg.locator('#fire').bounding_box(); pg.mouse.click(760, 420, delay=100); pg.wait_for_timeout(500); say(not peek(pg, 'leaving') and pg.evaluate('() => window.c64.where()') == 'globe', 'touch screen and mouse: a click on the picture chooses nothing')
    pg.mouse.click(box['x'] + box['width'] / 2, box['y'] + box['height'] / 2, delay=100); pg.wait_for_timeout(400); say(peek(pg, 'leaving') or pg.evaluate('() => window.c64.where()') != 'globe', '      a click on the fire button does'); pg.close(); cx = b.new_context(viewport={'width': 1280, 'height': 800})
    pg = start('click', saved(3)); first = (peek(pg, 'cont'), peek(pg, 'item')); pg.keyboard.press('ArrowDown', delay=60); pg.wait_for_timeout(7000); say(not peek(pg, 'leaving') and pg.evaluate('() => window.c64.where()') == 'globe', f'with a saved language (it begins at {first}): one arrow, and it does not go on by itself'); pg.close(); b.close()
print(bad, 'wrong'); sys.exit(bad > 0)
