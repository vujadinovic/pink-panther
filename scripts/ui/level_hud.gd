class_name LevelHud
extends CanvasLayer
## Title, objective line and a banner for the level prototypes (owned by area D).
## The alarm / diamond readout comes from the DebugHud next to it.

@onready var _title: Label = %Title
@onready var _objective: Label = %Objective
@onready var _banner: Label = %Banner


func _ready() -> void:
	_banner.text = ""


func set_title(text: String) -> void:
	_title.text = "%s   [Esc: levels]" % text


func set_objective(text: String) -> void:
	_objective.text = text


func show_banner(text: String) -> void:
	_banner.text = text


func get_banner() -> String:
	return _banner.text
