#!/usr/bin/env python3
"""The page with the weapons' sounds in Chromium at the size of a phone: every button, sound, the list, a page without WebAssembly and storage.   python3 test/soundpage.py build/hangok.html PICTURES"""
import http.server, json, os, sys, threading
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))) + '/tools/sounds'); import table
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
    for s, v, want in (('#tune', 'song', 2), ('#lang', 'language', None), ('#prev', 'line', 4), ('#next', 'line', 5)): tap(s); say(get(v) == want if want is not None else get(v) > 0, f'{name}: {s}')
    pg.screenshot(path=f'{out}/{name}-2.png'); tap('#lang'); tap('#all'); say(get('all_on') == 1, f'{name}: all in turn'); 
    pg.screenshot(path=f'{out}/{name}-2.png') if False else None; tap('#tab1'); pg.wait_for_timeout(200)
    for i, (v, to) in enumerate(((15, 5), (15, 9), (15, 3), (4, 1), (16, 12))):              # drag the thumb of every slider
        f.locator('#mixer input').nth(i).evaluate('(e) => e.scrollIntoView({ block: "center" })'); r = f.locator('#mixer input').nth(i).bounding_box(); now = get('mixer', i) if i < 4 else get('own_level', get('line')); x = lambda n: r['x'] + 15 + (r['width'] - 30) * n / v; y = r['y'] + r['height'] / 2; pg.mouse.move(x(now), y); pg.mouse.down(); pg.mouse.move(x((now + to) / 2), y); pg.mouse.move(x(to), y); pg.mouse.up(); pg.wait_for_timeout(250)
        got = get('mixer', i) if i < 4 else get('own_level', get('line')); say(abs(got - to) <= (0 if v < 5 else 1), f'{name}: slider {i} to {to}: {got}')
    pg.screenshot(path=f'{out}/{name}-4.png'); over = f.evaluate("() => [...document.querySelectorAll('#mixer *')].filter((b) => b.getBoundingClientRect().right > innerWidth + 1 || b.scrollWidth > b.clientWidth + 2 && b.tagName === 'BUTTON').map((b) => b.textContent)"); say(not over, f'{name}: the mixer fits {over}')
    for i in range(3): f.locator('#mixer .row >> nth=1').locator('button').nth(i).click(); pg.wait_for_timeout(150)
    say([get('mixer', 4 + i) for i in range(3)] == [0, 0, 0], f'{name}: three switches'); f.locator('#presets button').nth(1).click(); pg.wait_for_timeout(200); say(get('preset') == 1 and get('mixer', 2) == 15, f'{name}: preset'); f.locator('#lock').click(); pg.wait_for_timeout(700); say(get('heat') > 0, f'{name}: fire locked')
    f.locator('#lock').click(); part = lambda i, k: (f.locator(f'#parts > div:nth-child({i + 1}) button').nth(k).click(), pg.wait_for_timeout(1000)); wide = lambda: f.evaluate("() => [...document.querySelectorAll('.bar i')].map((e) => +/[\\d.]+/.exec(e.style.transform)[0])"); v = []
    pg.wait_for_timeout(900); v.append(f.evaluate(LEVEL)); [part(i, 1) for i in range(4)]; v.append(f.evaluate(LEVEL)); part(0, 0); v.append(f.evaluate(LEVEL)); part(0, 0); w = wide(); say(v[1] < .1 * v[0] and v[2] > .1 * v[0] and v[2] < v[0] and w[0] > .2 and w[2] > .2, f'{name}: everything {v[0]:.3f}, all parts muted {v[1]:.4f}, only the melody {v[2]:.3f}; meters {w}')
    was = [get('mixer', i) for i in range(7)] + [get('own_level', i) for i in range(12)]; f.locator('#a').click(); pg.wait_for_timeout(300); a = get('compare'), 0; f.locator('#b').click(); pg.wait_for_timeout(300); f.locator('#loop').click(); pg.wait_for_timeout(200); on = get('looping'); f.locator('#next').click(); pg.wait_for_timeout(200); f.locator('#prev').click(); pg.wait_for_timeout(200); f.locator('#tune').click(); pg.wait_for_timeout(300); [(f.locator('#tune').click(), pg.wait_for_timeout(200)) for _ in range(3)]
    say(a[0] == 1 and get('compare') == 0 and on == 1 and was == [get('mixer', i) for i in range(7)] + [get('own_level', i) for i in range(12)], f'{name}: A and B, loop; the setting stays when weapon and tune change'); f.evaluate('() => { scrollTo(0, 0); document.querySelector("main").scrollTop = 0; }'); pg.wait_for_timeout(100); pg.screenshot(path=f'{out}/{name}-5.png')
    f.locator('#mixer input').nth(0).evaluate('(e) => { e.value = 0; e.oninput(); }'); pg.wait_for_timeout(300); say(f.evaluate("() => [...document.querySelectorAll('#mixer label')].map((e) => e.className)")[1] == 'off', f'{name}: chords without music: shown as without effect'); f.locator('#presets button').nth(1).click(); pg.wait_for_timeout(200)
    f.locator('#tab0').click(); pg.wait_for_timeout(300); say(get('touch') == 0 and get('looping') == 0, f'{name}: and let go')
    tap('#show'); t = f.locator('#text').input_value().split('\n'); j = json.loads(t[1]); out_, options = table.game(t[1]); say('PLAZMAGOLYÓ 3' in t[0] and t[0].count(',') == 17 and sorted(j['versions']) == sorted(table.WEAPONS) and j['shot'] == 15 and out_.count('ws_') == 14, f'{name}: {t[0]} {t[1]}'); pg.screenshot(path=f'{out}/{name}-3.png'); tap('#close')
    over = f.evaluate("() => [...document.querySelectorAll('main button')].filter((b) => b.scrollWidth > b.clientWidth + 1 || b.getBoundingClientRect().right > innerWidth).map((b) => b.id || b.textContent)"); say(not over and not errs, f'{name}: everything fits {over}, errors {errs}')
    if not path: pg.reload(); pg.wait_for_timeout(1500); tap('#go'); pg.wait_for_timeout(500); say([get('favourite', i) for i in range(12)] == [1 + i % 3 for i in range(12)] and get('preset') == 1 and get('own_level', 5) != 8, f'{name}: the marks are still there after loading it again')
    b.close()
with sync_playwright() as p:
    run(p, 'phone', {'width': 390, 'height': 740}); run(p, 'csp', {'width': 390, 'height': 664}, 'frame'); run(p, 'side', {'width': 844, 'height': 390}); run(p, 'desk', {'width': 1200, 'height': 850}, touch=False)
sys.exit(bool(bad))
