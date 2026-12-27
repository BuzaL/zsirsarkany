#!/bin/sh
# fuzz.sh NAME SEED REGS [fixed...]: 40 frames in VICE and in our core
cd "$(dirname "$0")/.."; mkdir -p work/fz; n=$1; shift; s=$1; shift
python3 test/fuzzprg.py work/fz/$n.prg $s "$@" && { [ -n "$REUSE" ] || python3 test/capture.py work/fz/$n.prg - work/fz/$n 40 >/dev/null; }
echo "$n: $(python3 test/compare.py work/fz/$n --save 30 work/fz/$n.png | grep -E '^frames')"
