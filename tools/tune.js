// The tune of the language menu, for src/tune.s. "D5:2" = note, length in beats; r = rest; i3 = instrument; c1 = chord (row of ARPS).
const BEAT = 24; // pictures
const PC = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 }, num = (p) => { const [, l, a, o] = p.match(/^([A-G])([#b]?)(\d)$/); return 12 * +o + PC[l] + (a === '#' ? 1 : a === 'b' ? -1 : 0) + 1; };
const voice = (text) => { let last = 0, at = 0; const o = []; for (const t of text.trim().split(/\s+/)) { if (/^[ic]\d+$/.test(t)) { o.push((t[0] === 'i' ? 0x60 : 0x70) + +t.slice(1)); continue; }
  const [p, d] = t.split(':'), n = Math.round((at + +d) * BEAT) - Math.round(at * BEAT); at += +d; if (n < 1 || n > 126) throw new Error('tune.js: ' + t); if (n !== last) { o.push(0x80 + n); last = n; } o.push(p === 'r' ? 0 : num(p)); } o.push(255); return { bytes: o, beats: at }; };
const bass = 'i0 D2:1 r:.5 D3:.5 A2:.5 r:.5 D3:1   D2:1 r:.5 D3:.5 C3:.5 r:.5 A2:1   F2:1 r:.5 F3:.5 C3:.5 r:.5 F3:1   G2:1 r:.5 G3:.5 D3:.5 r:.5 C3:1';
const off = 'i1 ' + ['D4 1', 'D4 1', 'F4 2', 'G3 1'].map((x) => { const [n, c] = x.split(' '); return `r:.5 c${c} ${n}:.25 r:.75 ${n}:.25 r:.75 ${n}:.25 r:.75 ${n}:.25 r:.25`; }).join(' ');
const melody = `D5:.5 F5:.5 G5:1 r:.5 A5:.5 G5:.5 F5:.5   D5:1.5 r:.5 A4:.5 C5:.5 D5:1   F5:.5 A5:.5 C6:1 r:.5 A5:.5 G5:.5 F5:.5   G5:2.5 r:.5 F5:.5 G5:.5
  A5:.5 C6:.5 D6:1 r:.5 C6:.5 A5:.5 G5:.5   F5:1.5 r:.5 D5:.5 F5:.5 G5:1   A5:.5 G5:.5 F5:1 r:.5 D5:.5 C5:.5 A4:.5   D5:2.5 r:1.5
  A5:1 r:.5 A5:.5 A5:.5 G5:.5 A5:1   F5:1 r:.5 F5:.5 F5:.5 D5:.5 F5:1   C6:1 r:.5 A5:.5 C6:.5 D6:.5 C6:1   D6:.5 C6:.5 A5:.5 G5:.5 F5:.5 D5:.5 C5:1
  D5:.5 F5:.5 A5:1 D6:1.5 r:.5   C6:.5 A5:.5 F5:1 A5:1.5 r:.5   G5:.5 A5:.5 C6:1 A5:.5 G5:.5 F5:1   G5:1 F5:.5 D5:.5 C5:1 r:1`;
const ARPS = [[0, 0, 0, 0], [0, 3, 7, 12], [0, 4, 7, 12]];
const INSTRUMENTS = [ // waveform, attack/decay, sustain/release, pulse width, shift in semitones
  [0x11, 0x08, 0x88, 0, 0],    // bass
  [0x41, 0x04, 0x20, 6, 0],    // chords
  [0x41, 0x09, 0x00, 1, 0],    // North America: banjo
  [0x11, 0x46, 0xa6, 0, 12],   // South America: pan flute
  [0x41, 0x29, 0x89, 4, 0],    // Europe: accordion
  [0x11, 0x07, 0x05, 0, 0],    // Africa: marimba
  [0x41, 0x0a, 0x2a, 2, 12],   // Asia: koto
  [0x21, 0x39, 0x79, 0, -12],  // Oceania: something like a didgeridoo
];
const LEAD = { 2: 2, 3: 3, 1: 4, 4: 5, 5: 6, 6: 7 }; // continent (number in gfx/languages.txt) -> instrument
module.exports = (continents) => { const v = [bass, off, melody].map(voice); if (v.some((x) => v[2].beats % x.beats)) throw new Error('tune.js: the voices do not come round together: ' + v.map((x) => x.beats));
  const col = (n, k) => `${n}: .byte ${INSTRUMENTS.map((i) => i[k] & 255)}\n`;
  return { size: v.reduce((a, x) => a + x.bytes.length, 0), text: v.map((x, i) => `voice_${i}: .byte ${x.bytes}\n`).join('') + 'voice_lo: .lobytes voice_0, voice_1, voice_2\nvoice_hi: .hibytes voice_0, voice_1, voice_2\n' + col('i_wave', 0) + col('i_attack', 1) + col('i_sustain', 2) + col('i_pulse', 3) + col('i_octave', 4) + `arps: .byte ${ARPS.flat()}\nlead_instrument: .byte ${continents.map((k) => LEAD[k])}\n` }; };
