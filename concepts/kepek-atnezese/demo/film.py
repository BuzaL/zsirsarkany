#!/usr/bin/env python3
"""The demo as a film with sound: film.py WEBC64 OUT.mp4       (WEBC64: a folder webc64 with its build/; the demo in $WORK, see make.py)"""
import os, sys, subprocess, wave; import numpy as np
W = os.environ.get('WORK', '/tmp/kepek-demo'); WEB, OUT = os.path.abspath(sys.argv[1]), sys.argv[2]; sys.path.insert(0, WEB + '/test'); import native; native.ROOT = WEB
HEX = [0x000000, 0xffffff, 0x813338, 0x75cec8, 0x8e3c97, 0x56ac4d, 0x2e2c9b, 0xedf171, 0x8e5029, 0x553800, 0xc46c71, 0x4a4a4a, 0x7b7b7b, 0xa9ff9f, 0x706deb, 0xb2b2b2]; RGB = np.array([[p >> 16, p >> 8 & 255, p & 255] for p in HEX], np.uint8)
L = {l.split()[2][1:]: int(l.split()[1], 16) for l in open(W + '/game.lbl')}; g = native.Core(W + '/kepek-demo-2.d64'); RATE = 48000; g.L.audio_rate(RATE)
while g.ram[0xffff] != L['irq'] >> 8 or g.ram[0xfffe] != L['irq'] & 255: g.run_frames(1)
g.run_frames(2); g.audio(); sound = []; tmp = W + '/silent.mp4'; k = 3; h, w = 256, 336
v = subprocess.Popen(['ffmpeg', '-y', '-v', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{w}x{h}', '-r', '50', '-i', '-', '-vf', f'scale={w * k}:{h * k}:flags=neighbor', '-c:v', 'libx264', '-preset', 'medium', '-crf', '20', '-pix_fmt', 'yuv420p', tmp], stdin=subprocess.PIPE)
last = 0; n = 0
while n < 50 * 75:
    g.run_frames(1); s = int(g.ram[L['scene']]); n += 1
    if s == 0 and last: break
    last = s; v.stdin.write(RGB[g.pix[7:7 + h, 24:24 + w]].tobytes()); sound.append(g.audio())
v.stdin.close(); v.wait(); a = np.concatenate(sound); a = np.clip(a / max(.01, np.abs(a).max()) * .8, -1, 1); f = wave.open(W + '/sound.wav', 'wb'); f.setparams((1, 2, RATE, 0, 'NONE', '')); f.writeframes((a * 32767).astype('<i2').tobytes()); f.close()
subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', tmp, '-i', W + '/sound.wav', '-c:v', 'copy', '-c:a', 'aac', '-b:a', '128k', '-shortest', '-movflags', '+faststart', OUT], check=True); print(OUT, n / 50, 's', len(a) / RATE)
