# UI redizajn: sažetak istraživanja (Faza 1, 2026-12-07)

Šest istraživanja (Sonnet agenti, WebSearch/WebFetch). Ovde su samo pravila koja smo uzeli, svako sa izvorom.
Primeri iz igara označeni sa *(sećanje)* agenti nisu proverili na webu.

## 1. UX principi za igre

| Pravilo | Izvor | Šta radimo kod nas |
|---|---|---|
| Prvo upotrebljivost, pa zabava (Hodent: usability + engage-ability) | https://www.creativebloq.com/features/how-neuroscience-and-ux-impacts-video-game-design | Cilj: neznanac ulazi u meč za manje od 60 s bez pomoći |
| Vidljiv status sistema (Nielsen) | https://www.nngroup.com/articles/usability-heuristics-applied-video-games/ | Lobby uvek kaže šta se dešava; spinner i protekle sekunde pri povezivanju |
| Prepoznavanje umesto pamćenja | isto | Tasteri se vide na slotovima sposobnosti i na karticama likova |
| Potvrda samo za destruktivno | isto | Ne pitamo „jesi siguran“ za LOCAL GAME / RESUME |
| Hickov zakon: malo izbora, jedan podrazumevani | https://lawsofux.com/hicks-law/ | Početni ekran ima 3 velika dugmeta; uloga i mapa su korak niže, već izabrani |
| Fittsov zakon: glavna meta velika i blizu | https://lawsofux.com/fittss-law/ | Glavno dugme je najveće (88 px visine); MAIN MENU / EXIT su odvojeni |
| Gestalt: blizina, zajednički region, sličnost | https://www.nngroup.com/articles/gestalt-proximity/ | Sposobnosti u jednoj ploči, roll odvojen; sva dugmad istog oblika |
| Figura/podloga: jedna akcentna boja | https://www.gamedeveloper.com/design/game-design-and-gestalt-laws | Roze samo za glavnu akciju i izbor; crvena samo za opasnost; zelena samo za izlaz |
| Manje kognitivnog opterećenja | https://ixdf.org/literature/article/design-for-working-memory-players-will-remember-what-matters | Opisi sposobnosti nisu stalno na ekranu |
| Onboarding kroz raspored (World 1-1) | https://en.wikipedia.org/wiki/World_1-1 | Kartice izgledaju kao da se mogu kliknuti, izabrana „sija“; Join pamti poslednji IP |

## 2. Vizuelni dizajn

| Pravilo | Izvor | Kod nas |
|---|---|---|
| Kontrast 4.5:1 za tekst, 3:1 za veliki tekst | https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html | Svi parovi su izračunati u style guide-u |
| Minimalna veličina teksta (Xbox XAG 101: 26 px na 1080p) | https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/101 | Najmanje 22 px (PC), telo teksta 28 px |
| Ne oslanjati se samo na boju | https://gameaccessibilityguidelines.com/ensure-no-essential-information-is-conveyed-by-a-fixed-colour-alone/ | Uz boju uvek ide reč ili ikonica (PANTHER / INSPECTOR, ✕ za grešku) |
| Najviše 2 fonta | https://fonts.google.com/specimen/Bowlby+One (kandidati) | Titan One (naslovi) + Nunito (sve ostalo) |
| Mreža od 8 px sa korakom od 4 | https://uxdesign.cc/goodbye-8-point-grid-hello-4-point-grid-1aa7f2159051 | Skala 4/8/16/24/32/48/64/96 |
| Tekst na zauzetoj pozadini ide na ploču | https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/102 | HUD tekst na tamnoj šljiva ploči (88 %) |
| 60-30-10 paleta | opšta praksa | 60 % svetlo roze, 30 % šljiva, 10 % jarko roze |

## 3. Reference iz igara

| Nalaz | Izvor | Kod nas |
|---|---|---|
| Glavno dugme je najglasnija stvar na ekranu (Brawl Stars) | https://ixd.prattsi.org/2025/02/design-critique-brawl-stars/ | Jedno roze dugme po ekranu |
| Svaki izbor sužava sledeći (Toto Temple Deluxe) | https://gamedeveloper.com/design/designing-a-playable-ui-that-secretly-teaches-how-to-play | Tok: način igre → lik + mapa → igra |
| Spajanje mora biti jasno i bez slučajnog izlaska | isto | Lobby ima dva slota; izlaz je samo Esc / CANCEL |
| Jednostavna igra skriva dubinu (TowerFall) | https://gamedeveloper.com/design/the-magic-of-i-towerfall-i-depth-simplicity-community | Port i ostalo ide pod „Advanced“ |
| Slike umesto liste (Overcooked 2, Nidhogg 2) | https://caneandrinse.com/ghost-town-games/ , https://kotaku.com/nidhogg-2s-level-select-screen-is-a-nifty-callback-to-y-1797365004 | Mapa se bira preko velikog crteža plana |
| Heist UI kao nacrt (Monaco) | https://www.giantbomb.com/reviews/monaco-what-s-yours-is-mine-review | Pregled mape je plan sa trezorom i izlazima |
| Naslovna špica Pink Panthera (1963, DePatie-Freleng): tip je deo scene | https://www.artofthetitle.com/title/the-pink-panther | Ravni oblici, tvrde senke, „off-register“ pomak; ne kopiramo kadrove ni slova filma |

## 4. Pokret i „juice“

| Pravilo | Izvor | Kod nas |
|---|---|---|
| Mikro odziv ~100 ms, veće promene 200-300 ms, preko 500 ms je sporo | https://www.nngroup.com/articles/animation-duration | Hover 100 ms, panel 220 ms, ekran najviše 300 ms |
| Ulaz ease-out, izlaz ease-in i kraći | https://m2.material.io/go/design-easing | Ulaz QUINT/OUT 280 ms, izlaz CUBIC/IN 180 ms |
| Overshoot samo za važne ulaze | https://ixdf.org/literature/article/ui-animation-how-to-apply-disney-s-12-principles-of-animation-to-ui-design | BACK/OUT samo za kartice, logo i glavno dugme |
| Kaskadni ulaz stavki (stagger) | https://m1.material.io/motion/choreography.html | 45 ms između dugmadi, ukupno ispod 400 ms |
| Iris je za velike trenutke (crtani film) | https://en.wikipedia.org/wiki/Iris_out | Iris samo pri promeni scene (meni ↔ meč), ne između podekrana |
| Zvuk: hover najtiši, potvrda više, nazad niže | https://www.audiokinetic.com/en/approaching-ui-audio-ui-design-perspective-2 | Tri sopstvena sintetizovana zvuka |
| Idle pokret spor i mali, može da se ugasi | https://web.dev/learn/accessibility/motion | Spori reflektori u pozadini; „Reduce motion“ ih gasi |
| Animacija ne sme da blokira unos | https://forum.godotengine.org/t/fast-clicking-a-button-with-tween-animation-problem/106991 | Svaki tween se prekida (`kill()`) pre novog |
| Opcija „smanji pokret“ | https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/117 | U Podešavanjima; iris postaje kratak fade |

## 5. Godot tehnika

| Praksa | Dokumentacija |
|---|---|
| Tema se pravi generatorom i čuva kao .tres; uloge dugmadi preko type variation | https://docs.godotengine.org/en/stable/classes/class_theme.html , https://docs.godotengine.org/en/stable/tutorials/ui/gui_skinning.html |
| CanvasLayer prekida nasleđivanje teme: temu dobija prvi Control ispod svakog CanvasLayer-a | isto |
| FontVariation za težinu varijabilnog fonta (ključ je OpenType tag kao broj) | https://docs.godotengine.org/en/stable/classes/class_fontvariation.html |
| Kontejneri i sidra umesto apsolutnih pozicija | https://docs.godotengine.org/en/stable/tutorials/ui/gui_containers.html |
| canvas_items + keep: UI se skalira; proveriti 720p (0.667x) | https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html |
| Fokus: `grab_focus.call_deferred()`, vidljiv „focus“ stylebox, hover = fokus | https://docs.godotengine.org/en/stable/tutorials/ui/gui_navigation.html |
| Kontejner resetuje scale/position deteta: animiramo modulate ili ne-kontejner čvorove | https://docs.godotengine.org/en/stable/classes/class_tween.html |
| Tween u pauzi: `PROCESS_MODE_ALWAYS` | isto |

## 6. LAN lobby

| Pravilo | Izvor | Kod nas |
|---|---|---|
| Adresa hosta je najveća stvar na ekranu (Jackbox) | https://support.jackboxgames.com/hc/en-us/articles/15794759479959-How-do-I-join-a-game | IP velikim slovima + COPY |
| Manje kucanja IP-a | https://www.nngroup.com/articles/error-message-guidelines/ | Pamti poslednji IP, uklanja razmake i „:7777“ |
| Provera formata dok se kuca, bez okrivljavanja | https://www.nngroup.com/articles/errors-forms-design-guidelines/ | CONNECT je ugašen dok IP nije ceo; „Four numbers, like 192.168.1.20“ |
| Stanje za svaku fazu povezivanja, sa vremenom | https://www.nngroup.com/articles/visibility-system-status/ | „Connecting to … 3 s“ |
| Host zna da meč kreće čim se protivnik poveže | isto | „The match starts the moment they connect.“ |
| Greška = šta se desilo + šta da probaš | https://www.nngroup.com/articles/error-message-guidelines/ | Poruke u style guide-u |
| Pomoć za firewall tamo gde se greška desi | https://wiki.factorio.com/Server | „Still not working?“ sa 3 tačke |
| Oporavak jednim klikom, unos ostaje | https://www.nngroup.com/articles/error-message-guidelines/ | TRY AGAIN, IP ostaje u polju |
| Auto-discovery (Among Us, Minecraft) | https://docs.godotengine.org/en/latest/classes/class_packetpeerudp.html | Zahteva promenu mreže, pa ga sada ne radimo (zapisano kao otvoren posao) |
