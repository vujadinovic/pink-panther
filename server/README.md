# Server za plaćanje (FastAPI + SQLite)

Katalog, porudžbine, Payten `SESSIONTOKEN`, povratak na `RETURNURL` i otključavanje mape. Rute i polja:
`docs/payten/plan/UGOVOR.md`, sekcije 1-6. Sve komande se pokreću iz `server/`.

## Priprema (jednom)

```bash
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
```

## Pokretanje

```bash
# lažni Payten: bez interneta, bez lozinki
PAY_MODE=fake .venv/bin/uvicorn app.main:app --host 0.0.0.0 --port 8765
curl -s localhost:8765/api/v1/health          # {"ok":true,"mode":"fake"}
```

Ako igra radi na drugom računaru: `PUBLIC_BASE_URL=http://<LAN IP laptopa>:8765`, i na Fedori
`sudo firewall-cmd --add-port=8765/tcp`.

## Režimi i podešavanja

Čitaju se iz okruženja ili `server/.env` (okruženje je jače). Primer: `.env.example`.

| Ime | Podrazumevano | Značenje |
|---|---|---|
| `PAY_MODE` | `fake` | `fake`: lažna strana `/fake-hpp/{id}` (Pay / Decline) i `/api/v1/test/complete/{id}`. `payten`: pravo test okruženje |
| `PUBLIC_BASE_URL` | `http://127.0.0.1:8765` | adresa servera koju vidi pregledač |
| `DB_PATH` | `data/payments.db` | relativno na `server/` |
| `ORDER_TTL_MINUTES` | `60` | posle toga `pending` postaje `expired` |
| `PAYTEN_API_URL`, `PAYTEN_HPP_URL`, `PAYTEN_MERCHANT`, `PAYTEN_MERCHANT_USER`, `PAYTEN_MERCHANT_PASSWORD` | prazno | obavezno u `payten` režimu, inače server neće da se pokrene |
| `PAYTEN_SECRET_KEY` | prazno | ako postoji, proverava se `sdSha512`; ako ne, upisuje se događaj `hash_not_checked` |

**Bez `PAYTEN_SECRET_KEY` povratak se može falsifikovati:** `sessionToken` se vidi u adresi HPP strane, pa onaj ko
plaća može sam da pošalje `responseCode=00` na `/payten/return`. Dovoljno za demo, nije za produkciju.

Vrednost u `.env` koja ima razmak ili `#` stavi pod jednostruke navodnike.

## Ceo tok u fake režimu

```bash
curl -s localhost:8765/api/v1/catalog
curl -s -X POST localhost:8765/api/v1/orders -H 'Content-Type: application/json' \
  -d '{"customer_id":"3f9c0a1b2c3d4e5f60718293a4b5c6d7","product_id":"map_gallery","charity_id":"kids_health"}'
curl -s -X POST localhost:8765/api/v1/test/complete/<order_id> -H 'Content-Type: application/json' -d '{"result":"approved"}'
curl -s localhost:8765/api/v1/orders/<order_id>
curl -s 'localhost:8765/api/v1/unlocks?customer_id=3f9c0a1b2c3d4e5f60718293a4b5c6d7'
```

U pregledaču: posle `revoke` (ili sa drugim `customer_id`) napravi novu porudžbinu, pa
`xdg-open http://127.0.0.1:8765/pay/<order_id>` i klik **Pay**.

## Pravi Payten (test)

`cp .env.example .env`, upiši vrednosti iz PDF-a (str. 5) i `PAY_MODE=payten`. `.env` nikad ne ide u git.

```bash
.venv/bin/uvicorn app.main:app --host 0.0.0.0 --port 8765
curl -s -X POST localhost:8765/api/v1/orders -H 'Content-Type: application/json' \
  -d '{"customer_id":"testcustomer0001","product_id":"map_gallery","charity_id":"kids_health"}'
```

Očekivano: 201 i `pay_url`; u logu `SESSIONTOKEN PH... -> 00`. Otvori `pay_url`, plati test karticom: `RETURN PH... code=00 -> paid`.

## Pomoćne komande

```bash
.venv/bin/python -m app.admin list                          # porudžbine i otključavanja
.venv/bin/python -m app.admin revoke <customer_id> <map_id> # ponavljanje demoa
.venv/bin/python -m pytest -q                               # testovi (bez interneta, ne čitaju .env)
rm -f data/payments.db                                      # čista baza
```

## Log

Jedna linija po događaju, bez lozinki: `ORDER ...`, `SESSIONTOKEN ... -> 00`, `RETURN ... code=00 -> paid`,
`... already done (paid)`, `EXPIRED ...`. `cardToken` se nigde ne upisuje (ni u access log).
