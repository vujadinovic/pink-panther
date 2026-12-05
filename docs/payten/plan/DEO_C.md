# DEO C: paywall u igri (katanac, dijalog, rotacija, testovi)

Ti radiš deo C. Radiš samo u worktree-ju `../GameJam-pay-c` (grana `pay/c-paywall`). Ne implementiraš ništa iz
delova A i B: `PaymentStore` i `PaymentClient` su za tebe gotov interfejs (stub dok B ne završi).

## Cilj

Mapa `gallery` je zaključana dok `PaymentStore.is_unlocked("gallery")` ne kaže drugačije. U oba dizajna menija
igrač vidi katanac, ne može da pokrene meč na zaključanoj mapi, i kroz dijalog za donaciju je otključa. Nasumična
rotacija u seriji nikad ne bira zaključanu mapu. U mrežnoj igri samo host bira mapu, pa je dovoljno da je host ima.

## Pročitaj pre početka

1. `docs/payten/plan/PLAN.md` (ceo).
2. `docs/payten/plan/UGOVOR.md`, sekcije 3, 7 i 8 (ostalo samo preleti).
3. `scripts/payments/payment_store.gd`, `scripts/payments/payment_client.gd` (stubovi; ne menjaš ih).
4. `scripts/world/map_catalog.gd`, `scripts/match/match_series.gd`.
5. `scripts/ui/menu/design1/main_menu_design1.gd`, `d1_map_preview.gd`, `d1_style.gd`;
   `scripts/ui/menu/design2/main_menu_design2.gd`, `d2_map_blueprint.gd`, `d2_style.gd`.
6. `scripts/autoload/net.gd`, funkcije `_on_peer_connected`, `_load_match`, `_rpc_load_match` (samo da vidiš da
   host šalje `MapCatalog.selected_id`; **ne menjaš** ga).
7. `tests/series_test.gd`, `tests/net1/menu_design1_test.gd`, `tests/net1/menu_design2_test.gd`,
   `tests/small_maps_test.gd`.
8. `CLAUDE.md` ceo (na kraju ga dopunjuješ).

## Smeš da menjaš / praviš (LEAD ti dodeljuje ove fajlove za ovaj posao)

- `scripts/world/map_catalog.gd`, `scripts/match/match_series.gd`
- `scripts/ui/menu/design1/main_menu_design1.gd`, `scripts/ui/menu/design1/d1_map_preview.gd`
- `scripts/ui/menu/design2/main_menu_design2.gd`, `scripts/ui/menu/design2/d2_map_blueprint.gd`
- `scripts/ui/paywall/**` (novo)
- `tests/paywall/**` (novo), `tests/series_test.gd`, `tests/net1/menu_design1_test.gd`, `tests/net1/menu_design2_test.gd`
- `CLAUDE.md` (samo u poslednjem koraku)

## Ne smeš da menjaš

- `scripts/payments/**`, `tests/payments/**` (deo B), `server/**` (deo A)
- `scripts/autoload/net.gd`, `scripts/net/**`, `project.godot`, zamrznuti fajlovi iz `CLAUDE.md`, `.gitignore`,
  `scenes/**` (sve praviš u kodu, kao što to rade meniji), ostali testovi.

## Koraci, redom

Posle svakog koraka pokreni provere iz "Kriterijuma" koje se odnose na taj korak i commituj na svojoj grani.

0. `cd ../GameJam-pay-c && git status` (čisto). `godot --headless --import`.
1. **`MapCatalog`** (UGOVOR.md 8): dodaj `PAID_MAPS`, `is_locked(id)`, `get_product_id(id)`,
   `list_playable_maps()`. `list_maps()`, `get_map_path()`, `has_map()`, `apply_selected()` ostaju kakvi su
   (testovi i klijent u mreži i dalje učitavaju Gallery direktno). Doc komentar na vrhu: šta je zaključano i zašto.
2. **`MatchSeries`**:
   - `pick_next_map()`: kandidati iz `MapCatalog.list_playable_maps()` umesto `list_maps()`. Ostala pravila
     (bez ponavljanja do kraja ciklusa, nikad ista mapa dvaput zaredom, jedna mapa -> ista) ostaju.
   - `start()`: ako je `MapCatalog.is_locked(start_map)`, prva mapa je `MapCatalog.DEFAULT_ID` (zaštita i za
     stari `main_menu.gd` i za `Net._on_peer_connected`, koji zove `MatchSeries.start(..., MapCatalog.selected_id)`;
     `_reset_rounds()` onda upiše `MapCatalog.selected_id`, pa host šalje klijentu tu mapu).
   - `from_dict()` (klijent) **ne** proverava katanac: klijent igra mapu koju host pošalje.
3. **`tests/series_test.gd`**: na početku `_run()` stavi `PaymentStore.persist = false`, `PaymentStore.reset_memory()`,
   `PaymentStore.set_unlocked_maps(PackedStringArray())`; u `_test_rules()` zameni
   `MapCatalog.list_maps().size()` sa `MapCatalog.list_playable_maps().size()` (inače test pada jer se zaključana
   Gallery nikad ne pojavi). Ništa drugo u tom testu ne menjaš.
4. **`PaywallDialog`**: `scripts/ui/paywall/paywall_dialog.gd`, `class_name PaywallDialog extends Control`, sve
   napravljeno u kodu. API (koristi ga meni i test):
   ```gdscript
   signal closed(unlocked: bool)
   func open(map_id: String) -> void      # pokaže dijalog i počne učitavanje kataloga
   func get_client() -> PaymentClient     # PaymentClient dete koje dijalog sam napravi u _ready
   func get_state() -> String             # "loading", "choose", "waiting", "paid", "failed", "error"
   ```
   - Ceo ekran: tamna providna pozadina (`mouse_filter = STOP`, pokriva meni), u sredini panel ~760 x 520 px.
     Font: `assets/ui/fonts/pixelify_sans.ttf` (ima naša slova), boje: tamna pozadina panela, ružičasti akcent
     (`D1Style.PINK` je dobar izbor; isti izgled u oba dizajna je u redu).
   - Esc i dugme CANCEL/CLOSE: `get_client().cancel_purchase()`, `closed.emit(<da li je mapa sada otključana>)`,
     `queue_free()`.
   - Stanja i tekstovi (engleski, kao ostatak igre):
     | stanje | tekst | dugmad |
     |---|---|---|
     | `loading` | "Loading..." | CANCEL |
     | `choose` | naslov "UNLOCK <IME MAPE>"; "Donate <amount> <currency> to a cause you pick and <Ime> is yours for good." ; "Test payment: no real money." ; tri dugmeta-svrhe (radio, prva izabrana) | "DONATE <amount> RSD", CANCEL |
     | `waiting` | "Finish the payment in your browser. Waiting for confirmation..." | OPEN AGAIN (`reopen_browser`), CHECK NOW (`check_now`), CANCEL |
     | `paid` | "THANK YOU! <IME MAPE> IS UNLOCKED." | OK (zatvara sa `closed(true)`) |
     | `failed` | "The payment did not go through: <get_last_message()>" za `failed`; "The payment timed out." za `expired` / `timeout` | TRY AGAIN (nazad na `choose`), CLOSE |
     | `error` | po kodu: `server_unreachable` -> "The payment server is not reachable (<PaymentStore.get_server_url()>)."; `gateway_error` / `gateway_timeout` -> "The payment service did not answer. Try again."; ostalo -> poruka iz signala | TRY AGAIN (ponovi poslednji korak), CLOSE |
   - Veze sa klijentom: `open()` -> `fetch_catalog()`; `catalog_loaded` -> nađi proizvod čiji je `map_id` ovaj
     (nema ga -> `error` "This map cannot be unlocked right now."); DONATE -> `start_purchase(product_id, charity_id)`;
     `purchase_started` -> `waiting`; `purchase_finished` -> `paid` / `failed`; `request_failed` -> `error`.
   - Promenljive za test: `_donate_button`, `_ok_button`, `_cancel_button` (`Button`), `_message` (`Label`).
5. **Preview sa katancem**: `D1MapPreview.set_locked(on: bool)` i `D2MapBlueprint.set_locked(on: bool)`: kad je `on`,
   preko slike nacrtaj polu-providno tamno polje i katanac (`_draw()`: telo = zaobljen pravougaonik, luk = debela
   linija `draw_arc`, ključaonica = krug + mali pravougaonik), u bojama tog dizajna. `queue_redraw()`.
6. **Meni dizajn 1** (`main_menu_design1.gd`):
   - Nova promenljiva `_unlock_button: Button` sa tekstom "DONATE TO UNLOCK", odmah ispod map panela, vidljiva
     samo kad je `MapCatalog.is_locked(MapCatalog.selected_id)` i strana je HOME i nije `Net.is_networked()`.
     Klik -> `_open_paywall()`.
   - `_show_map()`: posle postojećeg teksta, za zaključanu mapu ime je `"<IME>  (LOCKED)"`, i
     `_map_preview.set_locked(...)`. Na JOIN strani ostaje "HOST PICKS IT" bez katanca.
   - `_on_local_pressed()` i `_on_host_pressed()`: na samom početku, ako je izabrana mapa zaključana ->
     `_open_paywall()` i `return` (meč se ne pokreće, `Net.host` se ne zove).
   - `_open_paywall()`: ako dijalog već postoji, ništa; inače `PaywallDialog.new()`, `add_child`, `open(id)`,
     `closed` -> `_refresh()`. Promenljiva `_paywall: PaywallDialog`.
   - U `_ready()`: `_payments = PaymentClient.new()`, `add_child`, `unlocks_refreshed` -> `_refresh()`,
     `refresh_unlocks()` (mapa plaćena dok je igra bila ugašena se tako otključa).
   - `ABTest.log_event(&"menu_click", {"button": "unlock"})` na klik "DONATE TO UNLOCK" (isti oblik kao ostala dugmad).
7. **Meni dizajn 2** (`main_menu_design2.gd`): isto kao korak 6 (iste promenljive `_unlock_button`, `_paywall`,
   `_payments`, ista pravila). Ime u nacrtu: `_map.show_map(...)` dobija `"<Ime>  (locked)"` kao `display_name`
   kad je zaključana, i `_map.set_locked(...)`. Dugme stavi ispod nacrta mape, u stilu tog menija
   (`_small_button(...)` je dobar početak).
8. **Testovi menija** (`tests/net1/menu_design{1,2}_test.gd`): na početak `_run()` dodaj
   `PaymentStore.persist = false` i `PaymentStore.reset_memory()` (da test ne zavisi od tvog stvarnog
   `payments.cfg`). Postojeće provere ostaju (strelice i dalje prolaze kroz sve mape, i zaključane).
9. **`tests/paywall/paywall_test.tscn` + `.gd`**, na kraju `PAYWALL TEST: PASS` (izlaz 0) ili `PAYWALL TEST: FAIL`
   (izlaz 1), watchdog 30 s. Na početku `PaymentStore.persist = false`, `reset_memory()`,
   `set_unlocked_maps(PackedStringArray())`. Na kraju vrati `MapCatalog.selected_id = MapCatalog.DEFAULT_ID` i
   `MatchSeries.stop()`. Slučajevi:
   1. Zaključano: `is_locked("gallery")`, ne `is_locked("standard")`; `list_maps()` ima `gallery`,
      `list_playable_maps()` nema; `get_product_id("gallery") == "map_gallery"`, `get_product_id("arena") == ""`.
   2. Rotacija: `MatchSeries.start(Roles.PANTHER, "gallery")` -> `MatchSeries.map_id == "standard"`; 40 puta
      `record_round(Roles.PANTHER, REASON_ESCAPED)` + `prepare_next_round()` -> nijednom `gallery`.
   3. Otključano (**prolazi tek kad je B spojen**): `PaymentStore.mark_unlocked("gallery")` -> nije zaključana,
      `list_playable_maps()` je ima, `MatchSeries.start(Roles.PANTHER, "gallery")` -> `map_id == "gallery"`; u
      40 rundi `gallery` se pojavi bar jednom. Zatim `set_unlocked_maps(PackedStringArray())`.
   4. Za oba dizajna (scene iz `ABConfig.EXPERIMENTS[...]["variants"][&"design1"/&"design2"]["scene"]`, kao u
      testovima menija): `MapCatalog.selected_id = "gallery"`, napravi meni, `await` jedan frame, pozovi
      `_refresh()`. Proveri: `_unlock_button.visible`; `_local_button.pressed.emit()` -> postoji dete
      `PaywallDialog` (`_paywall != null`) i `get_tree().current_scene` se nije promenio i `not Net.is_networked()`;
      zatvori dijalog; `_host_button.pressed.emit()` -> opet dijalog, `Net.is_networked() == false`.
      `MapCatalog.selected_id = "standard"`, `_refresh()` -> `_unlock_button.visible == false`. Oslobodi meni.
   5. Dijalog bez servera, preko signala klijenta (radi i sa stubom): `PaywallDialog.new()`, `add_child`,
      `open("gallery")`; `get_client().catalog_loaded.emit([{product_id:"map_gallery", map_id:"gallery",
      title:"Gallery", amount:"199.00", currency:"RSD"}], [{charity_id:"kids_health", title:"A"},
      {charity_id:"kids_homes", title:"B"}, {charity_id:"food_aid", title:"C"}])` -> `get_state() == "choose"`, tekst
      dugmeta sadrži `"199"`; `purchase_started.emit("PH1", "http://x")` -> `"waiting"`;
      `purchase_finished.emit("PH1", "gallery", "paid")` -> `"paid"`; klik OK -> `closed` sa `true` samo ako je
      `PaymentStore.is_unlocked("gallery")` (sa stubom `false`; posle B pozovi pre toga `mark_unlocked`).
      Novi dijalog: `request_failed.emit("server_unreachable", "")` -> `"error"`, poruka sadrži `"not reachable"`.
      Novi dijalog: `purchase_finished.emit("PH2", "gallery", "failed")` iz stanja `waiting` -> `"failed"`.
10. **Pokušaj iz menija, ručno** (bez servera): `godot`, izaberi Gallery: katanac, "DONATE TO UNLOCK", LOCAL GAME
    otvara dijalog, posle kratkog "Loading..." piše da server nije dostupan; CLOSE vraća meni; Esc isto.
    Uradi za oba dizajna: `godot -- ab_menu_design=design1`, `godot -- ab_menu_design=design2`.
11. **Kad je B spojen u `main`**: `git rebase main`, `godot --headless --import`, ponovo sve provere; slučaj 3
    sada mora da prođe. Ako je i A spojen: upali server (`server/README.md`, `fake` režim) i prođi ceo
    "Test celog toka" iz `PLAN.md`, koraci 1-4 i 7.
12. **`CLAUDE.md`** (poslednji commit): dodaj kratku sekciju "Payments (Gallery paywall)" posle "Maps": šta je
    zaključano, server (`server/`, `server/README.md`, port 8765, `fake`/`payten`), `PaymentStore` / `PaymentClient`
    API u dve rečenice, `PaywallDialog`, da rotacija preskače zaključane mape i da je u mreži dovoljno da host ima
    mapu, `pay_server=` argument. U spisak testova dodaj `tests/paywall/paywall_test.tscn`,
    `tests/payments/payment_client_test.tscn`, `tests/payments/server_e2e_test.tscn` (treba upaljen server) i
    `cd server && .venv/bin/python -m pytest -q`. U tabelu vlasništva: `server/` = PAY-A, `scripts/payments/` +
    `tests/payments/` = PAY-B, `scripts/ui/paywall/` + `tests/paywall/` = PAY-C. U "Known issues": nema
    `QUERYTRANSACTION` ni provere potpisa dok mentori ne odgovore (`docs/payten/plan/PITANJA_ZA_MENTORE.md`).

## Kako radiš bez delova A i B

- Stub `PaymentStore` uvek kaže "zaključano" i ništa ne pamti, a stub `PaymentClient` ne emituje ništa. To je
  dovoljno za sve osim slučaja 3 iz koraka 9: dijalog testiraš tako što **sam emituješ signale** klijenta
  (`get_client().catalog_loaded.emit(...)` itd.), kao u slučaju 5.
- Dok B nije spojen, očekivani rezultat `paywall_test` je FAIL **samo** zbog slučaja 3; sve ostalo mora da prođe.
  Ne zaobilazi to izmenom stuba.
- Server ne treba ni za šta osim ručne probe u koraku 11.

## Kriterijumi prihvatanja (posle `git rebase main` sa spojenim B)

```bash
cd ../GameJam-pay-c
godot --headless --import
godot --headless res://tests/paywall/paywall_test.tscn                    # PAYWALL TEST: PASS
godot --headless res://tests/series_test.tscn                             # SERIES TEST: PASS
godot --headless res://tests/net1/menu_design1_test.tscn                  # MENU DESIGN1 TEST: PASS
godot --headless res://tests/net1/menu_design2_test.tscn                  # MENU DESIGN2 TEST: PASS
godot --headless res://tests/small_maps_test.tscn                         # SMALL MAPS TEST: PASS (gallery se i dalje učitava)
godot --headless --quit-after 600                                         # bez grešaka, server ugašen
godot --headless res://tests/smoke_test.tscn                              # SMOKE TEST: PASS
godot --headless --fixed-fps 60 res://scenes/characters/anim_preview.tscn -- autotest
godot --headless --fixed-fps 60 res://tests/abil_c/abil_c_test.tscn
godot --headless res://tests/ab/ab_test.tscn
godot --headless res://tests/net1/net_test.tscn                           # sam, par sekundi posle prethodnog
cp tools/strict_warnings.cfg override.cfg
godot --headless --quit-after 600 && godot --headless res://tests/smoke_test.tscn && godot --headless res://tests/paywall/paywall_test.tscn
rm override.cfg
```
- `git diff main --stat` pokazuje samo fajlove iz "Smeš da menjaš".
- Ručna proba iz koraka 10 radi u oba dizajna.

## Kada staneš i pitaš LEAD-a

- Kad ti treba izmena `net.gd`, `project.godot`, zamrznutog fajla, `PaymentStore`/`PaymentClient` ili nove scene.
- Kad neki postojeći test pada iz razloga koji nije katanac na Gallery.
- Kad interfejs iz UGOVOR.md 7 ne može da uradi nešto što dijalogu treba.
- Pre izmene `CLAUDE.md` van koraka 12.
