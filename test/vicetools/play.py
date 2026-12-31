#!/usr/bin/env python3
"""Deterministic C64 runs in VICE 3.7.1 (x64sc, PAL) over the binary monitor.

Command line:  play.py PRG SCRIPT.json OUTDIR [--labels FILE] [--frames N]
As a module:   from play import Vice

Frame numbering: the program is stopped at its SYS address, then run up to the
first raster line >= 288 (just below the last visible line). That stop is
frame 0. Frame n is the same place n PAL frames (n * 19656 cycles) later.
A picture taken at frame n is the picture drawn during frame n, and input set
at frame n is on the port from there on, so the game sees it in frame n+1.
"""
import argparse
import ctypes
import json
import os
import re
import select
import shutil
import signal
import socket
import struct
import subprocess
import sys
import tempfile
import threading
import time
import zlib

ROMS = os.environ.get("C64_ROMS", "/home/claude/roms/open-roms/bin")
LINES, CYCLES_PER_LINE = 312, 63
CYCLES_PER_FRAME = LINES * CYCLES_PER_LINE      # 19656
CPU_HZ = 985248                                 # PAL
PAL_FPS = CPU_HZ / CYCLES_PER_FRAME             # 50.1246
STOP_LINE = 288                                 # first line below the picture
UP, DOWN, LEFT, RIGHT, FIRE = 1, 2, 4, 8, 16
JOY_NAMES = {"up": 1, "down": 2, "left": 4, "right": 8, "fire": 16,
             "u": 1, "d": 2, "l": 4, "r": 8, "f": 16}

# C64 keyboard matrix: name -> (CIA1 port A bit, port B bit)
KEYS = {name: (pa, pb) for pa, row in enumerate((
    "del return crsr_right f7 f1 f3 f5 crsr_down",
    "3 w a 4 z s e lshift",
    "5 r d 6 c f t x",
    "7 y g 8 b h u v",
    "9 i j 0 m k o n",
    "+ p l - . : @ ,",
    "pound * ; home rshift = up_arrow /",
    "1 left_arrow ctrl 2 space cbm q stop")) for pb, name in enumerate(row.split())}
# keyarr, rev_keyarr, latch_keyarr, latch_rev_keyarr in the x64sc process
KEY_BUILD_ID = "55e16eed7d907b097ba7c406d99ce2560f781d76"
KEY_OFFSETS = (0x38E560, 0x38E540, 0x4FCCE0, 0x4FCC80)

# binary monitor commands and unsolicited responses
C_MEM_GET, C_MEM_SET, C_CP_SET, C_CP_DEL, C_COND = 0x01, 0x02, 0x12, 0x13, 0x22
C_REGS, C_DUMP, C_RES_GET, C_RES_SET = 0x31, 0x41, 0x51, 0x52
C_PING, C_BANKS, C_REGNAMES, C_DISPLAY = 0x81, 0x82, 0x83, 0x84
C_PALETTE, C_JOY, C_EXIT, C_QUIT = 0x91, 0xA2, 0xAA, 0xBB
R_CHECKPOINT, R_STOPPED, R_RESUMED = 0x11, 0x62, 0x63
EVENT_ID = 0xFFFFFFFF


def _die_with_parent():
    """Child hook: no orphaned emulator when the Python process is killed."""
    ctypes.CDLL(None).prctl(1, signal.SIGKILL)          # PR_SET_PDEATHSIG


class ViceError(RuntimeError):
    pass


def joy_bits(v):
    """Accept 17, "up+fire", ["up", "fire"] or "" and return the port bits."""
    if isinstance(v, int):
        if not 0 <= v <= 31:
            raise ValueError("joystick bits must be 0..31: %r" % v)
        return v
    if isinstance(v, str):
        v = [p for p in re.split(r"[+,| ]+", v.lower()) if p]
    return sum({JOY_NAMES[p.lower()] for p in v})


def sys_address(prg):
    """Entry point from the BASIC line "SYS nnnn" at the start of the PRG."""
    with open(prg, "rb") as f:
        data = f.read(256)
    m = re.search(rb"\x9e[ (]*(\d+)", data[2:])
    if not m:
        raise ViceError("no BASIC SYS line in %s, give entry=" % prg)
    return int(m.group(1))


def load_labels(path):
    """ld65 -Ln format: al 00080D .name"""
    out = {}
    with open(path) as f:
        for line in f:
            p = line.split()
            if len(p) >= 3 and p[0] == "al":
                out[p[2].lstrip(".")] = int(p[1].split(":")[-1], 16) & 0xFFFF
    return out


def find_labels(prg):
    d, base = os.path.split(os.path.abspath(prg))
    for n in (os.path.splitext(base)[0] + ".lbl", base + ".lbl", "prg.lbl"):
        if os.path.exists(os.path.join(d, n)):
            return os.path.join(d, n)
    return None


def write_png(path, w, h, rgb):
    """Minimal PNG writer, so that the module needs no Pillow."""
    def chunk(tag, body):
        return (struct.pack(">I", len(body)) + tag + body +
                struct.pack(">I", zlib.crc32(tag + body)))
    rows = b"".join(b"\0" + rgb[y * w * 3:(y + 1) * w * 3] for y in range(h))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" +
                chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) +
                chunk(b"IDAT", zlib.compress(rows, 6)) + chunk(b"IEND", b""))


class StartError(ViceError):
    pass


class Vice:
    """One x64sc process, always stopped between calls."""

    # visible part used for pictures: 320x200 plus 32 pixels left/right and
    # 36 lines above/below = 384x272
    BORDER_X, BORDER_Y = 32, 36

    def __init__(self, prg, labels=None, entry=None, sound=True, raw_audio=None,
                 warp=True, joyport=2, sid=256, extra=(), timeout=300,
                 palette=None):
        self.prg = os.path.abspath(prg)         # (a .crt is a cartridge: entry = where the first stop is)
        if not os.path.exists(self.prg):
            raise FileNotFoundError(self.prg)
        self.labels = {}
        labels = labels or find_labels(self.prg)
        if labels:
            self.labels = load_labels(labels)
        self.entry = entry if entry is not None else sys_address(self.prg)
        self.timeout, self.joyport = timeout, joyport
        self.frame, self.pc, self._req = None, None, 0
        self._proc = self._xvfb = self._sock = None
        self._buf = b""
        self.raw_audio = raw_audio          # path of the 985248 Hz s16le file
        # palette: name of a VICE .vpl file ("colodore", "pepto-pal", ...)
        extra = list(extra)
        if palette:
            extra += ["-VICIIextpal", "-VICIIpalette", palette]
        for attempt in (1, 2, 3):
            self._dir = tempfile.mkdtemp(prefix="vicetools-")
            try:
                self._start(sound or raw_audio, warp, sid, extra)
                self.joy(0, 1)              # without this the ports read as all pressed
                self.joy(0, 2)
                break
            except BaseException as e:
                self.close()
                if attempt == 3 or not isinstance(e, StartError):
                    raise

    # ---- process -------------------------------------------------------
    def _start(self, sound, warp, sid, extra):
        # The signal follows the starting thread, so use it in the main one only.
        hook = (_die_with_parent if threading.current_thread() is threading.main_thread()
                else None)
        r, w = os.pipe()
        self._xvfb = subprocess.Popen(
            ["Xvfb", "-displayfd", str(w), "-screen", "0", "1024x768x24",
             "-nolisten", "tcp", "-r"], pass_fds=[w],
            preexec_fn=hook,
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        os.close(w)
        num = ""
        while not num.endswith("\n") and select.select([r], [], [], 20)[0]:
            part = os.read(r, 16).decode()
            if not part:
                break
            num += part
        os.close(r)
        num = num.strip()
        if not num:
            raise StartError("Xvfb did not start")
        self.display = ":" + num

        with socket.socket() as s:
            s.bind(("127.0.0.1", 0))
            port = s.getsockname()[1]
        env = dict(os.environ, DISPLAY=self.display, HOME=self._dir,
                   GDK_BACKEND="x11", NO_AT_BRIDGE="1",
                   GALLIUM_DRIVER="softpipe")   # cheapest for the unseen window
        env.pop("WAYLAND_DISPLAY", None)
        cmd = ["x64sc", "-default",
               "-kernal", ROMS + "/kernal_generic.rom",
               "-basic", ROMS + "/basic_generic.rom",
               "-chargen", ROMS + "/chargen_openroms.rom",
               "-pal", "-VICIImodel", "6569", "-seed", "1", "-raminitrandomchance", "0",
               "-raminitstartrandom", "0",
               "+autostart-delay-random", "-autostartprgmode", "1",
               "-VICIIfilter", "0", "-VICIIborders", "0", "-jamaction", "2",
               # 37 = the lines are held by the monitor. It also pulls down bits 5-7 of
               # its port, which no joystick does (in port 1: RUN/STOP held for good):
               # so port 1 has a plain joystick until a script uses it, see joy()
               "-controlport1device", "37" if self.joyport == 1 else "1", "-controlport2device", "37",
               "-sidenginemodel", str(sid), "-residsamp", "1" if self.raw_audio else "0",
               # not "dummy": with it VICE 3.7.1 never clocks the SID. In warp
               # mode only the header of this file is written.
               "-sounddev", "wav", "-soundarg", os.path.join(self._dir, "dev.wav"),
               "-soundrate", "44100",
               "-sound" if sound else "+sound",
               "-warp" if warp else "+warp",
               "-binarymonitor",
               "-binarymonitoraddress", "ip4://127.0.0.1:%d" % port]
        if self.raw_audio:
            cmd.append("-residrawoutput")
        self._log = open(os.path.join(self._dir, "vice.log"), "wb")
        # resid.raw is written to the current directory
        self._proc = subprocess.Popen(
            cmd + extra + ["-cartcrt" if self.prg.endswith(".crt") else "-autostart", self.prg], cwd=self._dir, env=env,
            preexec_fn=hook,
            stdout=self._log, stderr=subprocess.STDOUT)
        t0 = time.time()
        while True:
            try:
                self._sock = socket.create_connection(("127.0.0.1", port), 2)
                break
            except OSError:
                if self._proc.poll() is not None or time.time() - t0 > 30:
                    raise StartError("x64sc did not start:\n" + self.log(15))
                time.sleep(0.005)
        self._sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)

        # The first command stops the machine within the first frames of the
        # boot, long before the program is started.
        self._cmd(C_PING)
        self._regnames = self._reg_table()
        self._banks = self._bank_table()
        self.joy(0)
        if self.prg.endswith(".crt"):       # (it looks at both ports at once)
            self.joy(0, 3 - self.joyport)
        if self.raw_audio:
            # Any change of the SID output starts the raw file; do it here, at
            # a known clock, so that sample k belongs to clock _raw_clk + k.
            self._raw_clk = self.clock()
            self.poke(0xD418, 0x0F)
        self._run_to(None, self.entry, self.entry)
        self.entry_clock = self.clock() if self.raw_audio else None
        self._cp = self._checkpoint(0x0000, 0xFFFF)
        self._advance_to(STOP_LINE, LINES - 1)
        self.frame = 0

    def log(self, n=40):
        self._log.flush()
        with open(self._log.name, errors="replace") as f:
            return "".join(f.readlines()[-n:])

    def close(self):
        """Quit VICE; with raw_audio the sound file is complete afterwards."""
        if self._sock:
            try:
                self._send(C_QUIT)
                self._proc.wait(10)
            except Exception:
                pass
            self._sock.close()
            self._sock = None
        for p in (self._proc, self._xvfb):
            if p and p.poll() is None:
                p.terminate()
                try:
                    p.wait(5)
                except subprocess.TimeoutExpired:
                    p.kill()
                    p.wait()
        raw = os.path.join(self._dir, "resid.raw")
        if self.raw_audio and os.path.exists(raw):
            shutil.move(raw, self.raw_audio)
        if getattr(self, "_log", None):
            self._log.close()
        shutil.rmtree(self._dir, ignore_errors=True)

    def __enter__(self):
        return self

    def __exit__(self, *a):
        self.close()

    # ---- protocol ------------------------------------------------------
    def _send(self, cmd, body=b""):
        self._req += 1
        self._sock.sendall(struct.pack("<BBIIB", 2, 2, len(body), self._req, cmd) + body)
        return self._req

    def _recv(self, n, deadline):
        while len(self._buf) < n:
            self._sock.settimeout(max(0.01, deadline - time.time()))
            try:
                d = self._sock.recv(1 << 18)
            except socket.timeout:
                raise ViceError("no answer from VICE in %d s" % self.timeout)
            if not d:
                raise ViceError("VICE closed the connection:\n" + self.log(15))
            self._buf += d
        d, self._buf = self._buf[:n], self._buf[n:]
        return d

    def _packet(self, deadline):
        h = self._recv(12, deadline)
        _, _, blen, typ, err, rid = struct.unpack("<BBIBBI", h)
        return typ, err, rid, self._recv(blen, deadline)

    def _cmd(self, cmd, body=b""):
        rid, end = self._send(cmd, body), time.time() + self.timeout
        while True:
            typ, err, r, data = self._packet(end)
            if r == rid:
                if err:
                    raise ViceError("monitor command %02x failed, error %02x" % (cmd, err))
                return data

    def _resume(self):
        """Let the machine run until the next checkpoint."""
        rid, end = self._send(C_EXIT), time.time() + self.timeout
        resumed = hit = False
        while True:
            typ, err, r, data = self._packet(end)
            if typ == R_RESUMED:
                resumed = True
            elif typ == R_CHECKPOINT and r == EVENT_ID:
                hit = True
            elif typ == R_STOPPED and resumed:
                self.pc = struct.unpack("<H", data[:2])[0]
                if not hit:                 # -jamaction 2 enters the monitor
                    raise ViceError("the CPU stopped (JAM) at $%04x in frame %s" % (
                        self.pc, "0" if self.frame is None else self.frame + 1))
                return

    def _checkpoint(self, a, b, temporary=0):
        # stop, enabled, on exec
        d = self._cmd(C_CP_SET, struct.pack("<HHBBBBB", a, b, 1, 1, 4, temporary, 0))
        return struct.unpack("<I", d[:4])[0]

    def _condition(self, cp, text):
        t = text.encode()
        self._cmd(C_COND, struct.pack("<IB", cp, len(t)) + t)

    def _run_to(self, cond, a, b):
        cp = self._checkpoint(a, b)
        if cond:
            self._condition(cp, cond)
        self._resume()
        self._cmd(C_CP_DEL, struct.pack("<I", cp))

    def _advance_to(self, lo, hi):
        # numbers in monitor conditions are hexadecimal with a $
        self._condition(self._cp, "(RL >= $%x) && (RL <= $%x)" % (lo, hi))
        self._resume()

    # ---- running -------------------------------------------------------
    def run_frames(self, n=1):
        """Run n PAL frames, exact to the instruction that crosses line 288."""
        for _ in range(n):
            self._advance_to(100, 200)
            self._advance_to(STOP_LINE, LINES - 1)
            self.frame += 1
        return self.frame

    def run_to(self, frame):
        if frame < self.frame:
            raise ValueError("frame %d is in the past" % frame)
        return self.run_frames(frame - self.frame)

    def run_until(self, addr):
        """Run until the CPU executes addr (symbol or number). self.frame is
        not updated. ViceError if it is not reached in timeout seconds."""
        a = self.addr(addr)
        self._condition(self._cp, "RL == $fff")         # silence the frame stop
        self._run_to(None, a, a)

    # ---- machine state -------------------------------------------------
    def _reg_table(self):
        d, out, p = self._cmd(C_REGNAMES, b"\0"), {}, 2
        for _ in range(struct.unpack("<H", d[:2])[0]):
            size, rid, bits, nlen = d[p:p + 4]
            out[rid] = d[p + 4:p + 4 + nlen].decode()
            p += size + 1
        return out

    def _bank_table(self):
        d, out, p = self._cmd(C_BANKS), {}, 2
        for _ in range(struct.unpack("<H", d[:2])[0]):
            size, bid, nlen = struct.unpack("<BHB", d[p:p + 4])
            out[d[p + 4:p + 4 + nlen].decode()] = bid
            p += size + 1
        return out

    def regs(self):
        """CPU registers plus LIN (raster line) and CYC (cycle in the line)."""
        d, out, p = self._cmd(C_REGS, b"\0"), {}, 2
        for _ in range(struct.unpack("<H", d[:2])[0]):
            size, rid, val = struct.unpack("<BBH", d[p:p + 4])
            out[self._regnames.get(rid, rid)] = val
            p += size + 1
        return out

    def addr(self, a):
        """Number, "$d020", "0x400", symbol or symbol+offset."""
        if isinstance(a, int):
            return a
        m = re.fullmatch(r"\s*([^+\s]+)\s*(?:\+\s*(\S+))?\s*", a)
        base, off = m.group(1), m.group(2)
        num = lambda s: int(s[1:], 16) if s[0] == "$" else int(s, 0)
        v = num(base) if base[0] in "$0123456789" else self.sym(base)
        return v + (num(off) if off else 0)

    def sym(self, name):
        if name.lstrip(".") not in self.labels:
            raise KeyError("no label %r" % name)
        return self.labels[name.lstrip(".")]

    def mem(self, addr, length=1, bank="cpu"):
        """Bytes at addr. bank: cpu (what the CPU sees), ram, rom, io. Reading
        has no side effects."""
        a = self.addr(addr)
        d = self._cmd(C_MEM_GET, struct.pack("<BHHBH", 0, a, a + length - 1, 0, self._banks[bank]))
        return d[2:2 + length]

    def byte(self, addr, bank="cpu"):
        return self.mem(addr, 1, bank)[0]

    def word(self, addr, bank="cpu"):
        return struct.unpack("<H", self.mem(addr, 2, bank))[0]

    def poke(self, addr, data, bank="cpu"):
        """Test hook only; input goes through joy()."""
        data = bytes([data]) if isinstance(data, int) else bytes(data)
        a = self.addr(addr)
        self._cmd(C_MEM_SET, struct.pack("<BHHBH", 1, a, a + len(data) - 1, 0, self._banks[bank]) + data)

    def clock(self):
        """Absolute CPU clock, taken from a snapshot (slow, about 10 ms)."""
        path = os.path.join(self._dir, "clk.vsf")
        p = path.encode()
        self._cmd(C_DUMP, struct.pack("<BBB", 0, 0, len(p)) + p)
        with open(path, "rb") as f:
            d = f.read()
        i = d.index(b"MAINCPU\0")
        # module header: 16 bytes name, 2 bytes version, 4 bytes size
        return struct.unpack("<Q", d[i + 22:i + 30])[0]

    # ---- input ---------------------------------------------------------
    def joy(self, bits, port=None):
        """Hold these lines of the joystick port until the next call."""
        port, bits = port or self.joyport, joy_bits(bits)
        if port == 1 and self.joyport != 1:         # simulated only while it is held
            on = bool(bits) or getattr(self, "keep_port1", False)    # (keep_port1: it stays. Plugged in while the game looks at the keys it is like RUN/STOP)
            if on != getattr(self, "_port1", False):
                self._port1 = on
                name = b"JoyPort1Device"
                self._cmd(C_RES_SET, struct.pack("<BB", 1, len(name)) + name + struct.pack("<BI", 4, 37 if on else 1))
            if not on:
                return
        self._cmd(C_JOY, struct.pack("<HH", port - 1, 0xFF ^ bits))

    def key(self, name, down=True):
        """Hold or release one C64 key ("1", "a", "space", "return", "f1",
        "lshift", ... see KEYS) in the CIA 1 matrix, effective at once.

        The binary monitor has no matrix command and VICE's window delays keys
        by a random time, so this writes the matrix array of the emulator
        process. The address is that of one exact x64sc build, checked here."""
        n = name.lower()
        if n not in KEYS:
            raise ViceError("unknown key %r" % name)
        self._keymem = getattr(self, "_keymem", None) or self._find_matrix()
        pa, pb = KEYS[n]
        (self._down.add if down else self._down.discard)((pa, pb))
        rows, cols = [0] * 16, [0] * 8
        for pa, pb in self._down:
            rows[pa] |= 1 << pb
            cols[pb] |= 1 << pa
        with open("/proc/%d/mem" % self._proc.pid, "r+b", buffering=0) as f:
            for at, val in zip(self._keymem, (rows, cols, rows, cols)):
                f.seek(at)
                f.write(struct.pack("<%di" % len(val), *val))

    def _find_matrix(self):
        exe = os.path.realpath("/proc/%d/exe" % self._proc.pid)
        with open(exe, "rb") as f:
            if bytes.fromhex(KEY_BUILD_ID) not in f.read(4096):
                raise ViceError("keyboard input knows only the x64sc of Ubuntu "
                                "package vice 3.7.1+dfsg1-2build3; the joystick "
                                "works with any build")
        with open("/proc/%d/maps" % self._proc.pid) as f:
            base = next(int(l.split("-")[0], 16) for l in f if l.rstrip().endswith(exe))
        self._down = set()
        return [base + o for o in KEY_OFFSETS]

    # ---- picture -------------------------------------------------------
    def palette(self):
        if not hasattr(self, "_pal"):
            d, self._pal, p = self._cmd(C_PALETTE, b"\1"), [], 2
            for _ in range(struct.unpack("<H", d[:2])[0]):
                self._pal.append(tuple(d[p + 1:p + 4]))
                p += d[p] + 1
        return self._pal

    def pixels(self):
        """(width, height, colour index per pixel) of the 384x272 picture."""
        d = self._cmd(C_DISPLAY, b"\1\0")
        hl, dw, dh, ox, oy, iw, ih, bpp = struct.unpack("<IHHHHHHB", d[:17])
        self.geometry = (dw, dh, ox, oy, iw, ih, bpp)
        buf = d[4 + hl + 4:]
        x0, y0 = ox - self.BORDER_X, oy - self.BORDER_Y
        w, h = iw + 2 * self.BORDER_X, ih + 2 * self.BORDER_Y
        return w, h, b"".join(buf[(y0 + y) * dw + x0:(y0 + y) * dw + x0 + w] for y in range(h))

    def rgb(self):
        w, h, px = self.pixels()
        pal = self.palette()
        out = bytearray(w * h * 3)
        for c in range(3):
            out[c::3] = px.translate(bytes([p[c] for p in pal]).ljust(256, b"\0"))
        return w, h, bytes(out)

    def screenshot(self, path):
        w, h, rgb = self.rgb()
        write_png(path, w, h, rgb)
        return path


# ---- scripts -----------------------------------------------------------
class Script:
    """Timed input. A script file is either a list of [frame, joystick bits]
    or an object; every field is optional:
      {"port": 2, "frames": 500, "labels": "game.lbl",
       "joy":   [[50, 16], [55, 0], [60, "up+fire"]],
       "keys":  [[10, "1", 5]],              key 1 held for 5 frames
       "shots": [100, 200] or {"from": 0, "to": 500, "every": 50},
       "dump":  [{"frame": 100, "at": "score", "len": 3, "bank": "cpu"}]}
    "frame" in dump may be a list or a from/to/every object as well.
    Times are frames; "c123456" means CPU cycles after frame 0 and is
    rounded down to a frame."""

    def __init__(self, src):
        if isinstance(src, str):
            with open(src) as f:
                src = json.load(f)
        if isinstance(src, list):
            src = {"joy": src}
        bad = set(src) - {"port", "frames", "labels", "joy", "keys", "shots", "dump"}
        if bad:
            raise ValueError("unknown script fields: %s" % ", ".join(sorted(bad)))
        self.port, self.frames = src.get("port", 2), src.get("frames")
        self.labels = src.get("labels")
        self.actions = {}                               # frame -> list of calls
        for f, v, *port in src.get("joy", []):              # third value: the other port
            bits = joy_bits(v)
            self._add(f, lambda vc, bits=bits, port=port[0] if port else None: vc.joy(bits, port))
        for f, name, *hold in src.get("keys", []):
            f = self.time(f)
            self._add(f, lambda vc, name=name: vc.key(name, True))
            self._add(f + (hold[0] if hold else 5), lambda vc, name=name: vc.key(name, False))
        self.shots = set(self.times(src.get("shots", [])))
        self.dumps = [(set(self.times(d["frame"])), d) for d in src.get("dump", [])]

    @staticmethod
    def time(t):
        if isinstance(t, str) and t[:1] == "c":
            return int(t[1:]) // CYCLES_PER_FRAME
        return int(t)

    def times(self, t):
        if isinstance(t, dict):
            return list(range(t.get("from", 0), t["to"] + 1, t.get("every", 1)))
        return [self.time(x) for x in (t if isinstance(t, list) else [t])]

    def _add(self, frame, fn):
        self.actions.setdefault(self.time(frame), []).append(fn)

    def last(self):
        return max([0, *self.actions, *self.shots, *(f for fs, _ in self.dumps for f in fs)])

    def apply(self, vc):
        """Set the input that belongs to the frame the machine is at."""
        for fn in self.actions.get(vc.frame, []):
            fn(vc)


def play(prg, script, outdir, frames=None, **kw):
    """Run a script; returns (and writes to OUTDIR/dump.json) the dumps."""
    s = script if isinstance(script, Script) else Script(script)
    end = frames or s.frames or s.last()
    if s.last() > end:
        print("note: the script goes on after the last frame %d" % end, file=sys.stderr)
    os.makedirs(outdir, exist_ok=True)
    kw.setdefault("labels", s.labels)
    result = {"prg": os.path.abspath(prg), "frames": end, "shots": [], "dumps": []}
    with Vice(prg, joyport=s.port, **kw) as vc:
        for d in s.dumps:                               # fail early on a bad name
            vc.addr(d[1]["at"])
        while True:
            f = vc.frame
            if f in s.shots:
                p = os.path.join(outdir, "f%05d.png" % f)
                vc.screenshot(p)
                result["shots"].append(p)
            for when, d in s.dumps:
                if f in when:
                    data = vc.mem(d["at"], d.get("len", 1), d.get("bank", "cpu"))
                    result["dumps"].append({"frame": f, "at": d["at"],
                                            "addr": "%04X" % vc.addr(d["at"]),
                                            "hex": data.hex(" ")})
            if f >= end:
                break
            s.apply(vc)
            vc.run_frames(1)
    with open(os.path.join(outdir, "dump.json"), "w") as f:
        json.dump(result, f, indent=1)
    return result


def main():
    signal.signal(signal.SIGTERM, lambda *a: sys.exit(1))
    ap = argparse.ArgumentParser(description=__doc__, epilog=Script.__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("prg")
    ap.add_argument("script")
    ap.add_argument("outdir")
    ap.add_argument("--labels", help="ld65 -Ln file (default: next to the PRG)")
    ap.add_argument("--frames", type=int, help="last frame (default: from the script)")
    ap.add_argument("--palette", help="colodore, pepto-pal, ... (default: VICE's own)")
    a = ap.parse_args()
    kw = {"labels": a.labels} if a.labels else {}
    kw["palette"] = a.palette
    t = time.time()
    r = play(a.prg, a.script, a.outdir, a.frames, **kw)
    for d in r["dumps"]:
        print("%6d  %-16s %s  %s" % (d["frame"], d["at"], d["addr"], d["hex"]))
    print("%d frames in %.1f s, %d screenshots in %s" %
          (r["frames"], time.time() - t, len(r["shots"]), a.outdir))


if __name__ == "__main__":
    main()
