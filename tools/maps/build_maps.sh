#!/bin/sh
# Imports map files into playable scenes, then refreshes Godot's import cache.
#   sh tools/maps/build_maps.sh                 # every maps/*.map (the standard map too)
#   sh tools/maps/build_maps.sh maps/x.map ...  # only these
# maps/<id>.map -> scenes/world/maps/<id>.tscn (maps/standard.map -> scenes/world/map.tscn). The menu's Map
# picker and the series rotation list every scene in scenes/world/maps/ by themselves (MapCatalog).
# Validate first: python3 tools/maps/validate.py maps/*.map
set -e
cd "$(dirname "$0")/../.."
[ "$#" -gt 0 ] || set -- maps/*.map
for f in "$@"; do
	godot --headless --script res://tools/maps/import_map.gd -- "map=res://$f" 2>&1 | grep -E "build_map|ERROR" || true
done
godot --headless --import > /dev/null 2>&1 || true
