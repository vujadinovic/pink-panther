class_name Match
extends Node2D
## One match: the map, the camera and the characters. In local mode it spawns both characters and
## starts at once; in a network session NET-1 spawns them and calls start_match().

signal character_spawned(character: Character)

@export_group("Rules")
## Match length (s). Clouseau wins when it runs out.
@export var match_duration: float = 240.0
## "3, 2, 1" before the match (s). 0 = start at once.
@export var countdown_time: float = 3.0
## Panther speed while carrying the diamond (x max speed).
@export var carry_speed_multiplier: float = 0.85
## Fixed: the only exit is the one in the Panther's spawn room. Random: one of all exits, picked when
## the diamond is taken.
@export_enum("Fixed (Panther spawn room)", "Random") var exit_mode: int = MatchTypes.ExitMode.RANDOM
## Exit id used in Fixed mode (exit 0 is in the Panther spawn room).
@export var fixed_exit_id: int = 0
## Random seed for the exit pick (0 = random every match).
@export var rng_seed: int = 0
@export_group("Local mode")
## Spawn both characters and start at once (one computer). Ignored while Net.is_networked().
@export var auto_start_local: bool = true
## Whose view the local match starts with.
@export_enum("panther", "clouseau") var start_view_role: String = "panther"
@export_group("Scenes")
@export var panther_scene: PackedScene = preload("res://scenes/characters/panther.tscn")
@export var clouseau_scene: PackedScene = preload("res://scenes/characters/clouseau.tscn")

## role -> Character
var characters: Dictionary = {}


func _notification(what: int) -> void:
	# Right after instancing, before anything enters the tree: use the map picked in the menu.
	if what == NOTIFICATION_SCENE_INSTANTIATED:
		MapCatalog.apply_selected(self)


func _ready() -> void:
	add_to_group("match")
	MatchState.setup(build_settings())
	get_map().get_characters_root().child_entered_tree.connect(_on_character_entered)
	MatchState.register_match(self)
	EndCutscene.reset()
	MatchState.match_ended.connect(_on_match_ended)
	_add_diamond_guard()
	MusicPlayer.ensure(get_tree())  # the quiet theme song (scripts/audio/music_player.gd)
	SfxPlayer.ensure(get_tree())  # ability and action sounds (scripts/audio/sfx_player.gd)
	add_child(GameFeel.new())  # camera and screen "juice" (scripts/world/game_feel.gd), visual only
	if MatchSeries.active:
		# A series of rounds (roles swap, a new map every round): scripts/match/match_series.gd.
		add_child(SeriesDirector.new())
	add_child(PauseMenu.new())  # Esc: resume, restart (one computer), main menu, exit
	if auto_start_local and not Net.is_networked():
		spawn_character(Roles.PANTHER)
		spawn_character(Roles.CLOUSEAU)
		LocalView.allow_switch = true
		LocalView.set_view_role(StringName(start_view_role))
		start_match()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart") and not Net.is_networked():
		MatchState.reset()
		get_tree().reload_current_scene()


## The settings dictionary for MatchState (exit ids come from the map).
func build_settings() -> Dictionary:
	return {
		"duration": match_duration,
		"countdown": countdown_time,
		"carry_speed_multiplier": carry_speed_multiplier,
		"exit_mode": exit_mode,
		"fixed_exit_id": fixed_exit_id,
		"exit_ids": get_map().get_exit_ids(),
		"rng_seed": rng_seed,
	}


## Instance a character at its spawn point. Not added to the tree (a MultiplayerSpawner may do that).
func build_character(role: StringName, peer_id: int = 1) -> Character:
	var scene: PackedScene = panther_scene if role == Roles.PANTHER else clouseau_scene
	var character := scene.instantiate() as Character
	character.name = "Panther" if role == Roles.PANTHER else "Clouseau"
	character.peer_id = peer_id
	character.position = get_map().get_spawn_position(role)
	return character


func spawn_character(role: StringName, peer_id: int = 1) -> Character:
	var character: Character = build_character(role, peer_id)
	get_map().get_characters_root().add_child(character)
	return character


func get_character(role: StringName) -> Character:
	return characters.get(role) as Character


func get_map() -> Map:
	return $Map as Map


func start_match() -> void:
	MatchState.start_countdown()


## The end-of-round animation (the catch, the escape through the floor); see EndCutscene.
func _on_match_ended(_winner: StringName, reason: StringName) -> void:
	EndCutscene.begin(self, reason)


func _on_character_entered(node: Node) -> void:
	var character := node as Character
	if character == null:
		return
	characters[character.role] = character
	if character.role == Roles.CLOUSEAU:
		# He may not come within 2 tiles of the diamond (DiamondGuard): his body masks in its wall.
		character.collision_mask |= DiamondGuard.LAYER
	if character.role == Roles.PANTHER:
		_add_footprint_trail(character)
	character_spawned.emit(character)


## The no-entry ring around the diamond (Clouseau only), on the floor under the fog.
func _add_diamond_guard() -> void:
	var diamond: Diamond = get_map().get_diamond()
	if diamond == null:
		return
	var guard := DiamondGuard.new()
	guard.name = "DiamondGuard"
	get_map().get_node("FloorDecals").add_child(guard)
	guard.global_position = diamond.global_position


## The Panther's paw print trail, on the floor under the fog (seen by whoever can see that floor).
func _add_footprint_trail(panther: Character) -> void:
	var trail := FootprintTrail.new()
	trail.name = "FootprintTrail"
	get_map().get_node("FloorDecals").add_child(trail)
	trail.setup(panther)
