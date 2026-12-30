"""The core as a native library, with the calls of test/vicetools/play.py that the tests need."""
import ctypes, os, numpy as np
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H = 384, 272
_n = 0
def library():
    """A fresh copy each time: the core keeps its state in static variables."""
    import shutil, tempfile
    f = tempfile.NamedTemporaryFile(suffix='.so', delete=False); f.close(); shutil.copy(os.environ.get('CORE_SO', ROOT + '/build/core.so'), f.name)
    L = ctypes.CDLL(f.name); os.unlink(f.name)
    for n in ('image_buffer', 'index_picture', 'memory', 'audio_buffer', 'sid_param', 'picture', 'sid_log_'): getattr(L, n).restype = ctypes.c_void_p
    L.clock_.restype = ctypes.c_uint64; L.audio_rate.argtypes = [ctypes.c_float]; L.sid_log_.argtypes = [ctypes.c_void_p]; L.sid_raw.argtypes = [ctypes.c_void_p]
    return L
def skip():
    try: return next(int(l.split()[1], 16) for l in open(os.path.dirname(ROOT) + '/build/intro.lbl') if l.split()[2] == '.through')
    except (OSError, StopIteration): return 0
SKIP = skip()
class Core:
    reading = False                     # True: the test turns the pages of the introduction itself
    def __init__(self, path, line=None, cycle=None):
        self.L = L = library(); data = open(path, 'rb').read()
        ctypes.memmove(L.image_buffer(), data, len(data)); e = L.boot(len(data))
        if e: raise RuntimeError('boot error %d' % e)
        self.ram = np.ctypeslib.as_array(ctypes.cast(L.memory(), ctypes.POINTER(ctypes.c_uint8)), (65536,))
        self.pix = np.ctypeslib.as_array(ctypes.cast(L.index_picture(), ctypes.POINTER(ctypes.c_uint8)), (H, W))
        self.frame = 0
        if line is not None:
            L.position(line, cycle); self.joy(0, 1); L.step()
        while L.line() < 288: L.step()
    def run_frames(self, n=1):
        for _ in range(n):
            self.L.run_frame(); self.frame += 1
            if SKIP and bytes(self.ram[0xfc09:0xfc0b]) == b'ZI' and not self.reading: self.ram[SKIP] = 1        # the introduction (src/intro.s): nobody reads it
    def joy(self, bits, port=2):       # in VICE's test set-up the upper lines of port 1 read as low, so no keyboard
        self.L.joy_raw(port, bits | (0xe0 if port == 1 else 0))
    def audio(self):
        n = self.L.audio_take(); return np.ctypeslib.as_array(ctypes.cast(self.L.audio_buffer(), ctypes.POINTER(ctypes.c_float)), (n,)).copy()
