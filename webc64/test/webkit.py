"""Runs the page in WebKitGTK (Ubuntu package webkit2gtk-driver), Safari's engine: webkit.py PAGE.html OUT.png [csp]"""
import sys, os, json, time, base64, subprocess, threading, http.server, urllib.request
page, out, csp = os.path.abspath(sys.argv[1]), sys.argv[2], 'csp' in sys.argv
POLICY = "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; worker-src blob:; connect-src 'none'"
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self):
        self.send_response(200); self.send_header('Content-Type', 'text/html; charset=utf-8')
        if csp: self.send_header('Content-Security-Policy', POLICY)
        self.end_headers(); self.wfile.write(open(page, 'rb').read())
srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), H); threading.Thread(target=srv.serve_forever, daemon=True).start()
r, w = os.pipe(); xv = subprocess.Popen(['Xvfb', '-displayfd', str(w), '-screen', '0', '1000x900x24', '-nolisten', 'tcp'], pass_fds=[w], stderr=subprocess.DEVNULL); os.close(w); disp = ':' + os.read(r, 9).decode().strip()
env = {k: x for k, x in os.environ.items() if 'proxy' not in k.lower()}; env.update(DISPLAY=disp, GDK_BACKEND='x11', NO_AT_BRIDGE='1', LIBGL_ALWAYS_SOFTWARE='1')
drv = subprocess.Popen(['WebKitWebDriver', '--port=4555'], env=env, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL); time.sleep(1.5)
opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
def call(m, path, body=None):
    q = urllib.request.Request('http://127.0.0.1:4555' + path, method=m, data=None if body is None else json.dumps(body).encode(), headers={'Content-Type': 'application/json'})
    try: return json.load(opener.open(q, timeout=60))['value']
    except urllib.error.HTTPError as e: raise RuntimeError(e.read().decode()[:400])
try:
    s = call('POST', '/session', {'capabilities': {'alwaysMatch': {'webkitgtk:browserOptions': {'binary': '/usr/lib/x86_64-linux-gnu/webkit2gtk-4.1/MiniBrowser', 'args': ['--automation']}}}})
    S = '/session/' + s['sessionId']; print(s['capabilities']['browserName'], s['capabilities']['browserVersion']); js = lambda c, *a: call('POST', S + '/execute/sync', {'script': c, 'args': list(a)})
    call('POST', S + '/url', {'url': 'http://127.0.0.1:%d/' % srv.server_port}); t = time.time()
    while not js("return !!window.c64 || document.getElementById('note').hidden === false") and time.time() - t < 40: time.sleep(.2)
    print('loaded in %.1f s' % (time.time() - t), js("return window.c64 ? window.c64.engine : document.getElementById('note').textContent"), js('return navigator.userAgent'))
    el = call('POST', S + '/element', {'using': 'css selector', 'value': '#go'}); call('POST', S + '/element/%s/click' % list(el.values())[0], {}); time.sleep(3)
    def key(t, v): call('POST', S + '/actions', {'actions': [{'type': 'key', 'id': 'k', 'actions': [{'type': t, 'value': v}]}]})
    for v in (' ', ' '): key('keyDown', v); time.sleep(.15); key('keyUp', v); time.sleep(1.5)
    key('keyDown', '\ue014'); time.sleep(.4); print('keys', js('return window.c64.pads.keys')); key('keyUp', '\ue014')
    a = js('const c = window.c64; return {...c.stats, t: performance.now()}'); time.sleep(5)
    b = js('const c = window.c64; return {...c.stats, t: performance.now(), audio: c.sound.kind, ctx: c.sound.ctx && c.sound.ctx.state, rate: c.sound.ctx && c.sound.ctx.sampleRate, state: c.sound.state, running: c.running}')
    n = b['frames'] - a['frames']; print('fps %.2f, ms per frame %.2f' % (n / (b['t'] - a['t']) * 1000, (b['ms'] - a['ms']) / max(n, 1)), {k: b[k] for k in ('audio', 'ctx', 'rate', 'state', 'running')})
    open(out, 'wb').write(base64.b64decode(call('GET', S + '/screenshot')))
    try:                                         # two fingers: stick and fire are independent
        W, HH = js('return [innerWidth, innerHeight]'); mk = lambda i, acts: {'type': 'pointer', 'id': i, 'parameters': {'pointerType': 'touch'}, 'actions': acts}
        js("document.body.classList.remove('notouch'); dispatchEvent(new Event('resize'))")
        js("window.__ev = []; for (const n of ['pointerdown', 'pointerup']) addEventListener(n, (e) => __ev.push([n, e.pointerId, e.pointerType, Math.round(e.clientX)]), true)")
        P = lambda x, y: {'type': 'pointerMove', 'duration': 0, 'x': int(x), 'y': int(y)}; D, U, Z = {'type': 'pointerDown', 'button': 0}, {'type': 'pointerUp', 'button': 0}, {'type': 'pause', 'duration': 50}
        call('POST', S + '/actions', {'actions': [mk('a', [P(W * .25, HH * .6), D, P(W * .25 - 40, HH * .6), Z]), mk('b', [P(W * .75, HH * .6), Z, Z, D])]}); print('touch', js('return window.c64.pads.touch'))
        call('POST', S + '/actions', {'actions': [mk('a', [U]), mk('b', [Z])]}); print('after the stick is let go', js('return window.c64.pads.touch'), js('return __ev'))
    except RuntimeError as e: print('touch actions:', str(e)[:200])
    call('DELETE', S)
finally: drv.terminate(); xv.terminate()
