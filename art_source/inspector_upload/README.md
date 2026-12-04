# Inspector visuals (art + animation only)

Copy the `assets/` and `scripts/` folders into the project root, then run `godot --headless --import`.
No movement or AI is included. `inspector.gd` and the scene are NOT touched.

`scripts/inspector/inspector_visual.gd` replaces the placeholder drawing in the existing `Visual` node
(class `InspectorVisual`, origin = feet). With no changes elsewhere he shows up standing and breathing, facing south.

## API for the AI owner

Set these two properties on the `Visual` node, for example every physics frame:

    @onready var _visual: InspectorVisual = $Visual

    _visual.look_dir = velocity.normalized()   # any Vector2, snapped to 8 directions
    _visual.walking = velocity.length_squared() > 25.0

- `walking = false`: idle, slow breathing.
- `walking = true`: 4-frame step cycle at 8 fps (`WALK_FPS`).
- Size on screen: `SPRITE_SIZE` (32 px, the same height as the player). The art is 64x64.

## Art

`assets/inspector/idle_<dir>.png` and `walk_<dir>_<0-3>.png`, with `<dir>` in east, south-east, south,
south-west, west, north-west, north, north-east. The walk frames were generated from the idle sprites
(legs lift in turns, body bobs); redraw them by hand if you want a nicer cycle.