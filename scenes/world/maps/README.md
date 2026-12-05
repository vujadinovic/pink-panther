# Extra maps

Every `.tscn` in this folder shows up in the main menu's map picker by itself (`MapCatalog`,
`scripts/world/map_catalog.gd`). The standard map stays at `scenes/world/map.tscn`.

Add a map:

1. Write a layout, for example `tools/maps/museum_night.txt` (same legend as `tools/map_layout.txt`:
   `#` wall, `.` floor, `D` door, `P` / `C` spawns, `0`-`9` exits, `$` diamond).
2. Build it into this folder (the file name is the map id; the menu shows "Museum Night"):

   ```bash
   godot --headless --script res://tools/build_map.gd -- layout=res://tools/maps/museum_night.txt out=res://scenes/world/maps/museum_night.tscn
   godot --headless --import
   ```

3. Commit the layout and the `.tscn`. Never edit the generated scene by hand.

Over the network the host's map id is sent to the client, so both computers need the same branch.
