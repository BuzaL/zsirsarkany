#!/usr/bin/env python3
"""all.py [only=WORD] [jobs=2] [list]: the whole round of tests before a release, several at once.

    make && make cart && make -C webc64        first: the tests look at build/, and most of them run in webc64's core
    python3 test/all.py                        everything, about 40 minutes on two processors
    python3 test/all.py only=monkey            only the tests with this word in their line
    python3 test/all.py quick                  the short round after a small change, about 5 minutes

Run it in a copy of the working tree when somebody keeps building there: a test that reads a half-built file finds
faults that do not exist. Output of every test: build/tests/NAME.txt. Exit code 1 if anything is wrong.
The finished files in VICE on Windows: test/laptop/arzenal.py.
"""
import concurrent.futures as cf, os, re, subprocess, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE); OUT = ROOT + '/build/tests'
# the long ones first, so that nothing long is left alone at the end
TESTS = '''nodisk.py|film.py disk lap1 full|film.py disk lap2 full|film.py disk lap3 full|film.py cart lap1 full|film.py cart lap3 full
film.py browser lap3 full|ends.py|cart.py|monkey.py 400 3|monkey.py 400 5|monkey.py tape 400 1|monkey.py tape 400 2|monkey.py cart 150 1|monkey.py cart 150 2
monkey.py vice 100 1|film.py cart lap3 easy|film.py cart lap3 hard|film.py disk lap3 hard|background.py|background.py f7|background.py vortex
background.py 2|background.py kernal|table.py|tape.py|namefly.py|namefly.py return|calm.py|fallen.py|zone.py|zone.py cart|faststart.py|intromusic.py
flags.py|behind.py|leftover.py|leftsets.py|shapes.py|onefile.py'''.replace('\n', '|').split('|')
QUICK = 'tape.py|monkey.py 100 2|monkey.py cart 40 2|monkey.py tape 100 2|film.py disk lap3|film.py cart lap3|fallen.py|leftsets.py|behind.py'.split('|')
BAD = re.compile(r'WRONG|Traceback|Error\b')

def run(line):
    log = '%s/%s.txt' % (OUT, re.sub(r'\W+', '-', line.replace('.py', ''))); t = time.time()
    work = log[:-4] + '.work'; os.makedirs(work, exist_ok=True)      # (every test its own: two of them wrote to the same copy of the disk)
    with open(log, 'w') as f:
        try: code = subprocess.run([sys.executable] + ('test/' + line).split(), cwd=ROOT, stdin=subprocess.DEVNULL, stdout=f, stderr=subprocess.STDOUT, timeout=5400, env=dict(os.environ, WORK=work)).returncode
        except subprocess.TimeoutExpired: code = 'timeout'
    text = open(log, errors='replace').read().splitlines(); found = [l for l in text if BAD.search(l)]
    return line, code, time.time() - t, found, text[-1] if text else 'no output', log

if __name__ == '__main__':
    a = sys.argv[1:]; jobs = next((int(x[5:]) for x in a if x.startswith('jobs=')), 2); only = next((x[5:] for x in a if x.startswith('only=')), '')
    todo = [t for t in (QUICK if 'quick' in a else TESTS) if only in t]
    if 'list' in a: print('\n'.join(todo)); sys.exit()
    for need in ('build/zsirsarkany.d64', 'build/zsirsarkany.crt', 'webc64/build/core.so'):
        if not os.path.exists(ROOT + '/' + need): sys.exit('no %s: make && make cart && make -C webc64' % need)
    os.makedirs(OUT, exist_ok=True); wrong = 0; begin = time.time()
    with cf.ThreadPoolExecutor(jobs) as pool:
        for f in cf.as_completed([pool.submit(run, t) for t in todo]):
            line, code, secs, found, last, log = f.result(); bad = code != 0 or bool(found); wrong += bad
            print('%-5s %-32s %5d s  %s' % ('WRONG' if bad else 'ok', line, secs, last[:100]), flush=True)
            for l in found[:4]: print('        ' + l[:200], flush=True)
    print('%d tests, %d wrong, %d minutes' % (len(todo), wrong, (time.time() - begin) / 60)); sys.exit(wrong > 0)
