# UI redizajn: vizuelni pravci (Faza 2, 2026-12-07)

Ciljevi: jednostavno, lepo, intuitivno i brz ulazak u meč (najviše 2-3 klika od pokretanja do lobija).
Na osnovu istraživanja u `ui-research.md`.

## Pravac A: „Noir dosije“

Tamna soba, fascikla sa slikama osumnjičenih, pisaća mašina, crveni pečati. Inspektor je u središtu.

- Paleta: noć `#1b1020`, papir `#efe4cf`, crveni pečat `#c8323c`, roze `#ff4fa8` samo za Pantera.
- Fontovi: kucani slab (Special Elite) + Nunito.
- Za: jaka atmosfera, „heist“ odmah. Protiv: tamno, sitni detalji papira guše tekst. Roze gubi
  ulogu. Igru drugačije boji nego sam meč (koji je svetao mermer). Takav pravac je već probao
  stari design2 („Case File“) i izbačen je jer se teško čitao.

```
+----------------------------------------------------------+
|  CASE #1963            [stamp: CLASSIFIED]               |
|   ___________________      ___________________           |
|  | photo  PANTHER    |    | photo  INSPECTOR  |          |
|  |  wanted: thief    |    |  on duty          |          |
|  |___________________|    |___________________|          |
|        [ OPEN THE CASE ]   [host]  [join]                 |
+----------------------------------------------------------+
```

## Pravac B: „Crtani heist plakat“ (Pink Caper)  ← IZABRAN

Šezdesete, ravni isečeni oblici, debele šljiva konture, **tvrde senke** (bez zamućenja), krupna
zaobljena slova, lagan „off-register“ pomak kao u štampi. Svetla roze soba, krem papirne kartice,
jedno jarko roze dugme. Spori reflektori u pozadini (heist), iris na promeni scene (crtani film).

- Paleta: blush `#ffe8f1` (60 %), šljiva `#2a1530` (30 %), roze `#ff3d96` (10 %), dijamant `#4fc3f0`,
  mantil `#c98a3e` (Inspektor).
- Fontovi: **Titan One** (naslovi, logo) + **Nunito** (sve ostalo). Oba OFL.

```
+------------------------------------------------------------------+
|                          (reflektor)                    [gear]   |
|                    P I N K   H E I S T                           |
|               One thief. One inspector. One diamond.             |
|                                                                  |
|     [Panther]        +--------------------------+     [Inspector]|
|     sprite           |  PLAY ON THIS PC   (pink)|        sprite  |
|                      +--------------------------+                |
|                      |  HOST A LAN GAME          |               |
|                      +--------------------------+                |
|                      |  JOIN A LAN GAME          |               |
|                      +--------------------------+                |
|  You: PERA (edit)                                    QUIT        |
+------------------------------------------------------------------+
```

## Pravac C: „Minimalistički pink“

Čist ravan roze ekran, jedan font, nema dekoracije, puno praznog prostora.

- Paleta: roze `#ff4fa8`, bela, šljiva za tekst.
- Font: samo Nunito (ili Montserrat).
- Za: najjednostavnije, najčitljivije. Protiv: nema karaktera. Igra je rimejk klasika iz 1963.
  i treba da ima šarm crtanog filma. Pravac je blizu sadašnjeg design2 „Pink Board“, pa ne bi
  doneo ništa novo.

```
+--------------------------------------------+
|  PINK HEIST                                |
|                                            |
|  > Local game                              |
|    Host                                    |
|    Join                                    |
|                                            |
+--------------------------------------------+
```

## Zašto B

| Cilj | Kako ga B ispunjava |
|---|---|
| Jednostavno | Početni ekran ima samo 3 velika dugmeta. Izbor lika i mape je jedan ekran niže, već izabran |
| Lepo | Jedan prepoznatljiv stil (konture + tvrde senke + Titan One) na svakom ekranu, HUD-u i baneru |
| Intuitivno | Jedno roze dugme po ekranu = „ovo je sledeći korak“. Fokus izgleda isto kao hover, pa radi i tastatura |
| Brz ulazak | LOCAL: PLAY ON THIS PC → START (2 klika). HOST: HOST → OPEN LOBBY (2 klika do lobija). JOIN: JOIN → CONNECT (2 klika) |
| Odgovara igri | Svetla roze kao mermerni muzej u meču; crtani film iz 60-ih kao original |

Detalji (boje, veličine, stanja, pokret, tok, HUD) su u `ui-style-guide.md`.
