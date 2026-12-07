class_name UiTransition
extends CanvasLayer
## The cartoon iris between scenes (menu -> match, round -> round, match -> menu): when a new scene
## appears the screen starts closed (INK with a pink rim) and the circle opens in T_IRIS_OPEN, like
## the end of an old cartoon played backwards. Reduce motion: a short fade instead.
##
## Scene changes are NOT delayed: whoever changes the scene (the menu, Net, the SeriesDirector) does
## it at once, and this node only plays the opening when SceneTree.scene_changed fires. So nothing in
## the game or the network waits for an animation.
##
## One node on the tree root, made by UiTransition.ensure() (the menu calls it), kept for the whole
## launch. Above everything (layer 100); it never takes clicks.

const NODE_NAME: StringName = &"UiTransition"
const LAYER: int = 100
const SHADER: Shader = preload("res://assets/shaders/iris.gdshader")

var _rect: ColorRect
var _material: ShaderMaterial
var _tween: Tween


static func ensure() -> UiTransition:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return null
	var existing := tree.root.get_node_or_null(NodePath(String(NODE_NAME))) as UiTransition
	if existing != null:
		return existing
	var node := UiTransition.new()
	node.name = NODE_NAME
	tree.root.add_child.call_deferred(node)
	return node


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter(&"ink_color", UiPalette.INK)
	_material.set_shader_parameter(&"rim_color", UiPalette.PINK)
	_rect = ColorRect.new()
	_rect.name = "Iris"
	_rect.material = _material
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.visible = false
	add_child(_rect)
	get_tree().scene_changed.connect(play_open)


## Start closed and open the iris (called on every scene change; can be called by hand too).
func play_open() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var view: Vector2 = get_viewport().get_visible_rect().size
	_material.set_shader_parameter(&"screen_size", view)
	_material.set_shader_parameter(&"center", Vector2(0.5, 0.5))
	_rect.visible = true
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	if UiSettings.get_reduce_motion():
		_material.set_shader_parameter(&"progress", 0.0)
		_rect.color = UiPalette.INK
		_rect.material = null
		_rect.modulate.a = 1.0
		_tween.tween_property(_rect, "modulate:a", 0.0, UiPalette.T_FADE)
	else:
		_rect.material = _material
		_rect.modulate.a = 1.0
		_material.set_shader_parameter(&"progress", 1.0)
		_tween.tween_method(_set_progress, 1.0, 0.0, UiPalette.T_IRIS_OPEN) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func() -> void: _rect.visible = false)


func _set_progress(value: float) -> void:
	_material.set_shader_parameter(&"progress", value)
