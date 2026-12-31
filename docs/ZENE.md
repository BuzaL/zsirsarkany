# Zene

Lejátszó: `src/music/player.s` (a teljes leírás a fejlécében), hangszínek: `src/music/instruments.s`, dallamok: `tools/song/*.js`, a számok: `build/song.inc`.

Zenésznek, aki új dallamot írna: [ZENESZNEK.md](ZENESZNEK.md), angolul [FOR-MUSICIANS.md](FOR-MUSICIANS.md); kiindulás trackerhez: `tools/musician/template.xm` (`python3 tools/musician/template.py` készíti).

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
| 1., 4. pálya | felvezető 18 s, lyuk 51 s-nál, zuhanás 69 s-nál |
| 2. pálya | 13,5 s, 46,5 s, 64,5 s |
| 3. pálya, könnyű: 185-ről 275-re | 20 s, 69 s, 81 s |
| 3. pálya, normál: 190-ről 325-re | 19 s, 63 s, 73 s |
| 3. pálya, nehéz: 230-ról 366-ra | 16 s, 54 s, 63 s |
| 5. pálya: 195-ről 352-re | zuhanás 54 s-nál |
| zuhanás és utána a csend | 3,4 s |
| szomorú | 38 s, körbe |
| győzelem | kiáltás 3,5 s, utána díszmenet 21 s, körbe |
| menü | 40 s, körbe |
| nyelvválasztó (`src/tune.s`) | 31 s, körbe |

## Minden dal úgy, ahogy a játékban: `src/music/tour.s`

A `.sid` fájlok és a zeneprogram közös része. `tune_start` elindít egy dalt úgy, ahogy a játék (a 3. pályánál a gyorsítással és a kétszer játszott mezővel), `tune_step` lép egyet, és átvitellel jelzi, ha egy kör véget ért. A 3. pálya tempója a játék saját sora: `src/game/faster.s`. A nyelvválasztó zenéjének külön kis lejátszója van (`src/tune.s`), az is itt van.

A szomorú, a győzelmi és a menüzene magától soha nem ér véget, a játék vált róluk. Aki mást épít a lejátszóra, annak is ezt kell tennie: a régi zeneprogram ezért ragadt be a szomorú zenébe (a pálya után magától az jön, és körbejár).

## SID-lejátszóba

    make sid              # build/sid-release/ és benne zsirsarkany-sid.zip
    make sid MP3=mp3      # MP3-ak is, kb. 9 MB (kell hozzá a webc64/build/core.so)

| Fájl | Mi ez |
|---|---|
| `zsirsarkany.sid` | minden dal. 1-5 = a pályák (a 3. normál módban), 6 = fekete lyuk, 7 = szomorú, 8 = győzelem, 9 = menü, 10 = nyelvválasztó, 11, 12 = a 3. pálya könnyű és nehéz módban. Ugyanezek a számok a zeneprogram gombjai |
| `01-palya-1.sid` ... `12-palya-3-nehez.sid` | ugyanazok egyenként. Ami a játékban körbejár, két kör után 4 s alatt elhalkul |
| `DOCUMENTS/Songlengths.md5` | a hosszak a HVSC formátumában (a teljes fájl MD5-je, ezredmásodpercek) |
| `SONGLENGTHS/*.ssl` | a hosszak a 1541 Ultimate-nek: dalonként perc és másodperc BCD-ben. Ezt nem tudtuk igazi gépen kipróbálni |
| `README.txt` | lista hosszakkal, magyarul és angolul |

A pályák zenéje mindkét fajta fájlban a zuhanás és a csend után véget ér, a körbejárók csak az egyenkénti fájlokban. A vége után egy fájl sem ír többet a SID-be, így a hosszakat nem ismerő lejátszó is észreveszi. A fejléc: PSID v2NG, PAL, 6581, a CIA időzítője hívja másodpercenként 100-szor; a változók a fájlon belül vannak. Fej és hosszak: `src/music/sidheader.s`, `tools/sidrelease.py`. A mérésekhez külön fájl készül, `build/player.sid` (`src/music/measure.s`), abban más a számozás és állandó a 3. pálya tempója.

## A zeneprogram (`ZENE`, `src/main.s`)

`LOAD"ZENE",8`, majd `RUN`; saját lemezen: `build/zene.d64` (`make build/zene.d64`), ott `MUSIC` a neve. Magától végigmegy mindenen, a játék sorrendjében: nyelvválasztó, öt pálya, fekete lyuk, szomorú, győzelem, menü. A menü ismétlődik.

| Gomb | Mit csinál |
|---|---|
| 0-9 | egyenesen egy dalra: 0 nyelvválasztó, 1-5 a pályák, 6 fekete lyuk, 7 szomorú, 8 győzelem, 9 menü |
| + - | következő, előző (a zene oldalán a kurzorgombok is) |
| F1 F3 F5 | a 3. pálya könnyű, normál, nehéz módban |
| P | szünet |
| M | zene ki és be: nélküle csak a hangok szólnak |
| L | magyar vagy angol |
| F7 | a másik oldal: zene vagy hangok |
| SZÓKÖZ | a zene oldalán elölről; a hangoknál az 1. sárkány lő, nyomva tartva a fegyver ütemében |
| RETURN | a hangoknál a 2. sárkány lő |
| kurzorgombok | a hangoknál fegyvert választanak (SHIFT-tel visszafelé) |
| C | PREMIX vagy CLASSIC lövéshang |
| Q W E B | kis, közepes, nagy kő robbanása, vákuumbomba |
| H G S K N T U | sérülés, zsírcsepp, pajzs, kavics, túlmelegedés (és koppanás a nagy kövön), visszaszámlálás, menü |
| X V | elnyeli a lyuk (zuhanás, csend, szomorú); győzelem |

A tizenkét fegyver közül tizenegynek ugyanaz a hangja, csak az üteme más; a két sárkányé különbözik. A tűzkúp közepes robbanásként szól. A játékban ez a CLASSIC beállítás; PREMIX-ben ott minden fegyvernek saját hangja van. Ezek és a játékbeli zene hangereje: `tools/sounds/valasztas.json`, a leírása és a hangok a `tools/sounds/table.py`-ban. A lemezes változatban a hangoknak összesen kb. 270 bájt jut; ha nem férnek el, a `make` megmondja.

A hangokat ugyanazok a sorok indítják, mint a játékban (`src/game/sounds.s`, a megszakítás közepe). A nevek, színek, ütemek a játék forrásaiból jönnek (`tools/musicprog.js`), a két oldal és a gombok is ott vannak leírva.

## Próbák

    make test-music                  # a következő három együtt, kb. 10 perc (előtte: make -C webc64 build/core.so)
    python3 test/music.py            # minden dal .sid-je írásról írásra ugyanaz-e, mint a futó játék zenéje
    python3 test/musicprog.py        # a zeneprogram: minden dal végig, minden hang mindkét módban, minden gomb, véletlen gombok
    python3 test/sidfiles.py         # a .sid fájlok: fejléc, hosszak, csend a végük után, 6581 és 8580
    python3 tools/verify_tunes.py    # a lejátszó: minden hang a kottához képest
