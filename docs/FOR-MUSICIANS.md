# For musicians: writing music for Zsírsárkány (Grease Dragon)

This is for somebody who is at home in a tracker but not in C64 code. All numbers come from the game's present player and music. Magyarul: [ZENESZNEK.md](ZENESZNEK.md).

**In short:** please send an `.xm` module with four channels: 1 melody, 2 chords, 3 bass, 4 drums. One bar is 16 rows, the speed is 6. Start from [`tools/musician/template.xm`](../tools/musician/template.xm): the present music of the first level, with samples made of the game's own instruments. Patterns 0-2 of the template are lead-in A, 3-8 the field, 9-12 the black hole. You need not keep any of the present melodies, but please keep the numbers of bars and the tempos.

## 1. Which tunes are needed?

Everything is in 4/4. The game counts bars from 0, and so do we here.

| Tune | Where it is heard | Mood | Bars | Tempo (BPM) | Length |
|---|---|---|---|---|---|
| Lead-in A | beginning of levels 1 and 4 | awakening, layer by layer | 12 | 160 | 18 s |
| Lead-in B | beginning of level 2 | countdown, gets faster | 8 | 120 → 168 | 13.5 s |
| Lead-in C | beginning of level 3 | a long road, coming from far away | 16 | 160 (faster in level 3, see below) | 24 s |
| Field | levels 1, 2, 4 | driving, a struggle; three sections: field, zigzag, denser | 8 + 8 + 8 | 168, 176, 180 | 33 s |
| Black hole | end of levels 1-4 | tighter and tighter | 12 + 2, fall 1, silence 1 | 180 → 190 | 21.5 s |
| Vortex | level 5 | dizzy, faster all the way | 60 (three sections of 20) | 195 → 352 | 54 s |
| Sad | the hole has swallowed everybody; under it a question, a countdown, statistics | a quiet farewell | 12, loops | 76 | 38 s |
| Victory | end of a level, high scores, films | a shout of 2 bars, then a march | 2 + 12, the 12 loop | 136 | 3.5 + 21 s |
| Menu | menu, a part of the films | calm, expectant | 24, loops | 144 | 40 s |
| Language menu | the very first screen | light, travelling; each continent has its own lead instrument | 16, loops | 125 | 31 s |

The language menu has a small player of its own. Leave it for last, or leave it as it is.

**How a level is put together:** a lead-in, then always the field from bar 16 and the hole from bar 40. After a shorter lead-in the counter jumps to 16.

| Bar | What happens in the game | A must? |
|---|---|---|
| 0 | the level begins | yes |
| 4 | level 3: the first waves of rocks | nice if something moves here |
| 16 | asteroid field, the big rocks arrive | **yes, a new section** |
| 24 | zigzag, faster rocks | **yes, a new section** |
| 32 | denser rocks | **yes, a new section** |
| 40 | "BLACK HOLE!" | **yes, the greatest change** |
| 48 | levels 2 and 3: the red zone starts to move | nice if the tension rises |
| 52 | event horizon, the strongest pull | **yes, a new section** |
| 54 | the hole swallows: everything falls and slows down | **yes**; the player makes the fall out of one held note |
| 55 | complete silence | **yes** |

After a victory the dragons dance for the first 4 bars (2 bars of shout, 2 of the march), then the statistics appear.

**Please note:**
- **Any section may be a beginning.** After a death the music goes on from the first bar of the section: 0, 16, 24, 32, 40, in the vortex 0, 20, 40. These bars must work without what comes before them.
- **Level 3 has no field of its own:** it plays the first 24 bars of the vortex twice in a row at its own tempo: the level goes from 190 to 325 in normal mode, 185 to 275 in easy, 230 to 366 in hard. So write the vortex to work at 185 and at 350: a melody at half speed, no note shorter than an eighth.
- **Joints:** lead-ins A and B should lead into the beginning of the field, C into the beginning of the vortex. The end of the field and bar 23 of the vortex lead into the hole; bar 23 of the vortex into its own beginning as well. In the present music the step from A major to D minor does that.
- **Only the first 32 bars of the vortex are new material.** Bars 32-47 are bars 0-15 again, two semitones higher; bars 48-59 are bars 20-31 unchanged. This saves memory, please keep it.
- **Shared material now:** the same eight-bar theme is heard in the field, in the denser section (a tone higher), in the hole (slowed down), in the vortex, in the sad tune and at the end of the menu. Building on one such theme is a good idea: it holds the game together and takes little room.

**Free:** melody, harmony, key, rhythm, drums, how each section is built. The length of a lead-in too, within 16 bars, but that changes how long the level lasts, so ask first.

## 2. What can the machine do?

**There are three voices, three notes at a time.** The game uses two of them as well:

| Voice | In the music | Who takes it away? |
|---|---|---|
| 1 | melody | **nobody, it is always heard** |
| 2 | broken chords, or a second melody | shots: in CLASSIC mode all of it while a shot lasts (about 0.14 s; 2-4 times a second depending on the weapon, 7 times with the machine gun), in PREMIX mode three quarters of the time |
| 3 | bass, and the drums as well | explosions: a medium one for about 0.2 s, a big one for about 0.75 s |

So what matters belongs into voice 1, and the melody has to stand without the other two. In the menu, the sad tune and the victory nobody shoots, so there voice 2 counts fully.

- **Drums** are not samples but noise and quickly falling tones on the bass voice: kick 70 ms, snare 80 ms, hi-hat 20 ms. While one sounds the bass is silent, then it goes on. There is also a "zap" (140 ms), which takes the chord voice. One drum at a time, on the grid of sixteenths. In level 3, wherever the music runs at least 25% above its written tempo, drums last half as long.
- **Chords** on one voice only as broken chords: in sixteenths, eighths or a run of thirty-seconds. The player does not know the trackers' 0xy arpeggio.
- **Range** (C-4 = middle C): at present the bass moves between D-1 and F-3, the melody between G-4 and G-6, the chords between G#3 and D-6. The chip reaches about A#7.
- **Shortest note:** a thirty-second. In fast sections an eighth is the sensible limit. No triplets, no swing: everything goes onto this grid.
- **No loudness per note.** Accents come from pitch, length, drums and rests.
- **Happens by itself:** a held melody note begins to sway slightly after 0.16 s (about 6 Hz), melody notes that touch each other and are at least an eighth long slide into each other within 80 ms (can be switched off per section), and the melody takes a short breath at the end of every note.

**Instruments.** Each voice has one, which may change with the section but not with the note. These are used now:

| Voice, section | Waveform | Pulse width | Attack / decay | Sustain (of 15) |
|---|---|---|---|---|
| Melody, most places | pulse | drifts between 19 and 68%, there and back in 0.85 s | 16 / 48 ms | 11-12 |
| Melody, hole and horizon | sawtooth, stronger vibrato | | 16 / 48 ms | 12-13 |
| Melody, sad | triangle | | 24 / 72 ms | 14 |
| Chords | narrow pulse | between 6 and 56%, slowly (2.5 s) | 8 / 24 ms | 3-7 |
| Bass | sawtooth, pulse at the horizon | | 8 / 24 ms | 12-15 |

What can be set for an instrument: waveform, narrowest pulse width, speed of the drift, attack and decay (one common number, because of a bug in the chip), sustain, depth of the vibrato. For the bass also where the filter rests and how far it opens with every note.

- **Filter:** there is one, a low-pass with full resonance, on the bass only. It opens with every bass note and closes again within about 0.1-0.2 s.
- **6581 or 8580?** The music is made for the old chip, the 6581. Its filter differs from machine to machine, so do not let the sound depend on it. It plays on an 8580 as well, only the colour of the bass is different.
- **PAL machine, 100 steps a second:** envelopes, slides and drums move in steps of 10 ms, whatever the tempo.
- **Fastest tempo** now: 366 BPM (level 3, hard); please do not go beyond that.

**How much fits?** Little, because the game nearly fills the machine. All the notes together take 2.3 kB now. That holds 158 stored bars, made of 150 different one-voice bars: 90 melody, 16 chords, 44 bass with drums.

- The notes themselves have room for 1024 bytes, 959 are taken. A new bar of melody takes 6 bytes on average, one of bass 8, one of chords 12.
- **Whatever repeats is free, even if you move the whole bar up or down.** The bar's place in the song costs only 6 bytes.
- Rule of thumb for all the music: at most about 90 different bars of melody, 45 of bass and drums, 16 ways to break chords. Fewer is better.

## 3. Which format?

**`.xm`, a FastTracker 2 module.** [OpenMPT](https://openmpt.org) (Windows, BSD) and [MilkyTracker](https://en.wikipedia.org/wiki/MilkyTracker) (Windows, macOS, Linux, GPL) save it; both are free.

| | |
|---|---|
| Channels | 1 melody, 2 chords or second melody, 3 bass, 4 drums. One note at a time in each |
| Rows | **1 bar = 16 rows**, a row is a sixteenth. A pattern has 64 rows (4 bars); a shorter one is fine if it is a multiple of 16. Begin a new section with a new pattern |
| Speed | **always 6**, then the module's BPM is the real one. In the vortex 3 (`F03`) and half the BPM, because a module only goes up to 255 |
| Files | one for each tune: `lead-in-a`, `lead-in-b`, `lead-in-c`, `field`, `hole`, `vortex`, `sad`, `victory`, `menu` |
| Names of notes | middle C is C-4 in MilkyTracker; OpenMPT calls the same note C-5. Play the drums at C-4 (C-5) |

**What we read:**

| Sign | Meaning |
|---|---|
| note, number of the instrument | a change of instrument counts once per section |
| key off (`===`) | a rest from here on. Without it a note lasts until the next one |
| `Fxx` | tempo, written on a beat, in any channel. For a steady acceleration the beginning and the end of the section are enough, we spread the rest |
| `3xx` | slide into this note; how fast does not matter, it is always 80 ms |
| `ED3` | half a row later: that is the thirty-second |
| `Bxx` | in the last row: the tune loops from the given place |

**What we do not read:** volume, panning, 0xy arpeggio, 4xy vibrato, any other effect, your own samples, envelopes. If something is dear to you (a colour, a special sound), describe it in words: we set the instruments by hand.

**Numbers of the instruments** in the template: 1 melody pulse, 2 melody sawtooth, 3 melody triangle, 4 chords, 5 bass sawtooth, 6 bass pulse, 7 kick, 8 snare, 9 hi-hat, 10 zap. Please keep them. In the template a drum sounds on top of the bass, in the game instead of it: the result will be a little drier.

**Other formats are possible:**
- **MIDI**, with the same four tracks, quantised to sixteenths. Good if you write at a keyboard; you will not hear the sound.
- **[GoatTracker 2](https://sourceforge.net/projects/goattracker2/) `.sng`:** a real SID editor (GPL 2). It lets you hear the chip best, but its instrument tables do not match ours, so we would take over only the notes. Start it at double speed (100 Hz).
- **Text:** one line for each note: bar, sixteenth, voice, note, length.
- `.mod` can be read too, but its range is narrow for us; rather `.xm`.

**Honestly: there is no converter yet.** The game now takes its melodies from the text files `tools/song/*.js`. We estimate that a program that makes these from an XM needs 250-350 lines, error messages included; we would write it with the first tune that arrives. The second half always remains work by hand: tuning instruments, filter and tempos, saving memory. We may come back with questions, or ask you to make two nearly equal bars exactly equal.

## 4. Before you send it

- [ ] Every section is there, with exactly as many bars as the table says.
- [ ] Every new section begins with a new pattern and works without what comes before it.
- [ ] The melody stands alone: mute channels 2, 3 and 4.
- [ ] One note at a time per channel, on the grid of sixteenths, `ED3` only where it is really needed.
- [ ] In tunes that loop, the end leads into the beginning.
- [ ] Because of level 3, the first 24 bars of the vortex work at a tempo of 185 as well.
- [ ] You have added an MP3 or WAV, so that we know how you imagine it.
- [ ] You have written down: the title, your name as it should appear among the authors, and the one thing we must not spoil.

**How you hear the result:** we send you a `.sid` file and an MP3 from the emulated 6581, and the game's music program as a disk image (it runs in VICE). There you can listen to all the tunes, and on its second page play shots and explosions over them. Let us begin with one tune, the menu or the first field: that shows both of us whether it works.

**Rights.** The game is open source: the program under the MIT licence, the music under CC BY 4.0 (`LICENSE-MUSIC.md`), and the notes are part of the source. So:
- it has to be your own composition, without anybody else's melody or samples;
- please agree in writing that it may be distributed and changed freely together with the game. CC BY 4.0, like the other tunes, is the simplest; if you want something else, we mark that in the source;
- your name goes into `CREDITS.md` and into the author field of the `.sid` files; where it stands in the game itself we agree on together. The music stays yours, you may use it elsewhere too.

This is not legal advice; if you are not sure, let us talk first.
