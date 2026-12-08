# UI assets: izvori i licence (redizajn 2026-12-07)

Svaki asset koji koristi novi UI („Pink Caper“, design 3). Nema asseta sa nejasnom licencom.

| Asset | Fajl | Izvor | Licenca |
|---|---|---|---|
| Titan One (display font: logo, naslovi, brojevi) | `assets/ui/fonts/titan_one.ttf` | Google Fonts, https://fonts.google.com/specimen/Titan+One (fajl iz https://github.com/google/fonts/tree/main/ofl/titanone), autor Rodrigo Fuenzalida | SIL Open Font License 1.1, tekst u `assets/ui/fonts/OFL_titan_one.txt`. „Titan“ je Reserved Font Name: font koristimo neizmenjen (preimenovan je samo fajl, ne font) |
| Nunito (tekst, dugmad) | `assets/ui/fonts/nunito.ttf` | Google Fonts, https://fonts.google.com/specimen/Nunito (već u projektu) | SIL OFL 1.1, `assets/ui/fonts/OFL_nunito.txt` |
| UI zvuci: hover, confirm, back, error | `assets/audio/ui/*.wav` | Naš rad: sintetizovani u `tools/generate_ui_assets.py` (trouglasti talas + opadanje) | CC0 / naš rad, bez atribucije |
| Teksture teme: klizač, prekidač, kvadratić, strelice | `assets/ui/theme/*.png` | Naš rad: crtano u `tools/generate_ui_assets.py` (PIL) | CC0 / naš rad |
| Tema | `assets/ui/theme/pink_heist_theme.tres` | Generisana: `tools/build_ui_theme.gd` | naš rad |
| Iris prelaz | `assets/shaders/iris.gdshader` | Naš rad | naš rad |
| Sprajtovi Pantera i Inspektora (kartice u meniju) | `assets/player_64/`, `assets/inspector_64/` | Već u igri (generatori u `tools/*.py`, izvori u `art_source/`) | kao u ostatku igre |
| Ikone sposobnosti (HUD) | `assets/abilities/**` | Već u igri (`tools/generate_ability_icons.py`) | naš rad |

Fontovi koje smo razmatrali, a nismo uzeli: Bowlby One i Lilita One (oba OFL, ali nemaju č ć š ž đ,
a imena igrača mogu da ih imaju); poređenje u `docs/design/display_font_candidates.png`.

Napomena za ceo projekat (nije deo redizajna): `assets/ui/fonts/design2/` ima URW fontove
(AGPL-3.0 sa izuzetkom za fontove) koje nijedna skripta ne koristi. Mogu da se obrišu.
