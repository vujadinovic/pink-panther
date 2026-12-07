# Pink Heist: UI style guide („Pink Caper“, 2026-12-07)

Pravac: **crtani heist plakat iz 60-ih** (zašto: `ui-concept.md`; izvori: `ui-research.md`).
Ravni oblici, debele šljiva konture, **tvrde senke bez zamućenja**, krupna zaobljena slova, jedno
jarko roze dugme po ekranu.

**Jedan izvor istine:**
- `scripts/ui/theme/ui_palette.gd` (`UiPalette`): boje, razmaci, radijusi, trajanja, fontovi (za `_draw()` kod).
- `assets/ui/theme/pink_heist_theme.tres`: Godot Theme. Pravi ga `tools/build_ui_theme.gd`, a `.tres` se nikad ne menja ručno:
  `godot --headless --script res://tools/build_ui_theme.gd`
- `scripts/ui/theme/ui_theme.gd` (`UiTheme`): imena varijacija (`UiTheme.PRIMARY_BUTTON` …) i `UiTheme.apply(control)`.

U UI kodu nema `Color("…")`, `add_theme_*_override` za boje/fontove/veličine niti brojeva za
razmake. Sve ide kroz `theme_type_variation` ili `UiPalette`.

---

## 1. Paleta

| Ime (`UiPalette.`) | Hex | Namena | Kontrast |
|---|---|---|---|
| `BG` | `#ffe8f1` | pozadina ekrana (60 %) | – |
| `PAPER` | `#fffbfd` | kartice, dugmad, polja | – |
| `PAPER_2` | `#fbe1ec` | udubljenja, ugašena dugmad, trake | – |
| `LINE` | `#e7c6d5` | tanke linije, ivica ugašenog | samo oblik |
| `INK` | `#2a1530` | tekst, konture, senke (30 %) | 16.4:1 na PAPER, 14.5:1 na BG |
| `INK_SOFT` | `#6a4a63` | sporedni tekst, opisi | 7.4:1 na PAPER, 6.5:1 na BG |
| `PINK` | `#ff3d96` | glavno dugme, izbor, logo (10 %) | samo veliki tekst / oblici |
| `PINK_HOT` | `#ff63ad` | hover glavnog dugmeta | – |
| `PINK_SOFT` | `#ffc9e0` | hover sporednog dugmeta, izabrana pozadina | INK na njoj 11.8:1 |
| `PINK_DEEP` | `#d0156c` | **sitan** roze tekst (oznake, fokus prsten) | 5.1:1 na PAPER, 4.5:1 na BG |
| `TRENCH` | `#c98a3e` | boja Inspektora (oblici) | – |
| `TRENCH_DEEP` | `#8a5518` | tekst u boji Inspektora | 6.0:1 na PAPER |
| `TRENCH_LIGHT` | `#e2b073` | Inspektorova boja na tamnoj HUD ploči | 8.6:1 na INK |
| `PANTHER_LIGHT` | `#ff6fb3` | Panterova boja na tamnoj HUD ploči | 6.6:1 na INK |
| `GEM` / `GEM_LIGHT` | `#4fc3f0` / `#c9f1ff` | dijamant | – |
| `GOOD` / `GOOD_DEEP` | `#3fbf6a` / `#1e7a43` | izlaz, uspeh, dobar ping | GOOD_DEEP 5.2:1 |
| `DANGER` / `DANGER_DEEP` | `#e5383b` / `#b3122a` | alarm, greške, slab ping | DANGER_DEEP 6.7:1 |
| `AMBER` | `#ffc93c` | upozorenje, srednji ping, poslednjih 30 s | 11:1 na INK |
| `PLATE` | `INK` @ 88 % | ploče HUD-a preko mape | PAPER na njoj ~14:1 |

Pravila: roze je **signal** (glavna akcija, izbor, Panter), ne dekoracija. Crvena samo za
opasnost, zelena samo za izlaz i uspeh. Uz boju uvek ide reč ili ikonica (nikad samo boja).

## 2. Fontovi i veličine

Dva fonta (oba OFL, izvor u `ui-assets-licenses.md`):
- **Titan One** (`assets/ui/fonts/titan_one.ttf`): logo, naslovi, broj na tajmeru, pobednik. Uvek VELIKIM SLOVIMA.
- **Nunito** (`assets/ui/fonts/nunito.ttf`, varijabilni 200-1000): sve ostalo. Bold 700 za tekst, ExtraBold 800 za dugmad, Black 900 za podnaslove.

Silkscreen ostaje samo u svetu igre (tekst animacija hvatanja/bekstva), ne u UI-ju.

| Uloga (varijacija) | Font | px na 1080p | Boja |
|---|---|---|---|
| `LogoLabel` | Titan One | 132 | PINK, tvrda INK senka 8 px |
| `DisplayLabel` | Titan One | 88 | INK |
| `TitleLabel` | Titan One | 60 | INK |
| `HeadingLabel` | Titan One | 40 | INK |
| `SubheadingLabel` | Nunito 900 | 30 | INK |
| `Label` (telo teksta) | Nunito 700 | 28 | INK |
| `MutedLabel` | Nunito 700 | 26 | INK_SOFT |
| `CaptionLabel` | Nunito 800 | 22 (minimum) | INK_SOFT |
| `TagLabel` | Nunito 900 | 22, razmak 2 | PINK_DEEP |
| `ErrorLabel` / `SuccessLabel` | Nunito 800 | 26 | DANGER_DEEP / GOOD_DEEP |
| `BigValueLabel` (IP, kod) | Titan One | 72 | INK |
| Dugme (`Button`) | Nunito 800 | 30 | INK |
| `PrimaryButton` | Nunito 900 | 36 | PAPER, INK kontura 6 |
| HUD tekst (`HudLabel`) | Nunito 900 | 24 | PAPER na PLATE |
| HUD broj (`HudValueLabel`) | Titan One | 40 | PAPER, INK kontura 8 |

Nijedan tekst nije manji od **22 px** (podrazumevani prozor je 75 %, pa je 22 px ≈ 16.5 px na ekranu).
Razmak između slova najviše 2 px.

## 3. Razmaci, radijusi, konture

**Skala razmaka (mreža od 8, polukorak 4):** `XS 4` · `S 8` · `M 16` · `L 24` · `XL 32` · `XXL 48` · `XXXL 64` · `HUGE 96`.

- Unutar dugmeta: 16 vertikalno, 32 horizontalno. Između dugmadi u koloni: 16.
- Unutar kartice: 32 (`Card`), unutar velikog lista: 48 (`Sheet`).
- Između grupa: 48. Ivica ekrana: 96 levo/desno, 64 gore/dole (`ScreenMargin`).
- **Radijusi:** `R_SM 8` (taster), `R_MD 14` (dugme, polje), `R_LG 24` (kartica), `R_PILL 999` (čip).
- **Kontura:** 4 px INK svuda (kartice, dugmad, polja). Izabrana kartica: 6 px PINK.
- **Tvrda senka:** dugme 6 px dole, kartica 10 px dole-desno, uvek INK (izabrana kartica: PINK).

## 4. Dugmad i stanja

| Varijacija | Normal | Hover = Fokus | Pritisnuto | Ugašeno |
|---|---|---|---|---|
| `PrimaryButton` (jedno po ekranu) | PINK, INK kontura, senka 6 | PINK_HOT, senka 8 (podiže se 2 px) | tone na senku (pomak 6, bez senke) | PAPER_2, LINE kontura, INK_SOFT tekst |
| `Button` (sporedno) | PAPER, INK kontura, senka 6 | PINK_SOFT | tone na senku | isto |
| `GhostButton` (BACK, SETTINGS, QUIT) | bez pozadine, INK_SOFT tekst | PAPER_2 pozadina, INK tekst | PINK_SOFT | INK_SOFT 50 % |
| `DangerButton` (EXIT GAME) | PAPER, INK kontura, DANGER_DEEP tekst | DANGER pozadina, PAPER tekst | tone | – |
| `IconButton` (strelice, ×) | INK kvadrat 64 px, PAPER ikona | PINK | tone | LINE |
| `CardButton` (izbor lika) | PAPER, LINE kontura 4 | INK kontura | **izabrano:** PINK kontura 6 + PINK senka 10 | PAPER_2 |

- **Fokus** je uvek vidljiv: prsten PINK_DEEP 4 px, 6 px van dugmeta (`focus` stylebox). Prelaz mišem preko dugmeta mu daje fokus (`UiMotion.wire_button`), pa nikad ne svetle dva dugmeta.
- Najmanja meta je 64 px visine; glavno dugme ima 88 px.
- Tekst dugmeta je glagol, VELIKIM SLOVIMA: `PLAY ON THIS PC`, `OPEN LOBBY`, `CONNECT`, `NEXT ROUND`.
- Zvuk: prelaz `hover` (tih tik), klik `confirm`, nazad/otkaži `back`, greška `error` (`UiSfx`).

## 5. Pokret (`UiMotion`)

| Šta | Trajanje | Easing (Godot) |
|---|---|---|
| Hover / fokus (skala 1.04, boja) | 100 ms | `TRANS_BACK`, `EASE_OUT` |
| Pritisak (tone) | 60 ms dole, 160 ms nazad | `TRANS_QUAD` / `TRANS_BACK`, `EASE_OUT` |
| Ulaz panela / kartice | 220 ms (+ y 24 → 0, alfa 0 → 1) | `TRANS_QUINT`, `EASE_OUT` |
| Kaskada (stagger) stavki | 45 ms između, ukupno < 400 ms | – |
| Podekran menija: ulaz | 280 ms (x +48 → 0, alfa) | `TRANS_QUINT`, `EASE_OUT` |
| Podekran menija: izlaz | 180 ms (x 0 → −48, alfa) | `TRANS_CUBIC`, `EASE_IN` |
| Iris (promena scene: meni ↔ meč) | zatvaranje 400 ms, otvaranje 400 ms | `TRANS_QUART` `EASE_IN` / `TRANS_CUBIC` `EASE_OUT` |
| „Spremno“ na slotu sposobnosti | 150 ms bljesak + skok 1.15 | `TRANS_BACK`, `EASE_OUT` |
| Idle (reflektori, disanje likova) | petlja 4-8 s, mali pomak | `TRANS_SINE`, `EASE_IN_OUT` |

Pravila:
- Ništa u meniju ne traje duže od 400 ms (osim idle petlje). Animacija nikad ne blokira unos: svaki tween se prekida (`kill()`) pre novog.
- Overshoot (`TRANS_BACK`) samo za kartice, logo i glavno dugme, ne za tekst.
- Animiraju se `modulate` i čvorovi koji **nisu** deca kontejnera (kontejner resetuje `scale`/`position`).
- **Reduce motion** (Podešavanja): nema kaskade, overshoot-a ni idle pokreta; iris postaje fade od 150 ms. Zvuk ostaje.

## 6. Tok ekrana

```
 pokretanje ─► menu_router ─► HOME
                               │
   ┌───────────────┬───────────┼────────────────┬──────────────┐
   ▼               ▼           ▼                ▼              ▼
 PLAY ON PC      HOST        JOIN            SETTINGS        QUIT
   │               │           │                 (ime, zvuk,
   ▼               ▼           ▼                  ceo ekran,
 SETUP (local)   SETUP (host) JOIN (IP)           pokret, port)
 lik + mapa      lik + mapa    │ CONNECT
   │ START         │ OPEN LOBBY▼
   │               ▼         LOBBY (klijent: „Connecting…“)
   │             LOBBY (host: veliki IP, „Waiting…“)
   │               │  protivnik se poveže ─┐
   ▼ (iris)        ▼ (iris)                ▼ (iris)
 ┌──────────────────── MEČ ─────────────────────────────┐
 │ uvod u rundu → odbrojavanje → igra (HUD)             │
 │ Esc → PAUZA (RESUME / RESTART GAME / MAIN MENU / EXIT)│
 │ kraj → animacija → KRAJ RUNDE (kartica + dugmad)      │
 │        NEXT ROUND / NEW SERIES (iris) · MAIN MENU     │
 └───────────────────────────────────────────────────────┘
```

- Klikovi do lobija/meča: LOCAL 2, HOST 2 (do lobija), JOIN 2 (CONNECT). Enter na podrazumevanom dugmetu radi isto.
- **Esc / BACK** uvek ide jedan nivo gore. U lobiju Esc = CANCEL (prekida sesiju).
- Nema „ready“ dugmeta: mreža pokreće meč čim se klijent poveže. Lobby to piše jasno.
- Poruke (kratko, šta se desilo + šta da probaš):
  - povezivanje: `Connecting to 192.168.1.20… 3 s`
  - neuspeh: `Could not reach 192.168.1.20.` + `Same Wi-Fi? Right IP? The host must press HOST first.`
  - host otišao: `The host left the game.`
  - loš format: `Four numbers, like 192.168.1.20`

## 7. HUD u meču

Uvek vidljivo (tamne PLATE ploče, PAPER tekst, radijus 14, INK kontura 4):

| Mesto | Šta |
|---|---|
| Gore levo | ime igrača + lik (u boji lika), runda i rezultat serije, efekti kao čipovi |
| Gore sredina | tajmer (Titan One 40); poslednjih 30 s AMBER → DANGER i pulsira |
| Gore desno | dijamant: `IN THE VAULT` / `STOLEN!` (treperi); ispod ping (mreža) |
| Dole sredina | traka sposobnosti: roll (72 px) odvojen, pa **1 / 2 / 3** (I O P) po 112 px |
| Ivica ekrana | zelena strelica ka aktivnom izlazu (samo Panter) |

**Slot sposobnosti 1/2/3:**
- **Spremno:** puna ikonica, PAPER okvir, INK kontura, taster na čipu (`I` / `O` / `P`) dole.
- **Hlađenje:** ikonica 45 %, INK „sat“ preko nje (70 %), preostale sekunde u sredini (Titan One, PAPER sa konturom).
- **Upravo spremno:** skok 1.15 + beli bljesak 150 ms (već postoji, ostaje).
- **Upotreba:** kratko „zgnječi“ (već postoji).
- **Ućutkan / ukorenjen:** INK_SOFT preko i DANGER kosa crta.

Tekst na mapi uvek ide na PLATE, nikad direktno na pod. Centar ekrana je slobodan, osim za
odbrojavanje / GO i banner kraja.

## 8. Kraj runde i pauza

- **Kraj runde:** jedna centrirana PAPER kartica (`Sheet`, najviše 60 % širine, da se animacija vidi oko nje): oznaka runde (TagLabel), pobednik (Titan One, u boji lika), razlog, rezultat serije, napomena, pa dugmad ispod. Glavno dugme: `NEXT ROUND` / `NEW SERIES` (host); klijent vidi `Waiting for the host…`; sporedno `MAIN MENU`.
- **Pauza:** zatamnjenje INK 72 %, Sheet kartica: naslov, RESUME (glavno), RESTART GAME, MAIN MENU, EXIT GAME (DangerButton), pa `Esc: back to the game`. Tekstovi dugmadi ostaju tačno ovi (testovi ih traže).
