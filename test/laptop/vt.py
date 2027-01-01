"""x64sc 3.10 (Windows, eredeti ROM-ok) vezerlese a binaris monitoron at. A test/vicetools/play.py alapjan.
Minden, amit a VICE ir, a ZS_WORK/run/<nev> mappaba kerul (APPDATA is oda mutat)."""
import ctypes, os, shutil, socket, struct, subprocess, sys, time, zlib
sys.stdout.reconfigure(encoding='utf-8', errors='replace')
from utak import *
RUN = WORK + '/run'
EXE = exe('x64sc')
CPF, HZ = 19656, 985248
UP, DOWN, LEFT, RIGHT, FIRE = 1, 2, 4, 8, 16
KEYS = {n: (pa, pb) for pa, row in enumerate((
    "del return crsr_right f7 f1 f3 f5 crsr_down", "3 w a 4 z s e lshift", "5 r d 6 c f t x", "7 y g 8 b h u v",
    "9 i j 0 m k o n", "+ p l - . : @ ,", "pound * ; home rshift = up_arrow /", "1 left_arrow ctrl 2 space cbm q stop"))
    for pb, n in enumerate(row.split())}


class ViceError(RuntimeError): pass


class Vice:
    def __init__(self, name, args, warp=True, ports=(37, 37), console=False, text=False):
        self.dir = os.path.join(RUN, name)
        shutil.rmtree(self.dir, ignore_errors=True); os.makedirs(self.dir + '/appdata')
        with socket.socket() as s:
            s.bind(('127.0.0.1', 0)); port = s.getsockname()[1]
        with socket.socket() as s2: s2.bind(('127.0.0.1', 0)); tport = s2.getsockname()[1]
        self.tport, self.ts = tport, None
        env = dict(os.environ, APPDATA=self.dir + '\\appdata', LOCALAPPDATA=self.dir + '\\appdata')
        cmd = [EXE, '-default', '-pal', '-VICIImodel', '6569', '-sidenginemodel', '256', '-seed', '1',
               '-raminitrandomchance', '0', '-raminitstartrandom', '0', '+autostart-delay-random', '-VICIIfilter', '0',
               '-VICIIborders', '0', '-jamaction', '2', '-controlport1device', str(ports[0]), '-controlport2device', str(ports[1]),
               '-logfile', self.dir + '/vice.log', '-sounddev', 'dummy', '-soundwarpmode', '0', '-warp' if warp else '+warp',
               '-binarymonitor', '-binarymonitoraddress', 'ip4://127.0.0.1:%d' % port,
               *(['-remotemonitor', '-remotemonitoraddress', 'ip4://127.0.0.1:%d' % tport] if text else [])] + (['-console'] if console else ['-minimized']) + list(args)
        si = subprocess.STARTUPINFO(); si.dwFlags = subprocess.STARTF_USESHOWWINDOW; si.wShowWindow = 7
        self.log = open(self.dir + '/stdout.log', 'wb')
        self.p = subprocess.Popen(cmd, cwd=self.dir, env=env, stdout=self.log, stderr=subprocess.STDOUT, startupinfo=si,
                                  creationflags=subprocess.BELOW_NORMAL_PRIORITY_CLASS)
        self.buf, self.req, self.frame, self.sticks = b'', 0, 0, {i + 1: 0 for i in (0, 1) if ports[i] == 37}
        t0 = time.time()
        while True:
            try: self.s = socket.create_connection(('127.0.0.1', port), 1); break
            except OSError:
                if self.p.poll() is not None or time.time() - t0 > 40: self.close(); raise ViceError('nem indult el: %s' % self.dir)
                time.sleep(.05)
        self.s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        self.cmd(0x81)
        # a VICE induláskor magas prioritásra állítja magát: vissza a háttérbe (ZS_PRIO=idle: még lejjebb)
        ctypes.windll.kernel32.SetPriorityClass(ctypes.c_void_p(int(self.p._handle)), 0x40 if os.environ.get('ZS_PRIO') == 'idle' else 0x4000)
        self.regn = {}; d = self.cmd(0x83, b'\0'); p = 2
        for _ in range(struct.unpack('<H', d[:2])[0]): n = d[p]; self.regn[d[p + 1]] = d[p + 4:p + 4 + d[p + 3]].decode(); p += n + 1
        self.banks = {}; d = self.cmd(0x82); p = 2
        for _ in range(struct.unpack('<H', d[:2])[0]): n = d[p]; self.banks[d[p + 4:p + 4 + d[p + 3]].decode()] = d[p + 1] | d[p + 2] << 8; p += n + 1
        for i in (0, 1):
            if ports[i] == 37: self.joy(0, i + 1)
        self.cp = self.checkpoint(0, 0xffff)
        self.adv(288, 311)

    # --- protokoll ---
    def send(self, c, body=b''):
        self.req += 1; self.s.sendall(struct.pack('<BBIIB', 2, 2, len(body), self.req, c) + body); return self.req
    def recv(self, n):
        self.s.settimeout(300)
        while len(self.buf) < n:
            d = self.s.recv(1 << 18)
            if not d: raise ViceError('a VICE bontotta a kapcsolatot')
            self.buf += d
        d, self.buf = self.buf[:n], self.buf[n:]; return d
    def packet(self):
        h = self.recv(12); _, _, n, typ, err, rid = struct.unpack('<BBIBBI', h); return typ, err, rid, self.recv(n)
    def cmd(self, c, body=b''):
        rid = self.send(c, body)
        while True:
            typ, err, r, d = self.packet()
            if r == rid:
                if err: raise ViceError('monitor %02x hiba %02x' % (c, err))
                return d
    def resume(self):
        self.send(0xaa); res = hit = False
        while True:
            typ, err, r, d = self.packet()
            if typ == 0x63: res = True
            elif typ == 0x11 and r == 0xffffffff: hit = True
            elif typ == 0x62 and res:
                self.pc = struct.unpack('<H', d[:2])[0]
                if not hit: raise ViceError('JAM $%04x, kepkocka %d' % (self.pc, self.frame))
                return
    def checkpoint(self, a, b): return struct.unpack('<I', self.cmd(0x12, struct.pack('<HHBBBBB', a, b, 1, 1, 4, 0, 0))[:4])[0]
    def cond(self, cp, t): t = t.encode(); self.cmd(0x22, struct.pack('<IB', cp, len(t)) + t)
    def adv(self, lo, hi): self.cond(self.cp, '(RL >= $%x) && (RL <= $%x)' % (lo, hi)); self.resume()
    def run(self, n=1):
        for _ in range(n): self.adv(100, 200); self.adv(288, 311); self.frame += 1

    # --- allapot ---
    def mem(self, a, n=1, bank='ram', space=0):
        d = self.cmd(1, struct.pack('<BHHBH', 0, a, a + n - 1, space, self.banks[bank] if not space else 0)); return d[2:2 + n]
    def byte(self, a, bank='ram'): return self.mem(a, 1, bank)[0]
    def poke(self, a, data, bank='ram'):
        data = bytes([data]) if isinstance(data, int) else bytes(data)
        self.cmd(2, struct.pack('<BHHBH', 1, a, a + len(data) - 1, 0, self.banks[bank]) + data)
    def regs(self, space=0):
        d = self.cmd(0x31, bytes([space])); o = {}; p = 2
        for _ in range(struct.unpack('<H', d[:2])[0]): o[self.regn.get(d[p + 1], d[p + 1])] = d[p + 2] | d[p + 3] << 8; p += d[p] + 1
        return o
    def dump(self, path, disks=0): b = path.encode(); self.cmd(0x41, struct.pack('<BBB', 0, disks, len(b)) + b)
    def undump(self, path): b = path.encode(); self.cmd(0x42, struct.pack('<B', len(b)) + b)
    def res(self, name): d = self.cmd(0x51, bytes([len(name)]) + name.encode()); return d[2:2 + d[1]] if d[0] == 0 else int.from_bytes(d[2:2 + d[1]], 'little')
    def autostart(self, path, run=1): b = path.encode(); self.cmd(0xdd, struct.pack('<BHB', run, 0, len(b)) + b)

    def mon(self, line, wait=.4):
        """Egy sor a szoveges monitornak (attach, detach: ezt a binaris nem tudja). -> a valasz"""
        with socket.create_connection(('127.0.0.1', self.tport), 5) as t:
            t.settimeout(wait); t.sendall(line.encode() + b'\n'); o = b''
            try:
                while True:
                    d = t.recv(4096)
                    if not d: break
                    o += d
            except socket.timeout: pass
        self.cmd(0x81)
        return o.decode('latin1')

    # --- bemenet ---
    def joy(self, bits, port=2):
        self.sticks[port] = bits; self.cmd(0xa2, struct.pack('<HH', port - 1, 0xff ^ bits))
    def tap(self, bits, hold=4, gap=8, port=2): self.joy(bits, port); self.run(hold); self.joy(0, port); self.run(gap)

    def key(self, *names):
        """Pontosan ezek a billentyuk vannak lenyomva (a matrixban), a kovetkezo hivasig."""
        rows, cols = [0] * 16, [0] * 8
        for n in names: a, b = KEYS[n]; rows[a] |= 1 << b; cols[b] |= 1 << a
        f = self.dir + '/key.vsf'; self.dump(f); b = bytearray(open(f, 'rb').read()); p = b.rindex(b'KEYBOARD\0') + 22
        b[p:p + 96] = struct.pack('<24I', *rows, *cols); open(f, 'wb').write(b); self.undump(f)
        for p, j in list(self.sticks.items()): self.joy(j, p)       # a visszatoltes utan a portok 'mind lenyomva' allnanak
    def ktap(self, *names, hold=4, gap=8): self.key(*names); self.run(hold); self.key(); self.run(gap)

    # --- kep ---
    def pixels(self):
        d = self.cmd(0x84, b'\1\0'); hl, dw, dh, ox, oy, iw, ih, bpp = struct.unpack('<IHHHHHHB', d[:17]); b = d[4 + hl + 4:]
        x0, y0, w, h = ox - 32, oy - 36, iw + 64, ih + 72
        return w, h, b''.join(b[(y0 + y) * dw + x0:(y0 + y) * dw + x0 + w] for y in range(h))
    def shot(self, path):
        if not hasattr(self, 'pal'):
            d = self.cmd(0x91, b'\1'); self.pal = []; p = 2
            for _ in range(struct.unpack('<H', d[:2])[0]): self.pal.append(d[p + 1:p + 4]); p += d[p] + 1
        w, h, px = self.pixels(); chunk = lambda t, b: struct.pack('>I', len(b)) + t + b + struct.pack('>I', zlib.crc32(t + b))
        rows = b''.join(b'\0' + px[y * w:(y + 1) * w] for y in range(h))
        with open(path, 'wb') as f:
            f.write(b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 3, 0, 0, 0)) + chunk(b'PLTE', b''.join(self.pal))
                    + chunk(b'IDAT', zlib.compress(rows, 6)) + chunk(b'IEND', b''))
    def close(self):
        try: self.send(0xbb)
        except Exception: pass
        try: self.p.wait(5)
        except Exception: self.p.kill(); self.p.wait()
        self.log.close()
    def __enter__(self): return self
    def __exit__(self, *a): self.close()


def disk(name, src='1-oldal.d64'):
    """Friss masolat a lemezrol minden probahoz"""
    d = WORK + '/lemez'; p = os.path.join(d, name); shutil.copyfile(os.path.join(PACK, src), p); return p
