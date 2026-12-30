#!/usr/bin/env python3
"""The page with the weapons' sounds in Chromium at the size of a phone: every button, sound, the list, a page without WebAssembly and storage.   python3 test/soundpage.py build/hangok.html PICTURES"""
import http.server, os, sys, threading
from playwright.sync_api import sync_playwright
page, out = os.path.abspath(sys.argv[1]), sys.argv[2]; os.makedirs(out, exist_ok=True); bad = 0
def say(ok, t): global bad; bad += not ok; print('ok   ' if ok else 'WRONG', t, flush=True)
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self):
        self.send_response(200); self.send_header('Content-Type', 'text/html; charset=utf-8')
        if self.path == '/frame': self.end_headers(); self.wfile.write(b'<!DOCTYPE html><meta name=viewport content="width=device-width,initial-scale=1"><body style="margin:0"><iframe src="/csp" sandbox="allow-scripts" allow="autoplay" style="border:0;position:fixed;inset:0;width:100%;height:100%"></iframe>'); return
        if self.path == '/csp': self.send_header('Content-Security-Policy', "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; worker-src blob:; connect-src 'none'")
        self.end_headers(); self.wfile.write(open(page, 'rb').read())
srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), H); threading.Thread(target=srv.serve_forever, daemon=True).start(); URL = f'http://127.0.0.1:{srv.server_port}/'
LEVEL = "() => { const a = window.__an, d = new Float32Array(a.fftSize); a.getFloatTimeDomainData(d); return Math.sqrt(d.reduce((s, x) => s + x * x, 0) / d.length); }"
def run(p, name, size, path='', touch=True):
    b = p.chromium.launch(args=['--autoplay-policy=user-gesture-required']); cx = b.new_context(viewport=size, has_touch=touch, is_mobile=touch, device_scale_factor=2); pg = cx.new_page(); errs = []; pg.on('pageerror', lambda e: errs.append(str(e))); pg.goto(URL + path)
    f = pg.frames[1] if path == 'frame' else pg.main_frame; get = lambda n, i=0: f.evaluate(f"() => window.demo.peek('{n}', {i})"); tap = lambda s: (f.locator(s).tap() if touch else f.locator(s).click(), pg.wait_for_timeout(250))
    for _ in range(300):
        if f.evaluate('() => !!window.demo'): break
        pg.wait_for_timeout(100)
    pg.screenshot(path=f'{out}/{name}-0.png'); tap('#go'); pg.wait_for_timeout(1500); f.evaluate("() => { const s = window.demo.sound, a = window.__an = s.ctx.createAnalyser(); a.fftSize = 32768; s.volume.connect(a); }"); pg.wait_for_timeout(1000)
    music = f.evaluate(LEVEL); tap('#music'); pg.wait_for_timeout(1000); quiet = f.evaluate(LEVEL); say(music > .02 and quiet < .003 and get('muted') == 1, f'{name}: music {music:.3f}, off {quiet:.4f}')
    levels = []
    for w in range(12):
        f.locator('#weapon').select_option(str(w)); pg.wait_for_timeout(200)
        if w == 3: pg.wait_for_timeout(300)
        n = 1 + w % 3; tap(f'#versions button:nth-child({n + 1})'); pg.wait_for_timeout(900 if w == 8 else 150); levels.append(f.evaluate(LEVEL)); tap('#mark'); pg.wait_for_timeout(500); ok = get('line') == w and get('version', w) == n and get('favourite', w) == n
        if not ok: say(False, f'{name}: weapon {w}')
    say(min(levels) > .008, f'{name}: twelve weapons sound: {" ".join("%.3f" % x for x in levels)}')
    f.locator('#weapon').select_option('5'); pg.wait_for_timeout(300); r = f.locator('#fire').bounding_box(); x, y = r['x'] + r['width'] / 2, r['y'] + r['height'] / 2; pg.mouse.move(x, y); pg.mouse.down(); pg.wait_for_timeout(1700); h = get('heat'); pg.screenshot(path=f'{out}/{name}-1.png'); pg.mouse.up(); pg.wait_for_timeout(300); say(h > 15 and get('touch') == 0, f'{name}: fire held: heat {h}, let go')
    for s, v, want in (('#tune', 'song', 1), ('#lang', 'language', None), ('#prev', 'line', 4), ('#next', 'line', 5)): tap(s); say(get(v) == want if want is not None else get(v) > 0, f'{name}: {s}')
    pg.screenshot(path=f'{out}/{name}-2.png'); tap('#lang'); tap('#all'); say(get('all_on') == 1, f'{name}: all in turn'); 
    pg.screenshot(path=f'{out}/{name}-2.png') if False else None; tap('#tab1'); pg.wait_for_timeout(200)
    for i, (v, to) in enumerate(((15, 5), (15, 9), (15, 3), (4, 0), (16, 12))):              # drag the thumb of every slider
        r = f.locator('#mixer input').nth(i).bounding_box(); now = get('mixer', i) if i < 4 else get('own_level', get('line')); x = lambda n: r['x'] + 15 + (r['width'] - 30) * n / v; y = r['y'] + r['height'] / 2; pg.mouse.move(x(now), y); pg.mouse.down(); pg.mouse.move(x((now + to) / 2), y); pg.mouse.move(x(to), y); pg.mouse.up(); pg.wait_for_timeout(250)
        got = get('mixer', i) if i < 4 else get('own_level', get('line')); say(abs(got - to) <= (0 if v < 5 else 1), f'{name}: slider {i} to {to}: {got}')
    pg.screenshot(path=f'{out}/{name}-4.png'); over = f.evaluate("() => [...document.querySelectorAll('#mixer *')].filter((b) => b.getBoundingClientRect().right > innerWidth + 1 || b.scrollWidth > b.clientWidth + 2 && b.tagName === 'BUTTON').map((b) => b.textContent)"); say(not over, f'{name}: the mixer fits {over}')
    for i in range(3): f.locator('#mixer .row >> nth=1').locator('button').nth(i).click(); pg.wait_for_timeout(150)
    say([get('mixer', 4 + i) for i in range(3)] == [0, 0, 0], f'{name}: three switches'); f.locator('#presets button').nth(1).click(); pg.wait_for_timeout(200); say(get('preset') == 1 and get('mixer', 2) == 15, f'{name}: preset'); f.locator('#lock').click(); pg.wait_for_timeout(700); say(get('heat') > 0, f'{name}: fire locked'); f.locator('#tab0').click(); pg.wait_for_timeout(300); say(get('touch') == 0, f'{name}: and let go')
    tap('#show'); t = f.locator('#text').input_value(); say('PLAZMAGOLYÓ 3' in t and t.count(',') == 17, f'{name}: {t}'); pg.screenshot(path=f'{out}/{name}-3.png'); tap('#close')
    over = f.evaluate("() => [...document.querySelectorAll('main button')].filter((b) => b.scrollWidth > b.clientWidth + 1 || b.getBoundingClientRect().right > innerWidth || b.getBoundingClientRect().bottom > innerHeight + 1).map((b) => b.id || b.textContent)"); say(not over and not errs, f'{name}: everything fits {over}, errors {errs}')
    if not path: pg.reload(); pg.wait_for_timeout(1500); tap('#go'); pg.wait_for_timeout(500); say([get('favourite', i) for i in range(12)] == [1 + i % 3 for i in range(12)] and get('preset') == 1 and get('own_level', 5) != 8, f'{name}: the marks are still there after loading it again')
    b.close()
with sync_playwright() as p:
    run(p, 'phone', {'width': 390, 'height': 740}); run(p, 'csp', {'width': 390, 'height': 664}, 'frame'); run(p, 'side', {'width': 844, 'height': 390}); run(p, 'desk', {'width': 1200, 'height': 850}, touch=False)
sys.exit(bool(bad))
