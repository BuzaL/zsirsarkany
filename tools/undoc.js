// Makes a second copy of the sources that uses undocumented instructions of the 6510 where they do the same
// as two or three ordinary ones: node tools/undoc.js FROM TO. The sources themselves stay as they are.
// Only instructions that behave the same on every 6510 (NMOS) and 8500 are used:
//   lda M, tax        -> lax M        and #n, lsr  -> alr #n        and #n, clc -> anc #n (n < $80)
//   ldx M, txa        -> lax M        txa, clc, adc #n, tax  or  txa, sec, sbc #n, tax -> txa, axs #-n / #n
// Only the game and the music player are changed; the loader's timing is counted in ordinary instructions.
// (lax #n, ane, sha, shx, shy, tas and las are not: their result depends on the chip and its temperature.)
// An instruction is only joined with the one before it if no label stands between them: somebody may jump there.
// axs leaves another A and another carry behind, so it is used only where the next instructions need neither.
const fs = require('fs'), path = require('path'), [from, to] = process.argv.slice(2);
const count = {}, hit = (n) => { count[n] = (count[n] || 0) + 1; };
const parse = (l) => { const code = l.replace(/;(?=(?:[^"]*"[^"]*")*[^"]*$).*/, ''), m = /^\s*(?:([@\w]*):)?\s*(\S+)?\s*(.*?)\s*$/.exec(code); return { label: m[1] !== undefined || /^\s*:/.test(code), op: (m[2] || '').toLowerCase(), arg: m[3], blank: !code.trim() }; };
const value = (arg) => { const m = /^#(\$[0-9a-f]+|%[01]+|\d+)$/i.exec(arg); return m ? parseInt(m[1].replace(/^[$%]/, ''), m[1][0] === '$' ? 16 : m[1][0] === '%' ? 2 : 10) : null; };
const direct = (arg) => arg && arg[0] !== '#' && !/,\s*x\s*$/i.test(arg);
const USES_A = /^(sta|pha|tay|tax|cmp|adc|sbc|and|ora|eor|asl|lsr|rol|ror|bit)$/, SETS_A = /^(lda|txa|tya|pla)$/, USES_C = /^(adc|sbc|rol|ror|bcc|bcs|php)$/, SETS_C = /^(clc|sec|cmp|cpx|cpy)$/;
const KEEPS = /^(ldx|ldy|stx|sty|inx|iny|dex|dey|inc|dec|sta|pha|tay|tax)$/;
const BRANCH = /^(bcc|bcs|beq|bne|bmi|bpl|bvc|bvs|jmp)$/;
function target(L, i, arg) { // the line a branch goes to, -1 = not found nearby
  const anon = (l) => /^\s*:(?!:)/.test(l); let m = /^:(\++|-+)$/.exec(arg);
  if (m) { let n = m[1].length; const d = m[1][0] === '+' ? 1 : -1; for (let k = d > 0 ? i + 1 : i; k >= 0 && k < L.length; k += d) if (anon(L[k]) && !--n) return k; return -1; }
  for (let d = 1; d < 400; d++) for (const k of [i + d, i - d]) if (L[k] !== undefined && L[k].startsWith(arg + ':')) return k; return -1; }
function dead(L, i, a = false, c = false, deep = 0) { // are A and the carry overwritten before anybody looks at them, on every way?
  for (; i < L.length && !(a && c); i++) { const p = parse(L[i]); if (p.blank || !p.op) continue;
    if (!a && USES_A.test(p.op) && !(/^(asl|lsr|rol|ror)$/.test(p.op) && p.arg && p.arg.toLowerCase() !== 'a')) return false; if (!c && USES_C.test(p.op)) return false;
    if (BRANCH.test(p.op)) { const t = target(L, i, p.arg); if (t < 0 || deep > 3 || !dead(L, t, a, c, deep + 1)) return false; if (p.op === 'jmp') return true; continue; }
    if (SETS_A.test(p.op)) a = true; else if (SETS_C.test(p.op)) c = true; else if (/^(asl|lsr)$/.test(p.op)) c = true; else if (!KEEPS.test(p.op) && !(a && /^(and|ora|eor)$/.test(p.op))) return false; }
  return a && c; }
function change(text) {
  const L = text.split('\n');
  for (let i = 0; i < L.length; i++) {
    const p = parse(L[i]), next = (k) => { while (++k < L.length && parse(L[k]).blank); return k; }; if (!p.op) continue;
    const j = next(i), q = j < L.length ? parse(L[j]) : null; if (!q || q.label) continue;
    const swap = (name, arg) => { L[i] = L[i].replace(new RegExp(p.op + '\\s+' + p.arg.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'i'), name + ' ' + arg); L[j] = ';       ' + L[j].trim() + '   (done by ' + name + ')'; hit(name); };
    if (p.op === 'lda' && q.op === 'tax' && direct(p.arg)) swap('lax', p.arg);
    else if (p.op === 'ldx' && q.op === 'txa' && direct(p.arg) && !/,\s*y\s*$/i.test(p.arg)) swap('lax', p.arg);
    else if (p.op === 'and' && p.arg[0] === '#' && q.op === 'lsr' && !q.arg) swap('alr', p.arg);
    else if (p.op === 'and' && q.op === 'clc' && value(p.arg) !== null && value(p.arg) < 128) swap('anc', p.arg);
    else if (p.op === 'txa' && (q.op === 'clc' || q.op === 'sec')) { const k = next(j), r = parse(L[k] || ''), m = next(k), s = parse(L[m] || '');
      if (r.op === (q.op === 'clc' ? 'adc' : 'sbc') && r.arg[0] === '#' && !r.label && s.op === 'tax' && !s.label && dead(L, m + 1)) {
        L[j] = `        axs #${q.op === 'clc' ? `<(-(${r.arg.slice(1)}))` : r.arg.slice(1)}`; L[k] = ';       ' + L[k].trim() + '   (done by axs)'; L[m] = ';       tax'; hit('axs'); } }
  }
  return L.join('\n');
}
(function walk(a, b) { fs.mkdirSync(b, { recursive: true }); for (const f of fs.readdirSync(a)) { const x = path.join(a, f), y = path.join(b, f);
  if (fs.statSync(x).isDirectory()) walk(x, y); else if (/\.s$/.test(f) && /[\\/](game|music)[\\/]/.test(x) && f !== 'data.s') fs.writeFileSync(y, '.setcpu "6502X"\n' + change(fs.readFileSync(x, 'utf8'))); else fs.copyFileSync(x, y); } })(from, to);
console.log('undocumented instructions:', Object.entries(count).map(([n, c]) => `${c} ${n}`).join(', '));
