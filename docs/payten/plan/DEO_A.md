# DEO A: server za plaćanje (`server/`)

Ti radiš deo A. Radiš samo u worktree-ju `../GameJam-pay-a` (grana `pay/a-server`). Ne implementiraš ništa iz
delova B i C.

## Cilj

Mali FastAPI + SQLite server koji: daje katalog, pravi porudžbinu i od Paytena traži `SESSIONTOKEN`, preusmerava
pregledač na Paytenovu HPP stranu, prima rezultat na `RETURNURL`, proverava ga, otključava mapu tačno jednom i igri
odgovara na pitanje "da li je plaćeno". Ima `fake` režim (lažni Payten) da sve radi bez interneta i bez lozinki.

## Pročitaj pre početka

1. `docs/payten/plan/PLAN.md` (ceo).
2. `docs/payten/plan/UGOVOR.md`, sekcije 1-6. **To je tvoja specifikacija; imena ruta i polja su tačno ta.**
3. `docs/payten/plan/PITANJA_ZA_MENTORE.md` (zašto su neke stvari privremeno rešene ovako).
4. `CLAUDE.md`, samo "Git rules" i "Folder structure and ownership".
5. Ne treba ti PDF. Lozinke **ne prepisuj** ni u jedan fajl osim u `server/.env`, koji pravi LEAD (vidi korak 9).

## Smeš da menjaš / praviš

- sve u `server/` osim `server/.gdignore` (već postoji, ne diraj ga).

## Ne smeš da menjaš

- bilo šta van `server/`: `scripts/`, `tests/`, `scenes/`, `project.godot`, `.gitignore`, `CLAUDE.md`, `docs/`.
- `server/.env` ne praviš i ne commituješ (u `.gitignore` je). Praviš samo `server/.env.example` bez vrednosti tajni.

## Struktura (napravi tačno ove fajlove)

```
server/
  requirements.txt      fastapi, uvicorn[standard], httpx, python-dotenv, python-multipart, pytest
  .env.example
  README.md             kako se pokreće, režimi, komande iz ovog fajla
  app/__init__.py
  app/main.py           FastAPI app, rute iz UGOVOR.md 4 i 5, exception handleri
  app/config.py         čita .env (python-dotenv) i okruženje; vrednosti ispod
  app/db.py             SQLite: šema, funkcije za porudžbine, otključavanja, događaje
  app/catalog.py        katalog iz UGOVOR.md 3
  app/payten.py         pravi Payten: create_session_token(order) -> token ili izuzetak
  app/fake_payten.py    lažni Payten: lažni token, polja lažne HPP strane, potpis sa "fake-secret"
  app/pages.py          HTML strane (uspeh, neuspeh, već plaćeno, nepoznato, lažna HPP)
  app/admin.py          komandna linija: list / revoke (korak 8)
  tests/test_api.py     testovi kroz fastapi.testclient.TestClient
```
Napomena: `python-multipart` je obavezan, bez njega `await request.form()` ne radi.

## Podešavanja (`app/config.py`, iz okruženja ili `server/.env`)

| Ime | Podrazumevano | Značenje |
|---|---|---|
| `PAY_MODE` | `fake` | `fake` ili `payten` |
| `PUBLIC_BASE_URL` | `http://127.0.0.1:8765` | adresa servera koju vidi pregledač; za drugi računar LAN IP laptopa |
| `DB_PATH` | `data/payments.db` (relativno na `server/`) | folder se pravi sam |
| `ORDER_TTL_MINUTES` | `60` | posle koliko `pending` postaje `expired` |
| `PAYTEN_API_URL` | prazno | obavezno u `payten` režimu |
| `PAYTEN_HPP_URL` | prazno | obavezno u `payten` režimu |
| `PAYTEN_MERCHANT`, `PAYTEN_MERCHANT_USER`, `PAYTEN_MERCHANT_PASSWORD` | prazno | obavezno u `payten` režimu |
| `PAYTEN_SECRET_KEY` | prazno | opciono; ako postoji, proverava se `sdSha512` |

U `payten` režimu, ako fali neko obavezno: server odbije da se pokrene sa jasnom porukom koja **ne ispisuje**
vrednosti. Testovi postavljaju okruženje sami (ne čitaju pravi `.env`): napravi `config` tako da se može
napraviti iznova u testu (npr. funkcija `load_settings()` koju app zove pri pravljenju, i `create_app(settings)`).

`.env.example` (tačno ovako, bez vrednosti tajni):
```
PAY_MODE=fake
PUBLIC_BASE_URL=http://127.0.0.1:8765
# Payten test okruzenje: vrednosti su u CitMit-Hackaton.pdf, str. 5 (pita se LEAD). Nikad u git.
# API: PDF str. 5 kaze https://entegrasyon.asseco-see.com.tr/msu/api/v2 ; slajd LVL 7 kaze https://test.merchantsafeunipay.com/msu/api/v2
PAYTEN_API_URL=
# HPP: PDF str. 5 kaze https://entegrasyon.asseco-see.com.tr/chipcard/pay3d/ ; slajd LVL 10 kaze .../merchant/payment/{sessionToken}
PAYTEN_HPP_URL=
PAYTEN_MERCHANT=
PAYTEN_MERCHANT_USER=
PAYTEN_MERCHANT_PASSWORD=
PAYTEN_SECRET_KEY=
```

## Baza (`app/db.py`)

```sql
CREATE TABLE IF NOT EXISTS orders (
  order_id TEXT PRIMARY KEY, customer_id TEXT NOT NULL, product_id TEXT NOT NULL, map_id TEXT NOT NULL,
  charity_id TEXT NOT NULL, amount TEXT NOT NULL, currency TEXT NOT NULL, status TEXT NOT NULL,
  session_token TEXT, pg_tran_id TEXT, message TEXT NOT NULL DEFAULT '',
  created_at TEXT NOT NULL, updated_at TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS unlocks (
  customer_id TEXT NOT NULL, map_id TEXT NOT NULL, order_id TEXT NOT NULL, created_at TEXT NOT NULL,
  PRIMARY KEY (customer_id, map_id));
CREATE TABLE IF NOT EXISTS events (
  id INTEGER PRIMARY KEY AUTOINCREMENT, order_id TEXT, kind TEXT NOT NULL, payload TEXT NOT NULL,
  created_at TEXT NOT NULL);
```
Vremena: UTC ISO 8601. Svaki zahtev otvara svoju konekciju (`sqlite3.connect(DB_PATH)`), bez deljene konekcije
između niti. Prelaz u `paid` i upis u `unlocks` su u **jednoj** transakciji (UGOVOR.md, sekcija 2).
`events.kind`: `session_token_ok`, `session_token_error`, `return`, `bad_token`, `bad_hash`,
`hash_not_checked`, `paid`, `failed`, `expired`, `already_done`. `payload` je JSON bez `MERCHANTPASSWORD`,
`MERCHANTUSER` i `cardToken`.

## Koraci, redom

Posle svakog koraka pokreni `.venv/bin/python -m pytest -q` (od koraka 3 nadalje) i commituj na svojoj grani.

0. `cd ../GameJam-pay-a && git status` (čisto, grana `pay/a-server`). `cd server && python3 -m venv .venv &&
   .venv/bin/pip install -r requirements.txt` (posle koraka 1).
1. `requirements.txt`, `app/config.py`, `app/catalog.py`, prazan `app/main.py` sa `GET /api/v1/health`.
   Provera: `PAY_MODE=fake .venv/bin/uvicorn app.main:app --port 8765` i
   `curl -s localhost:8765/api/v1/health` -> `{"ok":true,"mode":"fake"}`.
2. `app/db.py` (šema, `create_order`, `get_order`, `set_session_token`, `mark_failed`, `mark_paid_once` koja vraća
   `True` samo kad je promenila red, `expire_if_old`, `list_unlocks`, `add_event`).
3. Greške u formatu iz UGOVOR.md 4 (handleri za `RequestValidationError`, `HTTPException`, nepoznatu rutu i
   `Exception`). `GET /api/v1/catalog`, `GET /api/v1/unlocks`. Prvi testovi.
4. `app/fake_payten.py` i `POST /api/v1/orders` u `fake` režimu, `GET /api/v1/orders/{id}` sa isticanjem.
5. `finish_from_return(fields) -> order` tačno po UGOVOR.md 5.2, `POST` i `GET /payten/return`, `GET /pay/{id}`,
   `GET /fake-hpp/{id}`, `POST /api/v1/test/complete/{id}`, `app/pages.py`.
6. `app/payten.py`: `SESSIONTOKEN` tačno po UGOVOR.md 6 sa `httpx.post(..., data=form, timeout=15)`.
   Timeout -> 504 `gateway_timeout`; odgovor nije JSON ili `responseCode != "00"` -> 502 `gateway_error`.
   Testovi za ovo **ne** idu na internet: zameni HTTP poziv (`httpx.MockTransport` ili monkeypatch funkcije).
7. Log u terminalu, jedna linija po događaju, bez tajni, npr.
   `10:41:02 ORDER PH9A0C44E1B27F3D80 map_gallery 199.00 RSD kids_health`,
   `10:41:02 SESSIONTOKEN PH9A... -> 00`, `10:41:31 RETURN PH9A... code=00 -> paid`, `... already done`.
8. `app/admin.py`: `.venv/bin/python -m app.admin list` (sve porudžbine i otključavanja) i
   `.venv/bin/python -m app.admin revoke <customer_id> <map_id>` (briše otključavanje, za ponavljanje demoa).
9. `README.md`. Pravi Payten proba (korak koji radi LEAD, ti samo pripremiš): LEAD napravi `server/.env` iz
   `.env.example` sa vrednostima iz PDF-a. Ti tada pokreneš `PAY_MODE=payten ...uvicorn...` i:
   ```bash
   curl -s -X POST localhost:8765/api/v1/orders -H 'Content-Type: application/json' \
     -d '{"customer_id":"testcustomer0001","product_id":"map_gallery","charity_id":"kids_health"}'
   ```
   Očekuješ 201 i `pay_url`. LEAD otvori `pay_url` u pregledaču i plati test karticom.

## Testovi (`tests/test_api.py`), najmanje ovi

1. health u `fake` režimu.
2. katalog: tačno telo iz UGOVOR.md 3.
3. porudžbina: 201, `order_id` odgovara `^PH[0-9A-F]{16}$`, `pay_url` = `PUBLIC_BASE_URL/pay/<id>`.
4. 400 za loš `customer_id` (`"x"`) i za telo bez `product_id` (ne 422); 404 `unknown_product`, `unknown_charity`.
5. `test/complete` approved -> `paid`; `/api/v1/unlocks` vraća `["gallery"]`; nova porudžbina -> 409 `already_unlocked`.
6. `test/complete` declined -> `failed`, `message == "Declined"`; mapa nije otključana.
7. Idempotentnost: isti povratak tri puta (`POST /payten/return` sa istim poljima) -> jedan red u `unlocks`,
   događaji `already_done`.
8. Lažan povratak: pogrešan `sessionToken` -> ostaje `pending`; pogrešan `sdSha512` -> ostaje `pending`.
9. Isticanje: porudžbina sa `created_at` 61 min unazad -> `GET` vraća `expired`.
10. `/pay/{id}`: `pending` -> 302 na `/fake-hpp/{id}`; `paid` -> 200.
11. `payten` režim sa zamenjenim HTTP-om: `responseCode "00"` -> 201 i `/pay/{id}` -> 302 na
    `PAYTEN_HPP_URL` (bez dupla `/`) + token; `responseCode "99"` -> 502 `gateway_error` sa porukom; timeout -> 504.
    Proveri i da poslata forma ima tačno polja iz UGOVOR.md 6.
12. `test/complete` u `payten` režimu -> 404 `not_found`.
13. Nijedan zapis u `events` ne sadrži lozinku iz test podešavanja.

## Kako radiš bez delova B i C

Ne trebaju ti. Sve proveravaš sa `curl` i `pytest`. Ceo tok u `fake` režimu:
```bash
cd server && PAY_MODE=fake .venv/bin/uvicorn app.main:app --host 0.0.0.0 --port 8765
# drugi terminal:
curl -s localhost:8765/api/v1/catalog
curl -s -X POST localhost:8765/api/v1/orders -H 'Content-Type: application/json' \
  -d '{"customer_id":"3f9c0a1b2c3d4e5f60718293a4b5c6d7","product_id":"map_gallery","charity_id":"kids_health"}'
curl -s -X POST localhost:8765/api/v1/test/complete/<order_id> -H 'Content-Type: application/json' -d '{"result":"approved"}'
curl -s localhost:8765/api/v1/orders/<order_id>
curl -s 'localhost:8765/api/v1/unlocks?customer_id=3f9c0a1b2c3d4e5f60718293a4b5c6d7'
xdg-open http://127.0.0.1:8765/pay/<order_id_nove_porudzbine>     # lažna strana, klik Pay
```

## Kriterijumi prihvatanja

- `cd server && .venv/bin/python -m pytest -q`: svi testovi prolaze (najmanje 13 iz liste).
- Ručni tok iz prethodne sekcije daje tačno tela iz UGOVOR.md.
- `git status` u korenu worktree-ja pokazuje izmene samo u `server/`; `git ls-files server | grep -E '\.env$|\.db$'`
  ne vraća ništa.
- `grep -rn -i "password" server --include=*.py | grep -v -i "MERCHANTPASSWORD\|PAYTEN_MERCHANT_PASSWORD\|merchant_password"`
  ne nalazi nijednu vrednost lozinke.
- Godot provere iz `CLAUDE.md` nisu pogođene (ne diraš Godot fajlove); pokreni bar
  `godot --headless --import && godot --headless --quit-after 600` da vidiš da `server/` ne pravi greške pri uvozu.

## Kada staneš i pitaš LEAD-a

- Pre bilo kakvog poziva pravog Paytena (korak 9), i kad ti treba `server/.env`.
- Pravi `SESSIONTOKEN` ne vrati `00`: prepiši `responseMsg`/`errorCode` (bez lozinki) i stani. Ne pogađaj druga
  imena polja i ne probaj drugu adresu na svoju ruku.
- Povratak sa HPP-a ima drugačija imena polja od UGOVOR.md 5.2, ili ne stiže.
- Kad misliš da ugovor (rute, polja, kodovi) mora da se promeni.
- Kad ti treba fajl van `server/`.
