// Is a language file fit for the game?   node tools/checktexts.js src/texts/xx.txt ...
// Checks the names, the room for every line, the letters and the total size. Lengths are counted in characters of the screen
// (tools/letters.js), so a Thai vowel above its consonant or an Arabic lam-alef does not count extra.
const fs = require('fs'), path = require('path'), letters = require('./letters.js'); let bad = 0; const { BASE, SLOTS, EXTRA, ROOM, CENTRED, BLANKS } = letters;
const read = (f) => fs.readFileSync(f, 'utf8').split('\n').map((x) => x.match(/^(\w+)\s*=\s"(.*)"/)).filter((m) => m).map((m) => [m[1], m[2]]);
const model = read(__dirname + '/../src/texts/en.txt').map((t) => t[0]);
const most = (n) => n === 'name' || n === 'best' ? 24 : /^(players|dragon\d|mode|shot|stage)$/.test(n) ? 12 : /^colour/.test(n) ? 9 : /^(weapon|mode\d|cpu)/.test(n) ? 15 : /^shot\d/.test(n) ? 15 : /^set/.test(n) ? 21 : /^stage\d/.test(n) ? 25 : /^(ready|hole)$/.test(n) ? 24 : /^(yes|mainmenu)$/.test(n) ? 20 : CENTRED.includes(n) || BLANKS.includes(n) ? 40 : 36;
const common = { [letters.picture('en', ' ')]: 1 }; for (const c of BASE) common[letters.glyph(c).join()] = 1;
for (const f of process.argv.slice(2)) { const lang = path.basename(f, '.txt'), T = read(f), H = Object.fromEntries(T), e = [], S = {}, N = {};
  for (const n of model) if (!(n in H)) e.push('missing: ' + n); for (const n in H) if (!model.includes(n)) e.push('unknown: ' + n);
  if (e.length) { console.log(f, e.join('; ')); bad++; continue; }
  for (const [n, t] of T) { try { S[n] = letters.compose(lang, n, t); N[n] = letters.names(lang, n, t); } catch (x) { e.push(`${n}: ${x.message}`); S[n] = []; N[n] = []; continue; }
    const k = S[n].length; if (!k && n !== 'name') e.push(n + ' is empty'); if (/line$|title$/.test(n)) { if (k !== 24) e.push(`${n} has ${k} letters, must have exactly 24`); } else if (k > most(n)) e.push(`${n} has ${k} letters, at most ${most(n)}`); }
  const at = (n) => N[n].map((c) => [...c].length > 1 ? '#' : c).join(''), turned = /^(he|ar|fa|ur)$/.test(lang);
  if (H.topline !== '000000              0:00') e.push('topline must stay as it is');
  if (!/^.\.00 .{5} 000 ..\.000000$/u.test(at('lowline'))) e.push('lowline must look like "R.00 TEMPO 000 HI.000000": 1 letter, 5 letters, 2 letters, the rest unchanged');
  if (!at('toptitle').slice(12).startsWith('CLAUDE')) e.push('toptitle: CLAUDE must begin at the 13th place'); if (N.lowtitle[14] !== ' ' && N.lowtitle[15] !== ' ') e.push('lowtitle: the colour changes behind the 15th place, so place 15 or 16 must be a blank, the word(s) for "space bar" behind it');
  [0, 1, 2, 3].forEach((i) => { if (!H['stage' + i].startsWith(`${i + 1}. `)) e.push(`stage${i} begins with "${i + 1}. "`); });
  if (!/999999/.test(H.holes)) e.push('holes needs 999999'); for (const n of ['eaten', 'saved', 'crashed']) if ((H[n].match(/\d/g) || []).join() !== '1') e.push(`${n} needs a single 1 for the number, and no other digit`);
  if (!/ $/.test(at('yours'))) e.push(turned ? 'yours begins with a blank: it stands to the left of the number' : 'yours ends with a blank');
  if (S.yours.length + 8 + S.newhigh.length > 38) e.push('yours and newhigh together: at most 30 letters');
  const plan = letters.assign(common, Object.entries(S)), size = Object.entries(S).filter(([n]) => n !== 'topline' && n !== 'name' && n !== 'best').reduce((a, [n, s]) => a + s.length + (CENTRED.includes(n) && s.length < 39 ? 2 : BLANKS.includes(n) ? (40 - s.length) >> 1 : 0), 0) + (plan.extra.length + 2 * plan.instead.length) * plan.size + 1;
  if (plan.during > SLOTS) e.push(`hole, turn and lowline use ${plan.during} letters beyond the common ones, at most ${SLOTS}`); if (plan.instead.length > plan.spare) e.push(`${plan.count} different letters beyond the common ones, at most ${SLOTS + EXTRA + plan.spare}`);
  if (plan.instead.length && ['best', 'saving'].some((k) => S[k].some((p) => plan.instead.includes(p)))) e.push('best and saving use too many letters of their own');
  if (size > ROOM) e.push(`${size} bytes, at most ${ROOM}: ${size - ROOM} letters too many`);
  console.log(`${f}: ${e.length ? e.join('\n    ') : `fits, ${size} bytes of ${ROOM}, ${plan.count} letters of its own`}`); bad += e.length ? 1 : 0; }
process.exit(bad ? 1 : 0);
