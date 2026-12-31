# Lessons

The challenges and bugs we met while making Zsírsárkány, and what became of them. In brackets: who noticed it, and the version in which the fix was finished.

- **the player:** BLZ while playing, or at his request
- **automatic test:** a test program, the robot player, a measurement or the assembler
- **review:** while planning, or reading code and pictures

## Graphics

**1. Stripes flashed above rocks at the edges of the bands.** *(automatic test, v1)*  
Cause: A sprite is 21 lines tall and a band 33, but small rocks floated by up to 10 lines, so they reached into the next band after the interrupt had already changed the sprite.  
Fix: They float by 6 lines at most, and the rule is written down in the code.

**2. A piece of a big rock vanished at the black hole.** *(automatic test, v1)*  
Cause: The hole swallowed rocks sprite by sprite, but a big rock is made of four.  
Fix: Big rocks are no longer swallowed. Since then a test compares every sprite pixel with what the game asked for.

**3. Pieces of shots stayed on the screen when the hole came closer.** *(automatic test, v1)*  
Cause: A shot wiped itself only up to the new edge of the hole, nobody removed what lay behind it.  
Fix: Before each step the hole clears the characters of shots behind its new edge (`cut_beams`).

**4. The big planet jumped by whole characters instead of gliding.** *(the player, v3)*  
Cause: It was made of ready characters, so it could only move in steps of 8 pixels.  
Fix: Its picture is a ring of ten character columns, and the program shifts ten of its lines by one pixel in each frame.

**5. Near the black hole shots hit an invisible wall.** *(the player, v6)*  
Cause: They ended at the leftmost column of the hole in every row, even where no hole could be seen.  
Fix: A shot has its own height in every column (`bm_path`), so it bends towards the hole and only disappears in its black middle.

**6. Letters with accents hung below the line.** *(the player, v7)*  
Cause: Plain letters had an empty line below them, while those with an accent began lower to make room for it.  
Fix: All letters stand on the lowest line, and an accent takes the two highest.

**7. In German and Italian the line about a new record was written over the score.** *(automatic test, v11)*  
Cause: It stood in a fixed column, but the place of the score depends on the length of the text before it.  
Fix: Its column now follows the score. The test that photographs every language showed the fault.

**8. A shot in front of the planet left garbage and did not have its own colour.** *(the player, v12)*  
Cause: The planet is made of characters too, and the shot's characters and colours went into the shared cells in separate passes.  
Fix: The shot is drawn into copies of the planet's characters, colouring is a single pass, and the tip gets its colour before its character.

**9. The gaps between the machine gun's shots painted the planet black.** *(the player, v19)*  
Cause: A gap was a character in black, and it replaced what was behind it.  
Fix: A gap is a 0 in the row of colours, and nothing is drawn there.

**10. The mine stayed in the menu after another colour had been chosen.** *(the player, v23)*  
Cause: In the menu, too, it waited four seconds for a rock, and a change of colour did not remove it.  
Fix: In the menu it goes off after a second, and a change of colour removes all balls at once (`orbs_end`).

**11. In the menu the two lowest lines of the dragons flickered.** *(the player, v27)*  
Cause: While the opening picture is shown, the game's characters wait where the live sprites are, and the sprite copier never writes the last lines.  
Fix: The menu clears that area when it opens.

**12. The plasma ball and the seeker, or their tails, stayed at the edge of the screen.** *(the player, v28)*  
Cause: A ball counted as gone before its tail had left the screen, too.  
Fix: The limit moved out far enough for the tail to leave as well. Since then `test/leftover.py` looks for characters left behind by every weapon.

**13. The word CPU was meant to be hidden, but it showed when something passed behind it.** *(the player, v29)*  
Cause: Only its colour was black, the letters were still on the screen.  
Fix: When it is not needed, blanks take its place.

**14. The second planet of a round was shifted by a column, its right edge showed on the left.** *(the player, v30)*  
Cause: Its picture turns in a ring, but the planet travelled 392 pixels instead of 400, so the ring did not come round exactly.  
Fix: It goes on for one more column, so the picture turns round exactly five times.

**15. The black hole left garbage behind and sometimes showed an unfinished picture.** *(the player, v30)*  
Cause: In a fast round the next size was not loaded within a bar, so loading began again, while the hole moved on and wiped just one column.  
Fix: The hole wipes every column it leaves (`hole_edge`), loading that is under way does not start again, and the missed size follows later.

**16. The first line of a dragon in the upper right corner appeared on the left.** *(automatic test, v30)*  
Cause: The interrupt wrote only the lower 8 bits of the X place, and the next band set the ninth.  
Fix: The ninth bit (`$d010`) is written in the same interrupt.

## Timing and speed

**17. Many frames were late while the vacuum bomb went off.** *(automatic test, v12)*  
Cause: One step of the ring was spread over three frames, and stars and pebbles went on at full speed.  
Fix: A step takes four frames, and the background moves more slowly meanwhile (`background_waits`).

**18. When the music got faster, the rocks did not.** *(the player, v12)*  
Cause: Their speed depended only on the part of the stage, not on the tempo of the song.  
Fix: At every new bar `push_rocks` works out their extra speed from the bar's tempo.

**19. At the end of a round, when the hole came near, the game slowed down.** *(the player, v30)*  
Cause: The picture of the hole was unpacked even when the frame had no time left for it.  
Fix: Before every step it checks where the raster beam is, and stops at line 215 (`LOAD_END`).

**20. With two players 11 to 16% of the frames were late.** *(the player, v31)*  
Cause: On average 14% of a frame was spent waiting, but heavy frames could not use the time of light ones.  
Fix: The sprites are finished first, the rest may run into the next frame up to line 8 (`OVERTIME`). 3 to 5% remained.

## Gameplay

**21. There was no way back to the menu after the end of a game.** *(the player, v7)*  
Cause: Fire always began a new round, there was no other choice.  
Fix: After the question there is a choice: yes or main menu. RUN/STOP goes to the menu as well.

**22. Small rocks did too little damage.** *(the player, v8)*  
Cause: They took 4 of 40 points in every mode.  
Fix: Damage is a separate number for each mode: 4, 6 or 8 for small rocks.

**23. In normal mode no grease came out of the rocks even at 15 to 20% health.** *(the player, v10)*  
Cause: A drop was only certain below 4 points, that is 10%.  
Fix: In normal mode the limit rose to 10 points, that is 25%, and the chance of a random drop is higher, too.

**24. Hardly any weapon hit the small pebbles.** *(the player, v19)*  
Cause: For every weapon only pebbles very close to the beam counted.  
Fix: Each weapon has its own height (`bm_under`, `bm_wide`), and it hits every pebble that would bump into the dragon.

**25. The seeker flew only straight ahead or at 45 degrees.** *(the player, v22)*  
Cause: It knew just three directions: straight on, or up and down at a fixed slope.  
Fix: At every step it works out the slope anew from the distance and height of the rock.

## Disk and tape

**26. Loading the game from disk took about a minute.** *(the player, v8)*  
Cause: The KERNAL fetches the file bit by bit, with a handshake for each.  
Fix: Our own programs in the C64 and the 1541 send two bits at a time between the bad lines. Loading takes about 5 seconds.

**27. There was no drive ROM and no flawless KERNAL to test the fast loader with.** *(automatic test, v8)*  
Cause: Commodore's ROMs are protected, and two serial calls of the open replacement sent a wrong byte or channel.  
Fix: We wrote a stand-in ROM for the 1541, and the test corrects the two faults of the replacement in a copy. The player tried it with the genuine DOS.

**28. The language menu received other sectors than it had asked for.** *(automatic test, v24)*  
Cause: The fast loader sends whichever sector of the track comes first, but the menu has room for one only.  
Fix: Bit `$20` of a request means: only this one.

**29. Bytes were damaged while the flags were loading.** *(automatic test, v24)*  
Cause: The transfer is timed to the cycle, but in lines with sprites the VIC stops the processor.  
Fix: The drive only sends in lines without sprites, and the menu works out which is the last of them.

**30. With a drive that is no 1541 the language menu got stuck.** *(automatic test, v24)*  
Cause: It waited on the wires of the fast loader although nobody was there to answer.  
Fix: In that case it leaves the bus alone, and the KERNAL loads everything.

**31. The new tape loader never found the leader on the tape.** *(automatic test, v30)*  
Cause: The KERNAL had left both timers of the CIA running, and the program took their flags for pulses.  
Fix: The loader stops both timers when it starts (`$dc0e`, `$dc0f`).

**32. The lower border did not open below the picture while the tape loaded, so the progress bar was hidden.** *(automatic test, v30)*  
Cause: The mode with 25 rows was back in line 251, so the VIC closed the border.  
Fix: In the table line 251 has the value for 24 rows as well.

**33. From tape there was nothing to see for a long time, although picture and language could come first.** *(the player, v30)*  
Cause: The whole game was a single slow KERNAL file.  
Fix: It became three parts: a fast loading routine, the picture with the language, the game. The pulses are 224 and 408 cycles long, so the picture can stay on.

**34. The version that loads in the background crashed after the start.** *(automatic test, v30)*  
Cause: A memory area had been taken out and left a gap, but a file has none, so everything behind it went to wrong addresses.  
Fix: The area is filled up, so file and memory map agree again.

**35. Saving took almost 10 seconds with a frozen picture.** *(the player, v32)*  
Cause: The drive was reset, deleted a file, wrote a new one and the directory, and then got our program back, all for a single block.  
Fix: Our program in the drive only overwrites the one sector of `SAVED`. That takes about 2 seconds while the game goes on.

## Music

**36. The SID's envelope bug can make notes start late.** *(review, v1)*  
Cause: The counter of the 6581 can run past its goal when a faster setting is chosen.  
Fix: Within a voice attack, decay and release share the same number, so the bug can never strike.

**37. The shots mixed into the music did not sound good.** *(the player, v6)*  
Cause: One way waited for a rest in the music, and in the other the shot was only a few slices tuned to the melody.  
Fix: The waiting one is gone. Premix now alternates the original sound of the shot with the music, 3 to 1 in steps of 10 ms.

**38. After a victory the music written for being swallowed was playing.** *(the player, v8)*  
Cause: The song had just one ending.  
Fix: There is a victory tune in three versions, and the menu got a tune of its own that does not speed up.

**39. Explosions in the lead voice tore the melody apart.** *(automatic test, v8)*  
Cause: Shots were already using the second voice, so explosions first took the place of the melody.  
Fix: After measuring, they borrow time from the bass (`FX_VOICE = 2`), and small ones only every other call.

**40. The sound of a hurt dragon was lost among the shots.** *(review, v9)*  
Cause: It uses the same voice, and the next shot cut it off at once.  
Fix: It is louder and has priority. Later the sounds of grease and shield got the same.

## Controls and languages

**41. Going up and down in the menu also changed the settings.** *(the player, v7)*  
Cause: A stick held slightly at an angle counted as two directions.  
Fix: One direction counts at a time (`menu_stick`): up and down win, sideways needs a short tap or has to be held.

**42. At the end only three letters of the word for “fire” appeared in every language.** *(the player, v7)*  
Cause: The letters of the question were only typed during the last half bar of the song, and no more fitted in.  
Fix: The question begins at a fixed time and is typed to its end.

**43. With fire held down the dragon hardly ever turned round.** *(the player, v11)*  
Cause: The stick had to be pulled back first, and fire pressed after that.  
Fix: The new gesture is two quick pushes in opposite directions, and fire may be held all the time.

**44. While dodging, the robot player turned round by accident 4 or 5 times per round.** *(automatic test, v11)*  
Cause: The new gesture also counted pushes at an angle.  
Fix: Only level pushes count, and near the hole one can only turn away from it. 1 or 2 per round remained.

**45. When the languages rolled on, a wrong name rolled out, for example English instead of Chinese.** *(the player, v26)*  
Cause: The wheel filled the places of the old names from the list of the new continent, too.  
Fix: While the wheel moves there are two lists, one below the other, and `seam` marks where they meet.

**46. In the language menu one push sometimes moved on by two continents.** *(the player, v26)*  
Cause: Both the interrupt and the main program took it for a new push.  
Fix: The main program notes what it has already dealt with (`joy_last`).

**47. Chinese, Korean, Arabic, Thai or Hindi do not fit into the few free characters.** *(review, v26)*  
Cause: During the game most characters belong to the planet, the hole and the shots.  
Fix: Each language file brings only its own letters, and the menu texts also use the places of the logo's characters. A second reader checked the texts, but some still need a native speaker.

**48. Z, left shift and the space bar together looked like RUN/STOP, and a joystick looked like keys.** *(automatic test, v27)*  
Cause: The keyboard matrix of the C64 has no diodes, and joystick 1 shares its wires.  
Fix: Two players have other keys, and RUN/STOP only counts while the space bar is up. `test/keys.py` tries every combination.

**49. With a joystick, turning round seemed to happen at random.** *(the player, v28)*  
Cause: Left-right and right-left both counted, so ordinary steering could set it off.  
Fix: Only a push forwards and then back counts, seen from where the dragon looks.

**50. Pressing fire on B entered a C when typing a name.** *(the player, v29)*  
Cause: The code tested a processor flag after an instruction that does not set it (`stx`).  
Fix: Names are typed on the keyboard, DEL erases and RETURN ends.

**51. In Chinese the word TOP over the table of scores had a wrong T.** *(the player, v29)*  
Cause: Languages that need many characters also use the places of some Latin letters.  
Fix: While the table is shown `latin_letters` puts the original ones back, and the heading is translated into every language.

**52. The key right of the semicolon (the apostrophe on an American keyboard) turned the dragon round instead of flying up.** *(the player, v32)*  
Cause: VICE probably passes it on as shift and 7, and shift means turning round.  
Fix: 7 flies up as well, and shift with 7 does not turn.

## Memory

**53. Six languages meant six complete game files on the disk.** *(the player, v7)*  
Cause: The texts were compiled into the program.  
Fix: There is one game file and a small text file for each language. Hungarian stays in the program as a reserve, so the tape works as well.

**54. There was hardly any memory left for new things.** *(review, v30)*  
Cause: Music, instruments, tables and variables wasted space in many small places.  
Fix: Nine steps freed 3097 bytes. A new format for the music gave most, 1412 bytes, and in 171,000 calls every write to the SID stayed the same.

**55. The opening picture and the pictures of the hole took about 9.5 KB together.** *(the player, v30)*  
Cause: Both stayed in memory all the time, although they are never needed at once.  
Fix: They share one place and are loaded from disk in the background (`src/game/disk.s`).

**56. All 72 language files held a text that nobody used.** *(the player, v32)*  
Cause: The line `topline` was left over from an older menu.  
Fix: It is gone everywhere, and the compiled files stayed the same to the byte.

## Tools/ca65

**57. The program of the bomb did not assemble although the line looked right.** *(automatic test, v12)*  
Cause: The label `rock` had the same name as an existing macro.  
Fix: The label was renamed.

**58. In the test the key for bombs seemed to be down all the time.** *(automatic test, v12)*  
Cause: The value set for the joystick in VICE's monitor pulled down every line of the keyboard matrix.  
Fix: The test sets off the bomb directly, and since v27 our own emulator core tries all the keys.

**59. The opening picture did not come back to the menu.** *(automatic test, v30)*  
Cause: A new unnamed label caught an older branch, `bcs :+`.  
Fix: The label got a name (`@table`). Longer routines should not have unnamed labels.

**60. A test picture showed a broken health bar and bomb.** *(the player, v30)*  
Cause: The test had set health to 90, but the highest value is 40, so the bar ran over.  
Fix: The test sets it to 40. The game had no fault.

## 29 December 2026: going on, the vortex, shared memory

**61. In the vortex the hole stuttered now and then.** *(the player, v33)*  
Cause: The hole was redrawn in two halves, and the halves often fell into different frames, so for a moment it was torn.  
Fix: Both halves appear in the same frame. Of about 450 torn frames in a round about 50 are left.

**62. The second game began with the wrong tune and went straight to "Continue?".** *(automatic test, v33)*  
Cause: Code had moved into the RAM behind the I/O chips, and an old line of the start-up (`$DD02`) no longer wrote into the chip but into that code. The broken instruction later damaged the music program.  
Fix: The line now stands where the chip is visible. After five rounds `test/behind.py` compares the code with the file, byte by byte.

**63. A victory behind the red front would have led to "Continue?" instead of the statistics.** *(automatic test, v33)*  
Cause: The fade begins at once, but the change of bar still ran in the same frame and took the bar number of the victory tune for the fall.  
Fix: After a victory the change of bar can no longer decide that the round is lost.

**64. Who kept shooting answered "Continue?" with no at once.** *(automatic test, v33)*  
Cause: Autofire and a button that was still down counted as an answer.  
Fix: The button counts only after nobody has pressed it for 14 frames, and not at all in the first second.

**65. With two players the menu read "DRACHE 2 TOD".** *(review, v33)*  
Cause: With one player the same line holds a longer text, and its end stayed there.  
Fix: Every line wipes what is left behind its text.

**66. In the vortex the hole did not attract the rocks, they only moved along with it.** *(the player, v33)*  
Cause: The pull was weak and nothing slowed a rock down, so it went round the hole or flew past. Only 36% fell in.  
Fix: A stronger pull, and near the hole a brake. Now 82-88% fall in, and about 80% of the grease.

**67. The tunes of the fast stages sounded like a tape being wound.** *(the player, v33)*  
Cause: Above 230-250 beats a minute the notes of the melody became too short.  
Fix: On these stages the melody goes at half speed and so do the drums. The beat is faster than before, yet the tune can still be sung.

**68. The tempo of the third stage's music jumped.** *(the player, v33)*  
Cause: Every section had a tempo of its own, and the speeding up came on top of that.  
Fix: One tempo for the whole stage, and only the speeding up raises it, a little with every bar.

**69. With some weapons one could win standing still and shooting all the time.** *(measured with a robot, v33)*  
Cause: The weapons had been measured with one kind of player only, one who moves well.  
Fix: Three ways of playing (moving, standing and shooting with care, standing and shooting all the time) and three levels of skill, and the heat and the pauses tuned by them.

## 2026-12-29/30: films, introduction, two sides of the disk, 72 languages

**70. At the black hole the whole picture was full of rubbish.** *(the player, v33)*  
Cause: The second half of the high score show is loaded to where the spare character sets lie. When a game began meanwhile, a piece of it stayed in place of the blank character, and only the hole uses these sets.  
Fix: The beginning of a round always puts the sets in order. `test/leftsets.py` tries all four moments.

**71. Four grey dots blinked at the bottom of the picture.** *(the player, v33)*  
Cause: The video chip of the C64C (8565) draws a grey dot whenever the program writes the border colour, even the same one. The game wrote it in every frame. We had only tested with the older machine, which does not do that.  
Fix: The border colour is written only when it changes. The tests know `-model c64c`, too.

**72. In the fifth stage the tempo began again at zero.** *(the player, v33)*  
Cause: Above 255 beats the number does not fit into one byte, and the carry got lost.  
Fix: The calculation gives back the carry as well.

**73. "Eternal flame" lost its picture in 45 languages.** *(the player, in Dutch, v33)*  
Cause: The translation had been told what the setting does, but not that its name is a picture. So it became "non-stop" and "immortal dragon".  
Fix: All 72 languages were compared line by line with the Hungarian and the English, which gave 148 corrections. Always write next to a text what the joke is.

**74. The farewell film stayed white for ever in Somali.** *(automatic test of 72 languages, v33)*  
Cause: A timer waited for a raster line that does not exist, if it was set in the very last lines of the picture. When that happened depended on the length of the text.  
Fix: From the last lines it waits for the next picture. Tried with all 312 lines.

**75. The measurement of the weapons said something else every time.** *(measurement, v33)*  
Cause: The runs were not independent: they began at the same moment, only the robot differed. So a chance result looked exact.  
Fix: Every run is a round of its own from the start, and all weapons get the same rounds.

**76. The high score show stopped at the first blow.** *(automatic test, v33)*  
Cause: For lack of room a routine had moved to memory that the show overwrites after its start.  
Fix: Only set-up code that has already run may lie there.

**77. At the red zone every fifth frame came late.** *(measurement, v33)*  
Cause: Many small things together: empty places in the sprite multiplexer, a chain of comparisons, needless copies.  
Fix: Somebody with fresh eyes measured it routine by routine: 20% late frames became 6%, with the same game and the same picture.

**78. In the farewell a black box with mirrored letters flashed up, and there was garbage now and then.** *(the player, v33)*  
Cause: Several of the same kind: some registers were set at once, those that belong to them one picture later. Nobody had seen it because the tests looked at every 45th picture.  
Fix: `test/ends.py` looks at every single picture and knows what must be true in it. It found the black box and ten more by itself.

**79. The same film had faults on some starts and none on others.** *(automatic test, v33)*  
Cause: The routine that sets a timer in step with the beam looked one cycle too late, so every second time everything came a cycle later. And the sky began earlier or later, depending on how long the unpacking took.  
Fix: One instruction shorter, and the sky begins with a fixed picture. Now VICE and our core show the same pictures to the last dot.

**80. Stars in the border went out for single pictures.** *(automatic test, v33)*  
Cause: The write that keeps the border open came at the very end of line 250; one time in three it was line 251 already, and the border shut.  
Fix: It comes two lines earlier.

**81. The cartridge kept old films.** *(automatic test, v33)*  
Cause: In the Makefile the list of films stood below the rule that needed it, so for make the cartridge did not depend on them.  
Fix: The list stands at the top.

## 30 December 2026: the same keys everywhere

**82. Soon after the settings the menu went away by itself, to the picture or the high scores.** *(the player, v33)*  
Cause: The settings did not touch the clock for the 15 seconds. Who had read the menu for 13 seconds, opened them and came back had two seconds left.  
Fix: Coming back begins the time anew.

**83. In the middle of the menu it looked as if the machine had reset and was unpacking.** *(the player, v33)*  
Cause: It really unpacked: the opening picture, each time it came back, 1.2 seconds with coloured stripes in the border, just as after loading.  
Fix: Stripes only at the start; later the screen is simply dark.

**84. The joystick to the right closed the high scores, up, down and left did not.** *(automatic test, v33)*  
Cause: One "and" for two things: F7 has the same bit as "right".  
Fix: Two questions.

**85. After the fifth stage the page could stand still for ever, only RUN/STOP led away.** *(automatic test, v33)*  
Cause: It waited until the hole was drawn completely, but the drawing waits for a sign that only comes while a round is played. It took a round that ended in the middle of a step, which hardly ever happens.  
Fix: The page calls the drawing behind that question.

**86. One new variable, and saving hung.** *(automatic test, v33)*  
Cause: An area in cfg/game.cfg was 4 bytes longer than the room up to the next one. The linker does not mind areas that overlap.  
Fix: The right length; now it says so.

**87. On the web page a tap on "menu" or "high scores" sometimes did nothing.** *(the player, v33)*  
Cause: The key was down for 0.15 seconds, but while a picture is unpacked the game does not look at the keyboard for up to 1.2. And on some screens the key means nothing.  
Fix: The emulator says which keys have been looked at; until then the key stays down. What means nothing on a screen is grey.

**88. A test failed because the dragon had survived.** *(automatic test, v33)*  
Cause: The test took its last health away and waited, but it had picked up a shield. Another one read the zero page while the KERNAL was using it, and saw a menu that was not there.  
Fix: The test takes the shield, too, and only believes a state that can be.

## 2026-12-30: disk taken out, reset, language menu

**89. Six European languages showed African flags.** *(automatic test on the laptop, v33)*  
Cause: A flag's number was continent * 32 + line, but Europe has 38 lines by now: from the 33rd on it ran into the next continent.  
Fix: Flags are counted through all continents, and a test compares all 83 lines with their drawings on disk, cartridge and in the browser.

**90. The language menu sometimes chose by itself.** *(the player, v33)*  
Cause: Several causes. A joystick in port 1 that moved while the keyboard was being read looked like RETURN; a joystick together with a key looked like fire; in the browser on a computer with a touch screen a click on the picture was fire, too.  
Fix: Only what is down for two pictures counts; not the fire of one port beside a direction of the other; RETURN only when it is alone in its column; with a mouse only the fire button is fire.

**91. After a lot of paging no more flags came, only grey cloth.** *(automatic test, v33)*  
Cause: A sprite's height has 8 bits, so what hangs in lines 8 to 55 at the top is read once more by the VIC below line 256, and the processor stands still meanwhile. The disk block that was just coming got damaged. After 16 errors the program gave up, however rare they were.  
Fix: No reading there while the flag flies, and only errors one after the other count.

**92. When the disk was taken out, the fast loader was lost for good and the game jumped back to the menu.** *(the player, v33)*  
Cause: After four seconds of silence the game let go of the program in the drive and never brought it back; stage 5 without a disk led to the menu.  
Fix: Whoever waits, waits: a floppy is shown, and the game asks again now and then. The program stays in the drive.

**93. After a reset of the drive the game never loaded again, and the score was lost.** *(automatic test on the laptop, v33)*  
Cause: After the reset the DOS leaves the CLK line free, and just that meant "ready" to us.  
Fix: Every command must be answered by "busy" first. If it is not, the game has the DOS load our program again. Silence is no answer.

**94. Rubbish came from the disk of another version, and the game crashed.** *(automatic test, v33)*  
Cause: The disks of all builds had the same ID, so the game took it for its own.  
Fix: The ID is made from the game's contents.

**95. The menu that nobody touched kept loading for minutes.** *(the player, v33)*  
Cause: The show and the opening picture share one place, and changed eight times before the drive rested.  
Fix: Each of them comes once, then the picture takes turns with the plain table.

**96. The four languages of side 1 took 28 blocks, though their texts have much in common.** *(the player, v33)*  
Cause: Each language was packed for itself.  
Fix: One file in which a later language may refer to the earlier ones: 20 blocks, and only the part up to the chosen language is read.

**97. A short push of the joystick moved the language menu by two lines.** *(automatic test, v33)*  
Cause: The interrupt believes only what it has seen twice. When the main loop had seen a push first, the interrupt took it for let go and then for a second push: 45 of 60 short pushes went two lines.  
Fix: The main loop tells the interrupt what it has seen, too. The test pushes 180 times, at every moment of the picture.

**98. The sliders for the chords and the shots changed nothing that could be heard.** *(the player, v33)*  
Cause: They lowered the sustain. But these notes are over after 90 ms: they live on their attack, and that always goes to the top.  
Fix: Attack, decay, pulse width and waveform change with the level. Every slider is measured in the sound that comes out, not in the table.

**99. New sounds for the weapons were good alone and poor in the music.** *(the player, v33)*  
Cause: Long sounds get cut by the notes several times, waiting for the beat makes a shot late, and a loud shot covers the tune.  
Fix: Short sounds, as loud in the music as the old laser, which was right from the start. They begin at once.

**100. With the fire button held, a dragon with the cone's explosion took the drums away.** *(measured, v33)*  
Cause: That explosion plays on the voice of bass and drums: two thirds of the time were its own.  
Fix: Weapons sound on the voice of the chords only.

**101. A shot at the very end of a round could stop the game when a film began.** *(automatic test, v33)*  
Cause: The film's program comes to the place where the weapons' sound engine was, and one more call was on its way.  
Fix: Before the film is loaded, every sound that waits is cleared.

**102. A saving of one byte was proven and still wrong.** *(review, v33)*  
Cause: "X is 0 here" was true for every call in the game. The film's program calls the same routine, with the stack pointer in X.  
Fix: A proof has to look at every program that shares the memory. Where a saved byte rests on such a fact, a line says so.

**103. An ending of 100 seconds stood still for 22.** *(the player, v33)*  
Cause: Three belches, one star at a time, and pauses that were as long as the tune.  
Fix: One big belch with all the stars at once: 56 seconds, 23 blocks less. What changes on the screen was counted for every scene.

**104. A check that never saw what it was made for.** *(a test on a second machine, v33)*  
Cause: The red zone was to skip work when time is short. A label inside the routine had the same name as the variable, so the assembler read a byte of the program instead. It built without a word, and looked right.  
Fix: The label has another name. A check like that needs a test in which it has to say no.

**105. A picture of rubbish for seven frames, after two films.** *(a look at every picture, v33)*  
Cause: The screen was switched on before the first frame was made. The tests compared states, not what is seen in between.  
Fix: The screen is empty and points to the right place before it is switched on. Where one part takes over from another, look at every single frame.

**106. A better edge showed an older flaw.** *(a look at every picture, v33)*  
Cause: Around the black hole there was a frame of black squares. When it was gone, one lonely square could be seen that had been there all the time.  
Fix: After a repair in a picture, look at the whole of it again, not only at the place that was repaired.

**107. The show of the high scores froze when it was started again, but only behind a new name.** *(the player, v33)*  
Cause: The letters of a new name fly, and their pictures were written over the show's own program. That did not matter as long as it was loaded again every time. Then we let it stay, to be quicker. It was tried twelve times in a row, but without a new name.  
Fix: Behind a new name it comes from the disk again. Whoever keeps something that used to be loaded every time has to look at what writes over it while it is in use.

**108. Fallen in the red zone, played on, and no black hole came.** *(the player, v33)*  
Cause: The zone's program is loaded to the place of the hole, which will never be needed there again. But the round goes on from the bar of the hole.  
Fix: It is asked for at the very moment of the fall, and only the 7 blocks that were written over: 3.6 seconds instead of 10. Behind every "never again" there is a question: not even if the player makes a mistake?

**109. The film's music hit every gulp, until it was to go on without a break.** *(the player, v33)*  
Cause: The tune began with the first picture, so the gulps were exactly on the beat. When it had to go on from the loading, the film began somewhere else in it every time.  
Fix: The tune's phrases of eight bars all end with the same chord, and there it can go anywhere. The film works out from where as many bars are left as it needs until the gulp. All 24 bars to begin with were tried.

**110. The high scores froze on tape, and only a machine had tried it.** *(a test, v33)*  
Cause: A routine moved to a new place, and copying it there was written as "if this is not the tape". For the compiler the cartridge is a tape, too. We wanted to leave out the cartridge and left out the tape as well.  
Fix: A condition names the one it is about. Every version has to be tried again, also the one that "has not been touched".

**111. We said of the wrong version that it was broken.** *(review, v33)*  
Cause: An old state was checked with the files of the new build copied beside it. The build saw that everything was there, and the new one was tried under the old one's name.  
Fix: An old state is measured only from an empty folder, with a clean build.

**112. Now and then a key press got lost, said the machine.** *(two tests, v33)*  
Cause: The menu was still being made and the screen was black, but its variables already looked like a finished menu. The tests pressed a key right then; no human does.  
Fix: The test waits until the menu can be seen. Before looking for a rare fault in the game, look at what the test was doing.

**113. Ninety bytes more, and the tape could not be read.** *(a test, v33)*  
Cause: With every byte the loader looks at the keys for the language, and once a page it makes the bar longer. Both of them with the same byte hardly fitted between two pulses. A slightly longer text moved the bar's steps, and there it did not fit any more.  
Fix: With the byte that makes the bar grow it does not look at the keys. Where time matters the worst case has to be measured, not the one that happens to come.
