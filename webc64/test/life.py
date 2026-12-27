"""Pause, background, interruption of the sound, mute, restart: life.py PAGE.html"""
import sys; sys.argv += ['/tmp/life']; exec(open(__file__.replace('life.py', 'page.py')).read().split('with sync_playwright')[0])
with sync_playwright() as p:
    b = p.chromium.launch(args=['--autoplay-policy=user-gesture-required']); pg = b.new_page(viewport={'width': 1000, 'height': 700}); errs = []; pg.on('pageerror', lambda e: errs.append(str(e))); pg.goto(URL); f = pg.frames[1]
    wait(pg, f, '() => window.c64 !== undefined'); S = lambda s: print('%-34s' % s, f.evaluate("() => ({ running: c64.running, frames: c64.stats.frames, ctx: c64.sound.ctx && c64.sound.ctx.state, cover: !document.getElementById('cover').hidden && document.getElementById('go').textContent, gain: c64.sound.volume && +c64.sound.volume.gain.value.toFixed(2) })"))
    S('before'); f.locator('#go').click(); pg.wait_for_timeout(700); S('started')
    f.evaluate("() => { Object.defineProperty(document, 'hidden', { get: () => window.__h, configurable: true }); window.__h = true; document.dispatchEvent(new Event('visibilitychange')); }"); pg.wait_for_timeout(400); S('in the background'); pg.wait_for_timeout(400); S('... still')
    f.evaluate("() => { window.__h = false; document.dispatchEvent(new Event('visibilitychange')); }"); pg.wait_for_timeout(300); S('back, waits for a tap'); f.locator('#go').click(); pg.wait_for_timeout(500); S('goes on')
    f.evaluate("() => { const c = c64.sound.ctx; window.__r = c.resume; c.resume = () => Promise.reject(new Error('interrupted')); c.suspend(); }"); pg.wait_for_timeout(2500); S('sound taken away')
    f.evaluate("() => { c64.sound.ctx.resume = window.__r; }"); f.locator('#go').click(); pg.wait_for_timeout(500); S('after the tap')
    f.locator('#sound').click(); S('muted'); pg.keyboard.press('Space'); S('space does not unmute'); f.locator('#sound').click(); S('sound on'); f.locator('#again').click(); pg.wait_for_timeout(300); S('restarted'); f.locator('#pause').click(); S('paused'); f.locator('#pause').click(); pg.wait_for_timeout(200); S('goes on'); print('errors', errs); b.close()
