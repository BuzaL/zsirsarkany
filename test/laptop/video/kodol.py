"""kodol.py NYERS KI.mp4 : az .idx (kep) es a resid.raw (hang) -> 1080p50 mp4, CRT-szurovel (crt.py ffmpegben: a felhasznalo VICE-anak kepehez illesztve). ZS_ELES=1: szuro nelkul"""
import sys, os, json, glob, subprocess, shutil, threading
N, KI = sys.argv[1:3]; J = json.load(open(N + '.json')); PAL = [tuple(p) for p in json.load(open(N + '.pal.json'))]; n = J['kocka']; CPF = 19656; HZ = 985248
FF = shutil.which('ffmpeg') or next(iter(glob.glob(os.environ.get('LOCALAPPDATA', '') + '/Microsoft/WinGet/Packages/Gyan.FFmpeg*/ffmpeg*/bin/ffmpeg.exe')))
raw = N + '.vag.raw'
with open(J['raw'], 'rb') as r, open(raw, 'wb') as o:
    r.seek(J['eltol']); left = n * CPF * 2
    while left > 0:
        b = r.read(min(left, 1 << 24)); assert b, 'rovid a hang'; o.write(b); left -= len(b)
fps = '985248/19656'                               # a PAL C64 valodi kepszama: 50,125
hang = ['-f', 's16le', '-ar', str(HZ), '-ac', '1', '-i', raw]
wav = N + '.wav'; subprocess.run([FF, '-y', '-v', 'error', *hang, '-af', 'aresample=48000:filter_size=64:cutoff=0.95,aformat=sample_fmts=dblp,highpass=f=20,lowpass=f=16000,loudnorm=I=-16:TP=-1.5:LRA=11,aresample=48000', '-ac', '2', wav], check=True); os.remove(raw)
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from crt_szin import SZIN, CSIK
ELES = os.environ.get('ZS_ELES') == '1'
if not ELES: PAL = [tuple(SZIN.get(c, c)) for c in PAL]
M = N + '.csik.pgm'; sor = [round(255 * (1 - CSIK * (abs((i % 4 + .5) / 4 - .5) * 2) ** 1.5)) for i in range(1088)]
with open(M, 'wb') as f: f.write(b'P5 1438 1088 255\n' + b''.join(bytes([x]) * 1438 for x in sor))
VEG = 'format=yuv420p'
if ELES: SZ = '[0:v]scale=1536:1088:flags=neighbor:out_color_matrix=bt709:out_range=tv,crop=1536:1080,pad=1920:1080:192:0:black,format=yuv420p[v]'
else:                                              # fenyesseg 1-4-1 vizszintesen; szin 1-2-3-2-1 es a felette levo sorral atlagolva; sorok kozott halvany csik
    C = '0 0 0 0 0 1 2 3 2 1 1 2 3 2 1 0 0 0 0 0 0 0 0 0 0'; Y = '0 0 0 1 4 1 0 0 0'
    SZ = "[0:v]scale=out_color_matrix=bt601:out_range=pc,format=yuv444p,convolution=0m='%s':1m='%s':2m='%s':0rdiv=1/6:1rdiv=1/18:2rdiv=1/18,scale=1438:1088:flags=bilinear:in_color_matrix=bt601:in_range=pc,format=gbrp[k];[2:v]format=gbrp[m];[k][m]blend=all_mode=multiply:shortest=1,scale=out_color_matrix=bt709:out_range=tv,format=yuv420p,crop=1438:1080,pad=1920:1080:240:0:black[v]" % (Y, C, C)
lut = [bytes(PAL[i][k] if i < len(PAL) else 0 for i in range(256)) for k in range(3)]
e = subprocess.Popen([FF, '-y', '-v', 'error', '-f', 'rawvideo', '-pix_fmt', 'gbrp', '-s', '384x272', '-r', fps, '-i', '-', '-i', wav, '-loop', '1', '-framerate', fps, '-i', M, '-filter_complex', SZ, '-map', '[v]', '-map', '1:a', '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '17', '-threads', '8', '-color_primaries', 'bt709', '-color_trc', 'bt709', '-colorspace', 'bt709', '-color_range', 'tv', '-c:a', 'aac', '-b:a', '192k', '-shortest', '-movflags', '+faststart', KI], stdin=subprocess.PIPE, creationflags=0x4000)
with open(N + '.idx', 'rb') as f:
    for _ in range(n): p = f.read(384 * 272); e.stdin.write(p.translate(lut[1]) + p.translate(lut[2]) + p.translate(lut[0]))
e.stdin.close(); assert e.wait() == 0; print('kesz', KI, os.path.getsize(KI) // 1000000, 'MB,', round(n * CPF / HZ), 'mp')
