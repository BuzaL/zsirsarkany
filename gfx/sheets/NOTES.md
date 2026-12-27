# Rajzlapok

Minden kép eredeti: saját 3D-s számításból (`tools/render/render.c`) vagy kézi rajzból készült, letöltött kép nincs benne.

## Szerkesztés

Bármelyik rajzprogram jó (mentés PNG-be, tömörítés mindegy, csak váltottsoros ne legyen). Átírás után `make`.

- A képek között 1 képpontos sötétlila vonal van. A vonal helye számít, a színe nem. A lap méretét ne változtasd.
- Csak a C64 16 színe használható (Colodore-értékek, a képek palettájában benne vannak). Ha hiba van, a fordítás megírja, melyik képponton.
- Sprite-lapok (`rock-*`, `explosion`, `grease`, `extra-dragon-*`): egy sprite 24 x 21 képpont, de egy rajzolt pont mindig **2 képpont széles**. Fekete = átlátszó, sötétszürke (11) és fehér (1) közös, minden más szín = a sprite saját színe, amit a játék ad meg.
- `hole-5, 8, 11, 14`: négy fázis egymás mellett. A vonalon lévő élénk jelek 8 képpontonként a karakterhatárt mutatják: egy 8 x 8-as mezőben csak egy szín lehet, és az mind a négy fázisban ugyanaz. Legfeljebb 138 különböző mező (most 90).
- `planet`: 72 x 40 képpont, 8 soronként egy szín.

| Lap | Képek |
|---|---|
| `rock-small` 8, `rock-medium1` 12, `rock-medium2` 8, `rock-big` 12 (2 x 2 sprite) | teljes 3D-s fordulat, körbeér |
| `explosion` 6, `grease` 1 | a `grease` kézi rajz |
| `extra-dragon-wings` 6, `extra-dragon-turn` 5, `extra-dragon-shaded` 3 | ráadás, a játék még nem használja |

## Újraszámolás

`tools/render/make_sheets.sh` (C-fordító, Python 3, numpy, Pillow). **Felülírja a kézzel átrajzolt lapokat.** A sziklák alakja a benne lévő magszámtól (`seed`) függ, a sárkány és a csepp rajza a `tools/render/drawn.txt`-ben van. Másik mappába is dolgozhat: `make_sheets.sh /tmp/lapok`.

## Módszerek és források

| Mihez | Módszer | Forrás |
|---|---|---|
| Színek | Colodore paletta, a VICE `colodore.vpl` fájljából | Philip "Pepto" Timmermann, http://www.colodore.com |
| Fekete lyuk | fénysugarak követése Schwarzschild-téridőben; az elrendezés (árnyék, fotongyűrű, a korong fölül és alul is látszik, a közeledő oldal fényesebb) | J.-P. Luminet: Image of a spherical black hole with thin accretion disk, Astronomy and Astrophysics 75, 228 (1979), https://ui.adsabs.harvard.edu/abs/1979A&A....75..228L/abstract |
| Fekete lyuk | a látvány mintája | O. James, E. von Tunzelmann, P. Franklin, K. S. Thorne: Gravitational lensing by spinning black holes in astrophysics, and in the movie Interstellar (2015), https://arxiv.org/abs/1502.03808 |
| Sziklák, tűz | gradiens zaj, több rétegben | Ken Perlin: Improving Noise (2002), URL nincs ellenőrizve |
| Sziklák fénye | Lommel–Seeliger-féle visszaverés (poros, holdszerű felszín) | tankönyvi képlet, URL nincs |
| Árnyalás pontozással | rendezett 4 x 4-es minta | B. E. Bayer: An optimum method for two-level rendition of continuous-tone pictures (1973), leírása: https://en.wikipedia.org/wiki/Ordered_dithering |

A fotongyűrű ekkora képen vékonyabb egy képpontnál, ezért külön vonalként van odarajzolva; a legkisebb méreten kimarad. A bolygó gyűrűjére eső árnyék kicsit szemből jövő fénnyel készült, hogy a gyűrű túlsó íve látszódjon.

Rajzok: Claude; a sárkány eredetije `gfx/ship.txt` (BLZ és Claude).
