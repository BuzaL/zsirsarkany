#!/usr/bin/env python3
"""The tunes for SID players: build/sid-release and in it zsirsarkany-sid.zip.   python3 tools/sidrelease.py [mp3]   (make sid, make sid MP3=mp3)

zsirsarkany.sid has all tunes, as they are in the game: some of them go round for ever. The numbered files have one each and end by themselves:
what goes round fades out after two rounds, and then there is silence (src/music/sidheader.s). The lengths are measured by running every
file on a 6502 simulator, and written down in three ways: Songlengths.md5 as in the High Voltage SID Collection, small .ssl files as the 1541 Ultimate
reads them, and in README.txt. mp3: recordings of the numbered files, played by the emulated 6581 of the browser version (webc64: make build/core.so)."""
import hashlib, os, shutil, subprocess, sys, zipfile
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); sys.path[:0] = [HERE, ROOT + '/webc64/test']; os.chdir(ROOT)
from sidrun import Sid
OUT, WORK, YEAR = 'build/sid-release', 'build/sid-work', 2026
# number in the file with all tunes, name of the file, title (31 letters with "Zsirsarkany nn "), what it is in Hungarian and in English; goes round?
TUNES = [
    ('palya-1', 'Stage 1', '1. pálya, CSILLAGPOR', 'level 1, STARDUST', False),
    ('palya-2', 'Stage 2', '2. pálya, KŐZÁPOR', 'level 2, ROCK STORM', False),
    ('palya-3', 'Stage 3', '3. pálya, KŐÁRADAT, normál: ütemenként gyorsul', 'level 3, ROCK FLOOD, normal: faster with every bar', False),
    ('palya-4', 'Stage 4', '4. pálya, ESEMÉNYHORIZONT: ugyanaz, mint az 1.', 'level 4, EVENT HORIZON: the same as level 1', False),
    ('palya-5', 'Stage 5', '5. pálya, ÖRVÉNY: végig gyorsul', 'level 5, VORTEX: faster and faster', False),
    ('fekete-lyuk', 'Black hole', 'a fekete lyuk: egy pálya vége, az első film eleje', 'the black hole: the end of a level, the beginning of the first film', False),
    ('szomoru', 'Sad', 'szomorú zene: mindenkit elnyelt a lyuk', 'the sad tune: the hole has swallowed everybody', True),
    ('gyozelem', 'Victory', 'győzelem, csúcslista: a kiáltás egyszer, a díszmenet körbe', 'victory, high scores: the shout once, the march round and round', True),
    ('menu', 'Menu', 'menü, és a filmek egy része', 'menu, and a part of the films', True),
    ('nyelvmenu', 'Language menu', 'nyelvválasztó földgömb: körönként másik földrész hangszere', 'the globe with the languages: another continent\'s instrument in every round', True),
    ('palya-3-konnyu', 'Stage 3, easy', '3. pálya, könnyű', 'level 3, easy', False),
    ('palya-3-nehez', 'Stage 3, hard', '3. pálya, nehéz', 'level 3, hard', False),
]
def run(*a): subprocess.run([str(x) for x in a], check=True)
def one(n, name, title):                                             # the file with tune n only
    path = f'{OUT}/{n:02}-{name}.sid'; run('ca65', '-I', 'src', '-I', 'build', '-D', f'ONE={n}', '-o', f'{WORK}/one.o', 'src/music/sidheader.s')
    run('ld65', '-C', 'cfg/sid.cfg', '-o', path, f'{WORK}/one.o', *(f'build/{m}.o' for m in ('player', 'instruments', 'data', 'tour')))
    d = bytearray(open(path, 'rb').read()); t = f'Zsirsarkany {n:02} {title}'.encode(); assert len(t) < 32; d[0x16:0x36] = t.ljust(32, b'\0'); open(path, 'wb').write(d); return path
def rounds(song, n=2):                                               # of a tune in the big file that goes round: seconds until n rounds are over
    s = Sid('build/zsirsarkany.sid'); lab = {l.split()[2][1:]: int(l.split()[1], 16) for l in open('build/zsirsarkany.lbl')}; s.init(song); k = 0; m = s.mem
    if song == 9: at = lambda: m[lab['continent']]
    else: at = lambda: m[lab['music_bar']]
    before = at()
    while n: s.play(); k += 1; now = at(); n -= now != before if song == 9 else now < before; before = now
    return (k - 1) / s.HZ
def ends(path, song=0):                                              # seconds until the file stops writing into the chip
    s = Sid(path); s.init(song); k = 0; heard = False
    while True:
        w = s.play()[1]; k += 1; heard = heard or not s.silent()
        if not w and heard and s.silent():
            if all(not s.play()[1] for _ in range(300)): return (k - 1) / s.HZ
            raise SystemExit(f'{path}: a pause that is not the end')
        assert k < 40000, path
def clock(t, ms=True): t = round(t * 1000) if ms else -int(-t // 1) * 1000; return f'{t // 60000}:{t // 1000 % 60:02}' + (f'.{t % 1000:03}' if ms else '')
def ssl(times): return b''.join(bytes(int(f'{x:02}', 16) for x in divmod(-int(-t // 1), 60)) for t in times)   # minutes, seconds as BCD
def build():
    shutil.rmtree(OUT, ignore_errors=True); os.makedirs(OUT + '/SONGLENGTHS'); os.makedirs(WORK, exist_ok=True); shutil.copy('build/zsirsarkany.sid', OUT)
    big = [rounds(i) if t[4] else ends('build/zsirsarkany.sid', i) for i, t in enumerate(TUNES)]; files = [(f'{OUT}/zsirsarkany.sid', big)]
    for i, t in enumerate(TUNES): p = one(i + 1, *t[:2]); files.append((p, [ends(p)]))
    db = '[Database]\n'
    for p, times in files:
        n = os.path.basename(p); db += f'; /{n}\n{hashlib.md5(open(p, "rb").read()).hexdigest()}={" ".join(clock(t) for t in times)}\n'; open(f'{OUT}/SONGLENGTHS/{n[:-4]}.ssl', 'wb').write(ssl(times))
    os.makedirs(f'{OUT}/DOCUMENTS', exist_ok=True); open(f'{OUT}/DOCUMENTS/Songlengths.md5', 'w', newline='\r\n').write(db); return big, files
def readme(big, files):
    table = lambda lang: ''.join(f'  {i + 1:2}   {clock(big[i], False):>5}  {clock(files[i + 1][1][0], False):>5}  {os.path.basename(files[i + 1][0]):22} {t[2 if lang == "hu" else 3]}{("  [körbe]" if lang == "hu" else "  [goes round]") if t[4] else ""}\n' for i, t in enumerate(TUNES))
    open(f'{OUT}/README.txt', 'w').write(f"""ZSÍRSÁRKÁNY: a játék zenéje / the music of the game
BLZ & Claude, {YEAR}. PSID v2NG, PAL C64, 6581.
CC BY 4.0: https://creativecommons.org/licenses/by/4.0/ (please name us / nevezz meg minket)

MAGYARUL
  zsirsarkany.sid       minden dal egy fájlban, ahogy a játékban szól
  01-... - 12-...       ugyanazok egyenként, a végén maguktól elhallgatnak

  dal  együtt egyenként fájl                  mi ez
{table('hu')}
  [körbe]: a játékban újra meg újra elölről kezdődik. A nagy fájlban soha nincs vége, az ott megadott hossz két kör. Az egyenkénti
  fájlban két kör után 4 másodperc alatt elhalkul, utána csend van. A pályák zenéje mindkét fajta fájlban magától véget ér:
  zuhanás, egy ütem csend, vége.

  Honnan tudja a lejátszó, hol a vége?
  - DOCUMENTS/Songlengths.md5: a HVSC gyűjtemény formátuma (a teljes fájl MD5-je). A lejátszók (sidplayfp, a VICE lejátszója) ott
    keresik: HVSC-mappának ezt a mappát kell megadni nekik.
  - SONGLENGTHS/*.ssl: ugyanaz a 1541 Ultimate-nek, a .sid fájlok melletti mappában.
  - Ha a lejátszó egyiket sem ismeri: az egyenkénti fájlok a végük után teljesen csendben maradnak, így csendfigyeléssel vagy füllel is
    megvan a vége. Telefonon ezért ezek a kényelmesebbek.

IN ENGLISH
  zsirsarkany.sid       all tunes in one file, as they are in the game
  01-... to 12-...      the same tunes one by one; they stop by themselves

  tune   all    one    file                   what it is
{table('en')}
  [goes round]: in the game it begins again and again. In the big file it never ends; the length given is two rounds. The single file
  fades out within 4 seconds after two rounds, then there is silence. The songs of the levels end by themselves in both kinds of files:
  everything falls, a silent bar, the end.

  How does a player know where a tune ends?
  - DOCUMENTS/Songlengths.md5: the format of the High Voltage SID Collection (MD5 of the whole file). Players (sidplayfp, the one of
    VICE) look for it there: give them this folder as the HVSC folder.
  - SONGLENGTHS/*.ssl: the same for the 1541 Ultimate, in a folder beside the .sid files.
  - If it knows neither: behind their end the single files stay completely silent, so silence detection finds it. That makes them the
    better choice on a phone.
""")
def zipped(name, paths):
    with zipfile.ZipFile(f'{OUT}/{name}', 'w', zipfile.ZIP_DEFLATED) as z:
        for p in paths: z.write(p, os.path.relpath(p, OUT))
    print(f'{OUT}/{name}: {os.path.getsize(f"{OUT}/{name}")} bytes')

# --- recordings ---------------------------------------------------------------------------------------------------------
LEAD = 100 * 256 * 5 / 985248
def harness(path, song=0):                                           # a program that does what a SID player does: $01 = $37, no interrupts, waits for the timer. A moment (LEAD) of silence comes first
    s = Sid(path); d = open(path, 'rb').read(); w = lambda a: [a & 255, a >> 8]
    code = [0x78, 0xa9, 0x7f, 0x8d, *w(0xdc0d), 0xa9, 0x37, 0x85, 0x01, 0xa0, 100, 0xca, 0xd0, 0xfd, 0x88, 0xd0, 0xfa, 0xa9, song, 0x20, *w(s.at_init), 0xa9, 0x11, 0x8d, *w(0xdc0e), 0xad, *w(0xdc0d)]
    loop = 0x80d + len(code); code += [0xad, *w(0xdc0d), 0x4a, 0x90, 0xfa, 0x20, *w(s.at_play), 0x4c, *w(loop)]
    prg = bytes([1, 8, *w(0x80b), *w(YEAR), 0x9e, *b'2061', 0, 0, 0, *code]); out = f'{WORK}/play.prg'; open(out, 'wb').write(prg.ljust(s.range[0] - 0x7ff, b'\0') + d[0x7e:]); return out
def recording(path, seconds, song=0, rate=44100, log=None):
    import numpy as np; from native import Core
    c = Core(harness(path, song)); c.L.audio_rate(float(rate)); c.audio(); out = []; n = int((seconds + LEAD) * 50.125) + 1
    if log is not None: buf = np.zeros((int(seconds * 100.3) * 40 + 4000, 2), np.uint32); c.L.sid_log_(buf.ctypes.data)
    for _ in range(n): c.run_frames(1); out.append(c.audio())
    if log is not None: k = (c.L.sid_log_(None) - buf.ctypes.data) // 8; log += [(int(v) >> 8, int(v) & 255) for v in buf[:k, 1]]
    return np.concatenate(out)
def mp3(files):
    import numpy as np, soundfile as sf; from scipy import signal
    sos = signal.butter(2, 28, 'high', fs=44100, output='sos'); x = [signal.sosfilt(sos, recording(p, t[0] + .5)) for p, t in files[1:]]; gain = .89 / max(np.abs(a).max() for a in x); out = []   # as loud to each other as in the game
    for (p, _), a, t in zip(files[1:], x, TUNES):
        n = os.path.basename(p)[:-4]; sf.write(f'{WORK}/x.wav', a * gain, 44100); out.append(f'{OUT}/mp3/{n}.mp3'); os.makedirs(OUT + '/mp3', exist_ok=True)
        run('ffmpeg', '-v', 'error', '-y', '-i', f'{WORK}/x.wav', '-ac', 1, '-b:a', '96k', '-metadata', f'title={t[2]}', '-metadata', 'artist=BLZ & Claude', '-metadata', 'album=Zsírsárkány', '-metadata', f'track={int(n[:2])}/{len(TUNES)}', '-metadata', f'date={YEAR}', out[-1])
    zipped('zsirsarkany-mp3.zip', out)

if __name__ == '__main__':
    big, files = build(); readme(big, files); print(open(f'{OUT}/DOCUMENTS/Songlengths.md5').read())
    zipped('zsirsarkany-sid.zip', [p for p, _ in files] + [f'{OUT}/DOCUMENTS/Songlengths.md5', f'{OUT}/README.txt'] + [f'{OUT}/SONGLENGTHS/{os.path.basename(p)[:-4]}.ssl' for p, _ in files])
    if 'mp3' in sys.argv: mp3(files)
