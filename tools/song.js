// The whole music: joins the parts in tools/song/ (notes, chords, sections, tempo are written there) and works out times,
// drums and arpeggios. The page, the MIDI, the SID data and the game all read this.
// The syntax of the bars is explained in song/common.js.
//
// The bars lie one after the other in this order. First the main line: it begins with the longest lead-in, so everything
// behind it has the same bar number whatever is heard before it. The other two lead-ins and the vortex lie at the end and
// jump into it ("to"); for the game their bars count from 0 as well.
const LEAD = require('./song/1-leadin.js');
const PARTS = [
  { id: 'lead3', stage: true, to: 'field', sections: LEAD[3] },
  { id: 'field', sections: [...require('./song/1-slow.js'), ...require('./song/2-fast.js')] }, // may be played several times
  { id: 'hole', sections: require('./song/3-hole.js') }, // the last two bars: everything falls, silence
  { id: 'sad', sections: require('./song/4-sad.js') }, // goes round after the silence
  { id: 'win', extra: true, sections: require('./song/5-win.js') },
  { id: 'menu', extra: true, sections: require('./song/6-menu.js') },
  { id: 'lead1', extra: true, stage: true, to: 'field', sections: LEAD[1] },
  { id: 'lead2', extra: true, stage: true, to: 'field', sections: LEAD[2] },
  { id: 'vortex', extra: true, stage: true, to: 'swallow', sections: require('./song/7-vortex.js') },
];
// What the player can start (music_part): the songs of the five stages, then the other tunes.
const SONGS = [['stage1', 'lead1'], ['stage2', 'lead2'], ['stage3', 'lead3'], ['stage4', 'lead1'], ['vortex', 'vortex'], ['win', 'win'], ['menu', 'menu'], ['sad', 'sad']];
// The kinds of sections, in the order of the columns in src/music/instruments.s and src/game/level.s.
const FEELS = ['start', 'field', 'zig', 'field2', 'hole', 'horizon', 'void', 'sad', 'win', 'menu', 'vortex'];
const SONG = {
  title: 'Zsírsárkány',
  tempo: 160,
  sig: { B: -1 }, // D minor
  sections: [], // { from: first bar, name, rate, feel }
  bars: [],
  scenes: {}, // first bar -> name
  rit: {}, // beat -> rate, where the tempo changes inside a section
};
let SWALLOW; // the bar in which everything falls
for (const part of PARTS) {
  part.from = part.loop = SONG.bars.length; // loop: where it goes on after its last bar
  for (const { name, rate, rateEnd, feel, fall, bars, loop, slide, arp, drums } of part.sections) {
    if (!FEELS.includes(feel)) throw Error(`section ${name}: unknown feel "${feel}"`);
    const from = SONG.bars.length, beats = bars.length * 4;
    if (rateEnd) for (let b = 0; b < beats; b++) SONG.rit[from * 4 + b] = rate + (rateEnd - rate) * b / (beats - 1);
    if (fall) { SWALLOW = from + bars.length - 1; fall.forEach((r, i) => { SONG.rit[SWALLOW * 4 + i] = r; }); }
    if (loop) part.loop = from;
    SONG.sections.push({ from, name, rate, feel, slide, arp, drums }); SONG.scenes[from] = name; SONG.bars.push(...bars);
  }
  part.end = SONG.bars.length;
}
const MAIN_BARS = PARTS.filter((p) => !p.extra).at(-1).end; // the main line
const part = (id) => PARTS.find((p) => p.id === id);
// The bars that are heard when song n of SONGS starts: again = how many more times the field is played, rounds = how
// often a tune goes round. Every bar as its number in SONG.bars; the first bar of what comes after them is "next".
const heard = (n, again = 0, rounds = 1) => {
  const p = part(SONGS[n][1]), run = (a, b) => Array.from({ length: b - a }, (_, i) => a + i), field = part('field'), sad = part('sad');
  const end = [...run(SWALLOW, sad.from), ...run(sad.from, sad.end)]; // what follows when nobody goes on
  if (!p.stage) return [...run(p.from, p.end), ...Array(rounds - 1).fill(run(p.loop, p.end)).flat()];
  if (p.to === 'swallow') return [...run(p.from, p.end), ...end];
  return [...run(p.from, p.end), ...Array(again + 1).fill(run(field.from, field.end)).flat(), ...run(field.end, SWALLOW), ...end];
};
const sectionOf = (bar) => SONG.sections.filter((s) => s.from <= bar).pop();
// Beats to seconds and back, since every section has its own speed.
const rateAt = (beat) => SONG.rit[beat] ?? sectionOf(Math.floor(beat / 4)).rate;
const GRID = [0]; // start of every beat in seconds, at the written tempo
for (let b = 0; b < SONG.bars.length * 4; b++) GRID.push(GRID[b] + 60 / (SONG.tempo * rateAt(b)));
const secAt = (beat) => {
  const i = Math.min(Math.floor(beat), GRID.length - 2);
  return GRID[i] + (beat - i) * (GRID[i + 1] - GRID[i]);
};
const beatAt = (sec) => {
  if (sec >= GRID.at(-1)) return GRID.length - 1;
  let i = 0; while (GRID[i + 1] <= sec) i++;
  return i + (sec - GRID[i]) / (GRID[i + 1] - GRID[i]);
};
const parseVoice = (s) => {
  let at = 0;
  return s.split(' ').map((t) => {
    const [p, d] = t.split(':');
    const e = { at, len: +d, notes: p === 'r' ? [] : p.split('+') };
    at += e.len;
    return e;
  });
};
const parsePitch = (n) => {
  const [, step, acc, oct] = n.match(/^([A-G])([#b]?)(\d)$/);
  const alter = acc === '#' ? 1 : acc === 'b' ? -1 : 0;
  const midi = 12 * (+oct + 1) + { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 }[step] + alter;
  return { step, alter, oct: +oct, midi };
};
// Which accidental must be printed, given the key and what the bar already showed.
const accidentalTracker = () => {
  const seen = {};
  return ({ step, alter, oct }) => {
    const k = step + oct, now = k in seen ? seen[k] : SONG.sig[step] || 0;
    seen[k] = alter;
    return now === alter ? null : alter;
  };
};
// Short notes share a beam: eighths inside half a bar, sixteenths inside a beat.
const beamed = (a, b) => !!(a && b && a.len <= 1 && b.len <= 1 && a.notes.length && b.notes.length &&
  Math.floor(a.at / (a.len < 1 || b.len < 1 ? 2 : 4)) === Math.floor(b.at / (a.len < 1 || b.len < 1 ? 2 : 4)));

const voiceToAbc = (s, chords, scene) => {
  const acc = accidentalTracker(), ev = parseVoice(s);
  const names = Object.fromEntries((chords || '').split(' ').filter(Boolean).map((c) => c.split('@').reverse()));
  return ev.map((e, i) => {
    const one = (n) => {
      const p = parsePitch(n), a = acc(p);
      const letter = p.oct >= 5 ? p.step.toLowerCase() + "'".repeat(p.oct - 5) : p.step + ','.repeat(4 - p.oct);
      return (a === null ? '' : { 1: '^', 0: '=', '-1': '_' }[a]) + letter;
    };
    const body = !e.notes.length ? 'z' : e.notes.length > 1 ? '[' + e.notes.map(one).join('') + ']' : one(e.notes[0]);
    return (names[e.at] ? `"${names[e.at]}"` : '') + body + (e.len > 1 ? (e.len % 1 ? e.len * 2 + '/2' : e.len) : e.len < 1 ? '/' : '') + (beamed(e, ev[i + 1]) ? '' : ' ');
  }).join('').replace(/^/, scene ? `"^${scene}"` : '');
};
const songToAbc = (perLine) => {
  let out = 'X:1\nM:4/4\nL:1/8\n%%score {RH LH}\nK:Dm\nV:RH clef=treble\nV:LH clef=bass-8\n';
  const n = MAIN_BARS;
  const dense = (i) => perLine === 2 && SONG.bars[i] && SONG.bars[i][1].split(':.5').length > 9; // on a phone, bars full of sixteenths get a line of their own
  for (let i = 0, count; i < n; i += count) {
    count = dense(i) || dense(i + 1) ? 1 : perLine;
    const row = SONG.bars.slice(i, i + count);
    const join = (f) => row.map((b, j) => {
      const k = i + j + 1;
      return f(b, i + j) + (k === n ? '|]' : SONG.scenes[k] ? '||' : '|');
    }).join(' ');
    out += `[V:RH] ${join((b, i) => voiceToAbc(b[1], b[0], SONG.scenes[i]))}\n[V:LH] ${join((b) => voiceToAbc(b[2]))}\n`;
  }
  return out;
};
// Straight eighths, except in the jazz ending where the off-beat lands late.
const swing = (x, bar) => (sectionOf(bar).feel === 'jazz' ? Math.floor(x / 2) + (x % 2 ? 2 / 3 : 0) : x / 2);
// Flat list of events with times in beats, one per printed note or rest.
const songEvents = (voice) => SONG.bars.flatMap((b, i) => parseVoice(b[voice + 1]).map((e) => ({
  bar: i, start: i * 4 + swing(e.at, i), end: i * 4 + swing(e.at + e.len, i), accent: e.at % 2,
  midi: e.notes.map((n) => parsePitch(n).midi - 12 * voice),
})));
// Drum part as [beat, drum, loudness].
const DRUM_KEYS = { k: 'kick', s: 'snare', h: 'hat', z: 'zap' };
const drumHits = () => SONG.bars.flatMap((row, bar) => {
  const { feel, from, drums } = sectionOf(bar), n = bar - from, b = bar * 4, hits = [], hit = (t, d, g = 1) => hits.push([b + t, d, g]);
  const each = (list, d, g) => list.forEach((t) => hit(t, d, g));
  const own = row[3]?.drums ?? drums?.[n % drums.length]; // written out: sixteen steps, see common.js
  if (own !== undefined) { if (own.length !== 16) throw Error('drums need 16 steps: ' + own); [...own].forEach((c, i) => { if (c !== '-') hit(i / 4, DRUM_KEYS[c]); }); return hits; }
  if (feel === 'field' || feel === 'field2' || feel === 'zig') {
    each(n % 2 ? [0, 1.5, 2.5] : [0, 2, 2.75], 'kick'); each([1, 3], 'snare'); each(feel === 'field' ? [0.5, 3.5] : [0.5, 2.25, 3.5], 'hat');
    if (feel !== 'zig' && n % 2) hit(3.5, 'zap');
    if (feel === 'zig' && n % 4 === 3) { each([0.5, 1.5], 'zap'); hit(3.5, 'snare', 0.9); }
  } else if (feel === 'hole') { // the beat keeps getting denser
    each([0, 1, 2, 3], 'kick'); each(n < 4 ? [1.5, 3.5] : [0.5, 1.5, 2.5, 3.5], 'snare', 0.8);
    each(n < 8 ? [0.75, 2.75] : [0.25, 0.75, 1.25, 1.75, 2.25, 2.75, 3.25, 3.75], 'hat', 0.9);
  } else if (feel === 'horizon' && bar !== SWALLOW) for (let t = 0; t < 4; t += 0.25) hit(t, t % 0.5 ? 'snare' : 'kick', n ? 0.75 + t / 16 : 0.7);
  return hits;
});
// The chip's third voice: broken chords in sixteenths. Chord symbols show the notes.
// Other ways to break them, as [start, length, which of the eight notes], in 32nds of a bar:
const STYLES = {
  eighth: [0, 1, 2, 3, 4, 3, 2, 1].map((n, k) => [k * 4, 4, n]),
  fast: Array.from({ length: 32 }, (_, k) => [k, 1, k % 8]),
  none: [],
};
const chordNotes = (root, kind) => {
  let r = parsePitch(root + '4').midi; if (r > 67) r -= 12;
  const c = kind === 'm' ? [0, 3, 7] : kind === 'dim7' ? [0, 3, 6] : [0, 4, 7];
  return [...c, 12, c[1] + 12, c[2] + 12, c[1] + 12, 12].map((x) => r + x);
};
const chordsOf = (bar) => [...bar[0].matchAll(/([A-G][#b]?)(m|dim7|)@(\d)/g)].map((m) => ({ name: m[1] + m[2], at: m[3] / 2, notes: chordNotes(m[1], m[2]) }));
const arps = () => SONG.bars.flatMap((bar, i) => { // midi: null = a rest
  const { feel, arp } = sectionOf(i), style = bar[3]?.arp ?? arp ?? (feel === 'horizon' && i !== SWALLOW ? 'fast' : undefined), ev = (from, to, midi) => ({ bar: i, start: i * 4 + from, end: i * 4 + to, midi });
  if (bar[3]?.two) return parseVoice(bar[3].two).map((e) => ev(e.at / 2, (e.at + e.len) / 2, e.notes.length ? parsePitch(e.notes[0]).midi : null));
  const chords = chordsOf(bar); if (!chords.length) return [];
  if (style) {
    const out = []; let at = 0;
    for (const [t, len, n] of [...STYLES[style], [32, 0, 0]]) {
      if (t > at) out.push(ev(at / 8, t / 8, null));
      if (len) out.push(ev(t / 8, (t + len) / 8, chords.filter((c) => c.at <= t / 8).pop().notes[n]));
      at = t + len;
    }
    return out;
  }
  const { notes } = chords[0];
  if (i === SWALLOW) return Array.from({ length: 12 }, (_, k) => ev(4 * (k / 12) ** 1.5, 4 * ((k + 1) / 12) ** 1.5, notes[7 - k % 8]));
  return Array.from({ length: 16 }, (_, k) => ev(k / 4, (k + 1) / 4, notes[k % 8]));
});
module.exports = { PARTS, SONGS, heard, part, FEELS, SWALLOW, SONG, MAIN_BARS, chordsOf, parseVoice, parsePitch, accidentalTracker, beamed, songToAbc, songEvents, secAt, rateAt, sectionOf, drumHits, arps, GRID };
