"""A .sid file on a 6502 simulator, the way a SID player runs it: rubbish in the RAM, nothing at the addresses of the ROMs, init with the number of
the song in A, then play again and again.   Sid(path).init(song); .play() -> cycles, writes into the SID"""
from py65.devices.mpu6502 import MPU
class Memory(list):
    def __init__(self, a): super().__init__(a); self.log = []; self.touched = set()
    def __setitem__(self, a, v):
        list.__setitem__(self, a, v)
        if 0xd400 <= a <= 0xd7ff: self.log.append((a & 31, v))
        elif not 0x100 <= a < 0x200: self.touched.add(a)
class Sid:
    def __init__(self, path, seed=37):
        d = open(path, 'rb').read(); word = lambda a: d[a] * 256 + d[a + 1]; assert d[:4] == b'PSID' and word(4) == 2 and word(6) == 0x7c
        text = lambda a: d[a:a + 32].split(b'\0')[0].decode('latin-1'); self.songs, self.first, self.speed, self.flags = word(14), word(16), word(18) << 16 | word(20), word(0x76)
        self.title, self.author, self.released = text(0x16), text(0x36), text(0x56)
        load = word(8); at = 0x7c if load else 0x7e; load = load or d[0x7c] + 256 * d[0x7d]; self.range = (load, load + len(d) - at)
        self.at_init, self.at_play = word(10), word(12); self.m = MPU(); ram = [(k * seed + 11) & 255 for k in range(65536)]; ram[load:self.range[1]] = d[at:]; ram[0xdc04:0xdc06] = [0, 0]
        self.mem = self.m.memory = Memory(ram); self.HZ = 50.12
    def call(self, at, a=0):
        m = self.m; m.pc = at; m.a = a; m.sp = 0xfd; list.__setitem__(self.mem, slice(0x1fe, 0x200), [0xfe, 0xff]); self.mem.log = []; c = m.processorCycles
        while m.pc != 0xffff:
            assert m.pc < 0xa000, 'runs where the ROMs are'
            m.step(); assert m.processorCycles - c < 50000, 'does not come back'
        return m.processorCycles - c, self.mem.log
    def init(self, song=0):
        self.writes = self.call(self.at_init, song)[1]; t = self.mem[0xdc04] + 256 * self.mem[0xdc05]; self.HZ = 985248 / (t + 1) if self.speed >> song & 1 and t else 985248 / 19656
    def play(self): return self.call(self.at_play)
    def silent(self): return not any(self.mem[0xd404 + 7 * v] & 1 for v in range(3)) and not any(self.mem[0xd406 + 7 * v] >> 4 for v in range(3))
