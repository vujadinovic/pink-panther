# Main menu, design 2 ("Case File")

Mockup of the main menu for the A/B test (design 1 is on branch `new-design-1`). Output: `docs/dizajn2.png`.
Same functions as the current menu (`scripts/net/session/main_menu.gd`): 1) pick Panther or Clouseau,
2) pick the map (< >, MapCatalog), 3) Single Player (= Local Game) / Host PvP / Join PvP, plus Advanced (port).

Look: a noir case file. Left: the title and the three steps. Right: a paper folder with two photos (the
chosen one has a pink frame and a CHOSEN stamp; the other one is grey), the map as a blueprint, three buttons.
Colors: pink #ff4fa8, trench #d8b26e, paper #efe3cc, ink #241a22, blueprint #1c4f86.
Fonts (on this PC): Montserrat Black (titles), Nimbus Mono PS (typewriter), URW Bookman Italic (taglines).

Render again (1920x1080):

```bash
python3 make_map.py ../../tools/maps/museum.txt map_museum.png 5   # map blueprint
google-chrome --headless=new --disable-gpu --hide-scrollbars --window-size=1920,1080 \
  --screenshot=$PWD/../../docs/dizajn2.png file://$PWD/dizajn2.html
```

## In the game

Built in Godot: scene `scenes/net/main_menu_design2.tscn`, code `scripts/ui/menu/design2/` (class prefix `D2`),
fonts `assets/ui/fonts/design2/` (with their licenses). `Net.MENU_SCENE` points to it; the old menu
(`scenes/net/main_menu.tscn`) is kept. Test: `godot --headless res://tests/net1/menu_design2_test.tscn`.
