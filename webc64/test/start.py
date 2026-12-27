"""From the language menu to the game, with pictures of the loading: start.py PAGE.html OUTDIR"""
import http.server, threading, sys, os
from playwright.sync_api import sync_playwright
from PIL import Image
page, out = sys.argv[1], sys.argv[2]; os.makedirs(out, exist_ok=True)
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self): self.send_response(200); self.send_header('Content-Type', 'text/html; charset=utf-8'); self.end_headers(); self.wfile.write(open(page, 'rb').read())
s = http.server.ThreadingHTTPServer(('127.0.0.1', 0), H); threading.Thread(target=s.serve_forever, daemon=True).start()
with sync_playwright() as p:
    b = p.chromium.launch(); cx = b.new_context(viewport={'width': 844, 'height': 390}, has_touch=True, is_mobile=True); pg = cx.new_page(); errors = []; pics = []
    pg.on('pageerror', lambda e: errors.append(str(e)))
    pg.goto('http://127.0.0.1:%d/' % s.server_port); pg.wait_for_function('window.c64 !== undefined')
    g = pg.locator('#go').bounding_box(); pg.touchscreen.tap(g['x'] + g['width'] / 2, g['y'] + g['height'] / 2)
    def shot(): pics.append(pg.screenshot(path='%s/s%d.png' % (out, len(pics))) and '%s/s%d.png' % (out, len(pics)))
    def fire(ms=150): pg.keyboard.down('Space'); pg.wait_for_timeout(ms); pg.keyboard.up('Space')
    pg.wait_for_timeout(2500); shot(); fire()
    for k in range(10): pg.wait_for_timeout(20 if k < 4 else 350); shot()
    pg.wait_for_timeout(5000); shot(); fire(); pg.wait_for_timeout(1500); shot(); fire(); pg.wait_for_timeout(8000)
    for k in range(4): d = 'ArrowDown' if k % 2 else 'ArrowUp'; pg.keyboard.down(d); fire(500); pg.keyboard.up(d)
    shot(); print(pg.evaluate('() => ({...window.c64.stats, engine: window.c64.engine, gaps: window.c64.sound.state.gaps})'), errors); b.close()
o = Image.new('RGB', (4 * 422, 4 * 195))
for i, f in enumerate(pics): o.paste(Image.open(f).convert('RGB').resize((422, 195)), (i % 4 * 422, i // 4 * 195))
o.save(out + '/all.png')
