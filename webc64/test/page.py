"""Plays the finished page in Chromium: page.py PAGE.html OUTDIR [csp] [throttle]"""
import sys, os, json, time, pathlib, threading, http.server, functools
from playwright.sync_api import sync_playwright
page, out = os.path.abspath(sys.argv[1]), sys.argv[2]; os.makedirs(out, exist_ok=True); csp = 'csp' in sys.argv
POLICY = "default-src 'none'; script-src 'unsafe-inline'%s; style-src 'unsafe-inline'; img-src data: blob:; media-src data: blob:; worker-src blob:; font-src data:; connect-src 'none'"
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self):
        self.send_response(200); self.send_header('Content-Type', 'text/html; charset=utf-8')
        if self.path.startswith('/frame'): self.end_headers(); self.wfile.write(b'<!DOCTYPE html><meta name=viewport content="width=device-width,initial-scale=1"><body style="margin:0"><iframe id=f src="/game" sandbox="allow-scripts" allow="autoplay; fullscreen; gamepad" style="border:0;position:fixed;inset:0;width:100%;height:100%"></iframe>'); return
        if csp: self.send_header('Content-Security-Policy', POLICY % (' blob:' if 'blob' in sys.argv else " 'wasm-unsafe-eval'" if 'wasm' in sys.argv else ''))
        self.end_headers(); self.wfile.write(open(page, 'rb').read())
srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), H); threading.Thread(target=srv.serve_forever, daemon=True).start(); URL = 'http://127.0.0.1:%d/frame' % srv.server_port
class Fingers:
    """Several touches at once, through the DevTools protocol."""
    def __init__(self, cdp): self.c, self.p = cdp, {}
    def send(self, t): self.c.send('Input.dispatchTouchEvent', {'type': t, 'touchPoints': [{'x': x, 'y': y, 'id': i} for i, (x, y) in self.p.items()]})
    def down(self, i, x, y): self.p[i] = (x, y); self.send('touchStart')
    def move(self, i, x, y): self.p[i] = (x, y); self.send('touchMove')
    def up(self, i): self.p.pop(i); self.send('touchStart' if self.p else 'touchEnd')
TAP = """() => { const s = window.c64.sound, c = s.ctx, a = window.__an = c.createAnalyser(); a.fftSize = 32768; s.volume.connect(a); }"""
def level(f): return f.evaluate("() => { const a = window.__an, d = new Float32Array(a.fftSize); a.getFloatTimeDomainData(d); let s = 0, p = 0, z = 0; for (const x of d) { s += x * x; p = Math.max(p, Math.abs(x)); if (x === 0) z++; } return { rms: Math.sqrt(s / d.length), peak: p, zeros: z }; }")
def wait(pg, f, what):                            # no wait_for_function: it needs eval, which the policy forbids
    for _ in range(600):
        if f.evaluate(what): return
        pg.wait_for_timeout(100)
    raise TimeoutError(what)
def run(p, name, size, touch, throttle=1):
    b = p.chromium.launch(args=['--autoplay-policy=user-gesture-required']); cx = b.new_context(viewport=size, has_touch=touch, is_mobile=touch, device_scale_factor=3 if touch else 1); pg = cx.new_page(); errs = []
    pg.on('pageerror', lambda e: errs.append(str(e))); pg.on('console', lambda m: errs.append(m.text) if m.type == 'error' else None)
    pg.goto(URL); f = pg.frames[1]; t0 = time.time(); cdp = cx.new_cdp_session(pg)
    if throttle > 1: cdp.send('Emulation.setCPUThrottlingRate', {'rate': throttle})
    wait(pg, f, "() => window.c64 !== undefined"); t_load = time.time() - t0; pg.screenshot(path='%s/%s-0.png' % (out, name))
    go = f.locator('#go').bounding_box(); x, y = go['x'] + go['width'] / 2, go['y'] + go['height'] / 2
    pg.touchscreen.tap(x, y) if touch else pg.mouse.click(x, y); wait(pg, f, "() => window.c64.running"); f.evaluate(TAP); pg.wait_for_timeout(2500); lv = level(f)
    W, H = size['width'], size['height']; bits = lambda: pg.wait_for_timeout(60) or f.evaluate("() => window.c64.pads.touch"); res = {}
    pg.screenshot(path='%s/%s-1.png' % (out, name))
    if touch:
        # DevTools can lift only all touches at once, so the second finger is the mouse here: also a pointer of its own
        t = Fingers(cdp); X, Y, FX = W * .25, H * .7, W * .8; m = pg.mouse; b_ = f.locator('#fire').bounding_box(); m.move(b_['x'] + b_['width'] / 2, b_['y'] + b_['height'] / 2)          # (the mouse counts on the button only)
        def tap(ms=150): m.down(); pg.wait_for_timeout(ms); m.up(); pg.wait_for_timeout(200)
        pg.wait_for_timeout(500); tap(); pg.wait_for_timeout(6000); pg.screenshot(path='%s/%s-2.png' % (out, name)); tap(); pg.wait_for_timeout(2500); tap(); pg.wait_for_timeout(2500); lv = level(f)
        t.down(1, X, Y); t.move(1, X, Y + 40); res['down'] = bits(); t.move(1, X - 60, Y); res['left'] = bits(); m.down(); res['left+fire'] = bits(); t.move(1, X + 40, Y - 60); res['up right+fire'] = bits(); m.up(); res['fire up'] = bits(); m.down(); t.up(1); res['stick up, fire held'] = bits()
        m.up(); res['none'] = bits(); t.down(1, X, Y); t.down(2, FX, Y); t.move(1, X + 50, Y); res['two fingers'] = bits(); t.up(2); t.up(1) if 1 in t.p else None
        t.down(1, X, Y)
        for k in range(24): t.move(1, X + 40 * ((k // 3) % 3 - 1), Y + 40 * ((k // 5) % 3 - 1)); m.down(); pg.wait_for_timeout(110); m.up(); pg.wait_for_timeout(110)
        t.up(1)
    else:
        for k, ms in (('Space', 150), ('ArrowDown', 100), ('ArrowUp', 100), ('Space', 150), ('Space', 150)): pg.wait_for_timeout(1500 if k != 'ArrowDown' else 6000); pg.keyboard.down(k); pg.wait_for_timeout(ms); pg.keyboard.up(k)
        for k in range(12): d = ['ArrowRight', 'ArrowUp', 'KeyA', 'KeyS'][k % 4]; pg.keyboard.down(d); pg.keyboard.down('Space'); pg.wait_for_timeout(300); pg.keyboard.up('Space'); pg.keyboard.up(d); pg.wait_for_timeout(100)
    pg.screenshot(path='%s/%s-3.png' % (out, name)); a = f.evaluate("() => ({...window.c64.stats, gaps: window.c64.sound.state.gaps, t: performance.now()})"); g0 = a['gaps']; pg.wait_for_timeout(6000)
    z = f.evaluate("() => ({...window.c64.stats, gaps: window.c64.sound.state.gaps, have: window.c64.sound.state.have / window.c64.sound.ctx.sampleRate * 1000, target: window.c64.sound.target / window.c64.sound.ctx.sampleRate * 1000, t: performance.now(), engine: window.c64.engine, audio: window.c64.sound.kind, base: window.c64.sound.ctx.baseLatency * 1000})"); n = z['frames'] - a['frames']; lv2 = level(f)
    if not f.locator('#pause').is_visible(): f.locator('#more').click()          # (on its side the bar opens with a button)
    f.locator('#pause').click(); pg.wait_for_timeout(300); pg.screenshot(path='%s/%s-4.png' % (out, name)); paused = f.evaluate("() => window.c64.running")
    print(json.dumps({'page': name, 'engine': z['engine'], 'audio': z['audio'], 'throttle': throttle, 'load_s': round(t_load, 2), 'ms_per_frame': round((z['ms'] - a['ms']) / n, 3), 'draw_ms': round((z['draw'] - a['draw']) / max(1, z['draws'] - a['draws']), 2), 'fps': round(n / (z['t'] - a['t']) * 1000, 2), 'sound': [lv, lv2], 'gaps_start': g0, 'gaps_6s': z['gaps'] - g0,
      'queue_ms': round(z['have']), 'target_ms': round(z['target']), 'base_ms': z['base'], 'touch': res, 'paused': not paused, 'errors': errs[:4]})); b.close()
with sync_playwright() as p:
    th = int(next((a[1:] for a in sys.argv if a[0] == 'x' and a[1:].isdigit()), 1)); which = next((a[5:] for a in sys.argv if a.startswith('only=')), '')
    for name, size, touch in (('portrait', {'width': 390, 'height': 760}, True), ('landscape', {'width': 844, 'height': 390}, True), ('desktop', {'width': 1280, 'height': 800}, False)):
        if which in name: run(p, name, size, touch, th)
