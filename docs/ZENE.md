# Zene

Lejátszó: `src/music/player.s` (a teljes leírás a fejlécében), hangszínek: `src/music/instruments.s`, dallamok: `tools/song/*.js`, a számok: `build/song.inc`.

## Mit hogyan kell indítani?

Mindent `sei` ... `cli` között.

| Mi | Hívás |
|---|---|
| Egy pálya zenéje | `lda stage`, `jsr music_part`; utána, ha kell, `music_scale` és `music_again` |
| Ugyanez a játékból | `jsr stage_music` (`stages.s`): a harmadik pálya gyorsítását is beállítja |
| Folytatás halál után | `sei`, `lda stage`, `jsr music_continue`, `jsr stage_scale`, `cli` |
| Mindenki meghalt | `lda #BAR_SWALLOW`, `jsr music_init`: zuhanás, egy ütem csend, aztán magától a szomorú zene |
| Szomorú zene azonnal | `lda #MUSIC_SAD`, `jsr music_part` |
| Győzelem, menü | `lda #MUSIC_WIN` vagy `#MUSIC_MENU`, `jsr music_part` |
| Ötödik pálya (örvény) | `lda #MUSIC_VORTEX`, `jsr music_part` (a száma 4, mint a pályáé) |
| A visszaszámlálás egy másodperce | `lda #SFX_TICK` (15) a `sound` változóba |

`music_part` és `music_continue` a `music_scale`-t 0-ra teszi. A `music_scale` a zuhanó ütemnél is 0 lesz, így a csend, a szomorú és a győzelmi zene mindig eredeti tempójú.

## Tempó

- `music_scale`: 0 = 100%, 64 = 150%, 96 = 175%, 128 = 200%. Menet közben is átírható, a következő ütéstől számít.
- `music_speed`: a dal saját tempója gyorsítás nélkül, 16 bit; ütés percenként = `music_speed` * 2,9375 / 256 (`tempo_now` a `hud.s`-ben).
- Ami ütemre megy (hangok, akkordfutam, dobok ritmusa), követi. A vibrato, a hangszínek, a lézer és a robbanás hossza nem változik. 125%-tól a dal saját dobjai fele olyan hosszúak, a csúszások kétszer olyan gyorsak, különben elnyomnák a basszust, és hamis lenne a dallam.

## Ütemszámok

A `music_bar` minden pályán 0-ról indul, de a felvezetők nem egyforma hosszúak: a rövidebb után a szám `BAR_FIELD`-re (16) ugrik. Onnantól minden pályán ugyanazt jelenti.

| Konstans | Ütem | Mi szól |
|---|---|---|
| `BAR_START` | 0 | felvezető: 1. és 4. pálya 12, 2. pálya 8, 3. pálya 16 ütem |
| `BAR_FIELD` | 16 | aszteroidamező, `BAR_ZIG` (24) cikázás, 32-től sűrűbb |
| `BAR_HOLE` | 40 | fekete lyuk (`HOLE_BAR`) |
| `BAR_HORIZON` | 52 | eseményhorizont |
| `BAR_SWALLOW` | 54 | minden zuhan (`SWALLOW_BAR`) |
| `BAR_SILENT` | 55 | csend |
| `BAR_OVER` | 56-67 | szomorú zene, körbe |

**Hosszabb pálya:** `music_again` = hányszor jöjjön *még* a 16-39. ütem a lyuk előtt. Ilyenkor a `music_bar` 39-ről 16-ra lép vissza.

**Örvény:** 0-59. ütem, a szakasz száma végig `KIND_VORTEX` (10). Percenként 195 ütésről 352-re gyorsul, minden ütéssel egy kicsit. Három, kb. 18 másodperces része `BAR_VORTEX_1`-`3`-nál (0, 20, 40) kezdődik. Három zenei ütem a játék két üteme (`which_bar`, `stages.s`). Csak az első 32 ütem van eltárolva, a többi ugyanaz még egyszer, részben két félhanggal feljebb (`FOLD` a `7-vortex.js`-ben). A végén a `BAR_SWALLOW` jön, mint a többi pályán.

**Fél sebességű dallam** (`tools/song/half.js`): a 3. és az 5. pálya percenként 185 és 366 ütés között jár. Ilyen tempónál az eredeti dallam olyan, mintha tekernék a kazettát, ezért a téma és a futamok fele olyan gyorsan szólnak, így egy hang sem rövidebb nyolcadnál, és a dob is felez.

**Harmadik pálya:** a mezője az örvény első 24 üteme (`HALF_SONG`, `HALF_BACK`). Az egész pályának egyetlen alaptempója van (`HALF_SPEED`), csak a `music_scale` emeli, ütemenként egy kicsit (`faster_bar`). Ha a szakaszoknak külön tempójuk volna, a határaikon ugrana a zene.

Az örvény ütemszámai mást jelentenek, mint a többi pályán, de a `BAR_HOLE`-t és a horizontot nem éri el.

## Folytatás (`music_continue`)

A lejátszó megjegyzi annak a szakasznak az első ütemét, amelyik utoljára szólt: felvezető, mező, cikázás, sűrűbb, lyuk (a horizontnál is a lyuk eleje), az örvénynél a három rész egyike. A `music_again` maradékát is. Közben szólhatott a zuhanás, a szomorú vagy a győzelmi zene. Hívás után a `music_bar`, `music_section`, `music_speed` rögtön az új értéket mutatja.

A harmadik pályán a folytatás után csak a `music_scale`-t kell újra beállítani (`stage_scale`), a `music_again`-t nem.

## Hosszak

| Dal | Hossz |
|---|---|
| 1., 4. pálya | felvezető 18 s, lyuk 51 s-nál, vége 69 s |
| 2. pálya | 13,5 s, 46,5 s, 65 s |
| 3. pálya, könnyű: 185-ről 275-re | 20 s, 69 s, 77 s |
| 3. pálya, normál: 190-ről 325-re | 19 s, 63 s, 70 s |
| 3. pálya, nehéz: 230-ról 366-ra | 16 s, 54 s, 61 s |
| 5. pálya: 195-ről 352-re | 54 s |
| szomorú | 38 s, körbe |

## A `.sid` fájl dalai

1, 2 = első két pálya; 3, 4, 5 = harmadik pálya könnyű, normál, nehéz módban; 6 = örvény; 7 = szomorú; 8 = győzelem; 9 = menü.
