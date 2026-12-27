// Looks at the new tunes as music:   node tools/lint_tunes.js
// Lists every accented or long melody note outside its chord that does not move on by step, leaps above an octave,
// seconds between the two melodies, and parallel fifths or octaves between them and between melody and bass.
const { execFileSync } = require('child_process');
if (!process.env.LINT) {
  for (const [name, n] of [['LEAD_IN', 3], ['WIN_TUNE', 3], ['MENU_TUNE', 3]]) for (let k = 1; k <= n; k++)
    process.stdout.write(execFileSync('node', [__filename], { env: { ...process.env, LINT: name, [name]: k } }));
  process.exit();
}
const S = require('./song.js'), which = process.env.LINT, id = { LEAD_IN: 'slow', WIN_TUNE: 'win', MENU_TUNE: 'menu' }[which];
const part = S.PARTS.find((p) => p.id === id), end = id === 'slow' ? S.SONG.sections.find((s) => s.feel === 'field').from + 1 : part.end;
const inside = (e) => e.midi != null && e.bar >= part.from && e.bar < end;
const flat = (v) => S.songEvents(v).filter((e) => e.midi.length && inside({ ...e, midi: 1 })).map((e) => ({ ...e, midi: e.midi[0] }));
const lead = flat(0), bass = flat(1), two = S.arps().filter((e) => inside(e) && S.SONG.bars[e.bar][3]?.two);
const name = (m) => ['C', 'C#', 'D', 'Eb', 'E', 'F', 'F#', 'G', 'G#', 'A', 'Bb', 'B'][m % 12] + (Math.floor(m / 12) - 1);
const at = (list, t) => list.find((e) => e.start <= t + 1e-6 && e.end > t + 1e-6);
let tones = 0, notes = 0, out = [];
lead.forEach((e, i) => {
  const beat = e.start - e.bar * 4, chord = S.chordsOf(S.SONG.bars[e.bar]).filter((c) => c.at <= beat).pop(), next = lead[i + 1], len = e.end - e.start;
  const inChord = chord.notes.some((n) => (n - e.midi) % 12 === 0), step = next && Math.abs(next.midi - e.midi) <= 2;
  notes += len; if (inChord) tones += len;
  if (!inChord && !step && (len >= 1 || beat % 1 === 0)) out.push(`bar ${e.bar - part.from + 1} beat ${beat + 1}: ${name(e.midi)} over ${chord.name}, then ${next ? name(next.midi) : '-'}`);
  if (next && Math.abs(next.midi - e.midi) > 12) out.push(`bar ${e.bar - part.from + 1}: leap ${name(e.midi)}-${name(next.midi)}`);
  const b = at(bass, e.start); if (b && !inChord && len >= 1 && [1, 11, 6].includes((e.midi - b.midi) % 12)) out.push(`bar ${e.bar - part.from + 1} beat ${beat + 1}: ${name(e.midi)} grates on the bass ${name(b.midi)}`);
  const s = at(two, e.start), s2 = next && at(two, next.start), d = s && Math.abs(e.midi - s.midi) % 12;
  if (s && [1, 2, 10, 11].includes(d)) out.push(`bar ${e.bar - part.from + 1} beat ${beat + 1}: the two melodies ${name(e.midi)} / ${name(s.midi)}`);
  if (s && s2 && next.midi !== e.midi && s.midi !== s2.midi && [0, 7].includes(d) && Math.abs(next.midi - s2.midi) % 12 === d) out.push(`bar ${e.bar - part.from + 1} beat ${beat + 1}: parallel ${d ? 'fifths' : 'octaves'}`);
});
const secs = S.GRID[part.end * 4] - S.GRID[part.loop * 4], range = lead.map((e) => e.midi);
console.log(`${which} ${process.env[which]}: ${part.end - part.from} bars, ${name(Math.min(...range))}-${name(Math.max(...range))}, ${(100 * tones / notes).toFixed(0)} % of the melody's time on chord notes${out.map((x) => '\n    ' + x).join('')}`);
