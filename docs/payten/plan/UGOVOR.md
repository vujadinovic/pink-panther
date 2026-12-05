# UGOVOR: igra ↔ server i deo B ↔ deo C

Ovaj fajl je jedini izvor istine za imena ruta, polja, statusa i funkcija. Ako nešto ovde ne piše,
nije deo ugovora. Ako deo misli da ugovor mora da se promeni: **stane i pita LEAD-a**, ne menja ga sam.

Brojevi sekcija se pominju u briefovima (`DEO_A.md`, `DEO_B.md`, `DEO_C.md`).

---

## 1. Osnovno

| Stvar | Vrednost |
|---|---|
| Server | FastAPI + SQLite, `server/` (deo A) |
| Adresa (podrazumevana) | `http://127.0.0.1:8765` (sluša na `0.0.0.0:8765`) |
| Druga adresa u igri | posle `--` na komandnoj liniji: `pay_server=http://192.168.1.10:8765`, ili ključ `server_url` u `user://payments.cfg` |
| Format | JSON, UTF-8, header `Content-Type: application/json` u zahtevu i odgovoru |
| Prefiks API-ja | `/api/v1` |
| Autentikacija igre | nema (hakaton). Igrača predstavlja `customer_id`. |
| Kodovi | `200` uspeh, `201` napravljena porudžbina, greške u sekciji 4 |

Igra **nikad** ne zna lozinke, `secretKey`, `sessionToken` niti podatke kartice. Igra zna samo `customer_id`,
`order_id`, `pay_url` i status.

## 2. Tipovi

| Polje | Oblik | Primer |
|---|---|---|
| `customer_id` | igra uvek šalje 32 mala heks znaka. Server prihvata `^[A-Za-z0-9_-]{8,64}$` | `"3f9c0a1b2c3d4e5f60718293a4b5c6d7"` |
| `order_id` | `"PH"` + 16 velikih heks znakova (18 znakova, ispod Raiffeisen granice od 20). Isto je i `MERCHANTPAYMENTID` kod Paytena | `"PH9A0C44E1B27F3D80"` |
| `product_id` | string iz kataloga | `"map_gallery"` |
| `map_id` | id mape iz `MapCatalog` | `"gallery"` |
| `charity_id` | string iz kataloga | `"kids_health"` |
| `amount` | **string** sa tačno dve decimale, tačka kao separator | `"199.00"` |
| `currency` | uvek `"RSD"` | `"RSD"` |
| `status` porudžbine | jedan od: `"pending"`, `"paid"`, `"failed"`, `"expired"` | `"pending"` |
| `mode` | `"fake"` (lažni Payten) ili `"payten"` (pravo test okruženje) | `"fake"` |

### Stanja porudžbine

```
pending ──(Payten: responseCode "00", provera prošla)──> paid      (mapa se otključava, samo pri ovom prelazu)
pending ──(Payten: responseCode nije "00")─────────────> failed
pending ──(starija od 60 min, pri čitanju)─────────────> expired
```

`paid`, `failed`, `expired` su završna stanja: iz njih nema prelaza. Prelaz u `paid` se radi jednim SQL
upitom `UPDATE orders SET status='paid' ... WHERE order_id=? AND status='pending'`, pa se mapa otključava
samo kad je `rowcount == 1` (isti rezultat koji stigne dvaput otključava jednom).

## 3. Katalog (fiksan, u kodu servera)

Jedan proizvod i tri dobrotvorne svrhe (opisi, ne imena pravih organizacija):

```json
{
  "mode": "fake",
  "products": [
    {"product_id": "map_gallery", "map_id": "gallery", "title": "Gallery", "amount": "199.00", "currency": "RSD"}
  ],
  "charities": [
    {"charity_id": "kids_health", "title": "Treatment of children with cancer"},
    {"charity_id": "kids_homes", "title": "Children without parental care"},
    {"charity_id": "food_aid", "title": "Food aid"}
  ]
}
```

Igra (deo C) ima istu vezu `"gallery" -> "map_gallery"` u `MapCatalog.PAID_MAPS`. Iznos igra samo
prikazuje; naplaćuje se iznos iz servera.

## 4. Rute koje zove igra

### Greške (sve rute ispod)

Svaka greška ima telo `{"error": "<kod>", "message": "<tekst za čoveka, engleski>"}`.

| HTTP | `error` | Kada |
|---|---|---|
| 400 | `bad_request` | nedostaje polje, pogrešan tip, `customer_id` ne odgovara obrascu. FastAPI-jev podrazumevani `422` se **mora** pretvoriti u ovo (exception handler za `RequestValidationError`). |
| 404 | `unknown_product` | `product_id` nije u katalogu |
| 404 | `unknown_charity` | `charity_id` nije u katalogu |
| 404 | `unknown_order` | nema porudžbine sa tim `order_id` |
| 404 | `not_found` | ruta ne postoji, ili test ruta u `payten` režimu |
| 409 | `already_unlocked` | igrač već ima tu mapu (nova porudžbina se ne pravi) |
| 502 | `gateway_error` | Payten je odgovorio, ali `responseCode` nije `"00"`, ili odgovor nije JSON. `message` = Paytenov `responseMsg` / `errorMsg` |
| 504 | `gateway_timeout` | Payten nije odgovorio za 15 s |
| 500 | `internal_error` | sve ostalo |

Kodovi samo na strani igre (deo B, nikad ih ne vraća server): `server_unreachable` (HTTPRequest nije
dobio odgovor: server ugašen, pogrešna adresa, isteklo `request_timeout`) i `bad_response` (odgovor nije
JSON ili mu fali polje iz ovog ugovora).

### 4.1 `GET /api/v1/health`

Odgovor `200`: `{"ok": true, "mode": "fake"}`

### 4.2 `GET /api/v1/catalog`

Odgovor `200`: tačno telo iz sekcije 3 (`mode` je trenutni režim servera).

### 4.3 `POST /api/v1/orders`

Zahtev:
```json
{"customer_id": "3f9c0a1b2c3d4e5f60718293a4b5c6d7", "product_id": "map_gallery", "charity_id": "kids_health"}
```

Šta server radi, redom:
1. Proveri polja (400), proizvod (404 `unknown_product`), svrhu (404 `unknown_charity`).
2. Ako tabela `unlocks` već ima (`customer_id`, `map_id`): 409 `already_unlocked`.
3. Napravi novi `order_id` (sekcija 2) i upiše porudžbinu sa `status='pending'`.
4. Zove Payten `SESSIONTOKEN` (sekcija 6). U `fake` režimu napravi lažni token `"FAKE"` + 28 heks znakova.
5. Uspeh: sačuva `session_token` uz porudžbinu i vrati 201. Neuspeh: porudžbina dobija `status='failed'`,
   `message` = Paytenova poruka, a odgovor je 502 `gateway_error` ili 504 `gateway_timeout`.

Odgovor `201`:
```json
{
  "order_id": "PH9A0C44E1B27F3D80",
  "status": "pending",
  "map_id": "gallery",
  "amount": "199.00",
  "currency": "RSD",
  "pay_url": "http://127.0.0.1:8765/pay/PH9A0C44E1B27F3D80"
}
```
`pay_url` = `PUBLIC_BASE_URL` + `/pay/` + `order_id`. Igra otvara baš ovaj URL u pregledaču.

### 4.4 `GET /api/v1/orders/{order_id}`

Odgovor `200`:
```json
{"order_id": "PH9A0C44E1B27F3D80", "status": "pending", "map_id": "gallery", "message": ""}
```
- `message`: `""` dok je `pending` i kad je `paid`; za `failed` Paytenov `responseMsg` (npr. `"Declined"`), za
  `expired` tekst `"The payment was not finished in time."`.
- Ako je porudžbina `pending` i starija od `ORDER_TTL_MINUTES` (60), server je pri čitanju upiše kao `expired`
  i vrati `expired`.
- Nepoznat id: 404 `unknown_order`.

Igra ovu rutu zove svake 2 s dok je porudžbina `pending`.

### 4.5 `GET /api/v1/unlocks?customer_id=<id>`

Odgovor `200`: `{"customer_id": "3f9c...", "map_ids": ["gallery"]}` (prazna lista ako nema ničega).
Loš ili nedostajući `customer_id`: 400 `bad_request`.

### 4.6 `POST /api/v1/test/complete/{order_id}` (samo `fake` režim)

Glumi pregledač koji se vraća sa Paytena, bez pregledača (za automatske testove).
Zahtev: `{"result": "approved"}` ili `{"result": "declined"}`.
Server sastavi ista polja kao lažna HPP strana (sekcija 5.3) i provuče ih kroz **istu** funkciju kao
`/payten/return`. Odgovor `200`: telo kao u 4.4. U `payten` režimu: 404 `not_found`. Nepoznat id: 404
`unknown_order`.

## 5. Rute koje otvara pregledač (igra ih ne zove)

Odgovori su HTML (engleski tekst, jednostavna ružičasta strana, bez Paytenovog logotipa).

### 5.1 `GET /pay/{order_id}`
- `pending`: `302` na stranu za plaćanje. `payten`: `PAYTEN_HPP_URL` bez završne `/` + `/` + `session_token`.
  `fake`: `PUBLIC_BASE_URL` + `/fake-hpp/` + `order_id`.
- `paid`: `200` HTML "This donation is already paid. Go back to the game."
- `failed` / `expired`: `200` HTML "This payment link is no longer valid. Start again in the game."
- nepoznat: `404` HTML "Unknown payment."

### 5.2 `POST /payten/return` i `GET /payten/return` (to je `RETURNURL`)

Paytenova HPP vraća pregledač ovde. Polja dolaze kao `application/x-www-form-urlencoded` (POST) ili u
query stringu (GET; PDF ne kaže koja metoda, pa prihvatamo obe). Polja koja čitamo (imena tačno ovako,
sa slajda LVL 16 i iz MSU dokumentacije):

`merchantPaymentId`, `customerId`, `sessionToken`, `responseCode`, `responseMsg`, `random`, `sdSha512`,
`pgTranId`, `errorCode`, `errorMsg`. Ostala polja se upisuju u log događaja (tabela `events`) i ne koriste se.
`cardToken` se **ne** upisuje nigde.

Provera, redom (jedna funkcija `finish_from_return(fields)`, deli je i 4.6):
1. Nađi porudžbinu po `merchantPaymentId`. Nema je ili nije `pending`: ne menjaj ništa (ako je već `paid`,
   prikaži stranu za uspeh; inače stranu "We could not confirm this payment.").
2. `sessionToken` iz polja mora biti jednak sačuvanom tokenu. Nije: događaj `bad_token`, ne menjaj ništa,
   strana "We could not confirm this payment.".
3. Ako je podešen tajni ključ (`PAYTEN_SECRET_KEY` u `payten`, konstanta `"fake-secret"` u `fake` režimu):
   izračunaj `SHA512(merchantPaymentId|customerId|sessionToken|responseCode|random|secretKey)` (spojeno znakom
   `|`, UTF-8) i uporedi sa `sdSha512`: prihvati ako je jednako heks zapisu (bez obzira na velika/mala slova)
   **ili** base64 zapisu. Ne slaže se: događaj `bad_hash`, ne menjaj ništa. Ključ nije podešen (`payten` bez
   `PAYTEN_SECRET_KEY`): preskoči korak i upiši događaj `hash_not_checked`.
4. `responseCode == "00"`: prelaz u `paid` (sekcija 2) i `INSERT OR IGNORE INTO unlocks`. Inače: prelaz u
   `failed`, `message` = `responseMsg` ili `errorMsg`.
5. Prikaži stranu: uspeh "Thank you! Your donation went through and Gallery is unlocked. You can close this
   tab and go back to the game." / neuspeh "The payment did not go through: <message>. Try again in the game."

### 5.3 `GET /fake-hpp/{order_id}` (samo `fake` režim)

Strana koja jasno piše **"FAKE PAYMENT PAGE (test mode, no money)"**, iznos i dva dugmeta: **Pay** i
**Decline**. Svako dugme je HTML forma sa `method="post"` na `/payten/return` i skrivenim poljima:
`merchantPaymentId` = order_id, `customerId` = customer_id, `sessionToken` = lažni token, `responseCode` =
`"00"` / `"99"`, `responseMsg` = `"Approved"` / `"Declined"`, `random` = 10 nasumičnih znakova, `sdSha512` =
heks SHA512 iz 5.2 sa ključem `"fake-secret"`, `pgTranId` = `"FAKE"` + 10 cifara. U `payten` režimu: 404.

## 6. Šta server šalje Paytenu (samo deo A)

`POST {PAYTEN_API_URL}`, `application/x-www-form-urlencoded`, timeout 15 s. Odgovor je JSON.

| Polje | Vrednost |
|---|---|
| `ACTION` | `SESSIONTOKEN` |
| `SESSIONTYPE` | `PAYMENTSESSION` |
| `MERCHANT` | `PAYTEN_MERCHANT` iz `.env` (u PDF-u, str. 5, piše kao `MERCHANTNAME`) |
| `MERCHANTUSER` | `PAYTEN_MERCHANT_USER` iz `.env` (u PDF-u `MERCHANTUSERNAME`) |
| `MERCHANTPASSWORD` | `PAYTEN_MERCHANT_PASSWORD` iz `.env` |
| `CUSTOMER` | `customer_id` |
| `MERCHANTPAYMENTID` | `order_id` |
| `AMOUNT` | `amount` iz kataloga, npr. `199.00` |
| `CURRENCY` | `RSD` |
| `RETURNURL` | `PUBLIC_BASE_URL` + `/payten/return` |
| `SESSIONEXPIRY` | `1h` |
| `LANGUAGE` | `en` |

Ne šaljemo `EXTRA`, `ORDERITEMS`, `CUSTOMEREMAIL`, `CUSTOMERNAME`, `CUSTOMERPHONE` (vidi
`PITANJA_ZA_MENTORE.md`, pitanja 9 i 10). Uspeh: `responseCode == "00"` i postoji `sessionToken`. Poruka
greške: prvo `responseMsg`, pa `responseMessage`, pa `errorMsg`, pa `"Payment service error"`.
`MERCHANTPASSWORD` i `MERCHANTUSER` se **brišu** iz svega što se upisuje u log ili u tabelu `events`.

## 7. GDScript interfejs između dela B i dela C

Fajlovi postoje od koraka 0 kao prazni stubovi (vraćaju podrazumevane vrednosti, ne emituju signale).
Vlasnik je deo B. Deo B popunjava tela i **ne menja** ništa od navedenog ispod (može da doda privatne
`_` funkcije i promenljive). Deo C koristi samo ovo.

### 7.1 `scripts/payments/payment_store.gd` (`class_name PaymentStore extends RefCounted`, sve statičko)

```gdscript
const FILE_PATH: String = "user://payments.cfg"
const DEFAULT_SERVER_URL: String = "http://127.0.0.1:8765"
const CMDLINE_SERVER_PREFIX: String = "pay_server="
static var persist: bool = true

static func get_customer_id() -> String             # 32 mala heks znaka, napravi se jednom i sačuva
static func get_server_url() -> String              # komandna linija > FILE_PATH > DEFAULT_SERVER_URL; bez "/" na kraju
static func is_unlocked(map_id: String) -> bool
static func get_unlocked_maps() -> PackedStringArray
static func mark_unlocked(map_id: String) -> void   # doda jednu mapu; čuva kad je persist
static func set_unlocked_maps(map_ids: PackedStringArray) -> void   # zameni listu odgovorom servera; čuva kad je persist
static func reset_memory() -> void                  # testovi: zaboravi sve iz memorije
```

`user://payments.cfg` (ConfigFile), sekcija `[payments]`: `customer_id` (String), `unlocked_maps`
(PackedStringArray), `server_url` (String, opciono, ručno). Kad je `persist == false`, fajl se ne čita i ne
piše; stanje počinje prazno (customer id se napravi u memoriji).

### 7.2 `scripts/payments/payment_client.gd` (`class_name PaymentClient extends Node`)

```gdscript
const STATUS_PENDING: String = "pending"
const STATUS_PAID: String = "paid"
const STATUS_FAILED: String = "failed"
const STATUS_EXPIRED: String = "expired"
const STATUS_TIMEOUT: String = "timeout"            # samo u igri
const ERROR_SERVER_UNREACHABLE: String = "server_unreachable"
const ERROR_BAD_RESPONSE: String = "bad_response"

signal catalog_loaded(products: Array, charities: Array)          # elementi: Dictionary iz sekcije 3
signal purchase_started(order_id: String, pay_url: String)
signal purchase_finished(order_id: String, map_id: String, status: String)   # paid / failed / expired / timeout
signal request_failed(error_code: String, message: String)        # kod servera (sekcija 4) ili ERROR_*
signal unlocks_refreshed(map_ids: PackedStringArray)

@export var open_browser: bool = true
@export var poll_interval: float = 2.0
@export var poll_timeout: float = 900.0
@export var request_timeout: float = 10.0
@export var server_url: String = ""                  # "" = PaymentStore.get_server_url()

func fetch_catalog() -> void
func start_purchase(product_id: String, charity_id: String) -> void
func check_now() -> void
func reopen_browser() -> void
func cancel_purchase() -> void
func refresh_unlocks() -> void
func is_busy() -> bool
func get_pending_order_id() -> String
func get_last_message() -> String
```

Ponašanje koje C sme da očekuje:
- Čvor mora biti u stablu pre poziva. Svaki zahtev je poseban `HTTPRequest` dete koje se oslobodi posle odgovora.
- `fetch_catalog()`: tačno jedan od `catalog_loaded` / `request_failed`.
- `start_purchase()`: dok je `is_busy()`, drugi poziv se ignoriše. Inače tačno jedan od:
  `request_failed` (porudžbina nije napravljena), ili `purchase_started` pa kasnije najviše jedan
  `purchase_finished`. Na 409 `already_unlocked`: `PaymentStore.mark_unlocked(map_id)` pa
  `purchase_finished("", map_id, STATUS_PAID)` bez `purchase_started`.
- Pre `purchase_finished(..., STATUS_PAID)` B je već pozvao `PaymentStore.mark_unlocked(map_id)`.
- `cancel_purchase()`: prestane da proverava, `is_busy()` postaje `false`, ne emituje ništa.
- Prolazne greške mreže tokom provere ne prekidaju proveru; posle `poll_timeout` dolazi `STATUS_TIMEOUT`.
- `refresh_unlocks()`: na uspeh `PaymentStore.set_unlocked_maps(...)` pa `unlocks_refreshed`; na neuspeh ništa.
- Nijedna funkcija ne poziva `push_error` / `push_warning` kad je server ugašen (glavni test od 10 s ne sme da
  ispiše greške). Za dijagnostiku: `print_verbose`.
- `get_last_message()`: `message` iz poslednjeg odgovora 4.4 ili iz tela greške; `""` ako ga nema.

## 8. Igra: koja mapa je zaključana (deo C, `scripts/world/map_catalog.gd`)

```gdscript
const PAID_MAPS: Dictionary = {"gallery": "map_gallery"}   # map_id -> product_id
static func is_locked(id: String) -> bool                  # PAID_MAPS.has(id) and not PaymentStore.is_unlocked(id)
static func get_product_id(id: String) -> String           # "" ako mapa nije na prodaju
static func list_playable_maps() -> Array[Dictionary]      # list_maps() bez zaključanih, isti redosled
```
`list_maps()` ostaje kakav je (izbor mape i dalje prikazuje i zaključane mape, sa katancem).
