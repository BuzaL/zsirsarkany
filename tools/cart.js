// Puts the cartridge together: node tools/cart.js -> build/zsirsarkany.crt (EasyFlash)
//
// 8 banks of 16 KB hold nearly everything (seen at $8000-$bfff); the second 64 KB of the first chip (banks 8-15, $8000-$9fff) are for
// the saved records, see src/cart.s. The same banks of the second chip ($a000-$bfff) have room for more: the show of the high scores. Bank 0: first the directory of the pieces that the game fetches for itself (4 bytes each: address,
// bank, slices of 64 bytes), last the driver for the flash ROM ($b800), the starting program ($bb00) and the vectors.
const fs = require('fs'), { execFileSync } = require('child_process'), OUT = 'build/', BANK = 0x4000, BANKS = 8, MORE = 2, SLICE = 64;
const FILMS = (process.argv[2] || '1').split(',').map(Number), file = (n) => [...fs.readFileSync(OUT + n)], art = (n) => [...fs.readFileSync(`gfx/title/${n}.bin`)], num = (f, n) => +new RegExp('^' + n + ' = (\\d+)', 'm').exec(fs.readFileSync(OUT + f, 'utf8'))[1];
const rom = new Array(BANK * (BANKS + MORE)).fill(0xff), used = Array.from({ length: MORE }, (_, i) => [(BANKS + i) * BANK, (BANKS + i) * BANK + 0x2000, 'records']), say = []; const take = (at, data, name) => { data.forEach((v, i) => { rom[at + i] = v; }); used.push([at, at + data.length, name]); return at; };

// ---- the pieces ----
const pack = file('languages.bin'), count = num('unlang.inc', 'CL_ITEMS'), at = (i) => pack[i * 2] | pack[i * 2 + 1] << 8, pieces = Array.from({ length: count }, (_, i) => ({ name: 'languages', data: pack.slice(at(i), at(i + 1)) }));
const bitmap = art('bitmap'), screen = art('screen'), colour = art('colour');
pieces.push({ name: 'unpacker of the languages', data: file('cart-unlang.bin') }, { name: 'black hole', data: file('cart-hole.bin') }, { name: 'opening picture', data: [...bitmap, ...colour.slice(960)] }, // (its last colours: see cart_picture)
  { name: 'opening picture', data: [...screen, ...new Array(24).fill(0), ...colour.slice(0, 960)] },
  { name: 'show of the high scores', data: file('cart-show1.bin'), whole: true }, { name: 'show of the high scores', data: file('cart-show2.bin'), whole: true },
  { name: 'films', data: file('film-cart.prg').slice(2), whole: true }, { name: 'red zone', data: file('cart-zone.bin') });
const TOP = 0x3800, DIRECTORY = (pieces.length + 9) * 4; take(0, new Array(DIRECTORY).fill(0), 'directory'); take(TOP, new Array(0x800).fill(0), 'starting program');
// programs: straight copies, whole pages. The file of the game has a hole where other versions keep the picture.
const game = file('game-cart-raw.prg').slice(2), HOLE = [0x4400, 0x5700], part = (a, b) => game.slice(a - 0x801, b - 0x801); if (part(...HOLE).some((v) => v)) throw new Error('cart.js: the game has something at $4400-$56ff');
{ // sprites: the file holds them column by column, because that packs better (unfold_sprites in src/game/sprites.s puts them in order). Here they can lie as they are
  const lbl = fs.readFileSync(OUT + 'game-cart.map', 'utf8'), load = { DRAGON_DATA: 0xc500, SPRITE_DATA: 0x6400 }, groups = [...fs.readFileSync(OUT + 'pictures.s', 'utf8').matchAll(/\.byte <\((\w+) \+ (\d+)\), >\(\w+ \+ \d+\), (\d+), (\d+)/g)]; if (!groups.length || !/DRAGONS +00D100/.test(lbl) || !/SPRITES +006400/.test(lbl)) throw new Error('cart.js: sprites?');
  const from = { DRAGON_DATA: file('dragons.bin'), SPRITE_DATA: file('sprites.bin') }, p = { DRAGON_DATA: 0, SPRITE_DATA: 0 }; for (const n of Object.keys(from)) { const a = load[n] - 0x801; if (from[n].some((v, i) => game[a + i] !== v)) throw new Error('cart.js: the sprites are not at their place'); for (let i = 0; i < from[n].length; i++) game[a + i] = 0; }
  for (const [, n, first, count, step] of groups) for (let c = 0; c < 3; c++) for (let i = 0; i < +count; i++) for (let y = 0; y < 21; y++) game[load[n] - 0x801 + +first + i * step + y * 3 + c] = from[n][p[n]++]; }
const flags = [1, 2, 3, 4, 5, 6].flatMap((n) => file(`flag-${n}.prg`).slice(2)), PACKS = 0xa300;
const lists = [[{ name: 'language menu', to: 0x801, data: file('globe-cart-raw.prg').slice(2) }, { name: 'flags', to: PACKS, data: flags }], [{ name: 'game', to: 0x801, data: part(0x801, HOLE[0]) }, { name: 'game', to: HOLE[1], data: part(HOLE[1], 0x801 + game.length) }],
  [{ name: 'introduction', to: 0x801, data: file('intro-cart.prg').slice(2) }]];
// ---- places: a small piece inside one bank, its last slice as well; programs from the beginning of a page, long pieces from that of a slice on ----
const free = () => { const u = used.slice().sort((a, b) => a[0] - b[0]), f = []; let p = 0; for (const [a, b] of u) { if (a > p) f.push([p, a]); p = Math.max(p, b); } if (p < rom.length) f.push([p, rom.length]); return f; };
const place = (data, name, align, whole) => { let best = null; for (const [a, b] of free()) { let p = Math.ceil(a / align) * align; if (whole && (p % BANK) + Math.ceil(data.length / SLICE) * SLICE > BANK) p = Math.ceil(p / BANK) * BANK; if (p + data.length <= b && (!best || b - a < best[1])) best = [p, b - a]; }
  if (!best) throw new Error(`cart.js: no room for ${name} (${data.length} bytes)`); return take(best[0], data, name); };
const parts = []; for (const l of lists) { for (const x of l) { if (x.to + Math.ceil(x.data.length / 256) * 256 > 0xd000) throw new Error('cart.js: too long'); const a = place(x.data, x.name, 256); parts.push(a / BANK | 0, 0x80 + (a % BANK >> 8), x.to & 255, x.to >> 8, Math.ceil(x.data.length / 256)); } parts.push(255); }
const order = pieces.map((x, i) => [x, i]).sort((a, b) => b[0].data.length - a[0].data.length), dir = (i, a, n) => take(i * 4, [a % BANK & 255, 0x80 + (a % BANK >> 8), a / BANK | 0, Math.ceil(n / SLICE)], 'directory');
for (const [x, i] of order) { const small = x.data.length < 2000; dir(i, place(x.data, x.name, small ? 1 : SLICE, small || x.whole), x.data.length); } dir(pieces.length, TOP, 0x300);
{ const m = /^ITEM_SHAPES *= CL_ITEMS \+ (\d+)/m.exec(fs.readFileSync('src/game/cart.s', 'utf8')); if (!m || +m[1] !== pieces.length + 6 - count) throw new Error('cart.js: ITEM_SHAPES in src/game/cart.s is ' + (pieces.length + 6 - count)); }
[0, 1, 2].forEach((k) => { const d = file(`shape-${k}.bin`); dir(pieces.length + 6 + k, place(d, 'dragons', 1, true), d.length); }); // behind the lines of the films and the texts, see below
// the films (docs/BEFEJEZES.md): as on the disk, one behind the other in banks of their own; the last byte of their lines in the directory: blocks of 254 bytes.
// A film that is not there: the first one in its place; 4 comes behind the third, or not at all
const LANGS = /^LANGS = (.*)/m.exec(fs.readFileSync('Makefile', 'utf8'))[1].trim().split(' ');
const FILM_BANK = 16, films = [], filmAt = []; for (const n of [1, 2, 3, 4]) { const f = `${OUT}end${n}.prg`; if (!FILMS.includes(n)) { filmAt.push(n > 3 ? [0, 0] : filmAt[0]); continue; } const d = [...fs.readFileSync(f)]; filmAt.push([films.length, Math.ceil(d.length / 254)]); films.push(...d, ...new Array(-d.length & 255).fill(0xff)); }
filmAt.forEach(([p, n], i) => take((pieces.length + 1 + i) * 4, [p % BANK & 255, 0x80 + (p % BANK >> 8), FILM_BANK + (p / BANK | 0), n], 'directory')); 
// behind them the languages' files as on the disk (tools/langfile.js), for the introduction and the films: a list of such lines, then the files
const texts = Array.from({ length: num('unlang.inc', 'CL_LANGUAGES') }, (_, i) => file(`language-${LANGS[i]}.prg`)), line = (p, n) => [p % BANK & 255, 0x80 + (p % BANK >> 8), FILM_BANK + (p / BANK | 0), n]; if (films.length % BANK > BANK - 512) while (films.length % BANK) films.push(0xff);
const list = films.length; films.push(...new Array(texts.length * 4 + 255 & ~255).fill(0xff)); texts.forEach((t, i) => { line(films.length, Math.ceil(t.length / 254)).forEach((v, k) => { films[list + i * 4 + k] = v; }); films.push(...t); }); take((pieces.length + 5) * 4, line(list, 0), 'directory'); const text_bytes = films.length - list;
while (films.length % BANK) films.push(0xff);

// ---- the starting program ----
const menu = fs.readFileSync(OUT + 'globe.inc', 'utf8'), first = (n) => +new RegExp('^' + n + ' = (\\d+)', 'm').exec(menu)[1];
fs.writeFileSync(OUT + 'cart-rom.inc', `; generated by tools/cart.js\nENTRY = $080d\nMENU_LIST_SIZE = ${lists[0].length * 5 + 1}\nINTRO_LIST = ${(lists[0].length + lists[1].length) * 5 + 2}\nFIRST_CONTINENT = ${first('FIRST_CONTINENT')}\nFIRST_LINE = ${first('FIRST_ITEM')}\n.macro cart_parts\n        .byte ${parts}\n.endmacro\n`);
const run = (c, ...a) => execFileSync(c, a, { stdio: 'inherit' }); for (const n of ['cart', 'eapi']) run('ca65', '-g', '-I', 'src', '-I', 'build', '-o', `${OUT}${n}.o`, `src/${n}.s`); run('ld65', '-C', 'cfg/cart.cfg', '-o', OUT + 'cart-start.bin', '-Ln', OUT + 'cart.lbl', '-m', OUT + 'cart.map', OUT + 'cart.o', OUT + 'eapi.o');
[['cart-eapi.bin', TOP], ['cart-boot.bin', TOP + 0x300], ['cart-cold.bin', TOP + 0x600]].forEach(([n, a]) => file(n).forEach((v, i) => { rom[a + i] = v; }));

// ---- the .crt file: only the banks that are in use, and one empty one for the records ----
const be = (v, n) => Array.from({ length: n }, (_, i) => v / 256 ** (n - 1 - i) & 255), text = (t, n) => [...Buffer.from(t.padEnd(n, '\0'), 'latin1')];
const out = [...text('C64 CARTRIDGE   ', 16), ...be(0x40, 4), 1, 0, ...be(32, 2), 1, 0, 0, 0, 0, 0, 0, 0, ...text('ZSIRSARKANY', 32)], chip = (bank, load, data) => out.push(...text('CHIP', 4), ...be(0x2010, 4), ...be(2, 2), ...be(bank, 2), ...be(load, 2), ...be(0x2000, 2), ...data);
for (let b = 0; b < BANKS; b++) for (const h of [0, 1]) chip(b, h ? 0xa000 : 0x8000, rom.slice(b * BANK + h * 0x2000, b * BANK + (h + 1) * 0x2000)); chip(8, 0x8000, new Array(0x2000).fill(0xff));
for (let b = BANKS; b < BANKS + MORE; b++) chip(b, 0xa000, rom.slice(b * BANK + 0x2000, (b + 1) * BANK));
for (let p = 0; p < films.length; p += 0x2000) chip(FILM_BANK + (p / BANK | 0), p % BANK ? 0xa000 : 0x8000, films.slice(p, p + 0x2000));
fs.writeFileSync(OUT + 'zsirsarkany.crt', Buffer.from(out));
const sums = {}; for (const [a, b, n] of used) if (!(n === 'directory' && b - a === 4) && n !== 'records') sums[n] = (sums[n] || 0) + b - a; const total = Object.values(sums).reduce((a, b) => a + b, 0);
for (const [n, v] of Object.entries(sums).sort((a, b) => b[1] - a[1])) say.push(`${n} ${v}`); console.log(`build/zsirsarkany.crt: ${total} of ${rom.length} bytes in use (${say.join(', ')}), films ${films.length} in banks of their own (languages ${text_bytes} of them), the longest free piece ${Math.max(...free().map(([a, b]) => b - a))}`);
fs.writeFileSync(OUT + 'cart-rom.json', JSON.stringify({ sums, used: used.filter((u) => u[2] !== 'directory' && u[2] !== 'records'), total }));
