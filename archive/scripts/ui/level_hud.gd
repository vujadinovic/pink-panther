class_name LevelHud
extends CanvasLayer
## Title, objective line, inspector warning and a banner for the level
## prototypes (owned by area D). The alarm / diamond readout comes from the
## DebugHud next to it.

@onready var _title: Label = %Title
@onready var _objective: Label = %Objective
@onready var _banner: Label = %Banner
@onready var _threat: Label = %Threat

var _flash_left: float = 0.0


func _ready() -> void:
	_banner.text = ""
	_threat.text = ""


func _process(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_banner.text = ""


func set_title(text: String) -> void:
	_title.text = "%s   [Esc: levels]" % text


func set_objective(text: String) -> void:
	_objective.text = text


func set_threat(text: String) -> void:
	_threat.text = text


## A banner that stays until replaced.
func show_banner(text: String) -> void:
	_flash_left = 0.0
	_banner.text = text


## A banner that disappears by itself.
func flash(text: String, seconds: float) -> void:
	_banner.text = text
	_flash_left = seconds


func get_banner() -> String:
	return _banner.text
