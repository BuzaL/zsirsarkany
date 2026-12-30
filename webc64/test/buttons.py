"""The buttons and the keyboard of the page: what is grey and what works, on every screen, in Chromium.   buttons.py PAGE.html OUTDIR [monkey [N [SEED]]]
Grey is what does nothing on that screen: by the page's own word (window.c64.able) and by what then happens. Pictures of a phone, upright and on its side."""
import os, random, sys
from playwright.sync_api import sync_playwright
page, out = os.path.abspath(sys.argv[1]), sys.argv[2]; os.makedirs(out, exist_ok=True); MONKEY = 'monkey' in sys.argv; numbers = [int(a) for a in sys.argv[3:] if a.isdigit()]
bad = 0
def say(ok, text):
    global bad; bad += not ok; print(('ok    ' if ok else 'WRONG ') + text, flush=True)
class Phone:
    def __init__(self, p, w, h):
        self.b = p.chromium.launch(); self.pg = self.b.new_context(viewport={'width': w, 'height': h}, has_touch=True, is_mobile=True, device_scale_factor=2).new_page(); self.errs = []
        self.pg.on('pageerror', lambda e: self.errs.append(str(e))); self.pg.goto('file://' + page); self.pg.wait_for_function('window.c64'); self.js = self.pg.evaluate
        say(self.off('menu') and self.off('best') and self.off('pause') and self.off('again'), 'before the start: Menu, high scores, pause, again are grey')
        self.tap('#go'); self.pg.wait_for_function('window.c64.running')
    def where(self): return self.js('window.c64.able.at')
    def tap(self, s): b = self.pg.locator(s).bounding_box(); self.pg.touchscreen.tap(b['x'] + b['width'] / 2, b['y'] + b['height'] / 2)
    def off(self, n): e = self.js("(n) => { const b = document.getElementById(n); return [b.disabled, b.getAttribute('aria-disabled')]; }", n); assert n not in ('menu', 'best') or not self.js('window.c64.running') or e[1] == str(e[0]).lower(); return e[0]
    def until(self, w, ms=9000):
        w = (w,) if isinstance(w, str) else w
        for _ in range(ms // 50):
            if self.where() in w: return True
            self.pg.wait_for_timeout(50)
        return False
    def fire(self): self.pg.dispatch_event('#firezone', 'pointerdown', {'pointerId': 9, 'pointerType': 'touch'}); self.pg.wait_for_timeout(90); self.pg.dispatch_event('#firezone', 'pointerup', {'pointerId': 9, 'pointerType': 'touch'})
    def key(self, name, n=0):              # a key of the drawn keyboard
        b = self.pg.locator('#keys div').filter(has=self.pg.locator('b', has_text=name)).nth(n).bounding_box(); self.pg.touchscreen.tap(b['x'] + b['width'] / 2, b['y'] + b['height'] / 2)
    def dark(self): return self.js("[...document.querySelectorAll('#keys div.off b')].map((b) => b.textContent)")
    def shot(self, n): self.pg.screenshot(path=f'{out}/{n}.png')
    def fits(self, box, least, what):      # nothing hidden or on top of each other, and large enough for a thumb
        r = self.js("""(s) => { const vis = [...document.querySelectorAll(s)].filter((e) => e.offsetParent !== null && getComputedStyle(e).visibility !== 'hidden').map((e) => { const r = e.getBoundingClientRect(); return [e.id || e.textContent.trim().slice(0, 9), r.left, r.top, r.right, r.bottom]; }); return [vis, innerWidth, innerHeight]; }""", box); v, W, H = r
        out_ = [a[0] for a in v if a[1] < -.5 or a[2] < -.5 or a[3] > W + .5 or a[4] > H + .5]; over = [(a[0], b[0]) for i, a in enumerate(v) for b in v[i + 1:] if min(a[3], b[3]) - max(a[1], b[1]) > 1 and min(a[4], b[4]) - max(a[2], b[2]) > 1]; small = [(a[0], round(a[3] - a[1]), round(a[4] - a[2])) for a in v if min(a[3] - a[1], a[4] - a[2]) < least]
        say(v and not out_ and not over and not small, f'{what}: {len(v)} targets, outside {out_}, one over the other {over[:4]}, smaller than {least} dots {small[:4]}')
def main(p):
    f = Phone(p, 390, 760); say(f.until('globe'), 'the languages'); say(f.off('menu') and f.off('best'), 'there Menu and high scores are grey'); f.shot('globe'); f.fits('#bar button', 40, 'the bar'); f.fire(); say(f.until('intro0'), 'the first page of the introduction'); f.pg.wait_for_timeout(3000); f.shot('intro-1'); say(f.off('menu') and f.off('best'), 'Menu (one page back) is grey there')
    f.tap('#mode'); f.pg.wait_for_timeout(100); f.shot('keys-intro-1'); say('SPACE' not in f.dark() and 'RUN/STOP' in f.dark() and 'Z' in f.dark(), f'keyboard, dark: {f.dark()}'); f.fits('#keys div', 40, 'the keyboard'); say(f.where() == 'intro0', 'the change to the keyboard changes nothing else')
    for k in range(3): f.key('SPACE'); f.pg.wait_for_timeout(400)
    say(f.where() == 'intro3' and 'SPACE' in f.dark(), 'space turns to the last page, there it is dark'); f.pg.wait_for_timeout(300); f.shot('keys-intro-4'); f.key('SPACE'); f.pg.wait_for_timeout(500); say(f.where() == 'intro3', 'and does nothing'); say(not f.off('menu'), 'Menu goes back a page'); f.tap('#menu'); f.pg.wait_for_timeout(400); say(f.where() == 'intro2', 'it does'); f.key('RETURN'); say(f.until('picture', 12000), 'RETURN starts'); f.pg.wait_for_timeout(1500); f.shot('keys-picture')
    say(not f.off('menu') and not f.off('best'), 'opening picture: both can be used'); f.key('F7'); say(f.until('table', 6000), 'F7 over the picture: the high scores'); f.pg.wait_for_timeout(2500); f.shot('keys-table'); f.tap('#best'); say(f.until('menu', 3000), 'the button leads back'); f.pg.wait_for_timeout(1200); f.shot('keys-menu'); say(f.off('menu') and not f.off('best'), 'menu: Menu is grey, high scores not')
    f.key('SPACE'); say(f.until('settings', 3000), 'space: the settings'); f.pg.wait_for_timeout(700); f.shot('keys-settings'); say(f.off('best') and not f.off('menu'), 'there high scores are grey'); f.tap('#menu'); say(f.until('menu', 3000), 'Menu: back'); f.pg.wait_for_timeout(800)
    f.tap('#mode'); f.pg.wait_for_timeout(100); say(f.where() == 'menu', 'joystick again, still the menu'); f.shot('stick-menu'); say('off' in f.js("document.getElementById('turn').className"), 'the turn button is grey in the menu'); f.tap('#bomb'); say(f.until('settings', 2000), 'the purple button: the settings'); f.pg.wait_for_timeout(900); f.tap('#bomb'); say(f.until('menu', 2000), 'and back'); f.pg.wait_for_timeout(900); f.tap('#best'); say(f.until('table', 3000), 'high scores'); f.pg.wait_for_timeout(1500); f.shot('stick-table'); f.fire(); say(f.until('menu', 3000), 'fire leads back'); f.pg.wait_for_timeout(1500); say(f.where() == 'menu', 'and only there')
    f.fire(); say(f.until('play', 3000), 'a game'); f.pg.wait_for_timeout(2500); f.shot('stick-play'); say(f.off('best') and not f.off('menu'), 'high scores are grey in it'); f.tap('#mode'); f.pg.wait_for_timeout(100); f.shot('keys-play'); say(set(f.dark()) == {'F7', 'RETURN', 'CRSR'}, f'keyboard, dark: {f.dark()}'); f.js("window.c64.core.poke(%d, 9)" % (AT['score'] + 2)); f.tap('#menu'); say(f.until('result', 3000), 'Menu ends it'); f.pg.wait_for_timeout(2800); f.shot('keys-result'); [f.where() == 'result' and (f.key('RETURN'), f.pg.wait_for_timeout(1300)) for _ in range(6)]; say(f.until('name', 3000), 'a name'); f.pg.wait_for_timeout(300)
    f.shot('name'); f.fits('#abc button', 32, 'letters (ten in a row)'); say(f.off('best') and not f.off('menu'), 'high scores are grey there'); f.tap('#menu'); say(f.until('menu', 3000), 'Menu leaves it'); f.pg.wait_for_timeout(1000)
    f.tap('#pause'); f.pg.wait_for_timeout(200); say(not f.js('window.c64.running'), 'pause'); f.tap('#best'); say(f.until('table', 3000) and f.js('window.c64.running'), 'a button goes on'); say(not f.errs, f'errors {f.errs}'); f.b.close()
    f = Phone(p, 844, 390); f.until('globe'); f.fire(); f.until('intro0'); f.pg.wait_for_timeout(2500); f.tap('#mode') if f.pg.locator('#mode').is_visible() else (f.tap('#more'), f.pg.wait_for_timeout(200), f.shot('side-bar'), f.fits('#bar button', 38, 'on its side: the bar'), f.tap('#mode')); f.pg.wait_for_timeout(200); f.shot('side-keys'); f.fits('#keys div', 40, 'on its side: the keyboard'); f.key('RETURN'); f.until('picture', 12000); f.pg.wait_for_timeout(1200); f.key('RETURN'); say(f.until('menu', 5000), 'on its side: RETURN to the menu'); f.pg.wait_for_timeout(1200); f.shot('side-keys-menu'); say(not f.errs, f'errors {f.errs}'); f.b.close()
WAY = {'globe': {}, 'intro0': {}, 'menu': {'best': 'table', 'bomb': 'settings'}, 'settings': {'menu': 'menu', 'bomb': 'menu'}, 'picture': {'menu': 'menu', 'best': 'table'}, 'table0': {'menu': 'menu', 'best': 'menu'}, 'table': {'menu': 'menu', 'best': 'menu'}, 'play': {'menu': 'result'}, 'result': {'menu': 'menu'}, 'question': {'menu': 'menu'}, 'name': {'menu': 'menu'}}
def monkey(p, n, seed):                    # taps at random moments, two at once, pause, the page hidden: what is not grey does what it says
    r = random.Random(seed); f = Phone(p, 390, 760); f.until('globe'); f.fire(); f.until('intro0'); f.pg.wait_for_timeout(1500); f.tap('#mode'); f.key('RETURN'); f.until('picture', 12000); f.js("() => { window.starts = 0; const c = window.c64, b = c.where; window.seen = new Set(); setInterval(() => { const w = c.where(); window.seen.add(w); if (w === 'globe') window.starts++; }, 15); }"); done = {}
    for k in range(n):
        if r.random() < .3: f.pg.wait_for_timeout(r.choice((30, 200, 700, 3000, 16500 if r.random() < .2 else 100)))
        for _ in range(60):                # (what has been tapped before is over; the screen may still be coming or going)
            if f.js('() => { const c = window.c64; return !c.taps.now && !c.taps.list.length && c.where() === c.able.at; }'): break
            f.pg.wait_for_timeout(30)
        w = f.where(); b = r.choice(('menu', 'best', 'menu', 'best', 'bomb', 'bomb', 'mode', 'pause', 'hide', 'fire', 'fire', 'twice')); way = WAY.get(w, {}).get(b)
        if b == 'pause': f.tap('#pause'); f.pg.wait_for_timeout(120); f.tap('#pause'); continue
        if b == 'hide': f.js("() => { Object.defineProperty(document, 'hidden', { value: true, configurable: true }); document.dispatchEvent(new Event('visibilitychange')); }"); f.pg.wait_for_timeout(60); f.js("() => { Object.defineProperty(document, 'hidden', { value: false, configurable: true }); document.dispatchEvent(new Event('visibilitychange')); }"); f.tap('#go'); continue
        if b == 'fire': f.js("document.body.classList.contains('board')") or f.fire(); f.pg.wait_for_timeout(60); continue
        if b == 'twice':                   # both count
            f.pg.wait_for_timeout(1200); w = f.where(); f.tap('#best'); f.tap('#best'); f.pg.wait_for_timeout(2500)          # (not while the menu fades in: there two are as good as one)
            if w in ('menu', 'table') and f.where() not in (w, 'menu' if w == 'table' else w): say(False, f'step {k}: twice high scores on "{w}" leads to "{f.where()}"')
            continue
        if b == 'bomb' and f.js("document.body.classList.contains('board') || document.body.classList.contains('naming')"): continue
        if b in ('menu', 'best') and f.off(b): f.tap('#' + b); f.pg.wait_for_timeout(50); continue
        f.tap('#' + b)
        if way and b != 'bomb':
            ok = f.until(way, 6000); done[w, b] = done.get((w, b), 0) + 1
            if not ok: say(False, f'step {k}: {b} on "{w}" leads to "{f.where()}", not to "{way}"')
    say(f.js('window.starts') == 0, f"never back at the languages; screens: {sorted(f.js('[...window.seen]'))}"); say(not f.errs, f'errors {f.errs}'); print('     ', done); f.b.close()
AT = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../build/game.lbl')) if l.startswith('al ')}
with sync_playwright() as p: monkey(p, *(numbers + [150, 1][len(numbers):])) if MONKEY else main(p)
print('buttons:', bad, 'wrong'); sys.exit(bad > 0)
