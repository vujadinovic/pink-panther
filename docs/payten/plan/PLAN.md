# PLAN: paywall za mapu Gallery (Payten, donacija)

Za LEAD-a i tri Sonnet sesije. Svaka sesija čita ovaj fajl, `UGOVOR.md` i svoj `DEO_X.md`.

## Cilj

Mapa `gallery` je zaključana. Igrač je otključava donacijom u dobrotvorne svrhe preko Paytenove hostovane
strane za plaćanje (HPP, test okruženje). Server na laptopu odlučuje da li je plaćeno; igra mu veruje i pamti
njegov odgovor, pa mapa ostaje otključana i posle restarta. Prvo najmanji tok koji radi od početka do kraja.

## Tok jedne uplate

```
Igra (meni)                     Naš server (FastAPI)                Payten                 Pregledač
   | klik na katanac / LOCAL      |                                    |                        |
   |-- GET /api/v1/catalog ------>|                                    |                        |
   |-- POST /api/v1/orders ------>|-- SESSIONTOKEN ------------------->|                        |
   |<-- 201 pay_url --------------|<-- sessionToken -------------------|                        |
   |-- OS.shell_open(pay_url) ------------------------------------------------------------------>|
   |                              |<-- GET /pay/{order_id} ----------------------------------------|
   |                              |-- 302 na HPP/{sessionToken} ---------------------------------->|
   |                              |                                    |<-- kartica, 3-D Secure -|
   |                              |<-- POST /payten/return (rezultat) -------- preusmeravanje -----|
   |                              |   provera tokena (+ potpisa), paid, unlock                    |
   |-- GET /api/v1/orders/{id} -->|   (svake 2 s)                      |                        |
   |<-- status: paid -------------|                                    |                        |
   PaymentStore pamti "gallery"; katanac nestaje
```

U `fake` režimu server umesto Paytena pravi lažni token, a `/pay/{id}` vodi na našu lažnu stranu
`/fake-hpp/{id}` sa dugmićima Pay / Decline. Sve ostalo je isto.

## Odluke ovog plana (pored tvojih)

1. **Bez nove autoload skripte i bez izmene `project.godot`.** `PaymentStore` je statička klasa (kao
   `PlayerProfile`), `PaymentClient` je čvor koji meni i dijalog dodaju sebi.
2. **Nijedan zamrznut fajl nije potreban.** Zaključavanje je u `MapCatalog` i `MatchSeries` (LEAD-ovi fajlovi, nisu
   zamrznuti). Ti ih ovim planom dodeljuješ delu C. `net.gd` se ne menja: host bira mapu i šalje je klijentu kao i
   do sada; klijent nikad ne proverava katanac, pa je dovoljno da host ima mapu.
3. **Igra nikad ne vidi `sessionToken`.** `pay_url` vodi na naš server (`/pay/{order_id}`), koji preusmerava na
   HPP. Zato je i oblik HPP adrese (pitanje 2 za mentore) samo jedna linija u serveru.
4. **Provera rezultata u prvom obimu:** porudžbina mora biti naša i `pending`, `sessionToken` iz povratka mora biti
   isti kao naš, a SHA512 potpis se proverava čim dobijemo `secretKey` (nema ga u PDF-u, pitanje 5).
   `QUERYTRANSACTION` ("dupla provera" sa slajda LVL 16) čeka odgovor mentora (pitanje 6). Posledica: ako
   igrač zatvori tab pre povratka, porudžbina posle 60 min postaje `expired` i igrač plati ponovo. Za demo je to
   prihvatljivo; posle odgovora mentora dodaje se faza 2.
5. **Cena 199.00 RSD**, tri svrhe opisom (bez imena pravih organizacija), sve u katalogu servera.
6. **Port 8765**, server sluša na `0.0.0.0`. Na Fedori: `sudo firewall-cmd --add-port=8765/tcp` ako igra radi na
   drugom računaru.
7. **Rezervni put, ako HPP povratak ne može da se proveri** (nema `secretKey` ni `QUERYTRANSACTION`): put sa 3-D
   Secure koji je Steva već probao sa ovim test nalogom. Naša strana sa formom za karticu šalje karticu pravo Paytenu
   na `{api}/post/auth3d/{sessionToken}`. Banka potvrdi kupca i vrati ga na naš server, a server sam uradi SALE sa
   `SESSIONTOKEN` i `AUTH3DTOKEN`. Odgovor `00` stiže serveru direktno od Paytena, pa potpis ne treba. Menja se
   **samo deo A** (ruta `/pay/{order_id}` vraća formu umesto preusmeravanja, plus ruta za povratak iz 3-D Secure).
   Igra i dalje samo otvara `pay_url` i pita za status, pa B i C ostaju isti. Ne radi se dok LEAD ne odluči.

## Podela

| Deo | Grana | Worktree | Šta |
|---|---|---|---|
| A | `pay/a-server` | `../GameJam-pay-a` | `server/`: FastAPI, SQLite, Payten `SESSIONTOKEN`, `RETURNURL`, lažni Payten, pytest |
| B | `pay/b-client` | `../GameJam-pay-b` | `scripts/payments/`: `PaymentStore`, `PaymentClient`, testovi sa lažnim HTTP serverom u GDScript-u |
| C | `pay/c-paywall` | `../GameJam-pay-c` | katanac u oba menija, `PaywallDialog`, `MapCatalog` / `MatchSeries` (rotacija), testovi, `CLAUDE.md` |

Zavisnosti: A ne zavisi ni od koga. B zavisi samo od ugovora (sekcije 4 i 7). C zavisi od stuba (sekcija 7);
ceo C test prolazi tek kad je B spojen (C tada radi `git rebase main`).

## Korak 0 (urađen u ovoj sesiji, ti commituješ)

- `scripts/payments/payment_store.gd` i `payment_client.gd`: prazni stubovi interfejsa (+ `.uid` fajlovi, da B i C ne
  naprave različite uid-ove za isti fajl). Stubovi se učitavaju i u strogom režimu (`tools/strict_warnings.cfg`).
- `server/.gdignore`: Godot ne skenira server ni njegov `.venv`.
- `.gitignore`: `CitMit-Hackaton.pdf`, `server/.env`, `server/.venv/`, `server/data/`, `.pytest_cache/`.
- `docs/payten/plan/*.md`.

## Vlasništvo fajlova

Nijedan fajl nema dva vlasnika. Sve što nije u tabeli, nijedan deo ne dira.

| Fajl / folder | Vlasnik |
|---|---|
| `server/**` (sem `server/.gdignore`, korak 0) | A |
| `scripts/payments/**` (posle koraka 0) | B |
| `tests/payments/**` | B |
| `scripts/ui/paywall/**` (novo) | C |
| `tests/paywall/**` (novo) | C |
| `scripts/world/map_catalog.gd` | C (LEAD dodeljuje) |
| `scripts/match/match_series.gd` | C (LEAD dodeljuje) |
| `scripts/ui/menu/design1/main_menu_design1.gd`, `d1_map_preview.gd` | C (LEAD dodeljuje) |
| `scripts/ui/menu/design2/main_menu_design2.gd`, `d2_map_blueprint.gd` | C (LEAD dodeljuje) |
| `tests/series_test.gd`, `tests/net1/menu_design1_test.gd`, `tests/net1/menu_design2_test.gd` | C (LEAD dodeljuje) |
| `CLAUDE.md` | C (jedan commit na kraju, opisuje sva tri dela) |
| `.gitignore` | LEAD (korak 0; ako nekom treba još red, pita) |
| `project.godot`, svi zamrznuti fajlovi, `scripts/autoload/net.gd`, `scripts/net/**` | niko u ovom poslu |
| `docs/payten/**` | LEAD |

Zamrznuti fajlovi koji su potrebni: **nijedan**.

## Redosled spajanja

Svaki deo commituje samo na svojoj grani i **ne spaja** u `main` i ne pushuje. Kad su mu kriterijumi
ispunjeni, javi LEAD-u. LEAD spaja ovim redom:

1. **A** (`pay/a-server`): samo novi fajlovi u `server/`, bez sudara.
2. **B** (`pay/b-client`): menja samo stubove i dodaje `tests/payments/`. Posle spajanja LEAD pokreće
   `tests/payments/server_e2e_test.tscn` sa upaljenim serverom (A je već u `main`).
3. **C** (`pay/c-paywall`): pre spajanja C radi `git rebase main` (već sadrži A i B) i ponovo pušta sve testove.

Komande za spajanje (LEAD, u `~/Documents/GameJam`):
```bash
git checkout main && git status            # mora biti čisto
git merge --no-ff pay/a-server
git merge --no-ff pay/b-client
# C: u ../GameJam-pay-c uradi `git rebase main`, pa testovi, pa:
git merge --no-ff pay/c-paywall
```

## Provere posle svakog spajanja (iz `CLAUDE.md`, moraju i dalje da prolaze)

```bash
godot --headless --import
godot --headless --quit-after 600            # NEMA grešaka (ni kad server za plaćanje nije upaljen)
godot --headless res://tests/smoke_test.tscn
godot --headless --fixed-fps 60 res://scenes/characters/anim_preview.tscn -- autotest
godot --headless --fixed-fps 60 res://tests/abil_c/abil_c_test.tscn
godot --headless res://tests/series_test.tscn
godot --headless res://tests/net1/menu_design1_test.tscn
godot --headless res://tests/net1/menu_design2_test.tscn
godot --headless res://tests/small_maps_test.tscn
```
Nove provere:
```bash
cd server && .venv/bin/python -m pytest -q && cd ..                      # A: svi prolaze
godot --headless res://tests/payments/payment_client_test.tscn           # B: PAYMENT CLIENT TEST: PASS
godot --headless res://tests/paywall/paywall_test.tscn                   # C: PAYWALL TEST: PASS
# sa upaljenim serverom u fake režimu (vidi "Test celog toka", korak 1):
godot --headless res://tests/payments/server_e2e_test.tscn               # B: PAYMENT E2E TEST: PASS
```

## Test celog toka (LEAD, posle spajanja C)

Priprema (jednom): `cd server && python3 -m venv .venv && .venv/bin/pip install -r requirements.txt`.
Čist početak za demo: `rm -f ~/.local/share/godot/app_userdata/"Pink Heist MP"/payments.cfg server/data/payments.db`.

1. **Lažni Payten, jedan računar.**
   `cd server && PAY_MODE=fake .venv/bin/uvicorn app.main:app --host 0.0.0.0 --port 8765` (prozor ostaje otvoren).
   U drugom terminalu `godot`. U meniju strelicama dođi do **Gallery**: preview ima katanac, ispod je dugme
   **DONATE TO UNLOCK**. Klik na **LOCAL GAME** otvara dijalog umesto meča (isto i **HOST**). Izaberi svrhu,
   klik **DONATE 199 RSD**: otvara se pregledač sa "FAKE PAYMENT PAGE". Klik **Pay**: strana "Thank you!".
   U igri za najviše 2 s piše da je Gallery otključana; zatvori dijalog, katanca nema, **LOCAL GAME** pokreće meč na
   Gallery. Ponovi sa **Decline**: dijalog piše da uplata nije prošla, mapa ostaje zaključana.
2. **Restart.** Zatvori igru, ugasi server (Ctrl+C), pokreni igru: Gallery je i dalje otključana (keš). Upali
   server ponovo: i dalje otključana (server je ima u bazi).
3. **Oba dizajna.** `godot -- ab_menu_design=design1` i `godot -- ab_menu_design=design2`: katanac i dijalog rade u oba.
4. **Rotacija.** Sa zaključanom Gallery (obriši `payments.cfg` i bazu) odigraj seriju lokalno: posle svake runde
   (R) nova mapa nikad nije Gallery. Automatski to proverava `tests/paywall/paywall_test.tscn`.
5. **Mreža.** Računar 1 (host) ima otključanu Gallery, računar 2 nema. Host izabere Gallery i HOST, klijent JOIN:
   oba igraju na Gallery. Obrnuto: host bez Gallery ne može da je izabere; klijent ne bira mapu.
6. **Pravi Payten (test).** U `server/.env` upiši vrednosti iz PDF-a (str. 5), `PAY_MODE=payten`, pokreni server isto
   kao u koraku 1. Plati test karticom iz PDF-a (str. 5). Očekivano: server log `SESSIONTOKEN -> 00`, posle uplate
   `RETURN ... paid`, igra otključa mapu. Ako `RETURNURL` ne stigne (strana ostane na Paytenu), pogledaj
   `PITANJA_ZA_MENTORE.md`, pitanje 4.
7. **Server ugašen.** Bez servera `godot`: meni radi, Gallery zaključana (ili otključana iz keša), klik na
   **DONATE** piše "The payment server is not reachable", nema grešaka u terminalu.

## Kasnije, opcione faze (ne rade se sada)

- `QUERYTRANSACTION` kao druga provera kad stigne odgovor mentora (pitanje 6).
- Čuvanje kartice (`EXTRA` `saveCard`), CIT/MIT (str. 6-11 PDF-a) i CSE forma u stilu igre (str. 12-17).
- Brojač prikupljenog u meniju (zbir `paid` porudžbina po svrsi).
