# Pictures of the menu, the game and the end screen in every language: languages.py OUTDIR
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from robot import *
from PIL import Image
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); out = sys.argv[1]; os.makedirs(out, exist_ok=True)
import re; langs = os.environ.get('LANGS','').split() or re.search(r'^LANGS = (.*)', open(f'{root}/Makefile').read(), re.M)[1].split(); sheet = Image.new('RGB', (384 * 4, 272 * len(langs)))
for y, l in enumerate(langs):
    with Vice(root + '/build/game-raw.prg', labels=root + '/build/game.lbl', sound=False) as v:
        v.poke(0x334, open(f'{root}/build/lang-{l}.prg', 'rb').read()[2:])       # as the loader does
        shots = []; shot = lambda: (v.screenshot(f'{out}/x.png'), shots.append(Image.open(f'{out}/x.png').convert('RGB')))
        start(v, 2, play=False); v.run_frames(90); shot(); v.joy(FIRE); v.run_frames(4); v.joy(0)
        v.run_frames(4); v.poke('round', [1]); v.poke('stage', [1])       # the first round has no red front
        r = Robot(v)
        while v.byte('front_on') == 0: v.poke('hp', [40, 40]); r.play(2)
        while v.byte('last_tick') & 8 or any(v.mem('turning', 2)) or not any(v.mem(0x6000 + 24 * 40, 40)): v.poke('hp', [40, 40]); v.joy(0, 2); v.joy(0, 1); v.run_frames(1)
        v.run_frames(4); shot(); v.joy(0, 1); v.poke('hp', [0, 0])
        while v.byte('state') != 3: v.run_frames(5)
        v.poke('saved_count', 1); v.poke('eaten_count', 1); v.poke('crash_count', 1); v.run_frames(600); shot()
        v.joy(DOWN); v.run_frames(3); v.joy(0); v.run_frames(3); v.joy(FIRE); v.run_frames(3); v.joy(0); v.run_frames(170); shot()
        for x, s in enumerate(shots): sheet.paste(s, (x * 384, y * 272))
sheet.save(f'{out}/languages.png')
