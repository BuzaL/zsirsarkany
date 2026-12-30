#!/usr/bin/env python3
"""Used once: the lines of the films' texts go where their part went. movetexts.py BRANCH reads endings/a1/texts and a3/texts as they are in BRANCH and writes, for every
language, endings/a1/texts (the question marks, the line after the tunnel) and endings/bye/texts (the farewell: credits, thank you, the end)."""
import os, re, subprocess, sys; ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); B = sys.argv[1]
git = lambda *a: subprocess.run(['git', '-C', ROOT, *a], check=True, capture_output=True).stdout.decode('utf8'); read = lambda f: dict(re.findall(r'^(\w+)\s*=\s*"(.*)"', git('show', f'{B}:{f}'), re.M))
HEAD = {'a1': ('question', 'last', 'marks2'), 'bye': ('written', 'authors', 'story', 'author1', 'work', 'author2', 'thanks', 'flown', 'last', 'marks1', 'marks2')}
NOTE = {'a1': '''# The texts of the film "The other side" (after lap 2). Order and names as here in every language: two question marks, one over each dragon, then the last line; both are
# shown twice as big. last: 18 long at most.
# marks2: accents for last, in a row of their own above it: as long as that, an apostrophe over the letter. A language may leave it empty and write its letters with
# their accents instead; they are a little lower then.
''', 'bye': '''# The texts of the farewell (behind the film of lap 3). Order and names as here in every language; 40 long at most, authors 20, last 18: these two, author1 and author2
# are shown twice as big. last: "the end".
# marks1, marks2: accents for authors and last, in a row of their own above them: as long as those, an apostrophe over the letter. A language may leave them empty and
# write its letters with their accents instead; they are a little lower then.
'''}
for f in git('ls-tree', '--name-only', B, 'endings/a1/texts/').split():
    l = os.path.basename(f)[:-4]; old, a3 = read(f), read(f'endings/a3/texts/{l}.txt'); q = a3['question'].strip(); end = a3['end'].strip().strip('?¿؟;？՞፧').strip()
    new = {'a1': {'question': q + ' ' * 6 + q, 'last': old['last'], 'marks2': old['marks2']}, 'bye': {**old, 'last': end, 'marks2': ''}}
    if l == 'hu': new['bye'].update(last='VEGE', marks2=" '  ")
    for d, t in new.items():
        os.makedirs(f'{ROOT}/endings/{d}/texts', exist_ok=True); w = max(map(len, HEAD[d]))
        open(f'{ROOT}/endings/{d}/texts/{l}.txt', 'w', encoding='utf8').write((NOTE[d] if l == 'hu' else '') + ''.join(f'{k.ljust(w)} = "{t[k]}"\n' for k in HEAD[d]))
