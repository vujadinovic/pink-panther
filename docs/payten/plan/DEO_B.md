# DEO B: Godot klijent za plaćanje (`scripts/payments/`)

Ti radiš deo B. Radiš samo u worktree-ju `../GameJam-pay-b` (grana `pay/b-client`). Ne implementiraš ništa iz
delova A i C.

## Cilj

Popuni dva stuba tako da igra: ima svoj `customer_id`, zna adresu servera, pamti otključane mape u
`user://payments.cfg`, ume da učita katalog, napravi porudžbinu, otvori pregledač na `pay_url`, proverava
porudžbinu svake 2 s dok ne bude gotova, i osveži listu otključanih mapa sa servera.

## Pročitaj pre početka

1. `docs/payten/plan/PLAN.md` (ceo).
2. `docs/payten/plan/UGOVOR.md`, sekcije 1-4 i **7** (tvoj interfejs; signali, imena, argumenti, konstante i
   exporti se ne menjaju).
3. `scripts/payments/payment_store.gd`, `scripts/payments/payment_client.gd` (stubovi iz koraka 0).
4. `scripts/match/player_profile.gd`: isti stil (statička klasa, `ConfigFile`, `persist` za testove).
5. `CLAUDE.md`: "Tech", "Run and verify", "Conventions", "Git rules".
6. `tests/player_profile_test.gd` i `tests/small_maps_test.gd`: kako izgleda test (PASS/FAIL, `get_tree().quit(code)`).

## Smeš da menjaš / praviš

- `scripts/payments/payment_store.gd`, `scripts/payments/payment_client.gd` (tela; vidi gore šta ne sme da se menja)
- novi fajlovi u `scripts/payments/` samo ako baš trebaju (privatni pomoćnici)
- `tests/payments/**` (novo)

## Ne smeš da menjaš

- sve ostalo: `server/`, menije, `scripts/world/`, `scripts/match/`, `scripts/autoload/`, `project.godot`, `CLAUDE.md`,
  `.gitignore`. Nema nove autoload skripte.

## Koraci, redom

0. `cd ../GameJam-pay-b && git status` (čisto). `godot --headless --import` (worktree nema `.godot/`).
1. **`PaymentStore`** po UGOVOR.md 7.1.
   - `_load()` jednom (kao `PlayerProfile`): ako je `persist`, čita `FILE_PATH`, sekcija `payments`.
   - `get_customer_id()`: ako ga nema, `Crypto.new().generate_random_bytes(16).hex_encode()` (32 mala heks
     znaka), sačuva (kad je `persist`).
   - `get_server_url()`: prvo argument posle `--` koji počinje sa `CMDLINE_SERVER_PREFIX`
     (`OS.get_cmdline_user_args()`), pa `server_url` iz fajla, pa `DEFAULT_SERVER_URL`; skini završnu `/`.
   - `mark_unlocked`, `set_unlocked_maps`: menjaju listu (bez duplikata) i čuvaju ceo fajl (customer_id + lista +
     server_url ako je bio u fajlu).
   - `reset_memory()`: obriše sve statičke promenljive i oznaku da je fajl učitan.
2. **`PaymentClient`, HTTP pomoćnik.** Privatna funkcija koja napravi `HTTPRequest` dete
   (`timeout = request_timeout`), pošalje zahtev, sačeka `request_completed` i vrati
   `{"ok": bool, "code": int, "body": Dictionary, "error": String}`:
   - `result != HTTPRequest.RESULT_SUCCESS` -> `ok=false`, `error = ERROR_SERVER_UNREACHABLE`.
   - telo nije JSON objekat -> `ok=false`, `error = ERROR_BAD_RESPONSE`.
   - kod 4xx/5xx sa telom `{"error","message"}` -> `ok=false`, `error` = serverov kod.
   - POST šalje `JSON.stringify(...)` sa headerom `Content-Type: application/json`.
   - dete se oslobodi (`queue_free`) posle odgovora. Bez `push_error`/`push_warning` (UGOVOR.md 7.2).
3. `fetch_catalog()` i `refresh_unlocks()` (UGOVOR.md 4.2, 4.5). Proveri da odgovor ima polja iz ugovora; ako nema
   -> `request_failed(ERROR_BAD_RESPONSE, ...)` (za katalog) / tišina (za unlocks).
4. `start_purchase()` (4.3): 201 -> zapamti `order_id`, `map_id`, `pay_url`; `OS.shell_open(pay_url)` ako je
   `open_browser`; `purchase_started`; počni proveru. 409 `already_unlocked` -> ponašanje iz 7.2. Ostale greške ->
   `request_failed(code, message)`.
5. Provera (4.4): `Timer` dete ili `_process` sa brojačem, svake `poll_interval` s jedan `GET`, nikad dva
   istovremeno. `pending` -> nastavi. `paid` -> `PaymentStore.mark_unlocked(map_id)`, `refresh_unlocks()`,
   `purchase_finished(order_id, map_id, STATUS_PAID)`, kraj. `failed`/`expired` -> zapamti `message`,
   `purchase_finished(...)`, kraj. Greška mreže -> nastavi. Prošlo `poll_timeout` -> `STATUS_TIMEOUT`, kraj.
   `check_now()` pošalje proveru odmah (ako nijedna nije u toku). `reopen_browser()`: `OS.shell_open(pay_url)` ako
   postoji porudžbina na čekanju i `open_browser`. `cancel_purchase()`: kraj bez signala.
6. **Lažni server za testove**: `tests/payments/mock_pay_server.gd` (`extends Node`), mali HTTP/1.1 server preko
   `TCPServer` + `StreamPeerTCP` na `127.0.0.1` i slobodnom portu (npr. 18765). Čita liniju zahteva, headere,
   telo po `Content-Length`; odgovara `HTTP/1.1 <kod>\r\nContent-Type: application/json\r\nContent-Length: N\r\n
   Connection: close\r\n\r\n<telo>` i zatvara vezu. Ponašanje se podešava iz testa: npr. rečnik
   `"METHOD /putanja" -> [kod, telo]`, i lista odgovora za `GET /api/v1/orders/<id>` koja se troši redom
   (`pending`, `pending`, `paid`). Pamti primljene zahteve (metoda, putanja, telo) da test može da ih proveri.
7. **`tests/payments/payment_client_test.tscn` + `.gd`**, na kraju `PAYMENT CLIENT TEST: PASS` (izlaz 0) ili
   `... FAIL` (izlaz 1), sa watchdog-om od 30 s. `PaymentStore.persist = false` i `reset_memory()` na početku;
   `PaymentClient.server_url` = adresa lažnog servera; `open_browser = false`; `poll_interval = 0.1`. Slučajevi:
   1. `get_customer_id()` je 32 heks znaka i isti pri drugom pozivu; `get_server_url()` == `DEFAULT_SERVER_URL`
      (bez argumenta na komandnoj liniji).
   2. `is_unlocked("gallery") == false`; `mark_unlocked("gallery")` -> `true`; `set_unlocked_maps([])` -> `false`.
   3. `fetch_catalog()` -> `catalog_loaded` sa 1 proizvodom i 3 svrhe (telo iz UGOVOR.md 3).
   4. Kupovina koja uspe: `purchase_started` sa `pay_url` iz odgovora; posle `pending, pending, paid` dolazi
      `purchase_finished(id, "gallery", "paid")`; `PaymentStore.is_unlocked("gallery")`; `is_busy() == false`;
      telo POST-a ima tačno `customer_id`, `product_id`, `charity_id`.
   5. Kupovina koja ne uspe: `failed` sa `message: "Declined"` -> `purchase_finished(..., "failed")`,
      `get_last_message() == "Declined"`, mapa nije otključana.
   6. 409 `already_unlocked` -> `purchase_finished("", "gallery", "paid")` bez `purchase_started`, mapa otključana.
   7. 502 `gateway_error` -> `request_failed("gateway_error", <poruka>)`.
   8. Server ugašen (`server_url = "http://127.0.0.1:1"`) -> `request_failed("server_unreachable", ...)` za
      `fetch_catalog()`; `refresh_unlocks()` ne emituje ništa i ne baca grešku.
   9. `refresh_unlocks()` sa `["gallery"]` -> `unlocks_refreshed` i `is_unlocked("gallery")`.
   10. `cancel_purchase()` usred čekanja -> nema `purchase_finished` ni posle 1 s.
   11. Timeout: `poll_timeout = 0.5`, server stalno vraća `pending` -> `purchase_finished(..., "timeout")`.
8. **`tests/payments/server_e2e_test.tscn` + `.gd`** (pravi server dela A u `fake` režimu na
   `PaymentStore.DEFAULT_SERVER_URL`). `persist = false`, `open_browser = false`. Tok: `fetch_catalog` ->
   `start_purchase("map_gallery", "kids_health")` -> na `purchase_started` pošalji
   `POST /api/v1/test/complete/<order_id>` `{"result":"approved"}` (svojim `HTTPRequest`-om) -> čekaj
   `purchase_finished(..., "paid")` -> `refresh_unlocks` vraća `gallery`. Pa ponovi kupovinu: mora doći
   `purchase_finished("", "gallery", "paid")` (409). Ako server ne odgovara na `/api/v1/health`: ispiši
   `PAYMENT E2E TEST: FAIL (start the server: cd server && PAY_MODE=fake .venv/bin/uvicorn app.main:app --port 8765)`.
   Uspeh: `PAYMENT E2E TEST: PASS`. Ovaj test ne ide u spisak obaveznih provera (treba mu upaljen server).
9. Doc komentari na vrhu oba skripta: šta rade, gde je ugovor, kako se menja adresa servera.

## Kako radiš bez delova A i C

- Bez A: sve proveravaš lažnim serverom iz koraka 6. Test 8 (`server_e2e`) pišeš sada, a pokrećeš kad je A u `main`
  (`git rebase main` u svom worktree-ju, pa server iz `server/README.md`). Ako A još nije spojen kad završiš ostalo,
  javi LEAD-u da je B gotov "osim e2e".
- Bez C: niko ne zove tvoj kod iz igre; ne praviš nikakav UI. Ručna proba je samo tvoj test.

## Kriterijumi prihvatanja

```bash
cd ../GameJam-pay-b
godot --headless --import
godot --headless res://tests/payments/payment_client_test.tscn      # PAYMENT CLIENT TEST: PASS
godot --headless --quit-after 600                                    # bez grešaka
godot --headless res://tests/smoke_test.tscn                         # SMOKE TEST: PASS
cp tools/strict_warnings.cfg override.cfg
godot --headless res://tests/payments/payment_client_test.tscn      # PASS i u strogom režimu
rm override.cfg
# kad je A u main i server upaljen u fake režimu:
godot --headless res://tests/payments/server_e2e_test.tscn          # PAYMENT E2E TEST: PASS
```
- `git diff main --stat` pokazuje samo `scripts/payments/` i `tests/payments/`.
- `git diff main -- scripts/payments/` ne menja nijedan potpis, signal, konstantu ni export iz UGOVOR.md 7.
- Commituj i `.uid` fajlove novih skripti.

## Kada staneš i pitaš LEAD-a

- Kad misliš da interfejs iz UGOVOR.md 7 mora da se promeni (deo C ga već koristi).
- Kad ti treba autoload, izmena `project.godot` ili fajl van tvojih foldera.
- Kad se pravi server (A) ponaša drugačije od UGOVOR.md 4: ne prilagođavaj klijent, prijavi razliku.
