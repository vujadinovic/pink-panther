# Pitanja za Payten mentore

## Odgovoreno prvom pravom uplatom (2026-12-05, porudžbina `PH128D2BA2C43166A1`, test MC kartica)

- **2:** `https://entegrasyon.asseco-see.com.tr/chipcard/pay3d/<token>` je prava HPP strana.
- **4:** povratak je **POST** forma, i `RETURNURL` `http://127.0.0.1:8765/payten/return` je prihvaćen.
- **5 (delom):** stižu i `sdSha512` i `SD_SHA512`, oba po 128 heks znakova, ali **različita**. Bez `secretKey` se ne
  poklapa nijedan (probano: prazan ključ, lozinka trgovca, ime trgovca). I dalje pitati za ključ i koje polje važi.
- **8:** `AMOUNT=199.00` prolazi (povratak kaže `amount: "199"`).
- **9: PROBLEM.** Bez `EXTRA` HPP radi **`transactionType: PREAUTH`**, ne SALE: novac je samo rezervisan, nije
  naplaćen. Treba `EXTRA` sa `"SALE":"YES"` (PDF str. 6). Pitati kako tačno kodirati `EXTRA` (jednom ili dvaput).
- **10, 11:** `CUSTOMEREMAIL/NAME/PHONE` nisu potrebni; `LANGUAGE=en` prolazi.
- **12:** banka je **Halk Banka** (`HALK_SRB`), pa granica od 20 znakova (Raiffeisen) ne važi, a za MIT važe Halk
  dodaci sa str. 4 (`COFINDICATOR`, `COFTRACEID`; povratak već nosi `COFTRACEID`).

Izvori: `CitMit-Hackaton.pdf` (v1.2, str. 1-18), slajdovi sa hakatona (fotografije, LVL 7, 9, 10, 16, 17, 38) i javna
MSU dokumentacija `https://www.merchantsafeunipay.com/msu/api/v2/doc` (pročitana delimično; stranica je predugačka i
deo se ne učitava). Za svako pitanje: šta piše gde, i šta radimo dok ne dobijemo odgovor ("privremeno").
Redosled: prvo ono što blokira prvi obim (HPP), pa ostalo.

## Blokira prvi obim (HPP uplata)

1. **Koja adresa API-ja važi za naš test nalog?** PDF str. 5: `https://entegrasyon.asseco-see.com.tr/msu/api/v2`.
   PDF str. 16 (curl primer) i slajd LVL 7: `https://test.merchantsafeunipay.com/msu/api/v2`. Dokumentacija: isto
   `test.merchantsafeunipay.com`.
   *Privremeno:* adresa iz PDF-a str. 5 (uz nju su dati i kredencijali); ako `SESSIONTOKEN` ne vrati `00`, pitamo vas
   pre nego što probamo drugu.
   **Odgovoreno u timu (2026-12-05): ne pitati.** Stevina integracija (drugi projekat) sa ovim test nalogom radi na
   `https://entegrasyon.asseco-see.com.tr/msu/api/v2`: `SESSIONTOKEN`, `SHOULDDO3D` i SALE preko 3-D Secure prolaze.

2. **Kako izgleda adresa HPP strane sa tokenom?** PDF str. 5: `https://entegrasyon.asseco-see.com.tr/chipcard/pay3d/`,
   a primer koda na str. 6 radi `${HPP_URL}/${token}` (sa `/` na kraju adrese daje `//`). Slajd LVL 10:
   `.../merchant/payment/{sessionToken}`. Dokumentacija (Pay by Link): `https://test.merchantsafeunipay.com/merchant/payment/[SESSIONTOKEN]`.
   *Privremeno:* adresa iz PDF-a str. 5 bez završne `/`, pa `/` + token. To je jedno podešavanje na serveru
   (`PAYTEN_HPP_URL`).
   *Iz tima (2026-12-05):* test HPP adresa je `https://entegrasyon.asseco-see.com.tr/chipcard/pay3d` (bez `/`), ali
   HPP put niko od nas još nije prošao do kraja. Pitati samo ako prva proba ne otvori stranu za plaćanje.

3. **Imena polja za trgovca.** PDF str. 5 daje `MERCHANTNAME` i `MERCHANTUSERNAME`, a zahtevi (str. 3, 6, 17 i slajd
   LVL 7) koriste `MERCHANT` i `MERCHANTUSER`.
   *Privremeno:* šaljemo `MERCHANT` = vrednost `MERCHANTNAME`, `MERCHANTUSER` = vrednost `MERCHANTUSERNAME`.

4. **RETURNURL: metoda i dozvoljene adrese.** Slajd LVL 16 kaže "RETURN URL prima (POST)"; PDF ne kaže metodu;
   dokumentacija kaže samo da se pregledač preusmerava. Da li HPP prihvata `http://` adresu u lokalnoj mreži
   (npr. `http://192.168.1.10:8765/payten/return`) ili `http://127.0.0.1:...`, ili traži `https://`?
   *Privremeno:* server prima i POST (forma) i GET (query); `RETURNURL` je `http://` adresa laptopa
   (`PUBLIC_BASE_URL`). Ako HPP odbije adresu, koristimo tunel (`cloudflared`/`ngrok`) sa `https://`.

5. **Provera potpisa `sdSha512`.** Slajd LVL 16 i dokumentacija: `SHA512(merchantPaymentId|customerId|sessionToken|responseCode|random|secretKey)`.
   - Gde dobijamo `secretKey` za test trgovca? Nije u PDF-u.
   - Da li je rezultat heks ili base64, i velika ili mala slova? (Dokumentacija kaže "encodeHexString".)
   - Primer odgovora na str. 7 ima i `SD_SHA512` i `sdSha512`: koje polje važi?
   - U listi polja piše `random`, a u formuli `randomKey`: da li je to isto polje?
   *Potvrđeno u timu (2026-12-05):* ključa nema ni u test podacima ni u Paytenovom sandboxu
   (`https://cse.payment-test.com`), i ne može se dobiti kroz API ili SDK. **Mora se tražiti od mentora.**
   *Privremeno:* proveravamo potpis samo ako je `PAYTEN_SECRET_KEY` podešen (prihvatamo heks bez obzira na slova i
   base64); bez ključa uplatu prihvatamo kad su `merchantPaymentId` naš, porudžbina na čekanju i `sessionToken`
   jednak onom koji je server dobio. Svaki takav slučaj se upisuje kao `hash_not_checked`.

6. **`QUERYTRANSACTION` ("dupla provera", slajd LVL 16).** Koji su tačni parametri (može li po `MERCHANTPAYMENTID`,
   ili samo po `PGTRANID`; greška ERR10100 pominje `PGTRANID` kad ima više transakcija), i koje polje u odgovoru
   kaže da je SALE uspeo (dokumentacija pominje statuse `IP, CA, FA, AP, VD, MR`, ali ne i polje)?
   *Privremeno:* ne koristimo ga. Ako igrač zatvori tab pre povratka na `RETURNURL`, porudžbina posle 60 min postaje
   `expired`.
   *Prvo pitati u timu:* da li Stevin `server/pay.js` zove `QUERYTRANSACTION`, i sa kojim poljima. Ako zove, ovo
   pitanje je rešeno.

7. **Notification URL.** Slajd LVL 16 kaže da je to produkcijski kanal i da na hakatonu svaki tim koristi svoj
   RETURNURL. Da li je ipak dozvoljeno podesiti notifikacije za test nalog (portal, Settings > Profile)?
   *Privremeno:* ne koristimo notifikacije.

8. **Format iznosa.** PDF str. 17: `AMOUNT:1`; slajd LVL 7: `499.00`; dokumentacija: "decimal", primeri `14.33`,
   `1000.00`. Da li `199.00` važi, i postoji li najmanji ili najveći iznos na testu?
   *Privremeno:* `199.00` (dve decimale, tačka).

9. **`EXTRA` za običnu HPP uplatu.** Da li bez `EXTRA` HPP radi SALE (a ne PREAUTH)? PDF str. 6 šalje
   `"SALE":"YES"` uz čuvanje kartice. PDF str. 5 kaže da `EXTRA` mora biti URL-kodiran, a primer radi
   `encodeURI(...)` unutar forme koja se ionako kodira: da li se kodira dvaput? Slajd LVL 7 piše `"SaveCard"`, PDF
   `"saveCard"`: da li je bitno veliko slovo?
   *Privremeno:* ne šaljemo `EXTRA`; u logu pratimo `transactionType` iz povratka.

10. **Obavezni podaci o kupcu.** Da li su `CUSTOMEREMAIL`, `CUSTOMERNAME`, `CUSTOMERPHONE` obavezni za
    `SESSIONTOKEN` na vašem testu (slajd LVL 7 ih stavlja pod "ko plaća", dokumentacija kaže da su opcioni)?
    *Privremeno:* ne šaljemo ih (igra ne traži ime i mejl). Ako ih API traži, šaljemo fiksne demo vrednosti iz `.env`.

11. **`LANGUAGE`.** PDF str. 17 `EN`, slajd LVL 7 `en`, dokumentacija: podrazumevano `tr`. Da li postoji `sr`?
    *Privremeno:* `en`.

12. **Dužina `MERCHANTPAYMENTID`.** PDF str. 4: najviše 20 znakova za Raiffeisen; slajd LVL 7 primer
    `team07-order-0042` (16); dokumentacija: do 128, preporuka 40. Koja banka stoji iza našeg test trgovca?
    *Privremeno:* 18 znakova (`PH` + 16 heks), samo slova i cifre.

13. **Trajanje tokena.** PDF str. 13 i slajd LVL 7: podrazumevano 168 h; primeri šalju `SESSIONEXPIRY: 1h`.
    *Privremeno:* `1h`, a porudžbina ističe posle 60 min.

14. **Oblik odgovora.** Str. 3 `responseMsg`, str. 17 `responseMessage`; `bankResponseExtras` je na str. 7 string, a
    na str. 11 objekat. Da li API greške vraća sa HTTP 200 i `responseCode` različitim od `00`, ili sa 4xx/5xx?
    *Privremeno:* čitamo `responseMsg`, pa `responseMessage`, pa `errorMsg`; `bankResponseExtras` ne čitamo; uspeh je
    samo `responseCode == "00"`, bez obzira na HTTP kod.

15. **Test kartica i 3-D Secure.** Šta traži 3-D Secure strana za MC test karticu sa str. 5 (OTP, lozinka)? Postoji
    li test kartica koja sigurno bude odbijena (da pokažemo neuspeh)?
    *Privremeno:* pratimo ekran; neuspeh pokazujemo u lažnom režimu (dugme Decline).

## Za kasnije faze (čuvanje kartice, CIT/MIT, CSE)

16. **Dijagram str. 12 i str. 17 se ne slažu za `OPTIONAL`:** str. 12 kaže "NO ili OPTIONAL -> CSE", a str. 17 crta samo
    grane YES i NO. *Privremeno:* `OPTIONAL` ide kao `NO` (CSE), po str. 12.
    *Iz tima (2026-12-05):* test nalog na `SHOULDDO3D` vraća `YES` za svih 14 probanih kartica, pa CSE grana ne može
    da se proba. **Pitati:** postoji li test kartica ili podešavanje naloga koje vraća `NO`?

17. **SALE posle CSE:** str. 15 kaže da su dovoljni `SESSIONTOKEN` + `ENCRYPTEDDATA` ("token već nosi iznos, valutu i
    ID"), a dijagram str. 17 šalje i kredencijale, `MERCHANTPAYMENTID`, `AMOUNT`, `CURRENCY`, podatke kupca i
    `SAVECARD`. Šta je tačno potrebno? *Privremeno:* oba skupa polja dok ne probamo.

18. **Adresa CSE SDK-a:** str. 13 kaže da je `[host]` otvoren. Da li je to host API-ja
    (`https://entegrasyon.asseco-see.com.tr/msu/sdk/{token}/cse-sdk.js`)? *Privremeno:* da.

19. **3-D Secure grana CSE-a (str. 17):** `auth3d/{SESSIONTOKEN}` je forma koja ide gde (puna adresa)? Na koju adresu
    stiže `auth3DToken` i `mdStatus`?

20. **CIT `EXTRA` (str. 6):** `{"saveCard":"YES","SALE":"YES","RecurringType":"Subscription","Recurring":"C"}`: za
    jednokratno čuvanje kartice bez pretplate, da li je dovoljno `saveCard`? Da li `ForceSave` traži poseban tekst
    pristanka na našoj strani?

21. **MIT `TraceID`:** str. 7 ga daje u `bankResponseExtras.TRACEID`, str. 11 ima i `traceId` na vrhu odgovora sa
    drugom vrednošću. Koju vrednost šaljemo u `EXTRA.TraceID`? Važe li Raiffeisen / Halk dodaci (str. 4) za naš test
    nalog?

22. **`RECURRINGPLANADD` (str. 9):** primer posle poziva preusmerava na HPP sa `sessionToken`, a primer odgovora
    nema `sessionToken`. Da li ovaj poziv uopšte vraća token? Format `STARTDATE` (slajd LVL 13: `dd-MM-yyyy`)?

## Ostalo

23. **Donacija sa test trgovcem.** Uplatu u igri predstavljamo kao donaciju u dobrotvorne svrhe (opisi svrha, bez
    imena pravih organizacija). Da li je to u redu za demo sa ovim test nalogom? U produkciji, da li organizacija
    mora sama biti Paytenov trgovac?
    *Privremeno:* sve je test novac; na strani piše "Test payment: no real money".
