# Renders the three laser sounds over the fast part, 25 s each: out/lovedhang-*.mp3
import subprocess, numpy as np, soundfile as sf
run = lambda *a: subprocess.run([str(x) for x in a], check=True, capture_output=True)
for n, name in enumerate(('classic', 'premix', 'inmix')):
    base = f'out/lovedhang-{n + 1}-{name}'
    run('ca65', '-I', 'src', '-D', f'MODE={n}', '-o', 'build/shotdemo.o', 'tools/shotdemo.s')
    run('ld65', '-C', 'cfg/sid.cfg', '-o', f'build/shotdemo{n}.sid', *(f'build/{m}.o' for m in ('player', 'instruments', 'data', 'shotdemo')))
    run('sidplayfp', '-q', '-os', '-t30', '-mof', '-vpf', '-f44100', f'-w{base}.wav', f'build/shotdemo{n}.sid')
    x, sr = sf.read(f'{base}.wav'); x = x if x.ndim == 1 else x.mean(1)
    x = x[2 * sr:27 * sr]  # sidplayfp starts with two seconds of silence
    x *= np.minimum(1, (len(x) - np.arange(len(x))) / (0.8 * sr)) * np.minimum(1, np.arange(len(x)) / (0.01 * sr))
    sf.write(f'{base}.wav', x, sr); run('ffmpeg', '-y', '-i', f'{base}.wav', '-b:a', '192k', f'{base}.mp3')
    print(f'{base}.mp3  {len(x) / sr:.1f} s, peak {np.abs(x).max():.2f}, rms {x.std():.3f}')
