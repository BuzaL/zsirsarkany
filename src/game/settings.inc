; ---------------------------------------------------------------------------
; The game's tuning knobs. Change a number, run "make", try it.
; What happens in which part of the song: see level.s
; Horizontal positions and speeds are in units of 2 pixels, with a fraction byte:
; a speed of $0080 is 1 pixel per frame, $0100 is 2 pixels per frame (50 frames a second).
; ---------------------------------------------------------------------------
HP_MAX          = 40            ; grease = life; one unit is one pixel of the bar
DAMAGE_PEBBLE   = 1             ; the same in every mode
; what a rock costs, of HP_MAX. Five steps: nothing at all (to practise), easy, normal, hard, very hard. The three modes are the ones in
; the middle, the others are for the player's own settings. All other settings of this kind: level.s
.define DAMAGE_SMALL   0, 4, 6, 8, 12
.define DAMAGE_MEDIUM  0, 6, 9, 12, 18
.define DAMAGE_BIG     0, 9, 13, 18, 27
HP_NEXT_ROUND   = 20            ; bonus for the next round
SAFE_FRAMES     = 50            ; blinking after a hit
SHIELD_TIME     = 200           ; in steps of 2 frames: 8 seconds
MAGNET_X        = 38            ; things to pick up fly to a dragon that is this near (2-pixel units)
MAGNET_Y        = 46            ; and lines
MAGNET_SPEED    = $0190         ; as fast as this (like SHIP_SPEED_X)
BOMBS_MAX       = 2             ; vacuum bombs a dragon can carry
BOMB_HP         = HP_MAX / 2    ; only who has more grease than that finds any
.define TEMPO_PUSH 0, 2, 4, 5, 8        ; how much faster rocks fly when the song gets faster: 1/128 pixel per frame for every beat per minute
SHIP_SPEED_X    = $0140         ; 2.5 pixels per frame
SPEED_HOLE_AHEAD = $0190        ; near the hole: flying the way it looks
SPEED_HOLE_BACK = $00a0         ; near the hole: flying backwards, not enough at the end
TURN_FRAMES     = 15            ; turning round (3 pictures)
TURN_WINDOW     = 50            ; left and right must follow each other within this many frames (50 = 1 second)
TURN_FIRE       = 30            ; and fire after that, unless it is held already
SHIP_SPEED_Y    = $0240         ; here the unit is 1 pixel: 2.25 pixels per frame
SHIP_MIN_X      = 20            ; limits of the dragon's place (x in 2-pixel units)
SHIP_MAX_X      = 146
SHIP_MIN_Y      = 50
SHIP_MAX_Y      = 230
FLAP_FRAMES     = 7             ; wing beat
BEAM_STEP       = 4             ; characters every second frame
; The weapons: length, rhythm, heat: see the tables in weapons.s
BIG_HP          = 3             ; shots needed for a big rock
SPLIT_CHANCE    = 110           ; of 256: a medium rock leaves a small one behind
FRONT_SPEED     = $58           ; the red front: 2 pixels / 256 per frame
.define FRONT_PERCENT 40, 50, 60, 70, 80 ; how much of the screen it takes before who still flies has survived
SCORE_SAVED     = $1000
NUM_STARS       = 24
NUM_PEBBLES     = 13            ; seven of them with two players
PEBBLES_TWO     = 7
ORB_LINE        = 180           ; the same for orbs (orbs.s)
PLANET_LINE     = 170           ; the same for the planet: it stands still for a frame
STAR_LINE       = 215           ; behind this raster line there is no time left for the stars in a frame
PEBBLE_LINE     = 165           ; behind this raster line there is no time left for them in a frame
OVERTIME        = 8            ; so far into the next frame the rest of a turn may take its time
LOAD_LINE       = 205           ; the same for loading the next size of the hole: it does not begin behind this line
LOAD_END        = 215           ; and stops at this one
PEBBLE_HURTS    = 2             ; from this round on they cost grease, before that they only push
PEBBLE_PUSH     = $0200         ; speed after bumping into one
FIRST_PULL      = $68           ; the first round: the hole never pulls more than that (as in hole_pull)
PLANET_NEAR_X   = 40            ; a planet pulls a little at everything that is so near (2-pixel units) ...
PLANET_NEAR_Y   = 60            ; ... and so near (lines)
PLANET_PULL_X   = $28           ; on a dragon, for each frame (2 pixels / 256); twice as much at half the distance
PLANET_PULL_Y   = $48           ; (1 pixel / 256)
PLANET_BENDS    = 9             ; on a rock: change of its speed up or down in every fourth frame
.define FRONT_SHORT 0, 24, 12, 0        ; the first four rounds: the red front stops so much earlier (2-pixel units, 160 = the screen)
WAVE_STEP       = 9             ; the third round: 32nd notes between two rows of a wave (and what the mode adds)
WAVE_PAUSE      = 26            ; and between two waves
WAVE_MEDIUM     = 80            ; chance (of 256) for a wave of medium rocks
SPREAD_STEP     = 1             ; the second round: so many 32nd notes less between two rocks,
SPREAD_CROSS    = 72            ; so much more chance (of 256) for a rock that flies at an angle
; from round to round (lap_settings), twice at most. Within a round it gets denser and faster with every stage
LAP_CROSS       = $2f           ; so much more chance (of 256) for a rock that flies at an angle
LAP_STEEP       = $20           ; and the steeper it flies (128 = 1 pixel in 4 frames)
LAP_SPEED       = $20           ; so much faster is every rock (2 pixels / 256 per frame)
DENSEST_STAGE   = 7             ; rocks do not come closer together than in this stage: the computer has no more time
SPREAD_SPEED    = $3f           ; and a random extra speed (and-mask)
GRAVITY         = 5             ; how fast rocks accelerate towards the hole

; score, as decimal digits (BCD): $0150 = 150 points
SCORE_PEBBLE    = $0020
SCORE_SMALL     = $0050
SCORE_MEDIUM    = $0030
SCORE_BIG       = $0200
SCORE_ITEM      = $0100
SCORE_BEAT      = $0010         ; for every beat survived
SCORE_BEAT_HOLE = $0050         ; the same near the black hole
.define SCORE_BRAVE $0200, $0100, $0050 ; and more, the closer the nose is to it: 32 pixels for each step
; all points count m_factor / 10 times: easy 10, normal 20, hard 40, own settings 1 to 50 (step_points in settings.s);
; so they must be multiples of 10

; colours
COL_BORDER      = 0
COL_SKY         = 0
COL_SHADE       = 11            ; shared by all sprites
COL_LIGHT       = 1             ; shared by all sprites
COL_HUD         = 3             ; score, time, high score
COL_HUD2        = 14            ; round and tempo
