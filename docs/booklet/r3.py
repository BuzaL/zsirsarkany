"""kep(FILE, width, height, key=value ...): one picture from konyv3d, as PNG. SZAL = number of threads"""
import subprocess, os
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)).replace(chr(92), '/') + '/'
def kep(ki, w, h, **k):
    raw = HERE + 'ki-%s.raw' % os.path.basename(ki).replace('.png', ''); env = dict(os.environ, OMP_NUM_THREADS=os.environ.get('SZAL', str(max(1, (os.cpu_count() or 2)//2))))
    subprocess.run([HERE + ('konyv3d.exe' if os.name == 'nt' else 'konyv3d'), 'out=' + raw, 'w=%d' % w, 'h=%d' % h] + ['%s=%s' % x for x in k.items()], check=True, env=env, **({'creationflags': 0x4000} if os.name == 'nt' else {}))
    im = Image.frombytes('RGBA', (w, h), open(raw, 'rb').read()); os.remove(raw); im.save(HERE + ki); return im
