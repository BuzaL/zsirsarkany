# make: the core as wasm, as plain JavaScript, and as a native library for the tests
SRC = $(wildcard core/*.c) core/chars.inc
WFLAGS = --target=wasm32 -O3 -ffast-math -nostdlib -fno-builtin-memset -fno-builtin-memcpy -mno-bulk-memory -Wall -Wno-dangling-else \
  -Wl,--no-entry -Wl,--strip-all -Wl,-z,stack-size=65536
JSOPT = -Os
all: build/core.wasm build/core.wasm.js build/core.so
core/chars.inc: core/font.txt core/chars.js
	node core/chars.js
build/core.wasm: $(SRC)
	mkdir -p build && clang $(WFLAGS) -o $@ core/core.c
build/core.wasm.js: $(SRC)
	clang $(WFLAGS) $(JSOPT) -DCORE_JS -o build/core-js.wasm core/core.c && wasm2js -O3 build/core-js.wasm -o $@
build/core.so: $(SRC)
	mkdir -p build && clang -O3 -ffast-math -march=native -shared -fPIC -fvisibility=hidden -Wall -Wno-dangling-else -o $@ core/core.c
